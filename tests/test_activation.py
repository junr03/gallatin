import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('activation', Path(__file__).resolve().parents[1] / 'scripts/activation.py')
activation = importlib.util.module_from_spec(spec)
spec.loader.exec_module(activation)


class MacRexTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.system = Path(tmp.name)
        manifest = self.system / 'etc/gallatin/rex'
        manifest.parent.mkdir(parents=True)
        manifest.write_text('/test/bin/rex')
        self.events = []

    def configure(self, running, fail=None):
        def rex(command, *, env, check, **kwargs):
            nonlocal running
            self.assertEqual(command[:2], ['/test/bin/rex', '--autostart=false'])
            self.assertNotIn('REX_SERVER', env)
            action = ' '.join(command[2:])
            self.events.append(action)
            if action == fail:
                if check:
                    raise subprocess.CalledProcessError(1, command)
                return subprocess.CompletedProcess(command, 1)
            if action == 'server status --json' and running is None:
                return subprocess.CompletedProcess(command, 1)
            if action == 'server start --tailscale --restore':
                running = 'new'
            value = 'new' if action == 'version --json' else running
            return subprocess.CompletedProcess(command, 0, json.dumps({'rex_version': value}))

        with patch.dict(os.environ, {'REX_SERVER': 'remote'}), \
                patch.object(activation.subprocess, 'run', side_effect=rex), \
                patch.object(activation, 'before_service_restart', lambda: self.events.append('detach')):
            activation.configure_mac_rex(self.system)

    def test_upgrade_checks_config_and_detaches_before_stop(self):
        self.configure('old')
        self.assertEqual(self.events, [
            'server status --json', 'version --json', 'config check', 'detach', 'server stop',
            'server start --tailscale --restore', 'server tailscale on', 'config reload',
            'server status --json',
        ])

    def test_matching_version_reloads_even_if_tailscale_fails(self):
        self.configure('new', fail='server tailscale on')
        self.assertEqual(self.events, [
            'server status --json', 'version --json', 'server tailscale on', 'config reload',
            'server status --json',
        ])

    def test_stopped_server_starts_without_detaching(self):
        self.configure(None)
        self.assertIn('server start --tailscale --restore', self.events)
        self.assertNotIn('detach', self.events)
        self.assertNotIn('server stop', self.events)

    def test_invalid_config_leaves_existing_server_running(self):
        self.configure('old', fail='config check')
        self.assertEqual(self.events[-1], 'config check')
        self.assertNotIn('server stop', self.events)

    def test_missing_cask_does_not_block_switch(self):
        with patch.dict(os.environ, {'XDG_STATE_HOME': str(self.system)}), \
                patch.object(activation, 'activate'), \
                patch.object(activation, 'previous', return_value={'system': 'old'}), \
                patch.object(activation.subprocess, 'run', side_effect=FileNotFoundError) as run:
            activation.switch({'family': 'blacktail'}, [str(self.system)])
            run.assert_called_once()
            self.assertEqual(json.loads(activation.state_file().read_text())['status'], 'complete')


class ActivationTest(unittest.TestCase):
    def test_partial_failure_records_attempt_and_rollback_restores_both_layers(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}):
            before = {'system': '/nix/store/old-system', 'user': '/nix/store/old-user'}
            calls = []
            def activate(family, layer, path):
                calls.append((layer, path))
                if path == '/nix/store/new-user':
                    raise subprocess.CalledProcessError(1, 'activate')
            with patch.object(activation, 'previous', return_value=before), patch.object(activation, 'activate', side_effect=activate), patch.object(activation, 'activate_services'):
                with self.assertRaises(subprocess.CalledProcessError):
                    activation.switch({'family': 'hyalite', 'profile': 'ubuntu'}, ['/nix/store/new-user', '/nix/store/new-system'])
                record = json.loads(activation.state_file().read_text())
                self.assertEqual(record['completed'], ['system'])
                self.assertEqual(record['attempted'], 'user')
                self.assertEqual(record['status'], 'failed')
                activation.rollback({'family': 'hyalite', 'profile': 'ubuntu'})
                self.assertEqual(calls[-2:], [('system', before['system']), ('user', before['user'])])

    def test_unresolved_switch_cannot_be_overwritten(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}):
            activation.save({'status': 'failed'})
            with patch.object(activation, 'activate') as activate:
                with self.assertRaises(ValueError):
                    activation.switch({'family': 'blacktail', 'profile': 'personal'}, ['/nix/store/new'])
                activate.assert_not_called()

    def test_blacktail_can_switch_after_failed_rollback_and_preserves_original_generation(self):
        selection = {'family': 'blacktail', 'profile': 'work', 'username': 'example', 'host': 'mac'}
        before = {'system': '/nix/store/last-good'}
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}), \
                patch.object(activation, 'previous', return_value=before) as previous, \
                patch.object(activation, 'execute') as execute:
            failure = subprocess.CalledProcessError(1, 'activate')
            execute.side_effect = [None, failure, None, failure, None, failure]
            with self.assertRaises(subprocess.CalledProcessError):
                activation.switch(selection, ['/nix/store/broken'])
            with self.assertRaisesRegex(RuntimeError, 'rollback incomplete'):
                activation.rollback(selection)
            with self.assertRaises(subprocess.CalledProcessError):
                activation.switch(selection, ['/nix/store/still-broken'])
            execute.side_effect = None
            activation.switch(selection, ['/nix/store/fixed'])
            execute.assert_called_with(['sudo', '-H', '/nix/store/fixed/activate'])
            previous.assert_called_once_with('blacktail')
            record = json.loads(activation.state_file().read_text())
            self.assertEqual(record['status'], 'complete')
            self.assertEqual(record['previous'], before)
            activation.rollback(selection)
            execute.assert_called_with(['sudo', '-H', '/nix/store/last-good/activate'])

    def test_blacktail_retry_rejects_changed_target(self):
        selection = {'family': 'blacktail', 'profile': 'work', 'username': 'example', 'host': 'mac'}
        record = {'selection': selection, 'previous': {'system': '/nix/store/old'}, 'status': 'failed'}
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}), \
                patch.object(activation, 'activate') as activate:
            activation.save(record)
            for key, value in [('profile', 'personal'), ('username', 'other'), ('host', 'other')]:
                with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'unresolved'):
                    activation.switch(selection | {key: value}, ['/nix/store/new'])
            activate.assert_not_called()
            self.assertEqual(json.loads(activation.state_file().read_text()), record)

    def test_blacktail_retry_requires_the_saved_generation_record(self):
        selection = {'family': 'blacktail', 'profile': 'work', 'username': None, 'host': None}
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}), \
                patch.object(activation, 'activate') as activate:
            for previous in (None, {}, {'system': None}):
                record = {'selection': selection, 'previous': previous, 'status': 'activating'}
                activation.save(record)
                with self.subTest(previous=previous), self.assertRaisesRegex(ValueError, 'generation'):
                    activation.switch(selection, ['/nix/store/new'])
                self.assertEqual(json.loads(activation.state_file().read_text()), record)
            activate.assert_not_called()

    def test_electricpeak_retries_with_the_original_rollback_generation(self):
        selection = {'family': 'electricpeak', 'profile': 'server', 'host': None, 'username': None}
        before = {'system': '/nix/store/last-good'}
        new = '/nix/store/fixed-system'
        services = [
            ['systemctl', '--user', 'daemon-reload'],
            ['systemctl', '--user', 'restart', 'rex.service'],
            ['systemctl', '--user', 'is-active', '--quiet', 'rex.service'],
        ]
        for status in ('failed', 'activating', 'rolling-back'):
            with self.subTest(status=status), tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}):
                activation.save({'selection': selection, 'previous': before, 'status': status})
                with patch.object(activation, 'previous', return_value={'system': '/nix/store/partial'}), patch.object(activation, 'execute') as execute:
                    activation.switch(selection, [new])
                    record = json.loads(activation.state_file().read_text())
                    self.assertEqual(record['status'], 'complete')
                    self.assertEqual(record['previous'], before)
                    self.assertEqual([call.args[0] for call in execute.call_args_list], [
                        ['sudo', '-H', 'nix-env', '--profile', '/nix/var/nix/profiles/system', '--set', new],
                        ['sudo', '-H', new + '/bin/switch-to-configuration', 'switch'],
                    ] + services)
                    execute.reset_mock()
                    activation.rollback(selection)
                    self.assertEqual([call.args[0] for call in execute.call_args_list], [
                        ['sudo', '-H', 'nix-env', '--profile', '/nix/var/nix/profiles/system', '--set', before['system']],
                        ['sudo', '-H', before['system'] + '/bin/switch-to-configuration', 'switch'],
                    ] + services)

    def test_legacy_profile_is_used_when_xdg_directory_has_no_generation(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            xdg, legacy, older = root / 'xdg', root / 'global', root / 'old'
            for directory in (xdg, legacy, older):
                directory.mkdir()
            (legacy / 'home-manager').touch()
            self.assertEqual(activation.home_profile(xdg, legacy, older), legacy / 'home-manager')

    def test_concurrent_operations_are_rejected(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}):
            with activation.operation_lock():
                with self.assertRaises(ValueError):
                    with activation.operation_lock():
                        pass

    def test_missing_previous_generation_requires_explicit_first_activation(self):
        with patch.object(activation, 'previous', return_value={'system': None}), patch.object(activation, 'activate') as activate:
            with self.assertRaises(ValueError):
                activation.switch({'family': 'blacktail', 'profile': 'personal'}, ['/nix/store/new'])
            activate.assert_not_called()

    def test_hyalite_service_activation_starts_and_verifies_rex(self):
        with patch.object(activation, 'execute') as execute:
            activation.activate_services('hyalite')
            commands = [call.args[0] for call in execute.call_args_list]
            self.assertEqual(commands, [
                ['systemctl', '--user', 'daemon-reload'],
                ['systemctl', '--user', 'enable', '--now', 'devbox-keepalive.timer'],
                ['systemctl', '--user', 'enable', '--now', 'rex.socket'],
                ['systemctl', '--user', 'restart', 'rex.service'],
                ['systemctl', '--user', 'is-active', '--quiet', 'rex.socket'],
                ['systemctl', '--user', 'is-active', '--quiet', 'rex.service'],
            ])

    def test_linux_detaches_before_restarting_rex(self):
        for family in ('electricpeak', 'hyalite'):
            events = []
            with self.subTest(family=family), patch.object(activation, 'execute', side_effect=events.append), \
                    patch.object(activation, 'before_service_restart', side_effect=lambda: events.append('detach')):
                activation.activate_services(family)
                self.assertLess(events.index('detach'), events.index(['systemctl', '--user', 'restart', 'rex.service']))

    def test_hyalite_switch_finishes_service_activation(self):
        selection = {'family': 'hyalite', 'profile': 'ubuntu'}
        before = {'system': '/nix/store/old-system', 'user': '/nix/store/old-user'}
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}):
            with patch.object(activation, 'previous', return_value=before), \
                    patch.object(activation, 'activate'), \
                    patch.object(activation, 'activate_services') as activate_services:
                activation.switch(selection, ['/nix/store/new-user', '/nix/store/new-system'])
                activate_services.assert_called_once_with('hyalite')
            record = json.loads(activation.state_file().read_text())
            self.assertEqual(record['status'], 'complete')
            self.assertNotIn('phase', record)

    def test_hyalite_rollback_finishes_service_activation(self):
        selection = {'family': 'hyalite', 'profile': 'ubuntu'}
        record = {
            'selection': {'family': 'hyalite', 'profile': 'ubuntu', 'host': None, 'username': None},
            'previous': {'system': '/nix/store/old-system', 'user': '/nix/store/old-user'},
            'completed': ['system', 'user'],
            'status': 'failed',
        }
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'XDG_STATE_HOME': tmp}):
            activation.save(record)
            with patch.object(activation, 'activate'), \
                    patch.object(activation, 'activate_services') as activate_services:
                activation.rollback(selection)
                activate_services.assert_called_once_with('hyalite')
            saved = json.loads(activation.state_file().read_text())
            self.assertEqual(saved['status'], 'rolled-back')
            self.assertNotIn('phase', saved)


if __name__ == '__main__':
    unittest.main()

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

    def test_electricpeak_retries_with_the_original_rollback_generation(self):
        selection = {'family': 'electricpeak', 'profile': 'server', 'host': None, 'username': None}
        before = {'system': '/nix/store/last-good'}
        new = '/nix/store/fixed-system'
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
                    ])
                    activation.rollback(selection)
                    execute.assert_called_with(['sudo', '-H', before['system'] + '/bin/switch-to-configuration', 'switch'])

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

    def test_hyalite_detaches_before_restarting_rex(self):
        events = []
        def execute(command):
            events.append(command)
        with patch.object(activation, 'execute', side_effect=execute), \
                patch.object(activation, 'before_service_restart', side_effect=lambda: events.append('detach')):
            activation.activate_services('hyalite')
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

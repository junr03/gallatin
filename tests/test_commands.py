import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts' / 'gallatin'


class CommandsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.env = os.environ | {'XDG_CONFIG_HOME': str(self.root / 'config'), 'XDG_STATE_HOME': str(self.root / 'state')}

    def tearDown(self):
        self.tmp.cleanup()

    def run_command(self, *args):
        return subprocess.run([str(SCRIPT), *args], env=self.env, text=True, capture_output=True)

    def test_setup_saves_selection_and_build_reuses_it_with_overrides(self):
        result = self.run_command('setup', '--family', 'blacktail', '--profile', 'personal', '--example')
        self.assertEqual(result.returncode, 0, result.stderr)
        selection = json.loads((self.root / 'config/gallatin/selection.json').read_text())
        self.assertEqual(selection['family'], 'blacktail')
        self.assertEqual(selection['profile'], 'personal')
        result = self.run_command('build', '--profile', 'runner', '--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('darwinConfigurations.blacktail-example-runner.config.system.build.toplevel', result.stdout)
        self.assertNotIn('activate', result.stdout)

    def test_build_assembles_then_builds_both_layers_without_activation(self):
        source = self.root / 'source'
        (source / 'scripts').mkdir(parents=True)
        assemble = source / 'scripts/assemble'
        assemble.write_text("#!/usr/bin/env python3\nimport os, pathlib, sys\npathlib.Path(os.environ['ASSEMBLY_LOG']).write_text(' '.join(sys.argv[1:]))\np = pathlib.Path(sys.argv[sys.argv.index('--output') + 1]); p.mkdir()\n")
        assemble.chmod(0o755)
        binary = self.root / 'bin'
        binary.mkdir()
        nix = binary / 'nix'
        nix.write_text("#!/usr/bin/env python3\nimport os, pathlib, sys\npathlib.Path(os.environ['NIX_LOG']).write_text(' '.join(sys.argv[1:]))\n")
        nix.chmod(0o755)
        self.env.update({'PATH': str(binary) + os.pathsep + self.env['PATH'],
                         'ASSEMBLY_LOG': str(self.root / 'assembly.log'), 'NIX_LOG': str(self.root / 'nix.log')})
        result = self.run_command('build', '--family', 'hyalite', '--profile', 'ubuntu', '--example', '--source', str(source))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('--public-only', (self.root / 'assembly.log').read_text())
        call = (self.root / 'nix.log').read_text()
        self.assertIn('hyalite-example-home', call)
        self.assertIn('hyalite-example-system', call)
        self.assertNotIn('switch', call)

    def test_check_discovers_and_builds_all_registered_family_checks(self):
        source = self.root / 'source'
        (source / 'scripts').mkdir(parents=True)
        assemble = source / 'scripts/assemble'
        assemble.write_text('#!/usr/bin/env python3\nimport pathlib,sys\npathlib.Path(sys.argv[sys.argv.index("--output") + 1]).mkdir()\n')
        assemble.chmod(0o755)
        binary = self.root / 'bin'
        binary.mkdir()
        nix = binary / 'nix'
        nix.write_text('#!/usr/bin/env python3\nimport json,os,pathlib,sys\n'
                       'with pathlib.Path(os.environ["NIX_LOG"]).open("a") as log: log.write(json.dumps(sys.argv[1:]) + "\\n")\n'
                       'if sys.argv[1] == "eval": print(json.dumps(["hyalite-new-check", "shared-example"]))\n')
        nix.chmod(0o755)
        self.env.update({'PATH': str(binary) + os.pathsep + self.env['PATH'], 'NIX_LOG': str(self.root / 'nix.log')})
        result = self.run_command('check', '--family', 'hyalite', '--profile', 'ubuntu', '--example', '--source', str(source))
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = [json.loads(line) for line in (self.root / 'nix.log').read_text().splitlines()]
        self.assertIn('#familyChecks.x86_64-linux.hyalite', calls[0][-1])
        self.assertTrue(any('#checks.x86_64-linux.hyalite-new-check' in arg for arg in calls[1]))
        self.assertTrue(any('#checks.x86_64-linux.shared-example' in arg for arg in calls[1]))

    def test_blacktail_host_values_only_change_disposable_relative_inputs(self):
        source = self.root / 'source'
        (source / 'scripts').mkdir(parents=True)
        assemble = source / 'scripts/assemble'
        assemble.write_text("#!/usr/bin/env python3\nimport pathlib, sys\npathlib.Path(sys.argv[sys.argv.index('--output') + 1]).mkdir()\n")
        assemble.chmod(0o755)
        binary = self.root / 'bin'
        binary.mkdir()
        nix = binary / 'nix'
        nix.write_text("#!/usr/bin/env python3\nimport json,os,pathlib,sys\ntree = pathlib.Path(sys.argv[-1].split('#')[0].removeprefix('path:'))\ndata = {name: (tree / 'blacktail' / directory / filename).read_text() for name,directory,filename in [('username', 'username-input', 'username'), ('host', 'mac-name-input', 'name')]}\npathlib.Path(os.environ['NIX_LOG']).write_text(json.dumps(data))\n")
        nix.chmod(0o755)
        self.env.update({'PATH': str(binary) + os.pathsep + self.env['PATH'], 'NIX_LOG': str(self.root / 'nix.log')})
        result = self.run_command('build', '--family', 'blacktail', '--profile', 'personal', '--username', 'sample', '--host', 'sample-mac', '--source', str(source))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads((self.root / 'nix.log').read_text()), {'username': 'sample', 'host': 'sample-mac'})
        self.assertFalse((source / 'blacktail').exists())

    def test_build_failure_prevents_switch(self):
        source = self.root / 'source'
        (source / 'scripts').mkdir(parents=True)
        assemble = source / 'scripts/assemble'
        assemble.write_text("#!/usr/bin/env python3\nimport pathlib, sys\npathlib.Path(sys.argv[sys.argv.index('--output') + 1]).mkdir()\n")
        assemble.chmod(0o755)
        binary = self.root / 'bin'
        binary.mkdir()
        nix = binary / 'nix'
        nix.write_text("#!/bin/sh\nexit 1\n")
        nix.chmod(0o755)
        self.env['PATH'] = str(binary) + os.pathsep + self.env['PATH']
        self.env['XDG_STATE_HOME'] = str(self.root / 'state')
        result = self.run_command('switch', '--family', 'hyalite', '--profile', 'ubuntu', '--source', str(source))
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.root / 'state/gallatin/rollback.json').exists())

    def test_electricpeak_switch_reaches_build_from_rex_session(self):
        source = self.root / 'source'
        (source / 'scripts').mkdir(parents=True)
        assemble = source / 'scripts/assemble'
        assemble.write_text('#!/usr/bin/env python3\nimport pathlib,sys\n'
                            'pathlib.Path(sys.argv[sys.argv.index("--output") + 1]).mkdir()\n')
        assemble.chmod(0o755)
        binary = self.root / 'bin'
        binary.mkdir()
        scope = binary / 'systemd-run'
        scope.write_text('#!/usr/bin/env python3\nimport os,sys\n'
                         'args = sys.argv[sys.argv.index("--") + 1:]\n'
                         'os.execv(args[0], args)\n')
        scope.chmod(0o755)
        nix = binary / 'nix'
        nix.write_text('#!/usr/bin/env python3\nimport os,pathlib,sys\n'
                       'assert os.environ["GALLATIN_SYSTEMD_SCOPE"] == "1"\n'
                       'pathlib.Path(os.environ["NIX_LOG"]).write_text(" ".join(sys.argv[1:]))\n'
                       'sys.exit(1)\n')
        nix.chmod(0o755)
        self.env.update({'PATH': str(binary) + os.pathsep + self.env['PATH'],
                         'NIX_LOG': str(self.root / 'nix.log'),
                         'REX_BIN_DIR': '/example/rex', 'INVOCATION_ID': 'example'})
        result = self.run_command('switch', '--family', 'electricpeak', '--profile', 'server', '--source', str(source))
        self.assertNotEqual(result.returncode, 0)  # The fake build fails intentionally.
        self.assertIn('nixosConfigurations.electricpeak.config.system.build.toplevel',
                      (self.root / 'nix.log').read_text())
        self.assertFalse((self.root / 'state/gallatin/rollback.json').exists())

    def test_hyalite_switch_from_rex_runs_in_a_surviving_user_scope(self):
        binary = self.root / 'bin'
        binary.mkdir()
        systemd_run = binary / 'systemd-run'
        systemd_run.write_text('#!/usr/bin/env python3\nimport json,os,pathlib,sys\n'
                               'pathlib.Path(os.environ["SCOPE_LOG"]).write_text(json.dumps({"args": sys.argv[1:], "scope": os.environ.get("GALLATIN_SYSTEMD_SCOPE"), "rex": os.environ.get("REX_BIN_DIR"), "invocation": os.environ.get("INVOCATION_ID")}))\n')
        systemd_run.chmod(0o755)
        self.env.update({'PATH': str(binary) + os.pathsep + self.env['PATH'],
                         'REX_BIN_DIR': '/example/rex', 'INVOCATION_ID': 'example',
                         'SCOPE_LOG': str(self.root / 'scope.json')})
        result = self.run_command('switch', '--family', 'hyalite', '--profile', 'ubuntu',
                                  '--source', str(self.root / 'source'))
        self.assertEqual(result.returncode, 0, result.stderr)
        scope = json.loads((self.root / 'scope.json').read_text())
        self.assertIn('--user', scope['args'])
        self.assertIn('--scope', scope['args'])
        self.assertIn(str(SCRIPT), scope['args'])
        self.assertIn('switch', scope['args'])
        self.assertEqual(scope['scope'], '1')
        self.assertIsNone(scope['rex'])
        self.assertIsNone(scope['invocation'])
        self.assertFalse((self.root / 'state/gallatin/rollback.json').exists())

    def test_switch_hides_routine_output_but_reports_activation_failure(self):
        source = self.root / 'source'
        (source / 'scripts').mkdir(parents=True)
        assemble = source / 'scripts/assemble'
        assemble.write_text('#!/usr/bin/env python3\nimport pathlib,sys\n'
                            'pathlib.Path(sys.argv[sys.argv.index("--output") + 1]).mkdir()\n')
        assemble.chmod(0o755)
        binary = self.root / 'bin'
        binary.mkdir()
        nix = binary / 'nix'
        nix.write_text('#!/usr/bin/env python3\nimport json\n'
                       'print(json.dumps([{"outputs": {"out": "/nix/store/fake-system"}}]))\n')
        nix.chmod(0o755)
        sudo = binary / 'sudo'
        sudo.write_text('#!/usr/bin/env python3\nimport os,sys\n'
                        'if "--set" not in sys.argv:\n'
                        ' print("Homebrew bundle detail\\nNeovim plugin checkout detail")\n'
                        ' if os.environ.get("FAIL_ACTIVATION"):\n'
                        '  print("completion failed", file=sys.stderr); sys.exit(9)\n')
        sudo.chmod(0o755)
        self.env['PATH'] = str(binary) + os.pathsep + self.env['PATH']
        args = ('switch', '--family', 'blacktail', '--profile', 'work',
                '--first-activation', '--source', str(source))
        result = self.run_command(*args)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn('Homebrew bundle detail', result.stdout)
        self.assertNotIn('Neovim plugin checkout detail', result.stdout)
        state = self.root / 'state/gallatin/rollback.json'
        self.assertEqual(json.loads(state.read_text())['status'], 'complete')
        self.assertIn('Homebrew bundle detail', next((state.parent / 'logs').glob('*.log')).read_text())

        self.env['FAIL_ACTIVATION'] = '1'
        result = self.run_command(*args)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('completion failed', result.stderr)
        self.assertIn('rerun nix run .#switch', result.stdout)
        self.assertIn('nix run .#rollback', result.stdout)
        self.assertEqual(json.loads(state.read_text())['status'], 'failed')

        del self.env['FAIL_ACTIVATION']
        result = self.run_command(*args)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(state.read_text())['status'], 'complete')

    def test_family_override_drops_other_family_host_settings(self):
        self.assertEqual(self.run_command('setup', '--family', 'blacktail', '--profile', 'personal',
                                          '--host', 'sample', '--username', 'sample').returncode, 0)
        result = self.run_command('build', '--family', 'hyalite', '--profile', 'ubuntu', '--example', '--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_update_reports_incomplete_after_automated_steps(self):
        import importlib.util
        import sys
        from unittest.mock import patch
        scripts = str(SCRIPT.parent)
        with patch.object(sys, 'path', [scripts] + sys.path):
            spec = importlib.util.spec_from_file_location('gallatin_test', SCRIPT)
            if spec is None:
                from importlib.machinery import SourceFileLoader
                loader = SourceFileLoader('gallatin_test', str(SCRIPT))
                spec = importlib.util.spec_from_loader(loader.name, loader)
            module = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(module)
            with patch.object(sys, 'argv', ['gallatin', 'update', '--source', str(self.root)]), \
                 patch.dict(os.environ, self.env, clear=True), \
                 patch.object(module.subprocess, 'run') as run:
                self.assertEqual(module.main(), 2)
                self.assertEqual(run.call_count, 2)

    def test_update_does_not_require_a_selection(self):
        self.assertEqual(self.run_command('update', '--dry-run').returncode, 0)

    def test_hyalite_build_includes_both_layers(self):
        result = self.run_command('build', '--family', 'hyalite', '--profile', 'ubuntu', '--example', '--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('packages.x86_64-linux.hyalite-example-home', result.stdout)
        self.assertIn('packages.x86_64-linux.hyalite-example-system', result.stdout)

    def test_missing_selection_and_unknown_profile_fail(self):
        self.assertNotEqual(self.run_command('build', '--dry-run').returncode, 0)
        self.assertNotEqual(self.run_command('build', '--family', 'blacktail', '--profile', 'unknown', '--dry-run').returncode, 0)


if __name__ == '__main__':
    unittest.main()

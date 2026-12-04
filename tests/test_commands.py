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
        self.env = os.environ | {'XDG_CONFIG_HOME': str(self.root / 'config')}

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

    def test_blacktail_host_values_use_flake_input_overrides(self):
        source = self.root / 'source'
        (source / 'scripts').mkdir(parents=True)
        assemble = source / 'scripts/assemble'
        assemble.write_text("#!/usr/bin/env python3\nimport pathlib, sys\npathlib.Path(sys.argv[sys.argv.index('--output') + 1]).mkdir()\n")
        assemble.chmod(0o755)
        binary = self.root / 'bin'
        binary.mkdir()
        nix = binary / 'nix'
        nix.write_text("#!/usr/bin/env python3\nimport os,pathlib,sys\npathlib.Path(os.environ['NIX_LOG']).write_text(' '.join(sys.argv[1:]))\n")
        nix.chmod(0o755)
        self.env.update({'PATH': str(binary) + os.pathsep + self.env['PATH'], 'NIX_LOG': str(self.root / 'nix.log')})
        result = self.run_command('build', '--family', 'blacktail', '--profile', 'personal', '--username', 'sample', '--host', 'sample-mac', '--source', str(source))
        self.assertEqual(result.returncode, 0, result.stderr)
        call = (self.root / 'nix.log').read_text()
        self.assertIn('--override-input blacktailUsername', call)
        self.assertIn('--override-input blacktailMacName', call)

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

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

    def test_family_override_drops_other_family_host_settings(self):
        self.assertEqual(self.run_command('setup', '--family', 'blacktail', '--profile', 'personal',
                                          '--host', 'sample', '--username', 'sample').returncode, 0)
        result = self.run_command('build', '--family', 'hyalite', '--profile', 'ubuntu', '--example', '--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)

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

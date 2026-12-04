import contextlib
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('updater', Path(__file__).resolve().parents[1] / 'scripts/update-pins.py')
updater = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updater)


class UpdatePinsTest(unittest.TestCase):
    def test_updates_skill_and_runner_pins_and_reports_gated_sources(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            pin = root / 'shared/skills/repositories.nix'
            pin.parent.mkdir(parents=True)
            pin.write_text('rev = "' + 'a' * 40 + '";\n')
            runner = root / 'shared/runners/github-actions-runner.nix'
            runner.parent.mkdir(parents=True)
            runner.write_text('"x86_64-linux" = { version = "1"; url = "old"; sha256 = "old"; };\n"aarch64-darwin" = { version = "1"; url = "old"; sha256 = "old"; };\n')
            version = '2.3.4'
            names = [f'actions-runner-linux-x64-{version}.tar.gz', f'actions-runner-osx-arm64-{version}.tar.gz']
            release = {'tag_name': 'v' + version, 'assets': [{'name': n, 'digest': 'sha256:' + 'c' * 64,
                       'browser_download_url': f'https://github.com/actions/runner/releases/download/v{version}/{n}'} for n in names]}
            response = io.BytesIO(json.dumps(release).encode())
            output = io.StringIO()
            with patch.object(sys, 'argv', ['update-pins', str(root)]), patch.object(updater.subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, 'b' * 40 + '\tHEAD\n')), patch.object(updater.urllib.request, 'urlopen', return_value=response), contextlib.redirect_stdout(output):
                self.assertEqual(updater.main(), 0)
            self.assertIn('b' * 40, pin.read_text())
            self.assertEqual(runner.read_text().count('c' * 64), 2)
            self.assertIn(version, runner.read_text())
            for name in ('lazy-lock.json', 'nuphy-io.rb', 'postgres-mcp', 'containers/source'):
                self.assertIn(name, output.getvalue())

    def test_runner_rejects_unverified_asset_before_writing(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runner = root / 'shared/runners/github-actions-runner.nix'
            runner.parent.mkdir(parents=True)
            runner.write_text('unchanged')
            with self.assertRaises(ValueError):
                updater.update_runner(root, {'tag_name': 'v2.3.4', 'assets': []})
            self.assertEqual(runner.read_text(), 'unchanged')


if __name__ == '__main__':
    unittest.main()

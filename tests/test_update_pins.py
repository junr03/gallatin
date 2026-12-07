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
    @staticmethod
    def codex_release():
        tag = 'rust-v0.174.0'
        names = ['codex-package-aarch64-apple-darwin.tar.gz', 'codex-package-x86_64-unknown-linux-musl.tar.gz']
        return {'tag_name': tag, 'assets': [
            {'name': name, 'digest': 'sha256:' + 'a' * 64,
             'browser_download_url': f'https://github.com/openai/codex/releases/download/{tag}/{name}'}
            for name in names
        ]}

    def test_codex_rejects_invalid_releases_without_writing(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / 'shared/packages/codex-release.json'
            path.parent.mkdir(parents=True)
            path.write_text('unchanged')
            for change in ('draft', 'prerelease', 'tag', 'missing', 'digest', 'url'):
                release = self.codex_release()
                if change in ('draft', 'prerelease'):
                    release[change] = True
                elif change == 'tag':
                    release['tag_name'] = 'rust-v0.174.0-rc1'
                elif change == 'missing':
                    release['assets'].pop()
                elif change == 'digest':
                    release['assets'][1]['digest'] = 'sha256:bad'
                else:
                    release['assets'][1]['browser_download_url'] = 'https://example.com/file'
                with self.subTest(change=change), self.assertRaises(ValueError):
                    updater.update_codex(root, release)
                self.assertEqual(path.read_text(), 'unchanged')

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
            codex_path = root / 'shared/packages/codex-release.json'
            codex_path.parent.mkdir(parents=True)
            codex_path.write_text('{}')
            codex = self.codex_release()
            responses = [io.BytesIO(json.dumps(item).encode()) for item in (release, codex)]
            output = io.StringIO()
            with patch.object(sys, 'argv', ['update-pins', str(root)]), patch.object(updater.subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, 'b' * 40 + '\tHEAD\n')), patch.object(updater.urllib.request, 'urlopen', side_effect=responses), contextlib.redirect_stdout(output):
                self.assertEqual(updater.main(), 0)
            self.assertIn('b' * 40, pin.read_text())
            self.assertEqual(runner.read_text().count('c' * 64), 2)
            self.assertIn(version, runner.read_text())
            self.assertEqual(json.loads(codex_path.read_text())['version'], '0.174.0')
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

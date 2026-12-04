import json
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts' / 'assemble'


def git(repo, *args):
    return subprocess.run(['git', '-C', str(repo), *args], check=True, text=True, capture_output=True).stdout.strip()


def repository(path, name, contents):
    path.mkdir()
    git(path, 'init', '-q')
    git(path, 'config', 'user.name', 'Assembly Test')
    git(path, 'config', 'user.email', 'assembly@example.invalid')
    git(path, 'config', 'commit.gpgsign', 'false')
    (path / name).write_text(contents)
    git(path, 'add', '.')
    git(path, 'commit', '-qm', 'fixture')
    return git(path, 'rev-parse', 'HEAD')


class AssemblyTest(unittest.TestCase):
    def test_selected_pair_contains_exact_commits(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            public, private, output = root / 'public', root / 'private', root / 'output'
            public_rev = repository(public, 'public.txt', 'public revision one')
            private_rev = repository(private, 'private.txt', 'private revision one')
            (public / 'public.txt').write_text('uncommitted public change')
            (private / 'private.txt').write_text('uncommitted private change')
            result = subprocess.run([str(SCRIPT), '--public-source', str(public), '--public-revision', public_rev,
                                     '--private-source', str(private), '--private-revision', private_rev,
                                     '--output', str(output)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(output.stat().st_mode & 0o777, 0o700)
            self.assertEqual((output / 'public.txt').read_text(), 'public revision one')
            self.assertEqual((output / 'sensitive/private.txt').read_text(), 'private revision one')
            self.assertEqual(json.loads((output / '.gallatin-assembly.json').read_text()),
                             {'publicRevision': public_rev, 'privateRevision': private_rev})

    def test_public_only_needs_no_private_source_or_pin(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            public, output = root / 'public', root / 'output'
            public_rev = repository(public, 'public.txt', 'public')
            result = subprocess.run([str(SCRIPT), '--public-source', str(public), '--public-only',
                                     '--private-source', str(root / 'missing'), '--output', str(output)],
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse((output / 'sensitive').exists())
            self.assertEqual(json.loads((output / '.gallatin-assembly.json').read_text()),
                             {'publicRevision': public_rev, 'privateRevision': None})

    def test_missing_or_invalid_private_revision_fails_without_output(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            public, private = root / 'public', root / 'private'
            repository(public, 'public.txt', 'public')
            repository(private, 'private.txt', 'private')
            for revision in (None, 'not-a-sha', '0' * 40):
                with self.subTest(revision=revision):
                    output = root / 'output'
                    args = [str(SCRIPT), '--public-source', str(public), '--private-source', str(private),
                            '--output', str(output)]
                    if revision is not None:
                        args += ['--private-revision', revision]
                    result = subprocess.run(args, capture_output=True, text=True)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertFalse(output.exists())

    def test_reserved_metadata_path_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            public, output = root / 'public', root / 'output'
            repository(public, '.gallatin-assembly.json', 'reserved')
            result = subprocess.run([str(SCRIPT), '--public-source', str(public), '--public-only',
                                     '--output', str(output)], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(output.exists())

    def test_pin_is_read_from_selected_public_commit(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            public, private, output = root / 'public', root / 'private', root / 'output'
            private_rev = repository(private, 'private.txt', 'private')
            repository(public, 'private-revision', private_rev + '\n')
            result = subprocess.run([str(SCRIPT), '--public-source', str(public), '--private-source', str(private),
                                     '--output', str(output)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(json.loads((output / '.gallatin-assembly.json').read_text())['privateRevision'], private_rev)


if __name__ == '__main__':
    unittest.main()

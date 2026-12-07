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

    def test_private_family_contracts_complete_partial_and_absent(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            public, private = root / 'public', root / 'private'
            manifest = {'blacktail': {'privateFiles': ['default.nix']},
                        'hyalite': {'privateFiles': ['home.nix', 'system/default.nix']}}
            repository(public, 'family-contracts.json', json.dumps(manifest))
            repository(private, 'README', 'private')
            (private / 'blacktail').mkdir()
            (private / 'blacktail/default.nix').write_text('private contents')
            git(private, 'add', '.')
            git(private, 'commit', '-qm', 'complete')
            complete = git(private, 'rev-parse', 'HEAD')
            def assemble(revision, output):
                return subprocess.run([str(SCRIPT), '--public-source', str(public), '--private-source', str(private),
                                       '--private-revision', revision, '--output', str(output)], capture_output=True, text=True)
            result = assemble(complete, root / 'complete')
            self.assertEqual(result.returncode, 0, result.stderr)  # Hyalite is absent and optional.
            (private / 'hyalite').mkdir()
            (private / 'hyalite/home.nix').write_text('do not reveal this')
            git(private, 'add', '.')
            git(private, 'commit', '-qm', 'partial')
            result = assemble(git(private, 'rev-parse', 'HEAD'), root / 'partial')
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('hyalite', result.stderr)
            self.assertIn('system/default.nix', result.stderr)
            self.assertNotIn('do not reveal this', result.stderr)
            self.assertFalse((root / 'partial').exists())

    def test_manifest_is_from_selected_commit_and_public_only_bypasses_it(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            public, private = root / 'public', root / 'private'
            older = repository(public, 'family-contracts.json', json.dumps({'blacktail': {'privateFiles': ['default.nix']}}))
            (public / 'family-contracts.json').write_text(json.dumps({'blacktail': {'privateFiles': ['other.nix']}}))
            git(public, 'add', '.')
            git(public, 'commit', '-qm', 'new contract')
            revision = repository(private, 'README', 'private')
            (private / 'blacktail').mkdir()
            (private / 'blacktail/default.nix').write_text('complete for older')
            git(private, 'add', '.')
            git(private, 'commit', '-qm', 'private contract')
            revision = git(private, 'rev-parse', 'HEAD')
            args = [str(SCRIPT), '--public-source', str(public), '--private-source', str(private), '--private-revision', revision]
            result = subprocess.run(args + ['--public-revision', older, '--output', str(root / 'old')], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            result = subprocess.run(args + ['--output', str(root / 'new')], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('other.nix', result.stderr)
            result = subprocess.run([str(SCRIPT), '--public-source', str(public), '--public-only', '--output', str(root / 'public-only')], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_unsafe_manifest_and_escaping_symlink_fail_without_output(self):
        for required in ('../outside', '/etc/passwd', 'a/../../outside', 'link'):
            with self.subTest(required=required), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                public, private, output = root / 'public', root / 'private', root / 'output'
                repository(public, 'family-contracts.json', json.dumps({'blacktail': {'privateFiles': [required]}}))
                repository(private, 'outside', 'secret contents')
                (private / 'blacktail').mkdir()
                (private / 'blacktail/link').symlink_to('../outside')
                git(private, 'add', '.')
                git(private, 'commit', '-qm', 'symlink')
                revision = git(private, 'rev-parse', 'HEAD')
                result = subprocess.run([str(SCRIPT), '--public-source', str(public), '--private-source', str(private),
                                         '--private-revision', revision, '--output', str(output)], capture_output=True, text=True)
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn('secret contents', result.stderr)
                self.assertFalse(output.exists())

    def test_malformed_manifest_fails_without_output(self):
        for contents in ('not json', '[]', '{"blacktail": {"privateFiles": "default.nix"}}'):
            with self.subTest(contents=contents), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                public, private, output = root / 'public', root / 'private', root / 'output'
                repository(public, 'family-contracts.json', contents)
                revision = repository(private, 'README', 'private')
                result = subprocess.run([str(SCRIPT), '--public-source', str(public), '--private-source', str(private),
                                         '--private-revision', revision, '--output', str(output)], capture_output=True, text=True)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('family-contracts.json', result.stderr)
                self.assertFalse(output.exists())


if __name__ == '__main__':
    unittest.main()

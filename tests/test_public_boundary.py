"""Publication policy applies to staged and historical Git trees from any directory."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

CHECKER = Path(__file__).resolve().parents[1] / 'scripts/check-public.py'


class PublicBoundaryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.git('init', '-q')
        self.git('config', 'user.email', 'test@example.test')
        self.git('config', 'user.name', 'Test')
        self.add('README', 'public')
        self.git('commit', '-qm', 'base')

    def git(self, *args):
        return subprocess.check_output(['git', *args], cwd=self.root, stderr=subprocess.DEVNULL, text=True).strip()

    def add(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        self.git('add', name)

    def check(self, *args, cwd=None, input=None):
        return subprocess.run(['python3', str(CHECKER), *args], cwd=cwd or self.root, input=input, text=True, capture_output=True)

    def test_nested_private_paths_and_legitimate_module_names(self):
        self.add('shared/runners/github-registration-token.nix', 'example')
        self.add('electricpeak/modules/onepassword-secrets/default.nix', 'example')
        self.assertEqual(self.check(cwd=self.root / 'shared').returncode, 0)
        self.add('blacktail/hosts/example.nix', 'private')
        self.assertEqual(self.check(cwd=self.root / 'shared').returncode, 1)

    def test_mcp_compose_tree_is_private_even_in_history(self):
        self.add('electricpeak/containers/source/utilities/docker-compose.yml', 'services: {}')
        self.assertEqual(self.check().returncode, 0)
        self.add('electricpeak/containers/source/mcp/private-service.key', 'private content')
        staged = self.check()
        self.git('commit', '-qm', 'fixture')
        for result in (staged, self.check('--commit', self.git('rev-parse', 'HEAD'))):
            self.assertEqual(result.returncode, 1)
            self.assertIn('MCP Compose tree', result.stderr)
            self.assertNotIn('private-service', result.stderr)
            self.assertNotIn('private content', result.stderr)

    def test_credential_redacted_and_history(self):
        base = self.git('rev-parse', 'HEAD')
        credential = 'ghp_' + 'A' * 30
        self.add('data.txt', credential)
        result = self.check()
        self.assertEqual(result.returncode, 1)
        self.assertNotIn(credential, result.stderr)
        self.git('commit', '-qm', 'bad')
        self.add('data.txt', 'clean')
        self.git('commit', '-qm', 'clean')
        head = self.git('rev-parse', 'HEAD')
        self.assertEqual(self.check('--range', base, head).returncode, 1)
        self.assertEqual(self.check('--history').returncode, 1)
        self.assertEqual(self.check('--commit', head).returncode, 0)

    def test_private_assembly_and_workflow(self):
        self.add('sensitive/electricpeak/settings.nix', 'private')
        self.assertEqual(self.check().returncode, 1)
        self.git('rm', '-f', '-q', 'sensitive/electricpeak/settings.nix')
        self.add('.github/workflows/test.yml', 'jobs:\n  test:\n    env:\n      TOKEN: ${{ secrets.PRIVATE }}\n')
        self.assertEqual(self.check().returncode, 1)

    def test_gitlink_and_pre_push_history(self):
        base = self.git('rev-parse', 'HEAD')
        self.git('update-index', '--add', '--cacheinfo', f'160000,{base},private-config')
        self.assertEqual(self.check().returncode, 1)
        self.git('update-index', '--force-remove', 'private-config')
        self.add('blacktail/keys/identity', 'private')
        self.git('commit', '-qm', 'private path')
        head = self.git('rev-parse', 'HEAD')
        update = f'refs/heads/main {head} refs/heads/main {base}\n'
        self.assertEqual(self.check('--pre-push', input=update).returncode, 1)
        self.assertEqual(self.check('--pre-push', input='malformed\n').returncode, 2)

    def test_new_branch_excludes_other_remote_tracking_refs(self):
        self.add('hosts/example.nix', 'already published')
        self.git('commit', '-qm', 'old private commit')
        old = self.git('rev-parse', 'HEAD')
        self.git('update-ref', 'refs/remotes/origin/main', old)
        self.git('rm', '-q', 'hosts/example.nix')
        self.git('commit', '-qm', 'remove private file')
        tip = self.git('rev-parse', 'HEAD')
        zero = '0' * 40
        update = f'refs/heads/new {tip} refs/heads/new {zero}\n'
        self.assertEqual(self.check('--pre-push', '--remote-name', 'origin', input=update).returncode, 0)
        deletion = f'refs/heads/old {zero} refs/heads/old {old}\n'
        self.assertEqual(self.check('--pre-push', input=deletion).returncode, 0)
        self.assertEqual(self.check('--pre-push', '--remote-name', 'bad remote', input=update).returncode, 2)

    def test_family_subdirectory_commit_and_index(self):
        self.add('blacktail/hosts/\tpersonal.nix', 'private-value')
        self.git('commit', '-qm', 'private')
        head = self.git('rev-parse', 'HEAD')
        for args in ((), ('--commit', head)):
            result = self.check(*args, cwd=self.root / 'blacktail')
            self.assertEqual(result.returncode, 1)
            self.assertIn('blacktail/hosts/', result.stderr)
            self.assertNotIn('private-value', result.stderr)

    def test_binary_credential_and_file_types(self):
        token = 'ghp_' + 'A' * 30
        path = self.root / 'binary.dat'
        path.write_bytes(b'\x00' + token.encode() + b'\xff')
        self.git('add', 'binary.dat')
        result = self.check()
        self.assertEqual(result.returncode, 1)
        self.assertNotIn(token, result.stderr)
        self.git('rm', '-f', '-q', 'binary.dat')
        for path in ('id_ed25519', 'backup.p12', 'vault.kdbx', 'file.age'):
            self.add(path, 'placeholder')
            self.assertEqual(self.check().returncode, 1, path)
            self.git('rm', '-f', '-q', path)

    def test_family_identity_and_documentation_addresses(self):
        self.add('configuration.nix', 'address = "192.0.2.9";')
        self.assertEqual(self.check().returncode, 0)
        private_address = '.'.join(('10', '42', '0', '9'))
        domain = '.'.join(('host', 'private', 'example', 'test'))
        uuid = '-'.join(('11111111', '2222', '4333', '8444', '555555555555'))
        self.add('configuration.nix', f'host = "{domain}"; address = "{private_address}"; device = "/dev/disk/by-uuid/{uuid}";')
        self.add('automations.yaml', 'device_id: ' + '0123456789abcdef' * 2)
        result = self.check()
        self.assertEqual(result.returncode, 1)
        self.assertGreaterEqual(result.stderr.count(' - ') + result.stderr.count('\n- '), 4)
        self.assertNotIn(private_address, result.stderr)

    def test_workflow_guards_allow_static_lint_but_reject_private_checkout(self):
        path = '.github/workflows/test.yml'
        self.add(path, 'jobs:\n  lint:\n    steps:\n      - run: shellcheck .github/scripts/checkout-private-source.sh\n')
        self.assertEqual(self.check().returncode, 0)
        for content in ('environment: production', 'run: bash .github/scripts/checkout-private-source.sh',
                        'repository: example/private-config', 'uses: tailscale/github-action@v1'):
            self.add(path, 'jobs:\n  check:\n    steps:\n      - ' + content + '\n')
            self.assertEqual(self.check().returncode, 1, content)

    def test_invalid_revision_fails_closed(self):
        self.assertEqual(self.check('--rev', 'not-a-revision').returncode, 2)


if __name__ == '__main__':
    unittest.main()

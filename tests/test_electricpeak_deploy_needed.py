import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/electricpeak-deploy-needed'


class ChangeSelection(unittest.TestCase):
    def test_multi_commit_and_documentation_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            def git(*args):
                return subprocess.check_output(['git', '-C', tmp, *args], text=True).strip()
            git('init', '-q')
            git('config', 'user.email', 'test@example.invalid')
            git('config', 'user.name', 'Test')
            git('config', 'commit.gpgsign', 'false')
            (root / 'readme').write_text('base')
            git('add', '.')
            git('commit', '-qm', 'base')
            base = git('rev-parse', 'HEAD')
            (root / 'electricpeak').mkdir()
            (root / 'electricpeak/README.md').write_text('docs')
            (root / 'docs').mkdir()
            (root / 'docs/note').write_text('one')
            git('add', '.')
            git('commit', '-qm', 'documentation')
            docs = git('rev-parse', 'HEAD')
            self.assertEqual(subprocess.run([SCRIPT, base, docs], cwd=tmp).returncode, 1)
            (root / 'shared').mkdir()
            (root / 'shared/module').write_text('two')
            git('add', '.')
            git('commit', '-qm', 'shared change')
            head = git('rev-parse', 'HEAD')
            self.assertEqual(subprocess.run([SCRIPT, base, head], cwd=tmp).returncode, 0)
            self.assertEqual(subprocess.run([SCRIPT, head, base], cwd=tmp, capture_output=True).returncode, 2)

    def test_move_from_relevant_tree_to_docs_triggers_deploy(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            def git(*args):
                return subprocess.check_output(['git', '-C', tmp, *args], text=True).strip()
            git('init', '-q')
            git('config', 'user.email', 'test@example.invalid')
            git('config', 'user.name', 'Test')
            git('config', 'commit.gpgsign', 'false')
            (root / 'shared').mkdir()
            (root / 'shared/module').write_text('unchanged content')
            git('add', '.')
            git('commit', '-qm', 'base')
            base = git('rev-parse', 'HEAD')
            (root / 'docs').mkdir()
            git('mv', 'shared/module', 'docs/module.md')
            git('commit', '-qm', 'move')
            head = git('rev-parse', 'HEAD')
            self.assertEqual(subprocess.run([SCRIPT, base, head], cwd=tmp).returncode, 0)


if __name__ == '__main__':
    unittest.main()

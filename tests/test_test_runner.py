"""Language discovery finds unittest suites without executing fixture scripts."""
import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts' / 'test'
loader = importlib.machinery.SourceFileLoader('gallatin_test_runner', str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
runner = importlib.util.module_from_spec(spec)
loader.exec_module(runner)


class TestDiscovery(unittest.TestCase):
    def test_discovers_suites_and_excludes_private_and_fixture_scripts(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for name, content in {
                'tests/test_unit.py': 'import unittest\n',
                'shared/tests/test_fixture.py': 'import sys\nprint(sys.argv[1])\n',
                'sensitive/tests/test_private.py': 'import unittest\n',
                '.agents/tests/test_internal.py': 'import unittest\n',
                'component/tests/test_component.rb': 'require "minitest/autorun"\n',
            }.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content)
            with patch.object(runner, 'ROOT', root):
                python, ruby = runner.language_tests()
            self.assertEqual([p.relative_to(root).as_posix() for p in python], ['tests/test_unit.py'])
            self.assertEqual([p.relative_to(root).as_posix() for p in ruby], ['component/tests/test_component.rb'])


if __name__ == '__main__':
    unittest.main()

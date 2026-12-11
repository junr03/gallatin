import contextlib
import importlib.util
import io
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/command_output.py'
spec = importlib.util.spec_from_file_location('command_output', SCRIPT)
output = importlib.util.module_from_spec(spec)
spec.loader.exec_module(output)


class CommandOutputTest(unittest.TestCase):
    def test_quiet_output_preserves_full_private_log_and_json(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, {'XDG_STATE_HOME': root}):
            report = output.Reporter()
            stream = io.StringIO()
            with contextlib.redirect_stdout(stream), contextlib.redirect_stderr(stream):
                result = report.run([sys.executable, '-c',
                                     'import sys; print("[1, 2]"); print("build detail", file=sys.stderr)'],
                                    label='Building', capture_stdout=True)
            report.close()
            self.assertEqual(result.stdout, '[1, 2]\n')
            self.assertEqual(stream.getvalue(), 'Building...\nBuilding: done.\n')
            self.assertIn('build detail', report.path.read_text())
            self.assertIn('[1, 2]', report.path.read_text())
            self.assertEqual(stat.S_IMODE(report.path.stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE(report.path.parent.stat().st_mode), 0o700)

    def test_failure_shows_tail_and_preserves_exit_status(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, {'XDG_STATE_HOME': root}):
            report = output.Reporter()
            stream = io.StringIO()
            with contextlib.redirect_stdout(stream), contextlib.redirect_stderr(stream):
                with self.assertRaises(subprocess.CalledProcessError) as error:
                    report.run([sys.executable, '-c',
                                'import sys; print("completion dependency missing", file=sys.stderr); sys.exit(7)'])
            report.close()
            self.assertEqual(error.exception.returncode, 7)
            self.assertIn('completion dependency missing', stream.getvalue())
            self.assertIn('failed (exit 7)', stream.getvalue())

    def test_verbose_streams_child_output(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, {'XDG_STATE_HOME': root}):
            report = output.Reporter(verbose=True)
            stream = io.StringIO()
            with contextlib.redirect_stdout(stream), contextlib.redirect_stderr(stream):
                report.run([sys.executable, '-c', 'print("plugin checkout detail")'])
            report.close()
            self.assertIn('plugin checkout detail', stream.getvalue())

    def test_sudo_prompt_is_not_interrupted_by_progress(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, {'XDG_STATE_HOME': root, 'PATH': root + os.pathsep + os.environ['PATH']}):
            sudo = Path(root) / 'sudo'
            sudo.write_text('#!/bin/sh\nsleep 2\n')
            sudo.chmod(0o755)
            report = output.Reporter()
            stream = io.StringIO()
            with patch.object(output.time, 'monotonic', side_effect=range(0, 2000, 20)), contextlib.redirect_stdout(stream):
                report.run(['sudo'], label='Selecting system generation')
            report.close()
            self.assertNotIn('Still working', stream.getvalue())

    def test_child_inherits_stdin_without_logging_it(self):
        with tempfile.TemporaryDirectory() as root:
            code = ('import sys; sys.path.insert(0, ' + repr(str(SCRIPT.parent)) + '); '
                    'from command_output import Reporter; r = Reporter(); '
                    'r.run([sys.executable, "-c", '
                    '"import sys; assert sys.stdin.readline().strip() == chr(120) * 8"]); r.close()')
            result = subprocess.run([sys.executable, '-c', code], input='xxxxxxxx\n',
                                    capture_output=True, text=True,
                                    env=os.environ | {'XDG_STATE_HOME': root}, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            log = next(Path(root).rglob('*.log')).read_text()
            self.assertNotIn('xxxxxxxx', log + result.stdout + result.stderr)

    def test_detach_moves_output_to_the_run_log_before_service_restart(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, {'XDG_STATE_HOME': root}):
            report = output.Reporter()
            try:
                with patch.object(output.signal, 'signal') as set_signal, \
                        patch.object(output.os, 'setsid') as setsid, \
                        patch.object(output.os, 'dup2') as dup2:
                    report.detach()
                set_signal.assert_called_once_with(output.signal.SIGHUP, output.signal.SIG_IGN)
                setsid.assert_called_once_with()
                calls = [call.args for call in dup2.call_args_list]
                self.assertEqual(calls[:2], [(report.log.fileno(), 1), (report.log.fileno(), 2)])
                self.assertEqual([target for _, target in calls], [1, 2, 0])
            finally:
                report.close()


if __name__ == '__main__':
    unittest.main()

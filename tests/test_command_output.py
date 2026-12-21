import contextlib
import importlib.util
import io
import os
from pathlib import Path
import pty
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


class Terminal(io.StringIO):
    def isatty(self):
        return True


class CommandOutputTest(unittest.TestCase):
    def test_activity_summarizes_only_recognized_output(self):
        store = '/nix/store/' + 'a' * 32 + '-neovim-0.11'
        examples = {
            f"building '{store}.drv'...": 'Building neovim-0.11',
            f"copying path '{store}' from 'https://example.test/private'...": 'Copying neovim-0.11',
            '==> Fetching downloads for: awscli and slack-rex': 'Downloading Homebrew packages',
            '✔︎ Bottle awscli (1.0)': 'Homebrew · Downloaded awscli',
            '\x1b[32m==>\x1b[0m Installing Cask reader': 'Homebrew · Installing reader',
            '==> Uninstalling Cask reader': 'Cleaning up Homebrew packages (sudo may prompt)',
            'Uninstalling awscli... (13,502 files, 140MB)': 'Cleaning up Homebrew packages (sudo may prompt)',
            'Uninstalled 42 formulae': 'Cleaning up Homebrew packages (sudo may prompt)',
            'Activating home-manager configuration for private-user': 'Activating Home Manager',
            'Activating installNpmPackages': 'Installing npm packages',
            'Activating lazyvimPlugins': 'Updating Neovim plugins',
            '==> Downloading https://example.test/private': None,
            '==> Installing tool\x1b]0;private\x07': None,
            'arbitrary diagnostic': None,
        }
        for line, expected in examples.items():
            with self.subTest(line=line):
                self.assertEqual(output.activity_description(line), expected)

    @patch.dict(os.environ, {'TERM': 'xterm', 'COLUMNS': '80'})
    def test_live_progress_waits_for_activity_and_replaces_one_row(self):
        terminal = Terminal()
        with contextlib.redirect_stdout(terminal):
            activity = output.Activity()
            try:
                activity.feed('stderr', 'sudo: authentication required\nHomebrew bun')
                activity.feed('stdout', 'private detail\n')
                self.assertEqual(terminal.getvalue(), '')
                activity.feed('stderr', 'dle...\n')
                self.assertIn('Updating Homebrew packages', terminal.getvalue())
                activity.feed('stdout', '==> Installing Cask reader\r==> Upgrading slack-rex\n')
                self.assertEqual(len(activity.progress.tasks), 1)
            finally:
                activity.stop()
        self.assertIn('Upgrading slack-rex', terminal.getvalue())
        self.assertNotIn('private detail', terminal.getvalue())
        self.assertIn('\r', terminal.getvalue())

    @patch.dict(os.environ, {'TERM': 'xterm', 'COLUMNS': '80'})
    def test_terminal_keeps_json_and_diagnostics_private_and_clears_before_failure(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, {'XDG_STATE_HOME': root}):
            with contextlib.closing(output.Reporter()) as report:
                terminal = Terminal()
                with contextlib.redirect_stdout(terminal), contextlib.redirect_stderr(terminal):
                    result = report.run([sys.executable, '-c',
                                         'import sys; print("[1]"); print("private", file=sys.stderr); '
                                         'print("Homebrew bundle...", file=sys.stderr)'], capture_stdout=True)
                    self.assertEqual(result.stdout, '[1]\n')
                    self.assertNotIn('[1]', terminal.getvalue())
                    self.assertNotIn('private', terminal.getvalue())
                    self.assertIn('private', report.path.read_text())
                    self.assertNotIn('\x1b', report.path.read_text())
                    with self.assertRaises(subprocess.CalledProcessError):
                        report.run([sys.executable, '-c',
                                    'print("Activating lazyvimPlugins"); print("missing plugin"); exit(1)'])
                text = terminal.getvalue()
                self.assertIn('Updating Neovim plugins', text)
                self.assertLess(text.rindex('\x1b'), text.index('failed (exit 1)'))
                self.assertIn('missing plugin', text)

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

    @patch.dict(os.environ, {'TERM': 'xterm'})
    def test_sudo_prompt_is_not_interrupted_by_progress(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, {'XDG_STATE_HOME': root, 'PATH': root + os.pathsep + os.environ['PATH']}):
            sudo = Path(root) / 'sudo'
            sudo.write_text('#!/bin/sh\necho "sudo: authentication required" >&2\n')
            sudo.chmod(0o755)
            report = output.Reporter()
            for stream in (Terminal(), io.StringIO()):
                with patch.object(output.time, 'monotonic', side_effect=range(0, 2000, 20)), contextlib.redirect_stdout(stream):
                    report.run(['sudo'], label='Selecting system generation')
                self.assertEqual(stream.getvalue(), 'Selecting system generation...\nSelecting system generation: done.\n')
            report.close()

    def test_nested_sudo_prompt_survives_homebrew_cleanup(self):
        # The nested command writes directly to the terminal after progress has started.
        with tempfile.TemporaryDirectory() as root:
            sudo = Path(root) / 'sudo'
            sudo.write_text("""#!/bin/sh
echo 'Homebrew bundle...'
echo '==> Upgrading notion-cli'
sleep 0.2
echo 'Uninstalling awscli... (123 files, 4MB)'
echo 'Uninstalled 42 formulae'
sleep 0.2
printf 'Password: ' >&0
sleep 0.3
""")
            sudo.chmod(0o755)
            code = ('import sys; from command_output import Reporter; '
                    'r = Reporter(); r.run([sys.argv[1]]); r.close()')
            master, slave = pty.openpty()
            try:
                subprocess.run([sys.executable, '-c', code, str(sudo)], cwd=SCRIPT.parent,
                               check=True, timeout=10,
                               stdin=slave, stdout=slave, stderr=slave,
                               env=os.environ | {'XDG_STATE_HOME': root, 'TERM': 'xterm'})
                os.set_blocking(master, False)
                with os.fdopen(master, 'rb', closefd=False) as terminal:
                    text = terminal.read().decode()
            finally:
                os.close(master)
                os.close(slave)
            self.assertIn('Password: ', text)
            self.assertNotIn('\x1b', text)
            self.assertIn('Updating Homebrew packages', text)
            self.assertNotIn('notion-cli', text)
            self.assertEqual(text.count('Cleaning up Homebrew packages'), 1)
            self.assertLess(text.index('Cleaning up Homebrew packages'), text.index('Password: '))
            self.assertNotIn('Password:', next(Path(root).rglob('*.log')).read_text())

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

"""Concise phase output with private full logs and visible failure diagnostics."""
from collections import deque
import codecs
import errno
from importlib.util import find_spec
import os
from pathlib import Path
import re
import selectors
import shlex
import signal
import subprocess
import sys
import tempfile
import time


def activity_description(line, *, milestones_only=False):
    """Extract known activities without echoing arbitrary diagnostics or URLs."""
    line = re.sub(r'\x1b\[[0-9;]*m', '', line).strip()
    if line in ('setting up Homebrew prefixes...', 'Homebrew bundle...'):
        return 'Updating Homebrew packages'
    if line.startswith(('==> Uninstalling ', 'Uninstalling ')) or re.fullmatch(
            r'Uninstalled \d+ (?:casks?|formulae?|apps?)', line):
        return 'Cleaning up Homebrew packages (sudo may prompt)'
    if line.startswith('Activating home-manager configuration for '):
        return 'Activating Home Manager'
    step = re.fullmatch(r'Activating ([a-zA-Z][a-zA-Z0-9_-]*)', line)
    if step:
        return {
            'installNpmPackages': 'Installing npm packages',
            'lazyvimPlugins': 'Updating Neovim plugins',
        }.get(step[1], None if milestones_only else f'Activating {step[1]}')
    if milestones_only:
        return None
    nix = re.match(r"(building|copying path) '/nix/store/[a-z0-9]{32}-([A-Za-z0-9+._?=-]+)'", line)
    if nix:
        verb = 'Building' if nix[1] == 'building' else 'Copying'
        return f'{verb} {nix[2].removesuffix(".drv")}'
    if line.startswith("unpacking '"):
        return 'Unpacking Nix input'
    if line.startswith('==> Fetching downloads for:'):
        return 'Downloading Homebrew packages'
    download = re.match(r'✔\ufe0e? (?:Cask|Formula|Bottle) ([\w@.+-]+) \(', line)
    if download:
        return f'Homebrew · Downloaded {download[1]}'
    brew = re.fullmatch(r'==> (Installing|Upgrading|Reinstalling) (?:Cask )?([\w@.+-]+(?:/[\w@.+-]+){0,2})', line)
    if brew:
        return f'Homebrew · {brew[1]} {brew[2]}'
    return None


class Activity:
    """Use fixed milestones when a nested sudo prompt can appear on /dev/tty."""

    def __init__(self, *, animated=True):
        self.pending = {'stdout': '', 'stderr': ''}
        self.progress = None
        self.last = None
        if not animated:
            return
        from rich.progress import Progress, SpinnerColumn, TextColumn, TimeElapsedColumn

        self.progress = Progress(
            SpinnerColumn(), TimeElapsedColumn(), TextColumn('{task.description}', markup=False),
            transient=True, redirect_stdout=False, redirect_stderr=False,
        )
        self.task = None

    def show(self, description):
        if self.progress is None:
            if description != self.last:
                print(f'  {description}', flush=True)
                self.last = description
            return
        if self.task is None:
            self.task = self.progress.add_task(description, total=None)
            self.progress.start()
        else:
            self.progress.update(self.task, description=description)

    def feed(self, stream, text):
        # Reads can split lines or combine several. Keep the two streams separate.
        lines = (self.pending[stream] + text.replace('\r', '\n')).split('\n')
        fragment = lines.pop()
        self.pending[stream] = fragment if len(fragment) < 4096 else ''
        # Print each major phase once under sudo. The live row only needs the newest event.
        fixed = self.progress is None
        for line in lines if fixed else reversed(lines):
            description = activity_description(line, milestones_only=fixed)
            if description:
                self.show(description)
                if not fixed:
                    break

    def stop(self):
        if self.progress is not None:
            self.progress.stop()


class Reporter:
    def __init__(self, verbose=False):
        self.verbose = verbose
        state = Path(os.environ.get('XDG_STATE_HOME', str(Path.home() / '.local/state')))
        directory = state / 'gallatin/logs'
        directory.mkdir(parents=True, exist_ok=True, mode=0o700)
        self.log = tempfile.NamedTemporaryFile(mode='wb', prefix=time.strftime('%Y%m%d-%H%M%S-'),
                                             suffix='.log', dir=directory, delete=False)
        self.path = Path(self.log.name)

    def close(self):
        self.log.close()

    def detach(self):
        """Keep activation alive and log output when Rex restarts its PTY."""
        sys.stdout.flush()
        sys.stderr.flush()
        signal.signal(signal.SIGHUP, signal.SIG_IGN)
        try:
            os.setsid()
        except OSError as error:
            if error.errno != errno.EPERM:
                raise
        os.dup2(self.log.fileno(), sys.stdout.fileno())
        os.dup2(self.log.fileno(), sys.stderr.fileno())
        with open(os.devnull, 'r') as stdin:
            os.dup2(stdin.fileno(), sys.stdin.fileno())

    def run(self, command, *, label='Running command', capture_stdout=False):
        print(f'{label}...', flush=True)
        self.log.write(('\n+ ' + shlex.join(map(str, command)) + '\n').encode())
        self.log.flush()
        tail = deque(maxlen=40)
        captured = []
        executable = os.path.basename(str(command[0]))
        live = not self.verbose and sys.stdout.isatty() and os.environ.get('TERM') not in ('dumb', 'unknown')
        # The Nix wrapper provides Rich. A bare checkout can still use plain output.
        activity = None
        if live and executable == 'sudo':
            # A spinner can erase a prompt even long after authentication at launch.
            activity = Activity(animated=False)
        elif live and find_spec('rich'):
            activity = Activity()
        # Inherit stdin and the controlling terminal: sudo/SSH can still prompt
        # on /dev/tty, without capturing passwords in the output log.
        with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as process:
            try:
                if activity and executable == 'nix':
                    activity.show('Evaluating Nix configuration')
                with selectors.DefaultSelector() as streams:
                    for name in ('stdout', 'stderr'):
                        streams.register(getattr(process, name), selectors.EVENT_READ,
                                         (name, codecs.getincrementaldecoder('utf-8')('replace')))
                    next_update = time.monotonic() + 15
                    while streams.get_map():
                        for key, _ in streams.select(timeout=1):
                            name, decoder = key.data
                            chunk = os.read(key.fileobj.fileno(), 65536)
                            text = decoder.decode(chunk, final=not chunk)
                            if not chunk:
                                streams.unregister(key.fileobj)
                            self.log.write(chunk)
                            self.log.flush()
                            if capture_stdout and name == 'stdout':
                                captured.append(text)
                            else:
                                tail.extend(text.splitlines())
                                if self.verbose:
                                    print(text, end='', file=sys.stderr, flush=True)
                                elif activity:
                                    activity.feed(name, text)
                        if not activity and executable != 'sudo' and time.monotonic() >= next_update:
                            print(f'  Still working: {label.lower()} (details in log)', flush=True)
                            next_update = time.monotonic() + 15
                status = process.wait()
            except BaseException:
                process.terminate()
                process.wait()
                raise
            finally:
                if activity:
                    activity.stop()
        if status:
            print(f'{label} failed (exit {status}).', file=sys.stderr, flush=True)
            if not self.verbose:
                print('\n'.join(tail), file=sys.stderr, flush=True)
            raise subprocess.CalledProcessError(status, command)
        print(f'{label}: done.', flush=True)
        return subprocess.CompletedProcess(command, status, stdout=''.join(captured))

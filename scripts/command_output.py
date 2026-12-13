"""Concise phase output with private full logs and visible failure diagnostics."""
from collections import deque
import codecs
import errno
import os
from pathlib import Path
import selectors
import shlex
import signal
import subprocess
import sys
import tempfile
import time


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
        # Inherit stdin and the controlling terminal: sudo/SSH can still prompt
        # on /dev/tty, without capturing passwords in the output log.
        with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as process:
            try:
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
                        if os.path.basename(str(command[0])) != 'sudo' and time.monotonic() >= next_update:
                            print(f'  Still working: {label.lower()} (details in log)', flush=True)
                            next_update = time.monotonic() + 15
                status = process.wait()
            except BaseException:
                process.terminate()
                process.wait()
                raise
        if status:
            print(f'{label} failed (exit {status}).', file=sys.stderr, flush=True)
            if not self.verbose:
                print('\n'.join(tail), file=sys.stderr, flush=True)
            raise subprocess.CalledProcessError(status, command)
        print(f'{label}: done.', flush=True)
        return subprocess.CompletedProcess(command, status, stdout=''.join(captured))

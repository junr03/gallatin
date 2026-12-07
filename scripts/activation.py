"""Build first, record generations, then activate and report partial failures."""
import json
import fcntl
from contextlib import contextmanager
import os
from pathlib import Path
import subprocess
import tempfile


command_runner = None

def state_file():
    base = Path(os.environ.get('XDG_STATE_HOME', str(Path.home() / '.local/state')))
    return base / 'gallatin/rollback.json'


@contextmanager
def operation_lock():
    path = state_file()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with open(path.parent / 'operation.lock', 'a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise ValueError('another switch or rollback is in progress')
        yield


def home_profile(user_state, global_state, legacy_state):
    candidates = [directory / 'home-manager' for directory in (user_state, global_state, legacy_state)]
    return next((path for path in candidates if path.exists()), candidates[0])


def previous(family):
    system = (Path('/nix/var/nix/profiles/system-manager-profiles/system-manager') if family == 'hyalite'
              else Path('/nix/var/nix/profiles/system'))
    paths = {'system': system}
    if family == 'hyalite':
        user_state = Path(os.environ.get('XDG_STATE_HOME', str(Path.home() / '.local/state'))) / 'nix/profiles'
        global_state = Path('/nix/var/nix/profiles/per-user') / os.environ['USER']
        legacy_state = Path(os.environ.get('XDG_STATE_HOME', str(Path.home() / '.local/state'))) / 'home-manager/profiles'
        # Activation migrates a legacy profile if the XDG profile is absent.
        paths['user'] = home_profile(user_state, global_state, legacy_state)
    return {name: str(path.resolve(strict=True)) if path.exists() else None for name, path in paths.items()}


def save(record):
    path = state_file()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with tempfile.NamedTemporaryFile(mode='w', dir=path.parent, prefix='.rollback-', delete=False) as f:
        tmp = Path(f.name)
        json.dump(record, f, indent=2)
        f.write('\n')
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def execute(command):
    if command_runner is not None:
        if '--set' in command:
            label = 'Selecting system generation'
        elif command[0] == 'systemctl':
            label = 'Updating user services'
        else:
            label = 'Activating configuration (sudo may prompt)'
        command_runner(command, label=label)
    else:
        print('+', ' '.join(command), flush=True)
        subprocess.run(command, check=True)


def activate(family, layer, path):
    if family == 'hyalite' and layer == 'user':
        execute([path + '/activate'])
    elif family == 'hyalite':
        execute(['sudo', '-H', path + '/bin/register-profile'])
        execute(['sudo', '-H', path + '/bin/activate'])
    else:
        execute(['sudo', '-H', 'nix-env', '--profile', '/nix/var/nix/profiles/system', '--set', path])
        execute(['sudo', '-H', path + ('/activate' if family == 'blacktail' else '/bin/switch-to-configuration'), *([] if family == 'blacktail' else ['switch'])])


def handoff(family):
    if family == 'hyalite':
        execute(['systemctl', '--user', 'daemon-reload'])
        execute(['systemctl', '--user', 'enable', '--now', 'devbox-keepalive.timer'])
        print('Rex handoff pending. From another session run nix run .#handoff to start the socket, restart Rex, and verify both.')


def switch(selection, built, first_activation=False):
    family = selection['family']
    target = {key: selection.get(key) for key in ('family', 'profile', 'host', 'username')}
    before = None
    path = state_file()
    if path.exists():
        prior = json.loads(path.read_text())
        status = prior.get('status')
        if (family == 'electricpeak' and prior.get('selection') == target
                and status in ('failed', 'activating', 'rolling-back')):
            # The system profile can already point at a partially activated generation.
            before = prior['previous']
        elif status not in ('complete', 'rolled-back'):
            raise ValueError('previous switch or handoff is unresolved; finish handoff or rollback before switching again')
    if before is None:
        before = previous(family)
    if any(value is None for value in before.values()) and not first_activation:
        raise ValueError('a previous generation is missing; use --first-activation after reviewing the first-adoption recovery procedure')
    record = {'selection': target, 'previous': before, 'completed': [], 'status': 'activating'}
    save(record)
    try:
        layers = [('system', built[-1]), ('user', built[0])] if family == 'hyalite' else [('system', built[0])]
        for layer, path in layers:
            # Record attempted before activation: a failing command can have changed state.
            record['attempted'] = layer
            save(record)
            activate(family, layer, path)
            record['completed'].append(layer)
            record.pop('attempted')
            save(record)
        handoff(family)
        record['status'] = 'handoff-pending' if family == 'hyalite' else 'complete'
        save(record)
    except (OSError, subprocess.CalledProcessError):
        record['status'] = 'failed'
        save(record)
        print('Activation failed; completed layers:', ', '.join(record['completed']) or 'none',
              '; attempted layer may have changed.')
        if family == 'electricpeak':
            print('Fix the activation error and rerun nix run .#switch, or run nix run .#rollback to restore the recorded generation.')
        else:
            print('Run nix run .#rollback to restore recorded generations.')
        raise


def rollback(selection):
    family = selection['family']
    record = json.loads(state_file().read_text())
    if record['selection'] != {key: selection.get(key) for key in ('family', 'profile', 'host', 'username')}:
        raise ValueError('saved rollback belongs to a different target')
    if any(value is None for value in record['previous'].values()):
        raise ValueError('no previous generation was recorded for at least one layer; follow first-adoption recovery')
    record['status'] = 'rolling-back'
    record['rollbackCompleted'] = []
    save(record)
    failures = []
    for layer in (['system', 'user'] if family == 'hyalite' else ['system']):
        try:
            activate(family, layer, record['previous'][layer])
            record['rollbackCompleted'].append(layer)
            save(record)
        except (OSError, subprocess.CalledProcessError) as error:
            failures.append(layer)
            print(f'Recovery failed for {layer}: {error}')
    if failures:
        record['status'] = 'failed'
        save(record)
        raise RuntimeError('rollback incomplete: ' + ', '.join(failures))
    handoff(family)
    record['status'] = 'rollback-handoff-pending' if family == 'hyalite' else 'rolled-back'
    save(record)


def complete_handoff(selection):
    if selection['family'] != 'hyalite':
        raise ValueError('the Rex handoff command applies only to Hyalite')
    if os.environ.get('REX_BIN_DIR') or os.environ.get('INVOCATION_ID'):
        raise ValueError('complete handoff from another session')
    record = json.loads(state_file().read_text())
    if record['selection'] != {key: selection.get(key) for key in ('family', 'profile', 'host', 'username')}:
        raise ValueError('saved handoff belongs to a different target')
    if record['status'] not in ('handoff-pending', 'rollback-handoff-pending'):
        raise ValueError('no Rex handoff is pending')
    execute(['systemctl', '--user', 'enable', '--now', 'rex.socket'])
    execute(['systemctl', '--user', 'restart', 'rex.service'])
    execute(['systemctl', '--user', 'is-active', '--quiet', 'rex.socket'])
    execute(['systemctl', '--user', 'is-active', '--quiet', 'rex.service'])
    record['status'] = 'rolled-back' if record['status'] == 'rollback-handoff-pending' else 'complete'
    save(record)


def acknowledge_recovery(selection):
    record = json.loads(state_file().read_text())
    expected = {key: selection.get(key) for key in ('family', 'profile', 'host', 'username')}
    if record['selection'] != expected:
        raise ValueError('saved recovery belongs to a different target')
    if record.get('status') not in ('failed', 'activating', 'rolling-back'):
        raise ValueError('no interrupted or failed activation needs manual recovery')
    if all(record['previous'].values()):
        raise ValueError('recorded generations are available; use rollback')
    record['status'] = 'rolled-back'
    record['manualRecoveryAcknowledged'] = True
    save(record)

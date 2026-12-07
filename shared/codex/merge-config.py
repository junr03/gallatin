from collections.abc import MutableMapping
from copy import deepcopy
import os
from pathlib import Path
import stat
import sys
import tempfile

from tomlkit import document, dumps, parse


def merge_settings(current, declared):
    """Apply declared settings while retaining user-managed TOML keys."""
    for key, value in declared.items():
        existing = current.get(key)
        if isinstance(existing, MutableMapping) and isinstance(value, MutableMapping):
            merge_settings(existing, value)
        else:
            current[key] = deepcopy(value)


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: codex-config-merge.py DEFAULTS CONFIG")

    defaults_path = Path(sys.argv[1])
    config_path = Path(sys.argv[2])
    config_path.parent.mkdir(parents=True, exist_ok=True)

    was_symlink = config_path.is_symlink()
    if was_symlink:
        resolved_path = config_path.resolve()
        if Path("/nix/store") not in resolved_path.parents:
            raise SystemExit(f"refusing to replace non-Nix Codex config symlink: {config_path}")

    declared = parse(defaults_path.read_text(encoding="utf-8"))
    exists = config_path.is_file()
    current_text = config_path.read_text(encoding="utf-8") if exists else ""
    current = parse(current_text) if current_text else document()
    merge_settings(current, declared)
    merged_text = dumps(current)

    if was_symlink:
        # Home Manager's former config link points into the read-only store.
        # Keep any settings it contains, but replace the link with a writable file.
        mode = 0o600
    elif exists:
        mode = stat.S_IMODE(config_path.stat().st_mode) | stat.S_IWUSR
    else:
        mode = 0o600

    if not was_symlink and exists and merged_text == current_text:
        if mode == stat.S_IMODE(config_path.stat().st_mode):
            return

    temporary_path = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            dir=config_path.parent,
            prefix=f".{config_path.name}.",
            delete=False,
        ) as temporary_file:
            temporary_file.write(merged_text)
            temporary_file.flush()
            os.fsync(temporary_file.fileno())
            temporary_path = Path(temporary_file.name)
        os.chmod(temporary_path, mode)
        os.replace(temporary_path, config_path)
    finally:
        if temporary_path is not None:
            temporary_path.unlink(missing_ok=True)


if __name__ == "__main__":
    main()

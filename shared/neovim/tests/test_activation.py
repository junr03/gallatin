"""Exercise the generated activation with offline Git repositories and fresh XDG dirs."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def git(repo, *args):
    return subprocess.check_output(
        ["git", "-C", str(repo), *args], text=True, stderr=subprocess.PIPE
    ).strip()


def repository(path):
    path.mkdir(exist_ok=True)
    git(path, "init", "-b", "main")
    git(path, "config", "commit.gpgsign", "false")
    git(path, "config", "user.name", "Activation Test")
    git(path, "config", "user.email", "activation@example.test")


def commit(path, content):
    (path / "version.txt").write_text(content)
    git(path, "add", ".")
    git(path, "commit", "-qm", content)
    return git(path, "rev-parse", "HEAD")


def main():
    activation = Path(sys.argv[1]).read_text()
    with tempfile.TemporaryDirectory(prefix="lazyvim-activation-") as temporary:
        root = Path(temporary)
        lazy = root / "lazy.nvim"
        shutil.copytree(sys.argv[2], lazy)
        lazy.chmod(0o755)
        for path in lazy.rglob("*"):
            path.chmod(0o755 if path.is_dir() else 0o644)
        repository(lazy)
        lazy_commit = commit(lazy, "lazy.nvim fixture")

        theme = root / "theme"
        repository(theme)
        locked = commit(theme, "locked theme")
        newer = commit(theme, "newer theme")

        # Match the real failure: a lazy completion module requires an undeclared
        # dependency, while its checkout still matches the lockfile exactly.
        blink = root / "blink.cmp"
        repository(blink)
        module = blink / "lua/blink/cmp/init.lua"
        module.parent.mkdir(parents=True)
        module.write_text('return {setup = function() end, get_lsp_capabilities = function() return {} end}\n')
        good_blink = commit(blink, "working completion")
        module.write_text('require("blink.lib")\nreturn {}\n')
        bad_blink = commit(blink, "missing completion dependency")
        module.write_text('return {setup = function() end, get_lsp_capabilities = function() return {} end}\n')
        restored_blink = commit(blink, "restore working completion")
        module.write_text('return {setup = function() error("invalid completion config") end, '
                          'get_lsp_capabilities = function() return {} end}\n')
        bad_config = commit(blink, "broken completion config")

        # Discover the other plugins only after cloning this spec provider.
        seed = root / "seed"
        repository(seed)
        specs = seed / "lua/fixture"
        specs.mkdir(parents=True)
        (specs / "plugins.lua").write_text(
            'return {{url = ' + json.dumps(theme.as_uri())
            + ', name = "tokyonight.nvim", lazy = true}, {url = '
            + json.dumps(blink.as_uri())
            + ', name = "blink.cmp", lazy = true, config = function() '
            + 'require("blink.cmp").setup() end}}\n'
        )
        seed_commit = commit(seed, "plugin spec")
        config = root / "config/nvim"
        config.mkdir(parents=True)
        (config / "init.lua").write_text(
            'vim.opt.rtp:prepend(' + json.dumps(str(lazy)) + ')\n'
            'require("lazy").setup({\n'
            '  spec = {{url = ' + json.dumps(seed.as_uri())
            + ', name = "seed", import = "fixture.plugins"}},\n'
            '  checker = {enabled = false},\n'
            '  change_detection = {enabled = false},\n'
            '  rocks = {enabled = false},\n'
            '  install = {colorscheme = {"habamax"}},\n'
            '})\n'
        )
        lock = {
            name: {"branch": "main", "commit": revision}
            for name, revision in {
                "seed": seed_commit,
                "blink.cmp": good_blink,
                "tokyonight.nvim": locked,
                "lazy.nvim": lazy_commit,
            }.items()
        }
        shared = root / "shared-lock.json"
        shared.write_text(json.dumps(lock))
        script = root / "activate.sh"
        script.write_text(
            'set -eu\nrun() { if [ "${DRY_RUN:-}" != 1 ]; then "$@"; fi; }\n'
            + activation.replace("/test-home", str(root)).replace(
                "/test-shared-lock.json", str(shared)
            )
        )
        env = os.environ | {
            "HOME": str(root / "home"),
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": os.devnull,
            "GIT_TERMINAL_PROMPT": "0",
        }
        installed = root / "data/nvim/lazy/tokyonight.nvim"

        def activate(**overrides):
            return subprocess.run(
                ["bash", str(script)], env=env | overrides, text=True,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60,
            )

        result = activate(DRY_RUN="1")
        assert result.returncode == 0, result.stdout
        assert not installed.exists()
        assert not (config / "lazy-lock.json").exists()
        print("PASS: dry run leaves plugins and lockfile untouched", flush=True)

        for scenario in ["fresh install", "repeat activation", "repair existing drift"]:
            if scenario == "repair existing drift":
                git(installed, "checkout", "-q", newer)
            result = activate()
            assert result.returncode == 0, result.stdout
            assert git(installed, "rev-parse", "HEAD") == locked
            written = json.loads((config / "lazy-lock.json").read_text())
            for name in ["seed", "tokyonight.nvim"]:
                assert written[name] == lock[name], (name, written, lock)
            print("PASS:", scenario, flush=True)

        lock["blink.cmp"]["commit"] = bad_blink
        shared.write_text(json.dumps(lock))
        result = activate()
        assert result.returncode != 0, result.stdout
        assert "blink.lib" in result.stdout, result.stdout
        print("PASS: locked completion with a missing dependency fails activation", flush=True)

        lock["blink.cmp"]["commit"] = bad_config
        shared.write_text(json.dumps(lock))
        result = activate()
        assert result.returncode != 0, result.stdout
        assert "invalid completion config" in result.stdout, result.stdout
        print("PASS: deferred completion configuration errors fail activation", flush=True)

        lock["blink.cmp"]["commit"] = restored_blink
        shared.write_text(json.dumps(lock))
        result = activate()
        assert result.returncode == 0, result.stdout
        print("PASS: repaired completion is verified in a fresh process", flush=True)

        lock["tokyonight.nvim"]["commit"] = "0" * 40
        shared.write_text(json.dumps(lock))
        result = activate()
        assert result.returncode != 0, result.stdout
        assert "Plugin differs from shared lockfile: tokyonight.nvim" in result.stdout
        print("PASS: invalid plugin lock fails activation", flush=True)


if __name__ == "__main__":
    main()

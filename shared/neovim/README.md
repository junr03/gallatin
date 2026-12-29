# Shared LazyVim configuration

Gallatin contains the full [LazyVim starter](https://github.com/LazyVim/starter)
at commit `803bc181d7c0d6d5eeba9274d9be49b287294d99`. All tracked starter files
are included unchanged under `config/`, including options, keymaps, autocmds,
the disabled plugin examples, editor tooling configuration, and license.
No optional extras or personal mappings are enabled.

## Install on Gallatin hosts

Enable the shared module in the family's Home Manager configuration:

```nix
{
  imports = [ inputs.gallatin.homeManagerModules.neovim ];
  gallatin.neovim.enable = true;
}
```

Home Manager links the complete starter configuration, installs writable
copies of the shared `lazy-lock.json` and `lazyvim.json`, and bootstraps missing
plugins with `nvim --headless '+Lazy! install'`. Bootstrap can rewrite the lock
before all plugin specs are discovered. Activation copies the shared lock again
and runs `nvim --headless '+Lazy! restore'` in a fresh process to discard that
bootstrap lock and its in-memory cache.
Activation requires network access and verifies that installed plugin commits
match Gallatin's lockfile. A final fresh process loads Blink completion and checks
its configuration and LSP capabilities, including errors deferred by lazy.nvim.
Blink stays on v1.10.2 with a v1 version constraint because the pinned LazyVim
configuration does not support v2's dependencies and options. Upgrade these together.
The Lua files remain read-only; the lockfile and
extras selection remain writable for LazyVim's normal commands.

Existing unmanaged files that collide with starter files must be moved aside
before activation. Existing plugin downloads and caches are retained.
Activation replaces local lockfile and extras selections with Gallatin's
copies, so save experiments you want to keep before activating again.

Use a host package set with Neovim 0.11.2 or newer and configure a Nerd Font
in the terminal for icons. The module includes Git, curl, fd, ripgrep,
lazygit, tree-sitter, a C compiler, tar, gzip, and unzip. Language servers,
formatters, and parser builds use LazyVim's normal runtime workflow; their
binaries are not pinned by the plugin lockfile. NixOS may need host-managed
packages for tools that require system libraries.

Ember Hollow is the shared startup colorscheme. Its native Neovim colorscheme
file is included in the starter, so it needs no third-party plugin or lockfile
entry. Switch themes during a session with `:colorscheme <name>`; Neovim can
complete available schemes after `:colorscheme` when you press Tab. A runtime
selection lasts for the current session, and the shared Ember Hollow default
is restored on the next start.

## Postal

Run `postal` to connect a mail account. Open a draft in Neovim to use
`:PostalSend` and recipient completion. Run `:checkhealth postal` to check
the CLI and plugin versions. The optional agent requires a separate ACP executable.

The CLI and plugin share the `postal` flake input, which tracks
[Postal’s default branch](https://github.com/kryptamine/postal).
Run `nix flake update` or `nix flake update postal`, then rebuild and activate
the host. Nix builds the CLI using upstream’s Cargo.lock and lazy.nvim loads
the plugin directly from that checkout. Skip Postal’s built-in updater.

## Configure once in Gallatin

Edit these files, submit a Gallatin PR, then update each host to its revision
and activate Home Manager:

- `config/lua/config/options.lua`: editor options.
- `config/lua/config/keymaps.lua`: key mappings.
- `config/lua/config/autocmds.lua`: autocommands.
- `config/colors/ember-hollow.lua`: the shared Rex Ember Hollow palette.
- `config/lua/plugins/*.lua`: plugins and overrides. The starter's `example.lua`
  remains disabled; `ember-hollow.lua` selects the shared startup colorscheme.
- `lazyvim.json`: shared optional extras selection.
- `lazy-lock.json`: shared plugin commits.

You can experiment with `:LazyExtras` and `:Lazy update`. To keep the results,
copy `~/.config/nvim/lazyvim.json` and `~/.config/nvim/lazy-lock.json` back to
this directory, review the diff, and commit them. These paths assume the
default XDG configuration directory. Hosts then restore those choices
on their next activation. Reopen Neovim after activation if it was running.

Run `:LazyHealth` for interactive health checks. Space is the starter's
leader; see the [LazyVim keymaps](https://www.lazyvim.org/keymaps).

Run the offline activation regression check with:

```sh
nix build --no-link .#checks.x86_64-linux.shared-neovim
```

It exercises first installation, repeated activation, drift repair, dry runs,
invalid-lock failures, and completion dependency failures using local Git repositories
and isolated XDG paths. It also checks the Postal version and draft command.

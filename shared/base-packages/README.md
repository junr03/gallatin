# Common base packages

Edit `shared/base-packages/default.nix` to change the common list for every
family. The list contains the [Cloudflare CLI](https://developers.cloudflare.com/cf/)
(`cf`), Codex CLI, curl, eza, fd, Git, ripgrep, and unzip. Blacktail and
Electricpeak install the list as system packages. Hyalite installs it in Home
Manager and passes Gallatin's Codex package explicitly so the exported module
also works with a host package set that lacks Gallatin's overlay.

The `workstation` flag adds five tools to the base list. Blacktail and Hyalite
both set it to `true` because they already use GnuPG, pkg-config, ShellCheck,
wget, and zip. Electricpeak uses the default (`false`). The flag only affects
this package list. It leaves the selected family and profile unchanged.

Shared Zsh uses eza for `ls` (directories first), `ll` (long listing with Git
status), `la` (also show hidden files), and `lt` (a two-level tree).
Use `command ls` for the system version.

Neovim retains its own runtime tool list and activation PATH so the editor
continues to work when imported independently of a family. Family-specific
packages and profile selections remain in their respective trees.

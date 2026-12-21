# Common base packages

Edit `shared/base-packages/default.nix` to change the common list for every
family. The list contains the [Cloudflare CLI](https://developers.cloudflare.com/cf/)
(`cf`), curl, diffnav, eza, fd, Git, ripgrep, tuicr, and unzip. Blacktail and
Electricpeak install the list as system packages. Hyalite installs it in Home
Manager. The tools are available independently of gh-dash, Codex, and Neovim.
Electricpeak's existing system-level curl and Git selections are preserved;
its other base tools, and Blacktail's curl, Git, and unzip, are now available
system-wide as well.

Shared Zsh uses eza for `ls` (directories first), `ll` (long listing with Git
status), `la` (also show hidden files), and `lt` (a two-level tree).
Use `command ls` for the system version.

Neovim retains its own runtime tool list and activation PATH so the editor
continues to work when imported independently of a family. Family-specific
packages and profile selections remain in their respective trees.

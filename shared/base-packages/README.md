# Common base packages

Edit `shared/base-packages/default.nix` to change the common list for every
family. The list currently contains curl, fd, Git, ripgrep, and unzip. All three families
already used these generic tools through their editor configuration. Blacktail
and Electricpeak install the list as system packages; Hyalite installs it in
Home Manager. This makes the tools available even when Neovim is disabled.
Electricpeak's existing system-level curl and Git selections are preserved;
its other base tools, and Blacktail's curl, Git, and unzip, are now available
system-wide as well.

Neovim retains its own runtime tool list and activation PATH so the editor
continues to work when imported independently of a family. Family-specific
packages and profile selections remain in their respective trees.

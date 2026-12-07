# Shared Home Manager defaults

Import `shared/user/home-manager.nix` to register all three modules, or import
`shared/git/home-manager.nix`, `shared/ssh/home-manager.nix`, or
`shared/tmux/home-manager.nix` and enable the corresponding `gallatin.git`,
`gallatin.ssh`, or `gallatin.tmux` option. Each module uses `mkDefault` so a
consumer can override individual settings. Git defaults to the main branch and
rebase on pull; SSH enables Home Manager without its historical implicit config;
tmux enables mouse support. Identity, signing, SSH agents and hosts, tmux
plugins, prefixes, and history remain family configuration. Electricpeak imports
only SSH defaults because its Git configuration deliberately sets identity only.

Blacktail and Hyalite consume these modules. `tests.nix` evaluates defaults and
family overrides using Home Manager; the root check builds it for each system.

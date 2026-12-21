# Shared Home Manager defaults

Import `shared/user/home-manager.nix` to register both modules, or import
`shared/git/home-manager.nix` and `shared/ssh/home-manager.nix` individually.
Enable `gallatin.git` or `gallatin.ssh` for the defaults you want. Each module
uses `mkDefault` so a consumer can override individual settings. Git defaults
to the main branch and rebase on pull. SSH disables Home Manager's historical
implicit settings. Each family configures identity, signing, SSH agents and hosts.

Blacktail and Hyalite import Git and SSH. Electricpeak imports only SSH because
its Git configuration sets identity only. The root check runs `tests.nix` on
each system to verify the defaults and family overrides.

# Shared Codex configuration

Import `shared/codex/home-manager.nix` and set `gallatin.codex.enable = true` to install shared agents, instructions, keybindings, and rules. The module merges `config.shared.toml` into `~/.codex/config.toml` during activation. Set `gallatin.codex.settings` to override shared settings for a host; nested settings merge recursively.

The merge preserves unrelated TOML values and comments, including project trust settings. It converts a previous Nix store config symlink to an owner-writable regular file, and refuses other symlinks. Managed rules are installed as `rules/gallatin.rules`, leaving locally approved `rules/default.rules` intact. Authentication, histories, sessions, caches, memories, databases, and plugin state remain runtime-owned.

Import `shared/skills` separately to install agent skills; see its [README](../skills/README.md).

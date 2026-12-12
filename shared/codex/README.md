# Shared Codex configuration

Import `shared/codex/home-manager.nix` and set `gallatin.codex.enable = true` to install shared agents, instructions, keybindings, and rules. The module merges `config.shared.toml` into `~/.codex/config.toml` during activation. Set `gallatin.codex.settings` to override shared settings for a host; nested settings merge recursively.

The merge preserves unrelated TOML values and comments, including project trust settings. It converts a previous Nix store config symlink to an owner-writable regular file, and refuses other symlinks. Managed rules are installed as `rules/gallatin.rules`, leaving locally approved `rules/default.rules` intact. Authentication, histories, sessions, caches, memories, databases, and plugin state remain runtime-owned.

Import `shared/skills` separately to install agent skills; see its [README](../skills/README.md).

## Notion MCP client

Enable the client per host in Home Manager. For example, a host with a local
Streamable HTTP server can use the following settings.

```nix
gallatin.codex = {
  enable = true;
  mcp.notion = {
    enable = true;
    url = "http://127.0.0.1:3031/mcp";
    tokenFile = "/run/secrets/mcp-bearer";
  };
};
```

Use HTTPS for remote endpoints. Supply the runtime path to the server's
bearer token as a string. The launcher reads it when Codex connects.
The Notion integration token stays on the server. The client can read,
create and edit notes shared with the integration.

The client is off by default. To remove a previously managed registration,
disable it, activate the host configuration and run `codex mcp remove notion`.
The settings merge preserves entries omitted from the configuration.

# Shared Codex configuration

Import `shared/codex/home-manager.nix` and set `gallatin.codex.enable = true` to install shared agents, instructions, keybindings, and rules. The module merges `config.shared.toml` into `~/.codex/config.toml` during activation. Set `gallatin.codex.settings` to override shared settings for a host; nested settings merge recursively.

The merge preserves unrelated TOML values and comments, including project trust settings. It converts a previous Nix store config symlink to an owner-writable regular file, and refuses other symlinks. Managed rules are installed as `rules/gallatin.rules`, leaving locally approved `rules/default.rules` intact. Authentication, histories, sessions, caches, memories, databases, and plugin state remain runtime-owned.

Import `shared/skills` separately to install agent skills; see its [README](../skills/README.md).

## Notion in Codex

Blacktail, Electricpeak and Hyalite share [Notion's hosted MCP endpoint](https://developers.notion.com/guides/mcp/get-started-with-mcp).
If a host already has a local command registered as `notion`, rename that
entry before activation. The merge preserves local keys, and Codex cannot
use both a command and a URL for the same server.

After activation, run `codex mcp login notion` on each host where you want
access. Over SSH, use `codex mcp login notion --no-browser` and paste the
callback URL only into the login prompt. Codex stores OAuth credentials
outside Nix.

Run `codex mcp get notion` to check the URL, then open a new Codex session
and ask it to read a known Notion page to verify access.

# Shared Codex configuration

Import `shared/codex/home-manager.nix` and set `gallatin.codex.enable = true` to install shared agents, instructions, keybindings, and rules. The module merges `config.shared.toml` into `~/.codex/config.toml` during activation. Set `gallatin.codex.settings` to override shared settings for a host; nested settings merge recursively.

The merge preserves unrelated TOML values and comments, including project trust settings. It converts a previous Nix store config symlink to an owner-writable regular file, and refuses other symlinks. Managed rules are installed as `rules/gallatin.rules`, leaving locally approved `rules/default.rules` intact. Authentication, histories, sessions, caches, memories, databases, and plugin state remain runtime-owned.

Import `shared/skills` separately to install agent skills; see its [README](../skills/README.md).

## Cloudflare in Codex

The [shared base packages](../base-packages/README.md) include the Cloudflare CLI
(`cf`). The Codex module registers [Cloudflare MCP](https://github.com/cloudflare/mcp)
and the shared skills module installs Cloudflare's skills. Codex prefers `cf`
unless the project has a Wrangler configuration file.

After activation, sign in separately on each host where you need access.

| Tool | Desktop | Over SSH |
| --- | --- | --- |
| CLI | `cf auth login` | `cf auth login --device --no-browser` |
| MCP | `codex mcp login cloudflare` | `codex mcp login cloudflare --no-browser` |

Complete the browser prompts. Paste the MCP callback URL only into the waiting
terminal prompt. Keep credentials out of Nix. Check the CLI with `cf auth whoami`
and the server URL with `codex mcp get cloudflare`. Start a new Codex session
to load the server and skills.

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

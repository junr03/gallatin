# MCP containers

Add each service to `docker-compose.yml` on its own network. Regenerate with
`compose2nix --runtime=docker --project=electricpeak --env_files=../.env`
(0.3.5) from this directory. Commit the generated file alongside the YAML.
Keep runtime configuration and systemd dependencies in Compose. The host
module supplies the loopback URL and bearer file to the
[shared Codex client](../../../../shared/codex/mcp/notion.nix).
The [OpNix module](../../../modules/onepassword-secrets/default.nix) provisions
credentials when the container is present.

The public system check imports this group with synthetic secret references.
To enable it on a host, import `"${gallatin}/electricpeak/containers/source/mcp"`
in the private host configuration and supply the corresponding entries in
`secret-references.nix`. Keep vault names, item paths and credentials private.

## Notion

Before activation, provision two single-line fields in 1Password and map
the following keys to their references. Missing fields can prevent OpNix
from starting other services.

- `notion-mcp-integration` holds an internal Notion token with Read content,
  Insert content and Update content. Share only the required pages or source
  databases. Edits can overwrite content and archive pages.
- `notion-mcp-bearer` holds an independent random password of at least 32 bytes
  encoded as hex. The Codex bridge reads this file when it starts. The Notion
  token stays on the server side.

The server listens on host loopback only. The Codex tool list limits this
client. A client with the bearer can exercise the integration's full access.
[Upstream discontinued maintenance](https://github.com/makenotion/notion-mcp-server).
Review image updates and rerun the smoke test before changing the digest.

The `electricpeak-mcp-compose` flake check verifies that the committed module
matches the Compose source and checks systemd ordering, credentials and client
registration. For an isolated HTTP test, run `./test.sh` with Docker,
compose2nix, jq and mcp-proxy on PATH. It uses temporary credentials and an
ephemeral loopback port. No
workspace requests are made.

After activation, check `systemctl is-active docker-notion-mcp`, start a new
Codex session and verify reading a shared page. Test creating and editing a
disposable page only with permission. After rotating either field, refresh
OpNix, restart the container and start a new Codex session. To revoke access,
disconnect the integration in Notion and remove the service and client
configuration. After activation run `codex mcp remove notion` to clear the
entry preserved by Home Manager's additive merge.

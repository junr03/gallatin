# Electricpeak

Electricpeak manages a NixOS server and its Home Manager user. Its public source
was imported from `eefab01eb848383e84c3a84460c3496d8571b425`.

The family entrypoint takes root flake inputs and returns named outputs, including
`nixosConfigurations.electricpeak-public` with synthetic settings and, when the
private contract is present, the production `electricpeak` configuration. See
[assembly](../docs/assembly.md) for its required private files and exact-pair
validation. Public examples remain available with private sources present.

Add family package selections and unfree declarations in `modules/packages.nix`,
service configuration under `modules/`, and reusable behavior under `shared/`.
Keep identities, host settings and credentials private. Electricpeak retains its
Rex snapshot and OpNix compatibility patch; see
[source revisions](../docs/source-revisions.md). Use the root
[commands](../docs/commands.md), [operations guide](../docs/operations.md), and
[conventions](../docs/conventions.md) for testing and activation.

## Container operations

Run `electricpeak-containers` in an Electricpeak SSH session. In LazyDocker,
press `b` in the Containers panel and choose **Open systemd units**. Use `isd`
to search for the exact unit, such as `docker-grafana.service`, and press
`Ctrl+O` for lifecycle actions. Installed units are visible even when their
containers have been removed. Network and volume helpers appear in `isd` too.

For a visible container, press `c` for unit status, journal, stop, restart, or
**Pull configured image and restart**. The pull action uses the configured
image reference and restarts the unit only if it is still active after a
successful pull. For a digest pin, update the Compose source and deploy it.
Use the systemd actions for managed services. LazyDocker's built-in Docker
actions bypass the units and their dependencies.

## Local Notion MCP for Codex

Codex launches the pinned Notion server over stdio on Electricpeak. It needs
outbound access to Notion. No listening port or background service is required.
[Upstream no longer maintains the self-hosted server](https://github.com/makenotion/notion-mcp-server),
so review the bundle and tool list when updating the pin.

Codex can search and read notes, create pages and database entries, edit page
properties and Markdown, and append or update blocks. Edits can overwrite
content or archive pages. Share only content you want Codex to manage.

1. Give the internal Notion integration **Read content**, **Insert content**
   and **Update content** [capabilities](https://developers.notion.com/reference/capabilities).
   Connect it to the notes page or its source database in Notion. For a linked
   view, grant access to the original database.
2. Store the raw token in a 1Password field readable by Electricpeak's OpNix
   account. In the private `electricpeak/configuration.nix` module, set
   `services.notionMcp.credentialReference = "op://example/example/notion-token";`
   using the actual field reference. Keep the token itself out of Nix and TOML.
3. After normal host activation, start a fresh Codex process on Electricpeak.
   Check `codex mcp get notion` and ask Codex to read a shared page by URL.
   Verify writes by creating a test page under a shared parent, editing its
   text and reading the result back.
   The launcher reads the owner-only token file at startup, so restart the
   process after token rotation.

To revoke access, disconnect the integration in Notion, remove the private
setting and activate again. Run `codex mcp remove notion` to clear the entry
that Home Manager's additive merge preserves, then restart Codex.

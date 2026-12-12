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

## MCP containers

The [MCP Compose group](containers/source/mcp/README.md) contains the service
definitions and generated Nix module. It enables the [shared Codex client](../shared/codex/mcp/notion.nix).
Enable the group in Gallatin Sensitive and keep production secret references there.

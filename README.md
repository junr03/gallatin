# Gallatin

Gallatin manages three configuration families from one flake and lockfile:
[Blacktail](blacktail/README.md) for macOS, [Electricpeak](electricpeak/README.md)
for a NixOS server, and [Hyalite](hyalite/README.md) for selected Ubuntu system
and user layers. Each family provides public examples with synthetic settings;
production configurations use an assembled private source tree.

Start with [configuration commands](docs/commands.md) and [operations and
recovery](docs/operations.md). [Assembly](docs/assembly.md) explains how to
build an exact public/private pair; [conventions](docs/conventions.md) explains
where to add configuration, packages, and tests. [Source revisions](docs/source-revisions.md)
records imported provenance and compatibility exceptions. The [convention audit](docs/convention-audit.md)
records the consolidation and its remaining validation.

The root flake exports family configurations, packages and checks, shared Home
Manager modules, and Darwin and NixOS runner modules. Building a configuration
does not activate it. Keep credentials and machine-specific private values in the
private repository or runtime secret stores, not the public tree.

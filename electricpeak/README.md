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
ZeroTier package set, Rex snapshot and OpNix compatibility patch; see
[source revisions](../docs/source-revisions.md). Use the root
[commands](../docs/commands.md), [operations guide](../docs/operations.md), and
[conventions](../docs/conventions.md) for testing and activation.

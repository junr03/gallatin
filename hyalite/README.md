# Hyalite

Hyalite manages selected System Manager and standalone Home Manager layers on an
Ubuntu host; Ubuntu owns the base operating system. Its public source was imported
from `4e96a5f12fc957638462bd6f9d01c327b397694f`.

The family entrypoint takes root flake inputs and returns named home and system
configurations, packages, checks and the `homeManagerModules.hyalite` module.
`homeConfigurations.hyalite-example` and `systemConfigs.hyalite-example` use
synthetic settings; production `hyalite` outputs are added when the private
contract is present. The exported Home Manager module supplies its required
shared arguments through the root factory and includes shell configuration.
Public examples live in `examples/`. See [assembly](../docs/assembly.md) for
private requirements and paired validation.

Add family package selections in `modules/pkgs.nix`, platform services in
`modules/`, reusable configuration under `shared/`, and private host values in
the private repository. See [conventions](../docs/conventions.md),
[commands](../docs/commands.md), and [operations](../docs/operations.md).

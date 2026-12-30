# Blacktail

Blacktail manages macOS clients with nix-darwin and Home Manager. This tree
imports the public Blacktail configuration from commit `9aa9781` of
`junr03/blacktail`; profile selections and state versions remain family-owned.

The family entrypoint takes root flake inputs and returns named outputs. It always
exports `darwinConfigurations.blacktail-example-{personal,work,runner}` with
synthetic settings. When its private contract is present, it also exports
`darwinConfigurations.blacktail-{personal,work,runner}`. The runner inherits the
personal selection and requires private runner settings. See
[assembly](../docs/assembly.md) for required private files and exact-pair checks.
Do not activate an example on a real host.

Add profile package selections in `modules/packages.nix`, Homebrew selections in
`modules/brews.nix` and `modules/casks.nix`, and reusable policy in shared
modules where appropriate. `Casks/` and `lib/` form the local Homebrew tap; verify
app pin changes against the vendor release. Rex is installed through the `rex-app@snapshot` Homebrew cask; its Lua configuration
remains managed by Home Manager. Run `/opt/homebrew/bin/rex terminfo setup` for
terminal compatibility and SSH host setup; the managed SSH config includes Rex's
per-user guard. Unfree package names are declared explicitly. Personal identities, keys, and runner credentials stay private or
in runtime secret stores.

The root flake accepts `blacktailUsername` and `blacktailMacName` path inputs;
empty files disable each override. Prefer the root [operator commands](../docs/commands.md)
for local selection and [operations](../docs/operations.md) for activation and
recovery. See the [module guide](modules/README.md) and
[conventions](../docs/conventions.md) for implementation details.

# Configuration conventions

Each family `default.nix` takes the root flake inputs and returns named outputs;
family modules express host roles and platform differences. Put reusable behavior
in `shared/`, and preserve distinct Darwin, NixOS, and Ubuntu lifecycle semantics.
Add family package selections in its package list rather than a universal host
factory. Electricpeak declares unfree Nix package names through
`gallatin.unfreePackages`; `electricpeak.unfreePackages` remains a compatibility
alias. Blacktail installs Rex through Homebrew and has no separate package-policy
module. The declaration list
owns the final Nixpkgs predicate, including when private modules retain an older
predicate. Shared base packages
and their independent-consumption contract are documented in
[shared/base-packages](../shared/base-packages/README.md).

Root Home Manager exports include `codex`, `skills`, `neovim`, `zsh`,
`user-defaults`, and `hyalite`. Shared modules use explicit enable options;
configuration and override details are in the [Codex](../shared/codex/README.md),
[skills](../shared/skills/README.md), [Neovim](../shared/neovim/README.md), and
[user defaults](../shared/user/README.md) guides. Runner modules are exported for
Darwin and NixOS; their options and test are documented in
[shared/runners](../shared/runners/README.md). Keep personal identity, signing,
credentials, machine-specific agents and host values in family adapters or the
private tree.

Keep tests beside the component they exercise and register them in its family or
shared checks. Prefix family-owned checks and packages with the family name.
Root output composition rejects duplicate leaves; `familyChecks.<system>.<family>`
is the single membership list used by the operator's family check action. The
root test runner covers language suites and Nix checks; see
[commands](commands.md). Public examples exercise exported interfaces, but cannot
prove private consumers still work: validate an exact public/private pair in
trusted infrastructure after shared interface changes.

Electricpeak's family package outputs are `electricpeak-opnix`,
`electricpeak-rawbackup-status-collector`, and `electricpeak-status-collector`.
The shared `codex` output is owned by the root. Family checks use their family
prefix; scripts should query `familyChecks` instead of retaining older check names.

# Configuration convention audit

This audit identified consolidation work against public source at `670cebd`.
The implementation keeps the family boundaries described in the
[glossary](../GLOSSARY.md) and [architecture decisions](adr/): Blacktail manages
macOS, Electricpeak a NixOS server, and Hyalite selected Ubuntu layers. The
[conventions guide](conventions.md) describes the resulting interfaces.

| Finding | Implementation |
|---|---|
| Codex package and adapter drift | One [shared Home Manager module](../shared/codex/home-manager.nix) merges configuration while preserving runtime state, and one [release manifest](../shared/packages/codex-release.json) selects the official stable package for both platforms. All three families enable the shared configuration, including Electricpeak’s PostgreSQL MCP settings. |
| Duplicated skill schema | [Shared skills](../shared/skills/README.md) owns repository and individual-skill options and collision validation; Blacktail retains compatibility aliases. |
| Shell, Git, SSH and tmux overlap | [Shared user defaults](../shared/user/README.md) cover common settings with overridable defaults; identity, signing, SSH agents and platform-specific tmux choices remain family-owned. Hyalite's exported module includes its shell configuration. |
| Darwin runner interception | The [shared runners](../shared/runners/README.md) implement the corrected Darwin bootstrap and share registration schema and arguments while retaining platform lifecycle differences. |
| Family composition | Family entrypoints take flake inputs and return named outputs; package construction and reusable interfaces live in their respective package and module directories. Hyalite examples live in `examples/`. |
| Package and unfree policy | Families retain their selections and platform installers. The shared unfree option uses explicit package names; Neovim keeps its independent runtime tools. |
| Check discovery and collisions | Family outputs use prefixes, duplicate output leaves fail composition, and `familyChecks` supplies operator membership. `scripts/test` runs language suites and native Nix checks. |
| Publication policy | A root scanner and hook use common policy and family rules, with nested-path and history coverage. |
| Private assembly | [Family contracts](assembly.md#private-family-contracts) validate complete private trees early while preserving public examples. |
| Documentation | Root and family guides describe outputs, examples, private contracts, operations, shared modules and dependency exceptions. |

Compatibility exceptions, imported provenance, and update ownership are recorded
in [source revisions](source-revisions.md). Public checks cannot establish
production parity. Native Darwin builds and trusted integration of the exact
candidate public/private pair must be run where those environments are available;
host activation remains manual. See the
[migration validation requirements](adr/0003-consolidate-all-families-in-one-migration.md).

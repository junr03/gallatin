# Gallatin consolidation design

Status: interview decisions recorded; ready for final design review. Implementation and host activation are separate next steps.

## Accepted scope

- Produce a glossary, consequential architectural decisions, and a full migration and cutover plan in a documentation pull request.
- Consolidate public configuration into Gallatin, with shared modules and Blacktail, Electricpeak, and Hyalite trees.
- Consolidate sensitive configuration into private `gallatin-sensitive`, with corresponding subdivisions.
- Distinguish configuration families, profiles expressing intended use, and individual hosts.
- Preserve intended machine roles and configuration selections while upgrading dependencies as part of the migration. Consolidating conventions does not imply identical package selections.
- Implement the complete consolidation across all three families, rather than a preliminary shared-feature demonstration or family-by-family migration. Do not add temporary forwarding paths or retain the separate runner flake for a compatibility phase.
- Decide host activation separately from code migration.
- Use one root flake and lockfile, with family-specific outputs, local shared imports, and named compatibility exceptions.
- Place reusable features under `shared/<feature>/`, alongside top-level `blacktail/`, `electricpeak/`, and `hyalite/` trees. Shared features own modules, assets, and tests; families own composition. Keep root scripts and documentation. Leave `electricpeak-services` outside this consolidation.
- Maintain the common package list in `shared/base-packages/default.nix`; Blacktail and Electricpeak install it as system packages, and Hyalite installs it through Home Manager.
- Upgrade all Nix inputs and explicitly pinned applications, tools, and plugins managed by these repositories to current compatible versions on their selected release tracks. Preserve machine roles, package selections, and persistent-state compatibility settings. Ubuntu's base OS and unmanaged software are outside upgrade scope.
- Pin one exact private revision and assemble it through a common command for authorized local builds and trusted CI; replace family-specific submodule mechanisms.
- Give the private repository a shared layer for common identities and settings plus explicit family/host overrides. Credentials remain in their existing secret stores or runtime delivery mechanisms.
- For paired changes, validate exact public and private candidate commits in trusted private CI without activation. Merge the private change, update the public pin to the resulting private commit, rerun integration, then merge public. Results identify the exact pair; candidate code requires explicit trust before receiving private inputs. A private merge alone does not activate hosts.
- Preserve Gallatin history; import reviewed snapshots of the other repositories with source commit provenance. Retain originals for historical reference and archive only after successful cutover.
- Preserve existing Blacktail profile selections during migration. Designing a worker role independently of the GitHub runner capability is follow-up work.
- Provide sanitized example configurations for public evaluation and build coverage in all three families. Validate actual private configurations separately in trusted CI.
- Keep Blacktail and Hyalite activation manual initially. Restore Electricpeak automatic deployment after its cutover gate, triggered by changes affecting its configuration or shared dependencies. Documentation-only changes do not deploy it.
- Deliver the implementation as a complete public/private migration, either in one PR pair or a stack of PRs. Stacking changes does not reintroduce the rejected demo or compatibility phase.
- Require public syntax, regression, example-build, and publication-boundary checks before merge. Attempt trusted integration against the exact public/private pair, but report missing production coverage or production-build failures without making them universal merge blockers. The user accepts finding and repairing production failures during rollout.
- Retain original repositories, record their final commits and last working host generations, and archive only after activation is verified everywhere. Document recovery for mutable application data separately from configuration rollback.
- Provide common root `check`, `build`, `switch`, `rollback`, and `update` commands with an explicit target. Both `build` and `switch` cover all managed system and user configuration for that target. Hyalite's System Manager and Home Manager layers participate together; do not require separate user and system commands for the normal workflow.
- Choose the configuration family, profile, and host settings during setup and save the selection outside Git. Commands reuse those local defaults; explicit command arguments override them. Do not introduce a separate named-target registry or guess the configuration from the hostname.
- Shared Home Manager modules expose explicit feature options, such as `gallatin.skills` and `gallatin.neovim.enable`. Importing a shared module declares its options; family composition enables it and supplies defaults. Retain `services.gallatin.githubActionsRunners` for system runner services.
- Recreation starts from an installed supported OS. Document prerequisites, source assembly, activation, secret bootstrap, and data recovery. Automated OS installation, partitioning, and new application-data backup systems are outside this migration.
- Perform the first activation of each migrated target deliberately and manually, with its required service handoff and essential-function checks. Repair failures during rollout. Resume Electricpeak automatic deployment after successful initial activation and runtime verification; Blacktail and Hyalite remain manual.
- Finish building all managed system and user layers before activation. Record previous system/user generations, then activate in the platform's required order. On a partial failure, stop and report exactly what changed and how to recover. Explicit rollback restores the recorded configuration pair, not application data.
- Restart affected ordinary services during switch. Defer a terminal or agent service restart that would terminate the current session, report the pending restart, and provide a command to finish from another session. Service handoff remains incomplete until that restart is verified.

## Repository findings

These findings describe the inspected sources, not additional requirements.

- Gallatin provides shared source modules and a separate runner flake. Blacktail and Electricpeak currently pin both sources independently.
- Blacktail uses a private gitlink and trusted integration builds. Its `runner` profile inherits `personal`; this does not establish a minimal worker role.
- Electricpeak assembles a pinned private source for production. Public pull request jobs cannot fetch private configuration or reach the server. Its current main workflow includes deployment.
- Hyalite is currently private. Its public migration requires a content review and a decision about history handling.
- Hyalite uses standalone Home Manager on Ubuntu, with System Manager as a foundation and a separate compatibility pin. Ubuntu retains responsibility for its base operating system.
- Electricpeak application implementation lives in `electricpeak-services`, outside the four named repositories.
- Hyalite's Codex configuration adapter work was committed on its active branch during the interview. Migration must preserve and account for active work; refresh all source revisions before implementation.

## Repository layout

```text
gallatin/
├── flake.nix
├── flake.lock
├── GLOSSARY.md
├── shared/
│   ├── codex/
│   ├── neovim/
│   ├── skills/
│   ├── zsh/
│   └── runners/
├── blacktail/
├── electricpeak/
├── hyalite/
├── scripts/
└── docs/

gallatin-sensitive/  (private)
├── shared/
├── blacktail/
├── electricpeak/
└── hyalite/
```

The shared feature list illustrates ownership, not an exhaustive inventory. Preserve existing reusable packages and scripts within the same feature-based structure. Production identities and topology stay private; public examples use synthetic values. Credentials, histories, sessions, caches, and application data remain runtime state.

## Operator workflow

The proposed command interface selects a family and profile directly:

```sh
nix run .#build -- --family blacktail --profile personal
nix run .#switch -- --family blacktail --profile personal
```

After setup saves the local selection, `nix run .#build` and `nix run .#switch` reuse it. The exact local settings filename and setup helper are implementation details. Shared sensitive values remain defined in the private repository; local defaults select the applicable configuration and supply machine-specific settings without committing them publicly.

`build` builds all managed system and user layers without activation. `switch` builds those same layers first, records the previous generations, and activates in platform order. Hyalite must orchestrate System Manager and Home Manager; existing NixOS and nix-darwin integrations should be reused where they already coordinate system and user configuration. A single command does not imply atomic activation.

On partial failure, stop, report completed and failed operations, and give recovery steps. `rollback` restores the recorded configuration pair and reports any recovery failure. Restart ordinary affected services as part of switching. Report a pending handoff when restarting the active terminal or agent service must be deferred; do not call that handoff complete until verified.

## Validation and rollout inventory

The inspected deployment architectures are `aarch64-darwin` for Blacktail and `x86_64-linux` for Electricpeak and Hyalite. Blacktail currently composes `personal`, `work`, and `runner` profiles. Electricpeak combines NixOS and Home Manager; Hyalite combines standalone Home Manager and a System Manager foundation. Refresh the source inventory before implementation and preserve current active work.

Carry forward relevant existing checks: Gallatin shared-module and activation regressions; Blacktail helper, activation, and packaging tests; Electricpeak public-boundary scans, generated configuration checks, and service/image checks; and Hyalite adapter, package, and configuration checks. Update assertions whose old behavior is intentionally replaced, such as Blacktail exposing no public example configurations. Keep public CI free of private credentials and production access, and keep private build logs and artifacts in trusted infrastructure.

## Delivery

Publish this design as a documentation pull request and obtain final confirmation of the shared understanding before implementation. The user chose full consolidation and dependency upgrades over a small demonstration and incremental family migration. Implementation may use one public/private PR pair or a stack. A stack is a review mechanism, not a requirement to operate an intermediate architecture.

1. Refresh all source revisions and inventory active branches before importing. Record provenance, preserve unrelated work, and review Hyalite content for public/private separation. Record original repository commits and working host generations for recovery.
2. Prepare the private shared/family trees and public shared/family trees. Add the root flake, lockfile, private revision pin, and assembly command. Upgrade managed inputs, tools, and plugins, keeping only justified compatibility exceptions. Preserve state compatibility settings and current profile selections.
3. Replace external Gallatin pins with local imports, implement explicit feature options, and unify the operator commands. Update CI, deployment references, bootstrap instructions, and generated files. Remove obsolete entry points as part of the complete migration; do not introduce a compatibility phase.
4. Run required public checks. In trusted private infrastructure, attempt integration against the exact public and private candidates without activation. Document production failures or missing coverage for rollout repair. Merge private first, update the public pin to the resulting commit, rerun integration, and then merge public. For a stack, apply this discipline to each dependent public/private pair.
5. Perform deliberate manual first activation on each host, with build-before-switch, service handoff, and essential-function verification. Repair production failures during rollout or restore the recorded configuration generations when needed. Resume Electricpeak automatic deployment only after its successful initial activation and runtime verification. Shared dependency changes must be included in its deployment selection; documentation-only changes must not deploy it.
6. Verify all hosts have completed cutover, then archive the old repositories. Keep the original source history available. Configuration rollback does not restore mutable plugin state, application databases, container volumes, or other application data; use the documented data recovery procedure where applicable.

Implementation should resolve routine file names and helper details within these decisions. Reopen the design only when new facts require changing the agreed scope, public/private boundary, upgrade policy, validation policy, or activation behavior.

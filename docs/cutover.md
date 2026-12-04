# Migration, activation and recovery

Do not activate a candidate as part of CI. Record the original repository revisions and the last working system and user generations for each target outside Git, along with backup locations and the exact public/private pair. Retain the original repositories until every target has passed its cutover checks.

## Rollout status

The first Blacktail work-profile Mac completed its manual cutover on 2026-12-04,
using public revision `7ccfffad2eb0e80ddda045829ae155831efa5ab8` and private
revision `0d7899216a7cb1d9de1a74b96c41bddb3408a446`. System and user activation,
fresh-shell tools, private Git access, the Nix daemon and the existing Rex session
were verified. Recovery metadata and the previous generation are retained locally.

Blacktail's cutover is accepted as done. A subsequent interactive Neovim check
found a Blink completion incompatibility; the shared fix restores Blink v1.10.2
and adds completion loading to activation verification. Applying this follow-up fix remains
pending. This acceptance covers the tested Mac; other Mac profiles,
Electricpeak and Hyalite have not been marked complete by this record.

## Prepare each target

Start with a supported installed OS, Nix, Git and access to the private source and its existing secret stores. On macOS install the Xcode command-line tools and Homebrew prerequisites; on Linux ensure systemd and sudo are available. Hyalite additionally needs System Manager and a working Ubuntu account; Ubuntu continues to own the base OS. Bootstrap secret-store access using its established host-specific procedure, never by putting resolved credentials in Git or CI logs. Restore required mutable data from its existing backup before starting dependent services.

Assemble the exact public revision and its private pin with `scripts/assemble --output /path/to/new-pair`. The command reads the public checkout’s pinned private revision; add `--private-source /path/to/private-checkout` when using a local private source. Protect the assembled directory as private data. Configure the local family/profile selection and any host-specific overrides using the root setup command. Run the root check and build commands for the selected target. Build every managed system and user layer before switching. Record both current generation identifiers and verify a recovery session is available.

For example, save the intended target outside Git and build it before activation:

```sh
nix run .#setup -- --family hyalite --profile ubuntu
nix run .#check
nix run .#build
nix run .#switch -- --first-activation
```

Use `--first-activation` only when a previous layer has no recorded generation.
Inspect the System Manager and Home Manager generation records after switching.
When Rex handoff is pending, use `nix run .#handoff` from a separate session;
use `nix run .#rollback` to restore the recorded pair when both prior generations
exist. See [commands.md](commands.md) for selection and recovery details.

## First activation

Activate each target deliberately with the root switch command. Blacktail and Hyalite remain manual. Hyalite's System Manager and Home Manager layers are one operation: build both, record both prior generations, then activate in platform order. If either layer fails, stop, record which layer changed and restore the recorded pair with the root rollback command. Verify login, shell, package and editor availability, secrets and network access, and the services required by that target. Check the system and user generations after switching.

For Electricpeak, inspect container health, service logs, storage mounts, secret refresh, remote management and the workflows that depend on it. Verify a separate management connection before restarting network or SSH services. Restart ordinary affected services. If restarting a terminal or agent would end the active session, leave its handoff pending, open a separate session, complete the restart there and verify the replacement service. Do not report cutover complete until this handoff and essential-function checks pass.

## Automatic Electricpeak deployment

The private repository polls public `main` every 15 minutes and also supports manual dispatch. The private `production` environment holds network and SSH credentials; public checks do not receive them. Deployment is disabled until the private repository variable `ELECTRICPEAK_CUTOVER_COMPLETE` is explicitly set to `true` after the manual activation and runtime checks above. Set `ELECTRICPEAK_BASELINE_SHA` to the exact public revision successfully activated during that first cutover. Configure production environment access and the private network and SSH secrets before enabling the gate.

The poll selects the current merged public commit and its exact private pin. It compares all changes since the last successfully verified deployment, or the initial baseline if none exists. Documentation-only changes do not deploy; family configuration, shared dependencies, root lock/flake, private pin and assembly changes do. A failed build, switch, verification or record step does not advance the successful baseline, so a later poll retries. If the baseline is not an ancestor of current main, deployment stops for operator review. Successful deployment metadata in the private repository records the public SHA. Polling adds up to 15 minutes of normal delay; dispatch the private workflow to check sooner.

A paired change is validated before merging, then merged private first. Update the public pin to the resulting private commit, rerun final-pair validation, and only then merge public. Integration records both full SHAs. Production build failures and missing coverage must be recorded and repaired during rollout; they do not replace required public checks. Never activate during validation.

## Recovery and retirement

On a partial switch, stop and preserve the reported phase, previous and active generations, exact pair and private diagnostic location. Use the root rollback command to restore the recorded system and user pair; verify both and reconnect through an independent session. Configuration rollback does not restore databases, container volumes, plugin state or other mutable application data. Recover those from their existing backups and follow the application's restore procedure; verify consistency before reopening access.

Record each target's successful first activation, essential checks, service handoff, recovery instructions and last working generations. Only after all targets have completed cutover and verification may the original repositories be archived. Keep their histories available. Do not delete them as part of this migration.

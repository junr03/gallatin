# Configuration commands

Run commands from a Gallatin Git checkout. They assemble its committed `HEAD`;
uncommitted edits are not included. `--source` selects another checkout. A
production command fetches the exact revision in `private-revision`; use
`--private-source` for a local private checkout or a different authorized Git
source. Public examples use `--example` and do not fetch private configuration.

Save local defaults outside Git:

```sh
nix run .#setup -- --family blacktail --profile personal --username USER --host MAC_NAME
nix run .#build
nix run .#build -- --profile runner
nix run .#check
```

Settings live in `$XDG_CONFIG_HOME/gallatin/selection.json` (or
`~/.config/gallatin/selection.json`). Explicit options override saved values.
Profiles are `personal`, `work`, and `runner` for Blacktail; `server` for
Electricpeak; and `ubuntu` for Hyalite. `--host` and `--username` are Blacktail
computer and account overrides. The other families currently expose one host
configuration each and reject those overrides. `--example` and `--production`
select public examples or private configurations. `--dry-run` prints targets
without fetching or building.

`check`, `build`, `switch`, and `rollback` show short phase updates. In an
interactive terminal, builds show a spinner, elapsed time and the latest
recognized activity on one line. The timer keeps running if a tool buffers
output or stalls.

During commands run through sudo, Gallatin prints a few fixed updates such
as `Cleaning up Homebrew packages (sudo may prompt)`. This keeps password
prompts visible even when a tool asks again partway through activation.

Homebrew, npm, Neovim, Nix diagnostics and command details go to the printed log
under `$XDG_STATE_HOME/gallatin/logs` (default `~/.local/state/gallatin/logs`).
Logs are owner-readable only and may contain private configuration details.
Review them before sharing. On failure, the last diagnostic lines are also
printed, and the command exits unsuccessfully. Sudo and SSH authentication
prompts remain interactive. Redirected output keeps the 15-second reminders
for commands that run without sudo.

For full live output, use `nix run .#switch -- --verbose` (also supported by
the other commands above). Logs are retained until you remove them. Nix may
print its own messages while building the command wrapper before Gallatin starts.
The wrapper uses the host's installed Nix client so it understands that host's
Nix settings. Blacktail's saved username and computer name are applied only to
the temporary assembly's relative inputs; the checkout and lockfile stay unchanged.

`build` builds the system and user configuration without activation. On Hyalite
it builds both the System Manager and Home Manager layers. `check` builds the selected target and its family regression checks, including
shared checks listed in `familyChecks`. Root CI runs the full flake checks
separately. `scripts/test` runs the discovered Python and Ruby suites and all
native Nix checks; use `nix develop .#public --command scripts/test --language`
or `scripts/test --nix` to run
one part. `update` updates the flake lock, shared skills repository revision,
and runner release pins. The flake lock update also advances the upstream
Codex package provider. It reports each
application, plugin, image, and compatibility pin that
requires manual review and updating. It exits with status 2 while those manual
updates remain outstanding.

Blacktail uses Nix's relaxed sandbox mode so Darwin packages can request custom
sandbox profiles. When upgrading from a configuration with `sandbox = true`,
the current daemon may reject such a package before the new setting can be
activated. For that first build and switch, use:

```sh
export NIX_CONFIG='sandbox = relaxed'
nix run .#build && nix run .#switch
unset NIX_CONFIG
```

Run this in a shell without other `NIX_CONFIG` settings, or restore its previous
value afterward. The user must be trusted by the Nix daemon for the override to
take effect. Relaxed mode also permits fixed-output derivations to run outside
the sandbox.

`nix run .#switch` builds every selected layer before recording the current
system and user generations and activating in system-then-user order. Examples
cannot be activated. If a previous generation does not exist, review the
first-adoption recovery procedure and pass `--first-activation`; the missing
layer cannot be restored by the paired rollback command. After manually
restoring a failed first adoption, `nix run .#acknowledge-recovery` records
that recovery so a new switch can proceed. A partial failure
reports completed and attempted layers. `nix run .#rollback` restores the
recorded pair, reports failures, and does not restore application data.

On Blacktail and Electricpeak, you can retry a failed or interrupted switch
or rollback by fixing the underlying error and running `nix run .#switch`
with the same family, profile, host and username. Gallatin keeps the original
rollback generation across retries. On Blacktail, an older generation can
remove a Homebrew tap while a newly installed formula still needs it.
Switching forward to a configuration that declares the tap restores it
before Homebrew reconciles the installed packages.

Electricpeak uses the standard NixOS system profile and `switch-to-configuration`.

On Blacktail, `switch` upgrades the Rex cask to the snapshot in the pinned
Homebrew tap when an upgrade is available. After activation Gallatin compares
the installed CLI version with the local server version.

- If they match, it reloads the configuration without interrupting programs.
- If they differ, it checks the new configuration before restarting Rex.
  **A restart ends every program in Rex.** Save work before switching.
  Session restore can reopen saved sessions but cannot preserve live processes.
- If the server is stopped, Gallatin starts it with session restore enabled.

Gallatin enables embedded Tailscale in all three cases. Run `rex server status`
to check the version and complete first-time sign-in. If you run the switch
inside Rex, Gallatin detaches before stopping the server and writes the result
to the operation log. Rex setup failures produce a warning and leave other
services running.

On Electricpeak and Hyalite, `switch` and `rollback` reload the user service
manager, restart Rex and verify that the service is active. Hyalite also
starts the keepalive timer and starts and verifies the Rex socket.
Both hosts enable embedded Tailscale on every Rex start. Electricpeak uses
the existing `electricpeak-rex` node name. On first use, run
`rex server status` for the sign-in link.

When invoked from Rex, Gallatin continues activation in a transient
user scope while Rex restarts. The Rex PTY disconnects; the operation log and
final status remain available after reconnecting. See [operations.md](operations.md)
for activation checks and application-data recovery.

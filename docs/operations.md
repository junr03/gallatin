# Activation and recovery

Activation is manual. CI checks and builds candidates without activating hosts.
Keep the exact public and private revisions and recovery information outside Git.

## Prepare a host

Start with a supported installed OS, Nix, Git, access to the private source and
its existing secret stores. On macOS, install the Xcode command-line tools and
Homebrew prerequisites. On Linux, ensure systemd and sudo are available.
Hyalite additionally needs System Manager and a working Ubuntu account; Ubuntu
continues to own the base OS. Bootstrap secret-store access using the existing
host-specific procedure. Restore required mutable data from its existing backup
before starting dependent services.

From a Gallatin checkout at the intended committed revision, select the family
and profile, then check and build the configuration. For example:

```sh
nix run .#setup -- --family hyalite --profile ubuntu --production
nix run .#check
nix run .#build
nix run .#switch
```

The commands assemble committed `HEAD` and its pinned private revision; see
[assembly.md](assembly.md) and [commands.md](commands.md). Before switching,
verify a recovery session is available. The switch builds all managed layers
and records the previous generations before activation. If a previous layer has
no recorded generation, review the first-adoption recovery procedure and pass
`--first-activation`; paired rollback cannot restore a missing generation.

## Finish Mac setup

If Homebrew already manages the stable Rex cask, save your sessions, quit
Rex and run `brew uninstall --cask rex-app` before switching. The snapshot
cask conflicts with the stable one and installs both the app and server.

After switching, open Raycast and sign in to sync your settings. Confirm
Command-Space opens Raycast. Blacktail disables both Spotlight shortcuts
and leaves indexing on. Log out and back in if the shortcuts still respond.

Quit Search before switching and reopen it afterward. Blacktail reapplies
the [Search preferences](../blacktail/modules/search.nix) on each switch.
Configure sync, passwords, and extensions in Search. Blacktail leaves
profiles, pinned sites, and browsing data alone.

Blacktail sets mouse tracking speed to 2.

## Verify activation

Check login, shell, packages, editor, secrets, network access and required
services. Check the active generations. Electricpeak and Hyalite restart Rex on
switch and rollback. Check the version and Tailscale connection with
`rex server status` after reconnecting. When run from
Rex, activation continues in a transient user scope so it survives the Rex
restart; verify the final status and services after reconnecting.

On Electricpeak, check container health, service logs, storage mounts, secret
refresh, remote management and dependent workflows. Verify a separate
management connection before restarting network or SSH services. Restart
ordinary affected services. If restarting a terminal or agent would end the
active session, complete the restart from a separate session and verify the
replacement service.

## Recovery

On a partial switch, preserve the reported phase, previous and active
generations, exact public/private pair and private diagnostic location. On
Blacktail and Electricpeak, you can fix the error and retry the switch for
the same target even if rollback failed. Use
`nix run .#rollback` to restore the recorded generations when needed. Verify them and
reconnect through an independent session. Configuration rollback does not
restore databases, container volumes, plugin state or other mutable application
data. Recover those from their existing backups and verify consistency before
reopening access. See [commands.md](commands.md) for first-adoption recovery
and service activation details.

## Paired changes

Validate a public/private candidate pair before merging, then merge private
first. Update the public pin to the resulting private commit, rerun final-pair
validation, and then merge public. Record both full revisions. Public checks
remain required; never activate during validation.

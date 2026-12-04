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

`build` builds the system and user configuration without activation. On Hyalite
it builds both the System Manager and Home Manager layers. `check` builds the selected target and its family regression checks. Root CI
runs the full flake checks separately. `update` updates the flake lock; the command reports that explicit
application, plugin, and skill pins still require separate review and updates.

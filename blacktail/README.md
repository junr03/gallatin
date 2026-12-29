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

## Set up GitHub access on a new Mac

Before cloning Gallatin or fetching its private configuration, unlock 1Password
and enable the SSH agent under **Settings → Developer**. Choose the option to
edit your SSH config if 1Password offers it. Enabling the agent alone can leave
SSH using the macOS agent.

Check `~/.ssh/config`. If 1Password didn't add an `IdentityAgent` entry, create
the file if needed and append this block.

```sshconfig
Host github.com
    IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
```

In a new Terminal window, verify that GitHub greets the expected account and
that the private repository returns a commit hash.

```sh
ssh -T git@github.com
git ls-remote git@github.com:junr03/gallatin-sensitive.git HEAD
```

The first Blacktail activation replaces this temporary SSH config with Home
Manager's configuration, which already points to the 1Password agent.

## Name the Mac before running setup

1. Open **System Settings → General → About** and change **Name** to the
   computer name you want Blacktail to manage.
2. Run `scutil --get ComputerName` in Terminal and verify the new name.
3. From the Gallatin checkout, run setup. Replace `personal` with `work` or
   `runner` if appropriate.

```sh
nix run .#setup -- --family blacktail --profile personal --production \
  --username "$(whoami)" --host "$(scutil --get ComputerName)"
```

Gallatin saves the name passed to `--host` and reapplies it on subsequent
switches. If you rename the Mac later, rerun setup before switching.

## Configuration

Add profile package selections in `modules/packages.nix`, Homebrew selections in
`modules/brews.nix` and `modules/casks.nix`, and reusable policy in shared
modules where appropriate. `Casks/` and `lib/` form the local Homebrew tap; verify
app pin changes against the vendor release. Rex is installed through the `rex-app` Homebrew cask; its Lua configuration
remains managed by Home Manager. Run `/opt/homebrew/bin/rex terminfo setup` for
terminal compatibility and SSH host setup; the managed SSH config includes Rex's
per-user guard. Unfree package names are declared explicitly. Personal identities, keys, and runner credentials stay private or
in runtime secret stores.

The root flake accepts `blacktailUsername` and `blacktailMacName` path inputs;
empty files disable each override. Prefer the root [operator commands](../docs/commands.md)
for local selection and [operations](../docs/operations.md) for activation and
recovery. See the [module guide](modules/README.md) and
[conventions](../docs/conventions.md) for implementation details.

# Install Blacktail on an Apple silicon Mac

## Prepare the Mac

- Install the Xcode command line tools (`xcode-select --install`) and Determinate Nix. Open a new Terminal window.
- Sign in to the App Store for the [managed apps](modules/mas-apps.nix).
- Set **System Settings → General → About → Name**. Verify it with `scutil --get ComputerName`.
- Install and unlock 1Password yourself. You also manage its CLI and Safari extension.
- In **1Password → Settings → Developer**, enable the SSH agent and allow it to edit your SSH config. If it skips that step, add this to `~/.ssh/config`:

  ```sshconfig
  Host github.com
      IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
  ```

- Check for the expected GitHub greeting and a commit hash from the private repository.

  ```sh
  ssh -T git@github.com
  git ls-remote git@github.com:junr03/gallatin-sensitive.git HEAD
  ```

## Install

- Clone Gallatin and select `personal`, `work`, or `runner`. Rerun setup if you rename the Mac.

  ```sh
  git clone git@github.com:junr03/gallatin.git
  cd gallatin
  nix run .#setup -- --family blacktail --profile personal --production \
    --username "$(whoami)" --host "$(scutil --get ComputerName)"
  nix run .#check
  ```

- Save your work and review [first activation and recovery](../docs/operations.md). Homebrew removes unlisted packages. Existing 1Password installs stay in place.
- Run `nix run .#switch -- --first-activation`. For later changes, run `nix run .#switch`.

## Verify

- Run `rex server status` and follow any Tailscale sign-in link.
- Run `rex hosts` to list your profile’s remotes. If any are missing, run `rex config check` and `rex config reload`.
- Run `rex hosts check` to test connections. For timeouts, check network access and the remote Rex server.
- Run `rex terminfo setup` for terminal and SSH compatibility.
- [Finish Raycast and Search setup](../docs/operations.md#finish-mac-setup).

# Install Hyalite on Ubuntu

- Start with a working Ubuntu account, systemd, sudo, Git, Nix and System Manager. Ubuntu manages the base OS.
- Verify access to the private repository and restore required data and secrets.
- Clone Gallatin and check both System Manager and Home Manager.

  ```sh
  git clone git@github.com:junr03/gallatin.git
  cd gallatin
  nix run .#setup -- --family hyalite --profile ubuntu --production
  nix run .#check
  ```

- Keep a recovery session open outside Rex. Review [first activation and recovery](../docs/operations.md). Rollback requires previous generations for both layers.
- Run `nix run .#switch -- --first-activation` for the first install. Use `nix run .#switch` afterward.
- Reconnect and run `rex server status`. Follow any Tailscale sign-in link.
- Verify both layers with `systemctl --failed` and `systemctl --user --failed`. Check `systemctl --user is-active rex.socket rex.service`.

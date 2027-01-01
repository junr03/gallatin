# Install Electricpeak on NixOS

- Start with a working NixOS server, Git, sudo and access to the private repository.
- Restore persistent data and provision [service secrets](modules/onepassword-secrets/) before starting dependent services.
- Review [scheduled jobs and their permissions](operations.md) before enabling the user timers.
- Clone Gallatin and check the production configuration.

  ```sh
  git clone git@github.com:junr03/gallatin.git
  cd gallatin
  nix run .#setup -- --family electricpeak --profile server --production
  nix run .#check
  ```

- Keep a recovery session open outside Rex. Run `nix run .#switch`. If a previous generation is missing, review [recovery](../docs/operations.md) before adding `-- --first-activation`.
- Reconnect and run `rex server status`. Follow any Tailscale sign-in link.
- Check `systemctl --failed`, storage mounts, [containers and timers](operations.md).

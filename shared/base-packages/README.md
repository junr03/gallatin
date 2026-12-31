# Common base packages

Edit [default.nix](default.nix) to change the common package list. Blacktail
and Electricpeak install it system-wide. Hyalite installs it in Home Manager.
The exported Hyalite module supplies Gallatin's Codex and Rust providers even
when the host doesn't use Gallatin's overlays.

## Command compatibility

- [BiteFoundry](https://bitefoundry.dev/) provides `notion` and `atlassian`.
  Use `confluence` or `conf` for the Confluence interface. Blacktail keeps
  Notion’s official CLI as `ntn`. Update versions and both platform hashes in
  [bitefoundry.nix](bitefoundry.nix).
- Git Spice provides both `git-spice` and `gs`.
- `yq-go` provides Mike Farah's `yq`, matching the Homebrew formula.
- The PostgreSQL 19 client includes `psql`, `pg_dump`, `pg_config`, and libpq.
  Use `pg_config --includedir` and `pg_config --libdir` in place of Homebrew
  paths. The package doesn't enable a server.
- Rust uses the stable toolchain with `rust-src`. The photo renamer runs as
  `rename_picture`.

Shared Zsh uses eza for `ls` (directories first), `ll` (long listing with Git
status), `la` (also show hidden files), and `lt` (a two-level tree).
Use `command ls` for the system version.

Neovim retains its own runtime tool list and activation PATH so the editor
continues to work when imported independently of a family. Family-specific
packages and profile selections remain in their respective trees.

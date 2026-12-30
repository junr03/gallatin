# Consolidation source revisions

The imported snapshots have the following Git provenance. The original repositories retain their history.

| Source | Revision |
|---|---|
| Gallatin | `3e72283e4782a1367d57b2685afe25cf1b544b10` |
| Blacktail | `9aa9781acb12368ac96b5bb620b9e730c50f9bc6` |
| Electricpeak | `eefab01eb848383e84c3a84460c3496d8571b425` |
| Hyalite | `4e96a5f12fc957638462bd6f9d01c327b397694f` |

The Hyalite snapshot includes the patch from the active Codex adapter branch. Production overrides and sensitive source provenance belong in the private repository.

## Dependency sources

The root lockfile records shared Nixpkgs, Home Manager and platform inputs. System Manager uses its own upstream Nixpkgs for Ubuntu compatibility. Electricpeak and Hyalite share the Rex snapshot channel. Run `nix flake update rex --refresh` to update both servers together. Blacktail installs the `rex-app@snapshot` Homebrew cask and uses the Rex Home Manager module for configuration without installing a Nix Rex package. The external Electricpeak services source gets the local rename-picture package through its Gallatin input.

OpNix retains its source repository's compatibility pin and client-lifetime patch. Advancing it requires passing the protected-alias preflight and retrieval tests in a Nix sandbox. Persistent-state versions remain family-owned. Ubuntu owns its base OS.

The runner archive hashes come from the GitHub Actions runner release. The LazyVim lockfile follows each plugin's selected branch. Gallatin's skills repository remains pinned to a Git revision.

Codex comes from the upstream `codex-cli-nix` flake on both macOS and Linux.
Gallatin does not maintain a separate Codex release manifest. Updating the
flake lock advances the provider and its package selection.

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

The root lockfile records shared Nixpkgs, Home Manager and platform inputs. System Manager uses its own upstream Nixpkgs for Ubuntu compatibility. Electricpeak uses the NixOS unstable package set for ZeroTier and the snapshot Rex channel. Blacktail and Hyalite use the Rex preview channel. The external Electricpeak services source gets the local rename-picture package through its Gallatin input.

OpNix retains its source repository's compatibility pin and client-lifetime patch. Advancing it requires passing the protected-alias preflight and retrieval tests in a Nix sandbox. Persistent-state versions remain family-owned. Ubuntu owns its base OS.

The runner archive hashes come from the GitHub Actions runner release. The LazyVim lockfile follows each plugin's selected branch. Gallatin's skills repository remains pinned to a Git revision.

Codex uses one official stable release across the supported macOS and Linux
platforms. `shared/packages/codex-release.json` records version and asset
digests; `shared/packages/codex.nix` packages it. The update command fetches
official release metadata and validates both platform assets before replacing
the manifest. The current pinned release is 0.174.0.

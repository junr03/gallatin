# Assemble a configuration pair

`scripts/assemble` exports committed Git objects into a new directory. It never
changes either source checkout, and uncommitted changes are not included. The
public revision defaults to the checkout's `HEAD`. Private assembly uses the
full commit SHA in `private-revision` from that public revision and fetches the
private repository over SSH. Access to that repository is required.

```sh
scripts/assemble --output /tmp/gallatin-pair
cat /tmp/gallatin-pair/.gallatin-assembly.json
```

For candidate integration, select both commits explicitly. The private source
may be a local repository or a Git URL accessible to the caller:

```sh
scripts/assemble --public-revision PUBLIC_COMMIT_SHA \
  --private-revision PRIVATE_COMMIT_SHA --private-source /path/to/gallatin-sensitive \
  --output /tmp/gallatin-candidate
```

Both revisions must be full lowercase commit SHAs. The output contains the
public tree, the private tree under `sensitive/`, and
`.gallatin-assembly.json` identifying the exact pair. The output directory must
not already exist. A failed assembly leaves no output directory. Treat an
assembled private tree as sensitive and keep it out of public artifacts.

Public evaluation requires neither a private pin nor private access:

```sh
scripts/assemble --public-only --output /tmp/gallatin-public
```

Public-only metadata records `privateRevision` as `null`. Assembly does not
build or activate any configuration. For paired changes, validate the candidate
pair in trusted infrastructure; merge the private change first, update the
public pin to the resulting commit, and validate that final pair again before
merging public changes.

## Private family contracts

`family-contracts.json` records supported systems, profiles, and required private
files. A private family may be absent. If its directory is present, assembly
validates the complete contract from the committed public manifest before
publishing the pair; a partial family fails with missing paths, without exposing
file contents. The root flake applies the same availability rule:

| Family | Required files under `sensitive/` |
|---|---|
| Blacktail | `blacktail/default.nix` |
| Electricpeak | `electricpeak/settings.nix`, `electricpeak/configuration.nix` |
| Hyalite | `hyalite/hosts/ubuntu/home.nix`, `hyalite/system/default.nix` |

Public examples are always available independently of private families. The
contract checks file presence; it does not establish that private imports or
settings remain compatible. Build and test the exact committed pair in trusted
infrastructure, including native macOS checks for Blacktail, before deployment.

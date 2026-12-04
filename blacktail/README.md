# Blacktail family

This tree imports the public Blacktail configuration from commit
`9aa9781` of `junr03/blacktail`. Profile selections and Home Manager and
nix-darwin state versions remain intact. Family composition uses the shared
Gallatin modules in this checkout.

The root flake imports `blacktail/default.nix` with its inputs. It exports
`darwinConfigurations.blacktail-example-{personal,work,runner}` using
synthetic identities, and, when `sensitive/blacktail/default.nix` is present,
`darwinConfigurations.blacktail-{personal,work,runner}`. The runner profile
inherits the personal selection and requires `hostProfile.runner` service
settings from private configuration. Production settings and public keys are
assembled from the pinned private repository; they are not in this tree.

The root flake may supply `blacktailUsername` and `blacktailMacName` path inputs
containing files named `username` and `name` respectively. Empty files disable
the corresponding override. Username applies to each selected profile and the
Mac name is applied only when set. Local machine selection belongs outside Git;
use the root operator commands once configured. Building does not activate a
host. Do not use the synthetic example for a real host.

`Casks/` and `lib/` form the local Homebrew tap. Updates to their app pins must
be verified against the vendor release. Credentials remain in their existing
secret stores; runner credentials are supplied at runtime. First activation,
service handoff, and host recovery remain separate rollout gates.

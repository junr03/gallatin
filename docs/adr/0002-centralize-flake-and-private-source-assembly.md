# Centralize dependency management without forcing identical dependency versions

Use one root Gallatin flake and lockfile, with family-specific outputs and local imports of shared modules. This removes repeated shared-source pins and makes changes to modules and their consumers reviewable together. Permit explicitly named dependency exceptions when compatibility requires them, including Hyalite's System Manager dependency; one lockfile does not require one Nixpkgs version for all consumers.

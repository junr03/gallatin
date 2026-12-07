{ config, lib, ... }:
{
  options.gallatin.unfreePackages = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Names of unfree packages explicitly allowed by this configuration.";
  };
  # Keep the declaration list authoritative when a private module still defines
  # an older predicate directly in nixpkgs.config.
  config.nixpkgs.config = lib.mkAfter {
    allowUnfree = false;
    allowUnfreePredicate = import ./unfree-predicate.nix {
      inherit lib;
      names = config.gallatin.unfreePackages;
    };
  };
}

{ config, lib, ... }:
{
  options.gallatin.unfreePackages = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Names of unfree packages explicitly allowed by this configuration.";
  };
  config.nixpkgs.config.allowUnfreePredicate =
    import ./unfree-predicate.nix { inherit lib; names = config.gallatin.unfreePackages; };
}

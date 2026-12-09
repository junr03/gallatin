# Every package installed directly by this repository, listed alphabetically.
#
# Entries are `{ name = <package>; }`. Set `unfree = true` to allow the package
# automatically. This module is shared by the public and production targets, so
# a package listed here reaches the server. Do not install packages from the
# public-only arm of configuration.nix.
#
# Modules that install or enable an unfree package for their own use add its
# name to `electricpeak.unfreePackages` next to that use, instead of editing
# this file.
{
  config,
  lib,
  pkgs,
  self,
  ...
}:
let
  entries = with pkgs; [
    {
      name = claude-code;
      unfree = true;
    }
    { name = self.packages.${pkgs.stdenv.hostPlatform.system}.codex; }
    { name = compose2nix; }
    { name = isd; }
    { name = jq; }
    { name = lazydocker; }
    # Not in nixpkgs; see packages/plaid-cli.nix.
    {
      name = pkgs.callPackage ../packages/plaid-cli.nix { };
      unfree = true;
    }
    { name = tree; }
  ];
in
{
  imports = [
    ../../shared/packages/unfree.nix
    (lib.mkAliasOptionModule [ "electricpeak" "unfreePackages" ] [ "gallatin" "unfreePackages" ])
  ];

  config = {
    gallatin.unfreePackages = map (entry: lib.getName entry.name) (
      lib.filter (entry: entry.unfree or false) entries
    );

    environment.systemPackages = map (entry: entry.name) entries ++ import ../../shared/base-packages { inherit pkgs; };
  };
}

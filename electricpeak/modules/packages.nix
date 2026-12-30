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
  ...
}:
let
  entries = with pkgs; [
    {
      name = claude-code;
      unfree = true;
    }
    { name = compose2nix; }
    { name = isd; }
    { name = lazydocker; }
    # Not in nixpkgs; see packages/plaid-cli.nix.
    {
      name = pkgs.callPackage ../packages/plaid-cli.nix { };
      unfree = true;
    }
  ];
in
{
  imports = [
    ../../shared/packages/unfree.nix
    (lib.mkAliasOptionModule [ "electricpeak" "unfreePackages" ] [ "gallatin" "unfreePackages" ])
  ];

  config = {
    # Nixpkgs calls the 0.6.3 distribution "isd", but its wheel is isd-tui.
    # Keep the metadata check and use the same package in the container menu.
    nixpkgs.overlays = [
      (_: prev: {
        isd = if prev.isd.version == "0.6.3" then
          prev.isd.overridePythonAttrs { pname = "isd-tui"; }
        else
          prev.isd;
      })
    ];

    gallatin.unfreePackages = map (entry: lib.getName entry.name) (
      lib.filter (entry: entry.unfree or false) entries
    );

    environment.systemPackages = map (entry: entry.name) entries ++ import ../../shared/base-packages { inherit pkgs; };
  };
}

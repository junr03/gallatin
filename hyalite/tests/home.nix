{ ... }:
{
  imports = [ ../modules/shell.nix ];
  home.username = "example";
  home.homeDirectory = "/home/example";
  # Compatibility baseline, not the package version; keep on upgrades.
  home.stateVersion = "26.05";
}

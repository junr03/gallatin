{ ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";
  nix.enable = false;
  security.enableWrappers = false;
}

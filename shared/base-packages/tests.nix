{ self, pkgs }:
let
  lib = pkgs.lib;
  contains = { pkgs, workstation ? false }: packages:
    let
      expected = import ./. { inherit pkgs workstation; };
      installed = map toString packages;
    in
    lib.all (package: builtins.elem (toString package) installed) expected;
  darwin = name: self.darwinConfigurations."blacktail-example-${name}";
  nixos = self.nixosConfigurations.electricpeak-public;
  hyalite = self.homeConfigurations.hyalite-example;
  noEditor = hyalite.extendModules {
    modules = [{ gallatin.neovim.enable = lib.mkForce false; }];
  };
in
assert lib.all (name:
  let host = darwin name; in
  contains { inherit (host) pkgs; workstation = true; } host.config.environment.systemPackages
) [ "personal" "work" "runner" ];
assert contains { inherit (nixos) pkgs; } nixos.config.environment.systemPackages;
assert lib.all (home:
  contains { inherit (home) pkgs; workstation = true; } home.config.home.packages
) [ hyalite noEditor ];
pkgs.runCommand "common-base-packages" { } "touch $out"

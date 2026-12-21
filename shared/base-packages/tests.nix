{ self, pkgs }:
let
  lib = pkgs.lib;
  contains = packageSet: packages:
    let
      expected = import ./. { pkgs = packageSet; };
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
  contains host.pkgs host.config.environment.systemPackages
) [ "personal" "work" "runner" ];
assert contains nixos.pkgs nixos.config.environment.systemPackages;
assert lib.all (home:
  contains home.pkgs home.config.home.packages
) [ hyalite noEditor ];
pkgs.runCommand "common-base-packages" { } "touch $out"

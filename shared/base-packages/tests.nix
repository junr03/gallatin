{ self, pkgs }:
let
  lib = pkgs.lib;
  base = packageSet: import ./. { pkgs = packageSet; };
  contains = packageSet: packages:
    lib.all (package: builtins.elem (toString package) (map toString packages)) (base packageSet);
  darwin = name: self.darwinConfigurations."blacktail-example-${name}";
  nixos = self.nixosConfigurations.electricpeak-public;
  hyalite = self.homeConfigurations.hyalite-example;
  noEditor = hyalite.extendModules {
    modules = [{ gallatin.neovim.enable = lib.mkForce false; }];
  };
in
assert contains (darwin "personal").pkgs (darwin "personal").config.environment.systemPackages;
assert contains (darwin "work").pkgs (darwin "work").config.environment.systemPackages;
assert contains (darwin "runner").pkgs (darwin "runner").config.environment.systemPackages;
assert contains nixos.pkgs nixos.config.environment.systemPackages;
assert contains hyalite.pkgs hyalite.config.home.packages;
assert contains noEditor.pkgs noEditor.config.home.packages;
pkgs.runCommand "common-base-packages" { } "touch $out"

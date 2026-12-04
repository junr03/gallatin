inputs:
let
  inherit (inputs) nixpkgs home-manager system-manager rex;
  system = "x86_64-linux";
  pkgs = import nixpkgs { inherit system; };
  gallatin = inputs.self.outPath;
  hyalitePackages = import ./packages { inherit pkgs rex; };
  mkHome = extraModules: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    extraSpecialArgs = { inherit gallatin hyalitePackages; };
    modules = [ ./modules ] ++ extraModules;
  };
  exampleHome = mkHome [ ./tests/home.nix ];
  overrideHome = mkHome [ ./tests/home.nix { hyalite.codex.settings = { model = "host-model"; features.multi_agent = false; }; } ];
  exampleSystem = system-manager.lib.makeSystemConfig { modules = [ ./examples/system.nix ]; };
  private = ../sensitive/hyalite;
  hasPrivate = builtins.pathExists private;
in
{
  homeConfigurations = { hyalite-example = exampleHome; } // nixpkgs.lib.optionalAttrs hasPrivate {
    hyalite = mkHome [ (private + "/hosts/ubuntu/home.nix") ];
  };
  systemConfigs = { hyalite-example = exampleSystem; } // nixpkgs.lib.optionalAttrs hasPrivate {
    hyalite = system-manager.lib.makeSystemConfig { modules = [ (private + "/system/default.nix") ]; };
  };
  homeManagerModules.hyalite = import ./modules;
  packages.${system} = {
    hyalite-example-home = exampleHome.activationPackage;
    hyalite-example-system = exampleSystem;
  };
  checks.${system} = {
    hyalite-home = exampleHome.activationPackage;
    hyalite-system = exampleSystem;
    hyalite-binaries = pkgs.callPackage ./tests/binaries.nix { inherit hyalitePackages; };
    hyalite-adapters = pkgs.callPackage ./tests { home = exampleHome; inherit gallatin overrideHome; };
  };
}

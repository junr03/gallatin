inputs:
let
  inherit (inputs) nixpkgs home-manager system-manager rex;
  system = "x86_64-linux";
  pkgs = import nixpkgs {
    inherit system;
    overlays = [ inputs.rust-overlay.overlays.default inputs.codex-cli-nix.overlays.default ];
    config.allowUnfreePredicate = import ../shared/packages/unfree-predicate.nix { lib = nixpkgs.lib; names = [ "rex" ]; };
  };
  gallatin = inputs.self.outPath;
  hyalitePackages = import ./packages { inherit pkgs rex; };
  shell = import ../shared/zsh/family.nix inputs.self "hyalite";
  mkHome = extraModules: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    extraSpecialArgs = { inherit gallatin hyalitePackages; };
    modules = [ ./modules shell inputs.self.homeManagerModules.neovim ] ++ extraModules;
  };
  exampleHome = mkHome [ ./examples/home.nix ];
  overrideHome = mkHome [ ./examples/home.nix { hyalite.codex.settings = { model = "host-model"; features.multi_agent = false; }; } ];
  exampleSystem = system-manager.lib.makeSystemConfig { modules = [ ./examples/system.nix ]; };
  sensitive = import ../lib/private-family.nix { lib = nixpkgs.lib; } { family = "hyalite"; root = ../. + "/sensitive/hyalite"; };
  private = sensitive.root;
  hasPrivate = sensitive.available;
in
{
  homeConfigurations = { hyalite-example = exampleHome; } // nixpkgs.lib.optionalAttrs hasPrivate {
    hyalite = mkHome [ (private + "/hosts/ubuntu/home.nix") ];
  };
  systemConfigs = { hyalite-example = exampleSystem; } // nixpkgs.lib.optionalAttrs hasPrivate {
    hyalite = system-manager.lib.makeSystemConfig { modules = [ (private + "/system/default.nix") ]; };
  };
  homeManagerModules.hyalite = { pkgs, ... }: {
    imports = [ ./modules shell inputs.self.homeManagerModules.neovim ];
    _module.args = {
      inherit gallatin;
      hyalitePackages = (import ./packages {
        inherit rex;
        pkgs = pkgs.extend inputs.rust-overlay.overlays.default;
      }) // {
        codex = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.codex;
      };
    };
  };
  packages.${system} = {
    hyalite-example-home = exampleHome.activationPackage;
    hyalite-example-system = exampleSystem;
  };
  checks.${system} = {
    hyalite-home = exampleHome.activationPackage;
    hyalite-system = exampleSystem;
    hyalite-binaries = pkgs.callPackage ./tests/binaries.nix { inherit hyalitePackages; };
    hyalite-export =
      let
        exported = home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          modules = [ inputs.self.homeManagerModules.hyalite ./examples/home.nix ];
        };
      in
      assert builtins.elem (toString inputs.self.packages.${system}.codex) (map toString exported.config.home.packages);
      exported.activationPackage;
    hyalite-adapters = pkgs.callPackage ./tests { home = exampleHome; inherit gallatin overrideHome; };
  };
}

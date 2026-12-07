inputs@{
  nixpkgs,
  darwin,
  determinate,
  home-manager,
  rust-overlay,
  nix-homebrew,
  homebrew-core,
  homebrew-cask,
  homebrew-bundle,
  homebrew-plaid-cli,
  sillTap,
  ...
}:
let
  lib = nixpkgs.lib;
  system = "aarch64-darwin";
  pkgs = nixpkgs.legacyPackages.${system};
  readOverride = input: filename:
    if input == null then "" else builtins.readFile (input + "/${filename}");
  usernameOverride = readOverride (inputs.blacktailUsername or null) "username";
  macNameOverride = readOverride (inputs.blacktailMacName or null) "name";
  selection = import ./profiles.nix { inherit lib; };
  private = import ../lib/private-family.nix { inherit lib; } { family = "blacktail"; root = ../. + "/sensitive/blacktail"; };
  privateProfiles = if private.available then import (private.root + "/default.nix") { inherit lib usernameOverride; } else { };
  exampleProfiles = import ./examples { inherit lib usernameOverride; };
  mkConfiguration = name: profile:
    darwin.lib.darwinSystem {
      inherit system;
      specialArgs = inputs // {
        hostProfile = profile;
        hostProfileName = name;
        hostProfileLineage = selection.lineage name;
        inherit macNameOverride;
      };
      modules = [
        { nixpkgs.overlays = [ rust-overlay.overlays.default (import ../shared/packages/overlay.nix) ]; }
        determinate.darwinModules.default
        ./modules
        home-manager.darwinModules.home-manager
        nix-homebrew.darwinModules.nix-homebrew
        {
          nix-homebrew = {
            user = profile.username;
            enable = true;
            taps = {
              "homebrew/homebrew-core" = homebrew-core;
              "homebrew/homebrew-cask" = homebrew-cask;
              "homebrew/homebrew-bundle" = homebrew-bundle;
              "plaid/homebrew-plaid-cli" = homebrew-plaid-cli;
              "junr03/homebrew-blacktail" = "${./.}";
              "saffsanity/homebrew-sill" = sillTap;
            };
            mutableTaps = false;
          };
        }
      ];
    };
  mkNamed = prefix: profiles:
    lib.mapAttrs' (name: profile: lib.nameValuePair "${prefix}${name}" (mkConfiguration name profile))
      (lib.mapAttrs (_: profile: profile // lib.optionalAttrs (usernameOverride != "") { username = usernameOverride; })
        (selection.profiles profiles));
  examples = mkNamed "blacktail-example-" exampleProfiles;
  production = mkNamed "blacktail-" privateProfiles;
in
{
  darwinConfigurations = examples // production;
  checks.${system} = {
    blacktail-profile-packages = import ./tests/profile-packages.nix { inherit lib pkgs; };
    blacktail-profiles = import ./tests/profiles.nix { inherit lib pkgs; };
    blacktail-npm = import ./tests/npm.nix { inherit home-manager pkgs; };
    blacktail-skills = import ./tests/skills.nix { inherit home-manager lib pkgs; };
    blacktail-codex = import ./tests/codex.nix { inherit home-manager pkgs; };
    blacktail-editor = import ./tests/editor.nix { inherit home-manager pkgs; inherit (inputs) rex; };
  } // lib.mapAttrs' (name: configuration: lib.nameValuePair "${name}-system" configuration.system) examples;
}

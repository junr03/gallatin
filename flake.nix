{
  description = "Gallatin configuration families";
  inputs = {
    blacktailUsername = {
      url = "path:./blacktail/username-input";
      flake = false;
    };
    blacktailMacName = {
      url = "path:./blacktail/mac-name-input";
      flake = false;
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    system-manager.url = "github:numtide/system-manager";
    darwin = {
      url = "github:LnL7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";
    postal = {
      url = "github:kryptamine/postal";
      flake = false;
    };
    sillTap = {
      url = "github:Saffsanity/homebrew-sill";
      flake = false;
    };
    emeraldianTap = {
      url = "github:iamrohithrnair/homebrew-tap";
      flake = false;
    };
    slackRexTap = {
      url = "github:kvkenyon/slack-rex";
      flake = false;
    };
    homebrew-bundle = {
      url = "github:homebrew/homebrew-bundle";
      flake = false;
    };
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    homebrew-plaid-cli = {
      url = "github:plaid/homebrew-plaid-cli";
      flake = false;
    };
    rex.url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";
    rex-agents = {
      url = "github:junr03/rex-agents";
      flake = false;
    };
    electricpeak-services = {
      url = "github:junr03/electricpeak-services";
      inputs.gallatin = {
        url = "path:./shared/rename-picture";
        flake = false;
      };
      inputs.nixpkgs.follows = "nixpkgs";
    };
    codex-cli-nix = {
      url = "github:sadjow/codex-cli-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    opnix = {
      url = "github:brizzbuzz/opnix/0ea3a9e6a94fdd0c444aa7729b98e568a0588222";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    inputs@{ nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      families = [
        (import ./blacktail inputs)
        (import ./electricpeak inputs)
        (import ./hyalite inputs)
      ];
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];
      mergeOutputs = import ./lib/merge-outputs.nix { inherit lib; };
      shared = {
        overlays.default = inputs.codex-cli-nix.overlays.default;
        homeManagerModules = {
          codex = import ./shared/codex/home-manager.nix;
          gh = import ./shared/gh/home-manager.nix;
          skills = import ./shared/skills;
          neovim = import ./shared/neovim/home-manager.nix inputs.postal;
          zsh = import ./shared/zsh/home-manager.nix;
          user-defaults = import ./shared/user/home-manager.nix;
        };
        darwinModules.github-actions-runner = import ./shared/runners/darwin-github-runner.nix;
        nixosModules.github-actions-runner = import ./shared/runners/nixos-github-runner.nix;
        devShells = lib.genAttrs systems (system:
          let pkgs = nixpkgs.legacyPackages.${system}; in {
            public = pkgs.mkShell {
              packages = with pkgs; [
                (python3.withPackages (p: [ p.rich p.tomlkit ]))
                ruby git actionlint gitleaks shellcheck
              ];
            };
          });
        packages = lib.genAttrs systems (
          system:
          let
            pkgs = import nixpkgs { inherit system; overlays = [ inputs.codex-cli-nix.overlays.default ]; };
          in
          {
            codex = pkgs.codex;
            postal = pkgs.callPackage ./shared/neovim/postal.nix { src = inputs.postal; };
            github-actions-runner = pkgs.callPackage ./shared/runners/github-actions-runner.nix { };
            codex-config = pkgs.callPackage ./shared/codex { };
            rename-picture = pkgs.callPackage ./shared/rename-picture/rename-picture.nix { };
          }
        );
        checks = lib.genAttrs systems (
          system:
          let
            pkgs = import nixpkgs { inherit system; overlays = [ inputs.codex-cli-nix.overlays.default ]; };
          in
          {
            shared-composition = import ./lib/tests.nix { inherit lib pkgs; };
            shared-family-packages = import ./shared/packages/tests.nix { inherit pkgs; self = inputs.self; };
            shared-codex = pkgs.callPackage ./shared/codex/tests { inherit (inputs) home-manager; };
            shared-user-defaults = pkgs.callPackage ./shared/user/tests.nix { inherit (inputs) home-manager; };
            shared-runners = pkgs.callPackage ./shared/runners/tests.nix { };
            shared-skills = pkgs.callPackage ./shared/skills/tests { inherit (inputs) home-manager; };
            shared-neovim = pkgs.callPackage ./shared/neovim/tests { postalSrc = inputs.postal; };
            shared-zsh = import ./shared/zsh/tests.nix { inherit pkgs; self = inputs.self; };
            shared-base-packages = import ./shared/base-packages/tests.nix { inherit pkgs; self = inputs.self; };
          }
        );
      };
      combined = mergeOutputs ([ shared (import ./scripts/commands.nix { inherit nixpkgs systems; }) ] ++ families);
      contracts = builtins.fromJSON (builtins.readFile ./family-contracts.json);
      familyChecks = lib.genAttrs systems (system:
        lib.mapAttrs (_: family: builtins.attrNames (shared.checks.${system} or { })
          ++ builtins.attrNames (family.checks.${system} or { }))
          (lib.filterAttrs (name: _: contracts.${name}.system == system) {
            blacktail = builtins.elemAt families 0;
            electricpeak = builtins.elemAt families 1;
            hyalite = builtins.elemAt families 2;
          }));
    in
    combined // { inherit familyChecks; };
}

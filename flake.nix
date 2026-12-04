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
    sillTap = {
      url = "github:Saffsanity/homebrew-sill";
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
    rex.url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
    rex-snapshot.url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";
    nixpkgs-zerotier.url = "github:NixOS/nixpkgs/nixos-unstable";
    electricpeak-services = {
      url = "github:junr03/electricpeak-services";
      inputs.gallatin = {
        url = "path:./shared/rename-picture";
        flake = false;
      };
      inputs.nixpkgs.follows = "nixpkgs";
    };
    opnix = {
      url = "github:brizzbuzz/opnix/0ea3a9e6a94fdd0c444aa7729b98e568a0588222";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    codex-cli-nix = {
      url = "github:sadjow/codex-cli-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    inputs@{ nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      families = [
        (import ./blacktail inputs)
        (import ./electricpeak (inputs // { rex = inputs.rex-snapshot; }))
        (import ./hyalite inputs)
      ];
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];
      shared = {
        darwinModules.github-actions-runner = import ./shared/runners/darwin-github-runner.nix;
        nixosModules.github-actions-runner = import ./shared/runners/nixos-github-runner.nix;
        packages = lib.genAttrs systems (
          system:
          let
            pkgs = nixpkgs.legacyPackages.${system};
          in
          {
            github-actions-runner = pkgs.callPackage ./shared/runners/github-actions-runner.nix { };
            codex-config = pkgs.callPackage ./shared/codex { };
            rename-picture = pkgs.callPackage ./shared/rename-picture/rename-picture.nix { };
          }
        );
        checks = lib.genAttrs systems (
          system:
          let
            pkgs = nixpkgs.legacyPackages.${system};
          in
          {
            shared-skills = pkgs.callPackage ./shared/skills/tests { };
            shared-neovim = pkgs.callPackage ./shared/neovim/tests { };
            shared-base-packages = import ./shared/base-packages/tests.nix { inherit pkgs; self = inputs.self; };
          }
        );
      };
    in
    lib.foldl' lib.recursiveUpdate (lib.recursiveUpdate shared (import ./scripts/commands.nix { inherit nixpkgs systems; })) families;
}

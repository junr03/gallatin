{ self, pkgs }:
let
  lib = pkgs.lib;
  system = pkgs.stdenv.hostPlatform.system;
  official = self.packages.${system}.codex;
  release = builtins.fromJSON (builtins.readFile ./codex-release.json);
  hasPackage = package: packages: builtins.any (candidate: toString candidate == toString package) packages;
  managed = home:
    home.gallatin.codex.enable
    && home.gallatin.skills.enable
    && builtins.hasAttr ".codex/rules/gallatin.rules" home.home.file
    && builtins.any (name: lib.hasPrefix ".agents/skills/" name) (builtins.attrNames home.home.file);
  publicBlacktail = lib.filterAttrs (name: _: lib.hasPrefix "blacktail-example-" name) self.darwinConfigurations;
  blacktailChecks = lib.mapAttrsToList (_: host:
    let
      config = host.config;
      homes = builtins.attrValues config.home-manager.users;
      installed = config.environment.systemPackages;
      predicate = config.nixpkgs.config.allowUnfreePredicate;
    in
    toString host.pkgs.codex == toString official
    && host.pkgs.codex.version == release.version
    && hasPackage official installed
    && homes != [ ] && lib.all managed homes
    && !(config.nixpkgs.config.allowUnfree or false)
    && predicate { name = "rex-1.0"; }
    && !(predicate { name = "gallatin-unknown-unfree-1.0"; })
  ) publicBlacktail;
  electricpeak = self.nixosConfigurations.electricpeak-public.config;
  legacyPolicy = (self.nixosConfigurations.electricpeak-public.extendModules {
    modules = [{ nixpkgs.config = { allowUnfree = true; allowUnfreePredicate = _: false; }; }];
  }).config;
  electricpeakHome = electricpeak.home-manager.users.${(import ../../electricpeak/examples/settings.nix).username};
  hyalite = self.homeConfigurations.hyalite-example.config;
  linuxChecks =
    hasPackage official (electricpeak.environment.systemPackages ++ electricpeakHome.home.packages)
    && hasPackage official hyalite.home.packages
    && managed electricpeakHome
    && managed hyalite
    && electricpeak.electricpeak.unfreePackages == electricpeak.gallatin.unfreePackages
    && !(electricpeak.nixpkgs.config.allowUnfree or false)
    && legacyPolicy.nixpkgs.config.allowUnfreePredicate { pname = "claude-code"; version = "fixture"; }
    && !legacyPolicy.nixpkgs.config.allowUnfree
    && !(electricpeak.nixpkgs.config.allowUnfreePredicate { name = "gallatin-unknown-unfree-1.0"; });
in
assert official.version == release.version;
assert if system == "aarch64-darwin" then blacktailChecks != [ ] && lib.all (x: x) blacktailChecks else linuxChecks;
pkgs.runCommand "shared-family-packages-check" { } "touch $out"

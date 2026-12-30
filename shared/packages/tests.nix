{ self, pkgs }:
let
  lib = pkgs.lib;
  system = pkgs.stdenv.hostPlatform.system;
  official = self.packages.${system}.codex;
  rexSnapshot = self.inputs.rex.packages.${system}.default;
  upstream = self.inputs.codex-cli-nix.packages.${system}.default;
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
    in
    toString host.pkgs.codex == toString official
    && host.pkgs.codex.version == official.version
    && hasPackage official installed
    && homes != [ ] && lib.all managed homes
    && !(config.nixpkgs.config.allowUnfree or false)
    && lib.all (name: builtins.any (cask: cask.name == name) config.homebrew.casks)
      [ "rex-app@snapshot" "search-browser" ]
    && config.system.defaults.CustomUserPreferences."com.superlogical.rex".RexAppUpdateChannel == "snapshot"
    && config.system.defaults.CustomUserPreferences.NSGlobalDomain."com.apple.mouse.scaling" == 2.0
    && lib.all (home: home.programs.rex.package == null) homes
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
    && hasPackage rexSnapshot electricpeakHome.home.packages
    && lib.hasInfix " --tailscale --tailscale-hostname electricpeak-rex"
      (builtins.head electricpeakHome.systemd.user.services.rex.Service.ExecStart)
    && hasPackage rexSnapshot hyalite.home.packages
    && managed electricpeakHome
    && managed hyalite
    && electricpeak.electricpeak.unfreePackages == electricpeak.gallatin.unfreePackages
    && !(electricpeak.nixpkgs.config.allowUnfree or false)
    && legacyPolicy.nixpkgs.config.allowUnfreePredicate { pname = "claude-code"; version = "fixture"; }
    && !legacyPolicy.nixpkgs.config.allowUnfree
    && !(electricpeak.nixpkgs.config.allowUnfreePredicate { name = "gallatin-unknown-unfree-1.0"; });
in
assert toString official == toString upstream;
assert official.version == upstream.version;
assert if system == "aarch64-darwin" then blacktailChecks != [ ] && lib.all (x: x) blacktailChecks else linuxChecks;
pkgs.runCommand "shared-family-packages-check" { } "touch $out"

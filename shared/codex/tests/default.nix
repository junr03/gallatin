{ home-manager, pkgs }:
let
  home = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ../home-manager.nix
      {
        home.username = "codex-test";
        home.homeDirectory = "/home/codex-test";
        home.stateVersion = "23.11";
        gallatin.codex.enable = true;
        gallatin.codex.settings = { features.multi_agent = false; };
      }
    ];
  };
  files = home.config.home.file;
  fixture = pkgs.writeText "old-codex-config.toml" ''
    model = "old"
    [projects.local]
    trust_level = "trusted"
  '';
in
assert files ? ".codex/rules/gallatin.rules";
assert !(files ? ".codex/rules/default.rules");
assert !(files ? ".codex/config.toml");
assert builtins.elem pkgs.cf home.config.home.packages;
assert home.config.home.activation.mergeCodexConfig.after == [ "writeBoundary" ];
assert home.config.home.activation.mergeCodexConfig.before == [ "linkGeneration" ];
assert home.config.gallatin.codex.settings.features.multi_agent == false;
pkgs.runCommand "shared-codex-check" {
  nativeBuildInputs = [ (pkgs.python3.withPackages (ps: [ ps.tomlkit ])) ];
  CODEX_MERGE_SCRIPT = ../merge-config.py;
  CODEX_SHARED_CONFIG = ../config.shared.toml;
  CODEX_STORE_FIXTURE = fixture;
} ''
  python ${./test_merge_config.py}
  touch "$out"
''

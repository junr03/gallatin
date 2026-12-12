{ home-manager, pkgs }:
let
  makeHome = notion: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ../home-manager.nix
      {
        home.username = "codex-test";
        home.homeDirectory = "/home/codex-test";
        home.stateVersion = "23.11";
        gallatin.codex.enable = true;
        gallatin.codex.mcp.notion = notion;
        gallatin.codex.settings = { features.multi_agent = false; };
      }
    ];
  };
  home = makeHome { };
  notion = {
    enable = true;
    url = "https://example.invalid/mcp?client=codex&test=1";
    tokenFile = "/run/secrets/test bearer";
  };
  client = (makeHome notion).config.gallatin.codex.settings.mcp_servers.notion;
  proxy = pkgs.writeShellScript "check-notion-proxy" ''
    set -eu
    test "$API_ACCESS_TOKEN" = "fixture"
    test "$#" = 5
    test "$*" = '--log-level WARNING --transport streamablehttp ${notion.url}'
  '';
  files = home.config.home.file;
  fixture = pkgs.writeText "old-codex-config.toml" ''
    model = "old"
    [projects.local]
    trust_level = "trusted"
  '';
in
assert !(home.config.gallatin.codex.settings ? mcp_servers.notion);
assert client.enabled && !(client ? env);
assert builtins.elem "API-retrieve-page-markdown" client.enabled_tools;
assert builtins.elem "API-update-page-markdown" client.enabled_tools;
assert !(builtins.elem "API-delete-a-block" client.enabled_tools);
assert files ? ".codex/rules/gallatin.rules";
assert !(files ? ".codex/rules/default.rules");
assert !(files ? ".codex/config.toml");
assert home.config.home.activation.mergeCodexConfig.after == [ "writeBoundary" ];
assert home.config.home.activation.mergeCodexConfig.before == [ "linkGeneration" ];
assert home.config.gallatin.codex.settings.features.multi_agent == false;
pkgs.runCommand "shared-codex-check" {
  nativeBuildInputs = [ (pkgs.python3.withPackages (ps: [ ps.tomlkit ])) ];
  CODEX_MERGE_SCRIPT = ../merge-config.py;
  CODEX_STORE_FIXTURE = fixture;
} ''
  python ${./test_merge_config.py}
  substitute ${client.command} launcher \
    --replace-fail '${notion.tokenFile}' "$PWD/test bearer" \
    --replace-fail '${pkgs.mcp-proxy}/bin/mcp-proxy' '${proxy}'
  chmod +x launcher
  if ./launcher 2>/dev/null; then exit 1; fi
  : > "test bearer"
  if ./launcher 2>/dev/null; then exit 1; fi
  echo fixture > "test bearer"
  ./launcher
  touch "$out"
''

{ configuration, pkgs }:
let
  base = configuration.config;
  host = (configuration.extendModules { modules = [ ./. ]; }).config;
  unit = host.systemd.services.docker-notion-mcp;
  secrets = host.services.onepassword-secrets;
  codex = host.home-manager.users.example.gallatin.codex;
  client = codex.settings.mcp_servers.notion;
in
assert !(base.services.onepassword-secrets.secrets ? notionMcpBearer);
assert !(base.services.onepassword-secrets.secrets ? notionMcpIntegration);
assert !(base.home-manager.users.example.gallatin.codex.settings ? mcp_servers.notion);
assert builtins.elem "opnix-secrets.service" unit.after;
assert builtins.elem "opnix-secrets.service" unit.requires;
assert builtins.elem "docker-notion-mcp" secrets.systemdIntegration.services;
assert secrets.secrets.notionMcpIntegration.mode == "0400";
assert secrets.secrets.notionMcpBearer.mode == "0440";
assert builtins.elem "--read-only" host.virtualisation.oci-containers.containers.notion-mcp.extraOptions;
assert codex.mcp.notion.url == "http://127.0.0.1:3031/mcp";
assert codex.mcp.notion.tokenFile == secrets.secretPaths.notionMcpBearer;
assert client.enabled && builtins.elem "API-post-page" client.enabled_tools;
pkgs.runCommand "electricpeak-mcp-compose" {
  nativeBuildInputs = [ pkgs.compose2nix ];
} ''
  bash ${../.}/mcp/test.sh --offline
  touch "$out"
''

{ config, electricpeakSettings, lib, pkgs, ... }:
let
  inherit (electricpeakSettings) username;
  secrets = config.services.onepassword-secrets.secretPaths;
  # Keep the bearer scoped to this client, including when Codex runs via SSH.
  client = pkgs.writeShellScript "notion-mcp-client" ''
    set -eu
    API_ACCESS_TOKEN=$(<${lib.escapeShellArg secrets.notionMcpBearer})
    : "''${API_ACCESS_TOKEN:?Missing MCP bearer}"
    export API_ACCESS_TOKEN
    exec ${pkgs.mcp-proxy}/bin/mcp-proxy --log-level WARNING --transport streamablehttp http://127.0.0.1:3031/mcp
  '';
in
{
  home-manager.users.${username}.gallatin.codex.settings.mcp_servers.notion = {
    enabled = true;
    command = toString client;
    enabled_tools = [
      "API-post-search"
      "API-retrieve-a-page"
      "API-retrieve-page-markdown"
      "API-retrieve-a-page-property"
      "API-get-block-children"
      "API-retrieve-a-block"
      "API-retrieve-a-database"
      "API-retrieve-a-data-source"
      "API-query-data-source"
      "API-post-page"
      "API-patch-page"
      "API-update-page-markdown"
      "API-patch-block-children"
      "API-update-a-block"
    ];
  };
}

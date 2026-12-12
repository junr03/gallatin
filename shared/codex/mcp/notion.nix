{ config, lib, pkgs, ... }:
let
  cfg = config.gallatin.codex.mcp.notion;
  # Keep the bearer scoped to this client, including when Codex runs via SSH.
  client = pkgs.writeShellScript "notion-mcp-client" ''
    set -eu
    API_ACCESS_TOKEN=$(<${lib.escapeShellArg cfg.tokenFile})
    : "''${API_ACCESS_TOKEN:?Missing MCP bearer}"
    export API_ACCESS_TOKEN
    exec ${pkgs.mcp-proxy}/bin/mcp-proxy --log-level WARNING --transport streamablehttp ${lib.escapeShellArg cfg.url}
  '';
in
{
  options.gallatin.codex.mcp.notion = {
    enable = lib.mkEnableOption "the Notion MCP client for Codex";
    url = lib.mkOption {
      type = lib.types.strMatching "https?://[^[:space:]]+";
      description = "Streamable HTTP endpoint for the self-hosted Notion MCP server.";
    };
    tokenFile = lib.mkOption {
      type = lib.types.strMatching "/.+";
      description = "Absolute runtime path to the MCP bearer token readable by this user.";
    };
  };

  config = lib.mkIf (config.gallatin.codex.enable && cfg.enable) {
    gallatin.codex.settings.mcp_servers.notion = {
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
  };
}

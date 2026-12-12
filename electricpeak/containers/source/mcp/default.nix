{ config, electricpeakSettings, lib, pkgs, ... }:
let
  inherit (electricpeakSettings) username secretReferences;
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
  imports = [ ./docker-compose.nix ];

  assertions = [{
    assertion = let
      server = config.virtualisation.oci-containers.containers.notion-mcp;
    in server.ports == [ "127.0.0.1:3031:3000/tcp" ]
      && builtins.elem "${secrets.notionMcpIntegration}:/run/secrets/integration:ro" server.volumes
      && builtins.elem "${secrets.notionMcpBearer}:/run/secrets/bearer:ro" server.volumes;
    message = "The MCP container must match the loopback client and mount both OpNix credentials read-only.";
  }];

  services.onepassword-secrets = {
    secrets.notionMcpIntegration = {
      reference = secretReferences."notion-mcp-integration";
      owner = "root";
      group = "root";
      mode = "0400";
      services = [ "docker-notion-mcp" ];
    };
    secrets.notionMcpBearer = {
      reference = secretReferences."notion-mcp-bearer";
      owner = username;
      # The container has no capabilities and reads the mounted file as group 0.
      group = "root";
      mode = "0440";
      services = [ "docker-notion-mcp" ];
    };
    systemdIntegration.services = lib.mkAfter [ "docker-notion-mcp" ];
  };

  systemd.services.docker-notion-mcp = {
    after = [ "opnix-secrets.service" ];
    requires = [ "opnix-secrets.service" ];
  };
  # compose2nix 0.3.5 omits read_only.
  virtualisation.oci-containers.containers.notion-mcp.extraOptions = [ "--read-only" ];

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

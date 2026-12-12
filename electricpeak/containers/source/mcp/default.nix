{ config, electricpeakSettings, ... }:
let
  secrets = config.services.onepassword-secrets.secretPaths;
in
{
  imports = [ ./docker-compose.nix ];

  home-manager.users.${electricpeakSettings.username}.gallatin.codex.mcp.notion = {
    enable = true;
    url = "http://127.0.0.1:3031/mcp";
    tokenFile = secrets.notionMcpBearer;
  };

  assertions = [{
    assertion = let
      server = config.virtualisation.oci-containers.containers.notion-mcp;
    in server.ports == [ "127.0.0.1:3031:3000/tcp" ]
      && builtins.elem "${secrets.notionMcpIntegration}:/run/secrets/integration:ro" server.volumes
      && builtins.elem "${secrets.notionMcpBearer}:/run/secrets/bearer:ro" server.volumes;
    message = "The MCP container must match the loopback client and mount both OpNix credentials read-only.";
  }];

  # compose2nix 0.3.5 omits read_only.
  virtualisation.oci-containers.containers.notion-mcp.extraOptions = [ "--read-only" ];
}

{ config, lib, pkgs, electricpeakSettings, ... }:
let
  cfg = config.services.crosspointTunnel;
  secret = config.services.onepassword-secrets.secretPaths.crosspointTunnel;
  listener = builtins.replaceStrings
    [ "@hostname@" "@guard@" ]
    [ cfg.hostname (builtins.toJSON (builtins.readFile ./opds.lua)) ]
    (builtins.readFile ./listener.yaml);
  cloudflared = lib.getExe pkgs.cloudflared;
in
{
  options.services.crosspointTunnel = {
    enable = lib.mkEnableOption "the Cloudflare Access tunnel for CrossPoint readers";
    hostname = lib.mkOption {
      type = lib.types.strMatching "[a-z0-9-]+(\\.[a-z0-9-]+)+";
      default = "reader.example.invalid";
      description = "Exact public DNS name of the reader service.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.onepassword-secrets.secrets.crosspointTunnel = {
      reference = electricpeakSettings.secretReferences."crosspoint-tunnel.json";
      kind = "file";
      owner = "root";
      group = "root";
      mode = "0400";
      services = [ "crosspoint-tunnel" ];
    };

    # Envoy runs as root in Docker. Only the connector group can traverse
    # the socket directory. Keep the connector credentials outside this mount.
    users.groups.crosspoint-reader = { };
    systemd.tmpfiles.rules = [ "d /run/crosspoint-reader 0710 root crosspoint-reader -" ];
    virtualisation.oci-containers.containers.envoy = {
      extraOptions = [ "--mount=type=bind,src=/run/crosspoint-reader,dst=/run/crosspoint-reader" ];
      # Envoy merges this extra listener into the host's existing bootstrap.
      cmd = [ "-c" "/etc/envoy/envoy.yaml" "--config-yaml" listener ];
    };

    systemd.services.crosspoint-tunnel = {
      description = "Cloudflare Access tunnel for CrossPoint readers";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" "docker-envoy.service" ];
      wants = [ "network-online.target" "docker-envoy.service" ];
      preStart = ''
        ${lib.getExe pkgs.jq} -e --arg host ${lib.escapeShellArg cfg.hostname} \
          --arg credentials "$CREDENTIALS_DIRECTORY/tunnel.json" -f ${./config.jq} \
          "$CREDENTIALS_DIRECTORY/tunnel.json" > "$RUNTIME_DIRECTORY/config.yml"
        ${cloudflared} tunnel --config "$RUNTIME_DIRECTORY/config.yml" ingress validate
      '';
      serviceConfig = {
        DynamicUser = true;
        SupplementaryGroups = [ "crosspoint-reader" ];
        LoadCredential = [ "tunnel.json:${secret}" ];
        RuntimeDirectory = "crosspoint-tunnel";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        ExecStart = "${cloudflared} tunnel --config /run/crosspoint-tunnel/config.yml --no-autoupdate run";
        Restart = "on-failure";
        RestartSec = "30s";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        RestrictAddressFamilies = [ "AF_UNIX" "AF_INET" "AF_INET6" ];
      };
    };
  };
}

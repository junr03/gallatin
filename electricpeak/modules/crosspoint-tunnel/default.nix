{ config, lib, pkgs, electricpeakSettings, ... }:
let
  cfg = config.services.crosspointTunnel;
  secret = config.services.onepassword-secrets.secretPaths.crosspointTunnel;
  listener = builtins.replaceStrings
    [ "@hostname@" "@guard@" ]
    [ cfg.hostname (builtins.toJSON (builtins.readFile ./opds.lua)) ]
    (builtins.readFile ./listener.yaml);
  connector = config.virtualisation.oci-containers.containers.cloudflared;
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

  config = lib.mkMerge [
    {
      systemd.services.docker-cloudflared.enable = cfg.enable;
      systemd.services.docker-network-crosspoint-tunnel.enable = cfg.enable;
    }
    (lib.mkIf cfg.enable {
      services.onepassword-secrets.secrets.crosspointTunnel = {
        reference = electricpeakSettings.secretReferences."crosspoint-tunnel.json";
        kind = "file";
        owner = "root";
        group = "root";
        mode = "0400";
        services = [ "docker-cloudflared" ];
      };

      # Only root can traverse the parent on the host. The two containers
      # see just the socket directory, read-only on the connector side.
      systemd.tmpfiles.rules = [
        "d /run/crosspoint-reader 0700 root root -"
        "d /run/crosspoint-reader/socket 0711 root root -"
      ];
      virtualisation.oci-containers.containers = {
        envoy = {
          extraOptions = [ "--mount=type=bind,src=/run/crosspoint-reader/socket,dst=/run/crosspoint-reader" ];
          # Envoy merges this extra listener into the host's existing bootstrap.
          cmd = [ "-c" "/etc/envoy/envoy.yaml" "--config-yaml" listener ];
        };
        # compose2nix 0.3.5 omits read_only.
        cloudflared.extraOptions = [ "--read-only" ];
      };

      # Keep the OpNix source root-only. Stage only the two files Docker
      # bind-mounts for the image user, and refresh both on each restart.
      systemd.services.docker-cloudflared = {
        serviceConfig = {
          RuntimeDirectory = "crosspoint-tunnel";
          RuntimeDirectoryMode = "0700";
        };
        preStart = ''
          umask 077
          install -m 0400 ${lib.escapeShellArg secret} "$RUNTIME_DIRECTORY/tunnel.json"
          ${lib.getExe pkgs.jq} -e --arg host ${lib.escapeShellArg cfg.hostname} \
            --arg credentials /etc/cloudflared/tunnel.json -f ${./config.jq} \
            "$RUNTIME_DIRECTORY/tunnel.json" > "$RUNTIME_DIRECTORY/config.yml"
          chown ${lib.escapeShellArg connector.user} "$RUNTIME_DIRECTORY/"{tunnel.json,config.yml}
        '';
      };
    })
  ];
}

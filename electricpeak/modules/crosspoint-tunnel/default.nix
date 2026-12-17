{ config, lib, electricpeakSettings, ... }:
let
  cfg = config.services.crosspointTunnel;
  token = config.services.onepassword-secrets.secretPaths.crosspointTunnel;
  uid = lib.head (lib.splitString ":" config.virtualisation.oci-containers.containers.cloudflared.user);
in
{
  options.services.crosspointTunnel.enable = lib.mkEnableOption "the CrossPoint Cloudflare Tunnel";

  config = {
    services.onepassword-secrets.secrets.crosspointTunnel = lib.mkIf cfg.enable {
      reference = electricpeakSettings.secretReferences."crosspoint-tunnel-token";
      owner = "root";
      group = "root";
      mode = "0400";
      services = [ "docker-cloudflared" ];
    };

    # compose2nix 0.3.5 omits read_only.
    virtualisation.oci-containers.containers.cloudflared.extraOptions = [ "--read-only" ];
    systemd.services.docker-cloudflared = {
      enable = cfg.enable;
      serviceConfig.RuntimeDirectory = "crosspoint-tunnel";
      serviceConfig.RuntimeDirectoryMode = "0700";
      # Leave the original OpNix secret root-only. Docker mounts only this file.
      preStart = lib.mkIf cfg.enable ''
        install -m 0400 -o ${lib.escapeShellArg uid} ${lib.escapeShellArg token} "$RUNTIME_DIRECTORY/token"
      '';
    };
  };
}

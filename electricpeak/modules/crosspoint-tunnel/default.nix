{ config, lib, pkgs, electricpeakSettings, electricpeakOpnix, ... }:
let
  cfg = config.services.crosspointTunnel;
  uid = lib.head (lib.splitString ":" config.virtualisation.oci-containers.containers.cloudflared.user);
  tokenConfig = pkgs.writeText "crosspoint-tunnel.json" (builtins.toJSON {
    secrets = [{
      reference = electricpeakSettings.secretReferences."crosspoint-tunnel-token";
      path = "token";
      mode = "0400";
    }];
  });
in
{
  options.services.crosspointTunnel.enable = lib.mkEnableOption "the CrossPoint Cloudflare Tunnel";

  config = {
    # compose2nix 0.3.5 omits read_only.
    virtualisation.oci-containers.containers.cloudflared.extraOptions = [ "--read-only" ];
    systemd.services.docker-cloudflared = {
      enable = cfg.enable;
      after = [ "opnix-secrets.service" ];
      requires = [ "opnix-secrets.service" ];
      serviceConfig.RuntimeDirectory = "crosspoint-tunnel";
      serviceConfig.RuntimeDirectoryMode = "0700";
      # Use the existing service account, but keep this lookup out of Envoy's
      # required batch. A failed lookup or empty field skips only the connector.
      serviceConfig.ExecCondition = lib.mkIf cfg.enable [
        "${electricpeakOpnix}/bin/opnix secret -token-file ${config.services.onepassword-secrets.tokenFile} -config ${tokenConfig} -output %t/crosspoint-tunnel"
        "${pkgs.coreutils}/bin/test -s %t/crosspoint-tunnel/token"
      ];
      preStart = lib.mkIf cfg.enable ''
        chown ${lib.escapeShellArg uid} "$RUNTIME_DIRECTORY/token"
      '';
    };
  };
}

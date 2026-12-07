{ config, lib, ... }:
{
  options.gallatin.ssh.enable = lib.mkEnableOption "shared SSH defaults";
  config = lib.mkIf config.gallatin.ssh.enable {
    programs.ssh.enable = lib.mkDefault true;
    programs.ssh.enableDefaultConfig = lib.mkDefault false;
    programs.ssh.settings."*" = {
      ForwardAgent = lib.mkDefault false;
      AddKeysToAgent = lib.mkDefault "no";
      Compression = lib.mkDefault false;
      ServerAliveInterval = lib.mkDefault 0;
      ServerAliveCountMax = lib.mkDefault 3;
      UserKnownHostsFile = lib.mkDefault "~/.ssh/known_hosts";
    };
  };
}

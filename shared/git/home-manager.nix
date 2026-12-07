{ config, lib, ... }:
{
  options.gallatin.git.enable = lib.mkEnableOption "shared Git defaults";
  config = lib.mkIf config.gallatin.git.enable {
    programs.git.enable = lib.mkDefault true;
    programs.git.settings.init.defaultBranch = lib.mkDefault "main";
    programs.git.settings.pull.rebase = lib.mkDefault true;
  };
}

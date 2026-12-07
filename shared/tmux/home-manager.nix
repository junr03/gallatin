{ config, lib, ... }:
{
  options.gallatin.tmux.enable = lib.mkEnableOption "shared tmux defaults";
  config = lib.mkIf config.gallatin.tmux.enable {
    programs.tmux.enable = lib.mkDefault true;
    programs.tmux.mouse = lib.mkDefault true;
  };
}

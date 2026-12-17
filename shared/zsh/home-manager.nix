{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.gallatin.zsh.enable = lib.mkEnableOption "shared zsh configuration";
  config = lib.mkIf config.gallatin.zsh.enable {
    programs.atuin = {
      enable = true;
      enableBashIntegration = false;
      enableZshIntegration = true;
    };

    programs.zsh = {
      enable = true;
      shellAliases = {
        ls = lib.mkDefault "eza --group-directories-first --icons=auto";
        ll = lib.mkDefault "eza -lh --git --icons=auto";
        la = lib.mkDefault "eza -lah --git --icons=auto";
        lt = lib.mkDefault "eza --tree --level=2 --icons=auto";
      };
      plugins = [
        {
          name = "powerlevel10k";
          src = pkgs.zsh-powerlevel10k;
          file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
        }
        {
          name = "powerlevel10k-config";
          src = lib.cleanSource ./config;
          file = "p10k.zsh";
        }
      ];
    };
  };
}

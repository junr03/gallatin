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
      shellAliases = lib.mapAttrs (_: lib.mkDefault) (import ./listing-aliases.nix);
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

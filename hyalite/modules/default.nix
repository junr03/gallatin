{
  lib,
  pkgs,
  ...
}:
{
  imports = [
    (lib.mkAliasOptionModule [ "hyalite" "codex" "settings" ] [ "gallatin" "codex" "settings" ])
    ../../shared/codex/home-manager.nix
    ../../shared/gh/home-manager.nix
    ./shell.nix
    ./pkgs.nix
    ./user-services.nix
    ../../shared/neovim/home-manager.nix
    ../../shared/skills
    ../../shared/zsh/home-manager.nix
  ];
  config = {
    gallatin.codex.enable = true;
    gallatin.skills.enable = true;
    gallatin.neovim.enable = true;
    gallatin.zsh.enable = true;
    targets.genericLinux.enable = true;
    programs.home-manager.enable = true;
    home.packages = [ (pkgs.callPackage ../../shared/rename-picture/rename-picture.nix { }) ];
  };
}

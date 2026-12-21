{
  config,
  lib,
  ...
}:
let
  listings = import ../../shared/zsh/listing-aliases.nix;
  environment = ''
    # Old installers leave binaries in ~/.local/bin. The Nix profile owns
    # managed commands; preserve that directory only as a fallback.
    export PATH="${config.home.profileDirectory}/bin:$HOME/.local/bin:$HOME/bin:$PATH"
  '';
in
{
  imports = [
    ../../shared/git/home-manager.nix
    ../../shared/ssh/home-manager.nix
  ];
  gallatin.git.enable = true;
  gallatin.ssh.enable = true;
  programs.bash = {
    enable = true;
    shellAliases = {
      ll = "ls -alF";
      la = "ls -A";
      l = "ls -CF";
    };
    initExtra = lib.mkDefault environment;
    profileExtra = lib.mkDefault environment;
  };
  programs.zsh = {
    enable = true;
    shellAliases = {
      # The Ubuntu overlay also assigns Bash's ls flags to these Zsh aliases.
      # Keep those flags away from eza until the overlay drops its definitions.
      l = lib.mkForce "command ls -CF";
      ll = lib.mkForce listings.ll;
      la = lib.mkForce listings.la;
    };
    initContent = lib.mkDefault (lib.mkOrder 1500 environment);
    profileExtra = lib.mkDefault environment;
  };
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  programs.mise.enable = true;
  programs.gh = {
    gitCredentialHelper.enable = true;
  };
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."github.com" = {
      HostName = lib.mkDefault "github.com";
      User = lib.mkDefault "git";
      IdentityFile = lib.mkDefault [ "${config.home.homeDirectory}/.ssh/github" ];
      IdentitiesOnly = lib.mkDefault true;
    };
  };
}

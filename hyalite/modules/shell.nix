{
  config,
  lib,
  ...
}:
let
  aliases = {
    agents = "tmux new-session -A -s agents";
  };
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
    ../../shared/tmux/home-manager.nix
  ];
  gallatin.git.enable = true;
  gallatin.ssh.enable = true;
  gallatin.tmux.enable = true;
  programs.bash = {
    enable = true;
    shellAliases = aliases // {
      ll = "ls -alF";
      la = "ls -A";
      l = "ls -CF";
    };
    initExtra = lib.mkDefault environment;
    profileExtra = lib.mkDefault environment;
  };
  programs.zsh = {
    enable = true;
    shellAliases = aliases // {
      # The Ubuntu overlay still sets l to ls -CF, but Zsh aliases ls to eza.
      l = lib.mkForce "command ls -CF";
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
  home.file.".tmux.conf".text = lib.mkDefault "source-file ~/.config/tmux/tmux.conf\n";
  programs.tmux = {
    enable = true;
    mouse = true;
    historyLimit = 100000;
    baseIndex = 1;
    extraConfig = lib.mkDefault ''
      setw -g pane-base-index 1
      set -g status-interval 5
      set -g status-left '#S '
      set -g status-right '%Y-%m-%d %H:%M '
      bind r source-file ~/.tmux.conf \; display-message "tmux config reloaded"
    '';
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

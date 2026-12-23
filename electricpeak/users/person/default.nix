{
  config,
  pkgs,
  lib,
  electricpeakSettings,
  ...
}:
let
  user = electricpeakSettings.username;
  userFiles = import ./files.nix { inherit config pkgs; };
in
{

  imports = [
    ./aios.nix
    ../../../shared/gh/home-manager.nix
    ../../../shared/ssh/home-manager.nix
  ];
  gallatin.ssh.enable = true;

  # Home Manager needs a bit of information about you and the
  # paths it should manage.
  home.username = "${user}";
  home.homeDirectory = "/home/${user}";

  # This value determines the Home Manager release that your
  # configuration is compatible with. This helps avoid breakage
  # when a new Home Manager release introduces backwards
  # incompatible changes.
  #
  # You can update Home Manager without changing this value. See
  # the Home Manager release notes for a list of state version
  # changes in each release.
  home.stateVersion = "25.05";

  home.file = userFiles;

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;

  programs = {
    git = {
      enable = true;
      settings.user = {
        name = electricpeakSettings.identity.name;
        email = electricpeakSettings.identity.email;
      };
    };

    ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings = {
        "*" = {
          HashKnownHosts = false;
          ControlMaster = "no";
          ControlPath = "~/.ssh/master-%r@%n:%p";
          ControlPersist = "no";
        };
        "github.com" = {
          User = "git";
          HostName = "github.com";
          IdentityFile = "~/.ssh/github";
        };
      };
    };
  };

  services.rex = {
    enable = true;
    tailscale = {
      enable = true;
      # Rex keys the saved Tailscale identity by hostname.
      hostname = "electricpeak-rex";
    };
  };
  services.ssh-agent.enable = true;
}

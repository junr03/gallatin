{ home-manager, pkgs }:
let
  evaluate = extra: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ../git/home-manager.nix
      ../ssh/home-manager.nix
      ../tmux/home-manager.nix
      {
        home.username = "example";
        home.homeDirectory = "/home/example";
        home.stateVersion = "25.05";
        gallatin.git.enable = true;
        gallatin.ssh.enable = true;
        gallatin.tmux.enable = true;
      }
      extra
    ];
  };
  defaults = (evaluate { }).config.programs;
  overrides = (evaluate {
    programs.git.settings.init.defaultBranch = "trunk";
    programs.git.settings.pull.rebase = false;
    programs.ssh.enableDefaultConfig = true;
    programs.ssh.settings."*" = {
      ForwardAgent = true;
      AddKeysToAgent = "yes";
      UserKnownHostsFile = "~/.ssh/custom_hosts";
    };
    programs.tmux.mouse = false;
  }).config.programs;
in
assert defaults.git.enable && defaults.git.settings.init.defaultBranch == "main" && defaults.git.settings.pull.rebase;
assert defaults.ssh.enable && !defaults.ssh.enableDefaultConfig;
assert defaults.ssh.settings."*".data.ForwardAgent == false;
assert defaults.ssh.settings."*".data.AddKeysToAgent == "no";
assert defaults.ssh.settings."*".data.Compression == false;
assert defaults.ssh.settings."*".data.ServerAliveInterval == 0;
assert defaults.ssh.settings."*".data.ServerAliveCountMax == 3;
assert defaults.ssh.settings."*".data.UserKnownHostsFile == "~/.ssh/known_hosts";
assert defaults.tmux.enable && defaults.tmux.mouse;
assert overrides.git.settings.init.defaultBranch == "trunk" && !overrides.git.settings.pull.rebase;
assert overrides.ssh.enableDefaultConfig && !overrides.tmux.mouse;
assert overrides.ssh.settings."*".data.ForwardAgent == true;
assert overrides.ssh.settings."*".data.AddKeysToAgent == "yes";
assert overrides.ssh.settings."*".data.UserKnownHostsFile == "~/.ssh/custom_hosts";
assert overrides.ssh.settings."*".data.Compression == false;
pkgs.runCommand "gallatin-user-defaults-test" { } "touch $out"

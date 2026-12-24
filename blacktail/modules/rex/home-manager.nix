{ config, lib, rexAgents, rexExecutable, ... }:
let
  rexBin = lib.escapeShellArg rexExecutable;
in
{
  programs.rex = {
    enable = true;
    package = null;
    config = builtins.readFile ./init.lua;
  };

  xdg.configFile."rex/agents".source = "${rexAgents}/agents";

  programs.ssh.includes = [ "${config.home.homeDirectory}/.config/rex/ssh_config" ];

  home.activation.reloadRexConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if ${rexBin} --autostart=false server status >/dev/null 2>&1; then
      run ${rexBin} --autostart=false config reload
    else
      echo "Rex server is not running; it will load the updated config on its next start."
    fi
  '';

  programs.zsh.initContent = lib.mkAfter ''
    # Rex sets REX_BIN_DIR for its terminals; Nix shell setup can replace PATH.
    if [[ -n "$REX_BIN_DIR" ]]; then
      export PATH="$REX_BIN_DIR:$PATH"
    fi
  '';

}

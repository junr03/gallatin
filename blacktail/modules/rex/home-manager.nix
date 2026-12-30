{ config, lib, pkgs, rexAgents, rexExecutable, rexHosts, ... }:
let
  rexBin = lib.escapeShellArg rexExecutable;
in
{
  programs.rex = {
    enable = true;
    package = null;
    config = builtins.readFile ./init.lua + lib.concatStrings (lib.mapAttrsToList (label: endpoint: ''
      rex.host({ label = ${builtins.toJSON label}, endpoints = { ${builtins.toJSON endpoint} } })
    '') rexHosts);
  };

  # The GUI server's PATH may omit Homebrew even when terminals can run rex.
  xdg.configFile."rex/agents".source = pkgs.runCommand "blacktail-rex-agents" { } ''
    mkdir "$out"
    cp ${rexAgents}/agents/*.lua "$out/"
    chmod u+w "$out/settings.lua"
    echo ${lib.escapeShellArg "return { rex_executable = ${builtins.toJSON rexExecutable} }"} > "$out/settings.lua"
  '';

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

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

  home.activation.configureRex = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    (
      # Always configure this Mac, even when switching from a remote Rex pane.
      unset REX_SERVER REX_CLIENT
      if [ ! -x ${rexBin} ]; then
        echo "Rex is unavailable. Check the Homebrew cask and rerun switch." >&2
        exit 0
      fi

      if ${rexBin} --autostart=false server status >/dev/null 2>&1; then
        run ${rexBin} --autostart=false config reload ||
          echo "Rex could not reload its configuration." >&2
      else
        run ${rexBin} server start --tailscale --restore >/dev/null || {
          echo "Rex failed to start. Check rex server status." >&2
          exit 0
        }
      fi
      # Start flags have no effect if another client started Rex first.
      run ${rexBin} --autostart=false server tailscale on >/dev/null ||
        echo "Could not enable Rex Tailscale. Check rex server status." >&2
    )
  '';

  programs.zsh.initContent = lib.mkAfter ''
    # Rex sets REX_BIN_DIR for its terminals; Nix shell setup can replace PATH.
    if [[ -n "$REX_BIN_DIR" ]]; then
      export PATH="$REX_BIN_DIR:$PATH"
    fi
  '';

}

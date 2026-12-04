{ config, lib, ... }:
let
  rexBin = lib.getExe config.programs.rex.package;
in
{
  programs.rex = {
    enable = true;
    config = builtins.readFile ./init.lua;
  };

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

{
  config,
  lib,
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
    ../../shared/skills
  ];
  config = {
    gallatin.codex.enable = true;
    gallatin.skills.enable = true;
    gallatin.neovim.enable = true;
    targets.genericLinux.enable = true;
    programs.home-manager.enable = true;

    # gh-dash can create its own config before the first managed switch.
    # Bypass the collision check only for the file we back up before linking.
    xdg.configFile."gh-dash/config.yml".force = true;
    home.activation.backupGhDashConfig = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
      (
        path="$HOME"/${lib.escapeShellArg config.xdg.configFile."gh-dash/config.yml".target}
        if [[ -L "$path" ]]; then
          if [[ $(readlink "$path") != /nix/store/*-home-manager-files/* ]]; then
            echo "Refusing to replace unmanaged symlink at $path" >&2
            exit 1
          fi
        elif [[ -f "$path" ]]; then
          echo "Backing up $path to $path.before-gallatin"
          run mv -T --update=none-fail -- "$path" "$path.before-gallatin"
        elif [[ -e "$path" ]]; then
          echo "Expected a regular file at $path" >&2
          exit 1
        fi
      )
    '';
  };
}

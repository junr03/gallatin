{
  config,
  electricpeakSettings,
  lib,
  pkgs,
  ...
}:
let
  username = electricpeakSettings.username;
  configPath = "gallatin/electricpeak-containers";
  configHome = config.home-manager.users.${username}.xdg.configHome;
  docker = "${config.virtualisation.docker.package}/bin/docker";
  systemctl = "${config.systemd.package}/bin/systemctl";
  journalctl = "${config.systemd.package}/bin/journalctl";
  containers = lib.filterAttrs (
    _: container: config.systemd.services.${container.serviceName}.enable or false
  ) config.virtualisation.oci-containers.containers;
  containerCases = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: container: ''
      ${lib.escapeShellArg name})
        unit=${lib.escapeShellArg "${container.serviceName}.service"}
        image=${lib.escapeShellArg container.image}
        ;;
    '') containers
  );

  control = pkgs.writeShellApplication {
    name = "electricpeak-container-control";
    text = ''
      action=$1
      id=$2
      name=$(${docker} inspect --type container --format '{{.Name}}' "$id")
      case "''${name#/}" in
        ${containerCases}
        *) printf 'No configured OCI unit for %s\n' "$name" >&2; exit 1 ;;
      esac

      case "$action" in
        status) exec ${systemctl} --system status -- "$unit" ;;
        logs) exec sudo ${journalctl} --unit "$unit" --pager-end ;;
        stop|restart) prompt="$action $unit" ;;
        pull)
          if [[ $image == *@* ]]; then
            printf '%s uses a digest pin. Update its Compose source and deploy to change the image.\n' "$unit" >&2
            exit 1
          fi
          prompt="Pull $image and restart $unit if active"
          ;;
        *) printf 'Unknown container action: %s\n' "$action" >&2; exit 1 ;;
      esac

      read -r -p "$prompt? [y/N] " answer
      [[ $answer == [yY] ]] || exit 0

      if [[ $action == pull ]]; then
        ${docker} pull "$image"
        action=try-restart
      fi
      exec sudo ${systemctl} --system "$action" -- "$unit"
    '';
  };

  containerCommand = name: action: {
    inherit name;
    attach = true;
    command = "${lib.getExe control} ${action} {{ .Container.ID }}";
  };

  launcher = pkgs.writeShellApplication {
    name = "electricpeak-containers";
    text = ''
      export CONFIG_DIR=${lib.escapeShellArg "${configHome}/${configPath}"}
      unset DOCKER_CONTEXT
      export DOCKER_HOST=unix:///run/docker.sock
      exec ${lib.getExe pkgs.lazydocker}
    '';
  };
in
{
  home-manager.users.${username} = {
    home.packages = [ launcher ];
    xdg.configFile."${configPath}/config.yml".text = builtins.toJSON {
      commandTemplates.checkDockerComposeConfig = "${pkgs.coreutils}/bin/false";
      bulkCommands.containers = [
        {
          name = "Open systemd units";
          attach = true;
          command = "${pkgs.coreutils}/bin/env ISD_STARTUP_MODE=system ${lib.getExe pkgs.isd}";
        }
      ];
      customCommands.containers = [
        (containerCommand "Unit status" "status")
        (containerCommand "Unit journal" "logs")
        (containerCommand "Stop unit" "stop")
        (containerCommand "Restart unit" "restart")
        (containerCommand "Pull configured image and restart" "pull")
      ];
    };
  };
}

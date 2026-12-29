{ config, lib, pkgs, slackRexExecutable, ... }:
let
  label = "com.kvkenyon.slack-rex.daemon";
  dataDir = "${config.home.homeDirectory}/Library/Application Support/slack-rex";
  plist = pkgs.writeText "${label}.plist" (lib.generators.toPlist { escape = true; } {
    Label = label;
    ProgramArguments = [ slackRexExecutable "daemon" ];
    EnvironmentVariables.PATH = "${builtins.dirOf slackRexExecutable}:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
    RunAtLoad = true;
    KeepAlive = true;
    ProcessType = "Background";
    ThrottleInterval = 3;
    StandardOutPath = "${dataDir}/daemon.log";
    StandardErrorPath = "${dataDir}/daemon.log";
  });
in
{
  # Homebrew Bundle runs before Home Manager. Its symlink can change even
  # when the generated plist and the Home Manager generation are identical.
  home.activation.slackRex = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${pkgs.bash}/bin/bash ${./slack-rex.sh} \
      ${lib.escapeShellArg slackRexExecutable} ${plist} ${label} ${lib.escapeShellArg dataDir} \
      || echo "Slack Rex activation failed. Check the launch agent." >&2
  '';
}

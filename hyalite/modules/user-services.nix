{
  config,
  pkgs,
  hyalitePackages,
  ...
}:
let
  keepalive = pkgs.writeShellApplication {
    name = "devbox-keepalive";
    text = ''
      # Preserve the existing six-minute activity window for the EC2 reaper.
      status=0
      ${pkgs.coreutils}/bin/timeout --signal=TERM 360s \
        ${pkgs.coreutils}/bin/nice -n 19 ${pkgs.coreutils}/bin/sha256sum /dev/zero || status=$?
      if [ "$status" -ne 124 ]; then exit "$status"; fi
    '';
  };
in
{
  home.packages = [ keepalive ];
  xdg.configFile."systemd/user/rex.service.d/extra-listen.conf".text =
    "# Listener configuration is managed in rex.service by Hyalite.\n";
  # Home Manager prints service changes but never restarts a live Rex server.
  # Operators apply the handoff explicitly after reviewing active sessions.
  systemd.user.startServices = "suggest";
  systemd.user.services.rex = {
    Unit = {
      Description = "Rex Personal Server";
      Documentation = [ "https://superlogical.com" ];
    };
    Service = {
      Type = "notify";
      NotifyAccess = "main";
      ExecStart = "${hyalitePackages.rex-personal}/bin/rex server run --log-format text";
      Environment = [
        "GODEBUG="
        "REX_CGROUP_DELEGATED=1"
      ];
      Restart = "on-failure";
      RestartSec = "5s";
      KillMode = "mixed";
      OOMPolicy = "continue";
      OOMScoreAdjust = 0;
      Delegate = true;
      # DelegateSubgroup is unsupported by Ubuntu 22.04's systemd 249.
      # Rex receives delegation as before, without relying on that newer option.
    };
  };
  systemd.user.sockets.rex = {
    Unit.Description = "Rex Personal Server Socket";
    Socket = {
      ListenStream = "%t/rex/server.sock";
      SocketMode = "0600";
      DirectoryMode = "0700";
      RemoveOnStop = true;
    };
    Install.WantedBy = [ "sockets.target" ];
  };
  systemd.user.services.devbox-keepalive = {
    Unit.Description = "Generate a brief activity window for the EC2 devbox reaper";
    Service = {
      Type = "oneshot";
      ExecStart = "${keepalive}/bin/devbox-keepalive";
    };
  };
  systemd.user.timers.devbox-keepalive = {
    Unit.Description = "Keep this devbox from being reaped for inactivity";
    Timer = {
      OnBootSec = "5min";
      OnUnitActiveSec = "12h";
      Persistent = true;
      RandomizedDelaySec = "2min";
      Unit = "devbox-keepalive.service";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}

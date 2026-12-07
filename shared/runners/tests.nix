{ lib, pkgs }:
let
  fakePackage = pkgs.runCommand "runner-fixture" { version = "fixture"; } ''
    mkdir -p "$out"
    cat > "$out/config.sh" <<'SCRIPT'
#!/bin/sh
printf '%s\n' "$ACTIONS_RUNNER_INPUT_TOKEN" > token-seen
printf '%s\n' "$@" > args-seen
touch .runner
SCRIPT
    chmod +x "$out/config.sh"
    touch "$out/run.sh"
  '';
  evaluated = lib.evalModules {
    modules = [
      ./darwin-github-runner.nix
      ({ lib, ... }: {
        options = {
          assertions = lib.mkOption { type = lib.types.listOf lib.types.anything; default = [ ]; };
          users.knownUsers = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
          users.users = lib.mkOption { type = lib.types.attrsOf lib.types.anything; default = { }; };
          launchd.daemons = lib.mkOption { type = lib.types.attrsOf lib.types.anything; default = { }; };
        };
        config.services.gallatin.githubActionsRunners.test = {
          enable = true;
          repository = "https://github.com/example/repository";
          accessTokenFile = "/tmp/token";
          uid = 501;
          package = fakePackage;
          labels = [ "one" "two" ];
        };
      })
    ];
    specialArgs = { inherit pkgs; };
  };
  script = builtins.elemAt evaluated.config.launchd.daemons.gallatin-github-runner-test-bootstrap.serviceConfig.ProgramArguments 1;
in
pkgs.runCommand "gallatin-runner-bootstrap-test" { } ''
  ${pkgs.bash}/bin/bash -n ${script}
  grep -F '/usr/bin/sudo -n -u' ${script}
  grep -F -- '-H /bin/bash -lc' ${script}
  grep -F -- '--labels' ${script}
  if grep -F '/usr/bin/su -s' ${script}; then exit 1; fi
  mkdir -p "$TMPDIR/bin" "$TMPDIR/home"
  printf 'access-token\n' > "$TMPDIR/access-token"
  cat > "$TMPDIR/bin/install" <<'SCRIPT'
#!/bin/sh
shift; shift; shift
exec ${pkgs.coreutils}/bin/install -d "$@"
SCRIPT
  cat > "$TMPDIR/bin/chown" <<'SCRIPT'
#!/bin/sh
exit 0
SCRIPT
  cat > "$TMPDIR/bin/sudo" <<'SCRIPT'
#!/bin/sh
shift; shift; shift; shift
exec "$@"
SCRIPT
  cat > "$TMPDIR/bin/curl" <<'SCRIPT'
#!/bin/sh
printf '{"token":"registration-token"}'
SCRIPT
  chmod +x "$TMPDIR/bin/"*
  sed -e "s@/Users/test@$TMPDIR/home@g" \
      -e "s@/tmp/token@$TMPDIR/access-token@g" \
      -e "s@/usr/bin/sudo@$TMPDIR/bin/sudo@g" \
      -e "s@-H /bin/bash@-H ${pkgs.bash}/bin/bash@g" \
      -e "s@${pkgs.curl}/bin/curl@$TMPDIR/bin/curl@g" ${script} > "$TMPDIR/bootstrap"
  PATH="$TMPDIR/bin:$PATH" ${pkgs.bash}/bin/bash "$TMPDIR/bootstrap"
  test "$(cat "$TMPDIR/home/token-seen")" = registration-token
  grep -Fx 'one,two' "$TMPDIR/home/args-seen"
  test ! -e "$TMPDIR/home/.gallatin-registration-token"
  touch "$out"
''

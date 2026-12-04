{ pkgs, hyalitePackages }:
pkgs.runCommand "hyalite-binary-smoke-tests"
  {
    nativeBuildInputs = [ pkgs.gnugrep ];
  }
  ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    ${hyalitePackages.codex}/bin/codex --version | grep -F '0.174.0'
    ${hyalitePackages.rex-personal}/bin/rex version | grep -F '${hyalitePackages.rex-personal.version}'
    mkdir "$out"
  ''

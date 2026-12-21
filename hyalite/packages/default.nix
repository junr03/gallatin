{ pkgs, rex }:
{
  inherit (pkgs) codex rust-bin;
  rex-personal = rex.packages.x86_64-linux.default;
}

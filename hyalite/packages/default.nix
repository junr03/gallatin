{ pkgs, rex }:
{
  codex = pkgs.codex;
  rex-personal = rex.packages.x86_64-linux.default;
}

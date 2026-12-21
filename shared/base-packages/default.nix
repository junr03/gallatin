{
  pkgs,
  codex ? pkgs.codex,
}:
with pkgs;
[
  cf
  codex
  curl
  diffnav
  eza
  fd
  git
  gnupg
  pkg-config
  ripgrep
  shellcheck
  tuicr
  unzip
  wget
  zip
]

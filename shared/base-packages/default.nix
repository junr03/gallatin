{
  pkgs,
  codex ? pkgs.codex,
}:
with pkgs;
[
  cf
  codex
  curl
  eza
  fd
  git
  gnupg
  pkg-config
  ripgrep
  shellcheck
  unzip
  wget
  zip
]

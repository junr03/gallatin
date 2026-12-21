{
  pkgs,
  codex ? pkgs.codex,
  workstation ? false,
}:
with pkgs;
[
  cf
  codex
  curl
  eza
  fd
  git
  ripgrep
  unzip
]
++ lib.optionals workstation [
  gnupg
  pkg-config
  shellcheck
  wget
  zip
]

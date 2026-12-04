{
  lib,
  pkgs,
  profiles,
}:
let
  select = (import ./profile-packages.nix { inherit lib; }).select;
in
select {
  inherit profiles;
  entries = with pkgs; [
    # General packages for development and system management
    { name = bash-completion; }
    { name = coreutils; }
    { name = killall; }
    { name = fastfetch; }
    { name = openssh; }
    { name = sqlite; }
    { name = wget; }
    { name = zip; }
    { name = codex; }
    { name = pre-commit; }
    { name = nil; }

    # Security tools
    { name = gnupg; }
    { name = libfido2; }

    # Media-related packages
    { name = ffmpeg; }

    # Node.js development tools
    { name = prettier; }
    { name = nodejs; }

    # Text and terminal utilities
    { name = nixfmt; }
    { name = shellcheck; }
    { name = tmuxinator; }

    # Python packages
    { name = python3; }
    { name = virtualenv; }

    # Rust packages
    {
      name = pkgs.rust-bin.stable.latest.default.override {
        extensions = [ "rust-src" ];
      };
    }
    { name = rust-analyzer-unwrapped; }
    { name = pkg-config; }
  ];
}
++ import ../../shared/base-packages { inherit pkgs; }

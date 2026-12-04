{
  pkgs,
  hyalitePackages,
  ...
}:
{
  home.packages =
    (import ../../shared/base-packages { inherit pkgs; })
    ++ (with pkgs; [
      awscli2
      aws-iam-authenticator
      argocd
      uv
      prek
      git-spice
      jq
      htop
      tree
      shellcheck
      rsync
      gnupg
      zip
      zstd
      less
      nettools
      bubblewrap
      wget
      pkg-config
    ])
    ++ (with hyalitePackages; [
      codex
      rex-personal
    ]);
}

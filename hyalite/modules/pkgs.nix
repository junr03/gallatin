{
  pkgs,
  hyalitePackages,
  ...
}:
{
  home.packages =
    (with pkgs; [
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
      unzip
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

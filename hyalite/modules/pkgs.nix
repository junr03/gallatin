{
  pkgs,
  hyalitePackages,
  ...
}:
{
  home.packages =
    (import ../../shared/base-packages {
      inherit pkgs;
      inherit (hyalitePackages) codex;
      workstation = true;
    })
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
      rsync
      zstd
      less
      nettools
      bubblewrap
    ])
    ++ [ hyalitePackages.rex-personal ];
}

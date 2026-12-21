{
  pkgs,
  hyalitePackages,
  ...
}:
{
  home.packages =
    (import ../../shared/base-packages {
      inherit pkgs;
      inherit (hyalitePackages) codex rust-bin;
    })
    ++ (with pkgs; [
      aws-iam-authenticator
      argocd
      htop
      nettools
      bubblewrap
    ])
    ++ [ hyalitePackages.rex-personal ];
}

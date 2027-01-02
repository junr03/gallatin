{
  pkgs,
  codex ? pkgs.codex,
  rust-bin ? pkgs.rust-bin,
}:
let
  bitefoundry = pkgs.callPackage ./bitefoundry.nix { };

  # Keep the gs shorthand alongside Nixpkgs' git-spice command.
  gitSpice = pkgs.symlinkJoin {
    name = pkgs.git-spice.name;
    paths = [ pkgs.git-spice ];
    postBuild = "ln -s git-spice $out/bin/gs";
  };

  # Homebrew's libpq includes client programs missing from standalone pkgs.libpq.
  pg = pkgs.postgresql_19;
  postgresClient = pkgs.runCommand "postgresql-client-${pg.version}" { } ''
    mkdir -p "$out/bin" "$out/lib/pkgconfig"
    ln -s ${pg.pg_config}/bin/pg_config "$out/bin/"
    ln -s ${pg}/bin/{clusterdb,createdb,createuser,dropdb,dropuser,reindexdb,vacuumdb} "$out/bin/"
    ln -s ${pg}/bin/{pg_amcheck,pg_basebackup,pg_dump,pg_dumpall,pg_isready,pg_restore,pgbench,psql} "$out/bin/"
    ln -s ${pg}/bin/{pg_receivewal,pg_recvlogical,pg_verifybackup} "$out/bin/"
    ln -s ${pg.dev}/include "$out/include"
    ln -s ${pg.lib}/lib/libpq* "$out/lib/"
    ln -s ${pg.dev}/lib/pkgconfig/libpq.pc "$out/lib/pkgconfig/"
  '';
in
with pkgs;
[
  awscli2
  bash-completion
  bitefoundry.atlassian
  bitefoundry.notion
  cf
  codex
  coreutils
  curl
  diffnav
  (callPackage ./emeraldian.nix { })
  eza
  fastfetch
  fd
  git
  gitSpice
  gnupg
  go
  jq
  killall
  less
  nil
  nixfmt
  nodejs
  openssh
  pkg-config
  postgresClient
  pre-commit
  prek
  prettier
  python3
  (callPackage ../rename-picture/rename-picture.nix { })
  ripgrep
  rsync
  (rust-bin.stable.latest.default.override { extensions = [ "rust-src" ]; })
  rust-analyzer-unwrapped
  shellcheck
  sqlite
  tree
  # This patch lets tuicr send local drafts to Codex. Once our pinned tuicr
  # includes https://github.com/agavra/tuicr/pull/1116, drop the address patch,
  # set handoff_program to the address-drafts helper and bind ;aa to handoff.
  (tuicr.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      cp ${../gh/extensions/host.rs} src/app/extensions.rs
    '';
    patches = (old.patches or [ ]) ++ [
      ../gh/extensions/tuicr.patch
      (pkgs.replaceVars ../gh/tuicr-address.patch {
        address = pkgs.writeShellScript "address-drafts" (builtins.readFile ../gh/address-drafts.sh);
      })
    ];
  }))
  unzip
  uv
  virtualenv
  watch
  wget
  worktrunk
  yq-go
  zip
  zstd
]

{ self, pkgs }:
let
  lib = pkgs.lib;
  contains = packageSet: packages:
    let
      expected = import ./. { pkgs = packageSet; };
      installed = map toString packages;
    in
    lib.all (package: builtins.elem (toString package) installed) expected;
  darwin = name: self.darwinConfigurations."blacktail-example-${name}";
  nixos = self.nixosConfigurations.electricpeak-public;
  hyalite = self.homeConfigurations.hyalite-example;
  native = if pkgs.stdenv.hostPlatform.isDarwin then (darwin "work").pkgs else nixos.pkgs;
  commands = pkgs.buildEnv {
    name = "gallatin-shared-bin";
    paths = import ./. { pkgs = native; };
    pathsToLink = [ "/bin" ];
  };
  noEditor = hyalite.extendModules {
    modules = [{ gallatin.neovim.enable = lib.mkForce false; }];
  };
in
assert lib.all (name:
  let host = darwin name; in
  contains host.pkgs host.config.environment.systemPackages
) [ "personal" "work" "runner" ];
assert contains nixos.pkgs nixos.config.environment.systemPackages;
assert lib.all (home:
  contains home.pkgs home.config.home.packages
) [ hyalite noEditor ];
pkgs.runCommand "common-base-packages" { } ''
  bin=${commands}/bin
  export PATH="$bin:$PATH"
  for command in aws go killall watch wt rust-analyzer pre-commit prek uv pg_dump; do
    test -x "$bin/$command"
  done
  for command in notion atlassian confluence conf; do
    "$bin/$command" --version
  done
  "$bin/emeraldian" --version | grep -F emeraldian
  "$bin/gs" --version | grep -F git-spice
  "$bin/git-spice" --version | grep -F git-spice
  "$bin/yq" --version | grep -F 'mikefarah/yq'
  "$bin/rename_picture" --help >/dev/null
  test -d "$("$bin/rustc" --print sysroot)/lib/rustlib/src/rust/library"
  "$bin/psql" --version
  test -f "$("$bin/pg_config" --includedir)/libpq-fe.h"
  test -f "$("$bin/pg_config" --libdir)/libpq${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}"
  test ! -e "$bin/postgres"
  touch "$out"
''

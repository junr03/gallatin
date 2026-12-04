{ lib, pkgs }:
let
  selection = import ../profiles.nix { inherit lib; };
  base = { personal.username = "example"; work.username = "work-example"; };
  profiles = selection.profiles base;
in
assert selection.lineage "runner" == [ "runner" "personal" ];
assert selection.lineage "work" == [ "work" ];
assert profiles.runner == base.personal;
assert (selection.profiles (base // { runner.username = "runner-example"; })).runner.username == "runner-example";
pkgs.runCommand "blacktail-profiles" { } "touch $out"

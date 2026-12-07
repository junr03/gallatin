{ lib, pkgs }:
let
  merge = import ./merge-outputs.nix { inherit lib; };
  combined = merge [
    { checks.test.first = 1; packages.test.first = 2; }
    { checks.test.second = 3; }
  ];
  duplicate = builtins.tryEval (builtins.deepSeq (merge [
    { checks.test.example = 1; }
    { checks.test.example = 2; }
  ]) true);
  policy = import ../shared/packages/unfree-predicate.nix { inherit lib; names = [ "allowed" ]; };
  privateFamily = import ./private-family.nix { inherit lib; };
  complete = privateFamily { family = "blacktail"; root = ../blacktail/examples; };
  partial = builtins.tryEval (privateFamily { family = "electricpeak"; root = ../electricpeak/examples; }).available;
  absent = privateFamily { family = "hyalite"; root = ../. + "/.missing-sensitive-fixture"; };
in
assert combined.checks.test == { first = 1; second = 3; };
assert !duplicate.success;
assert policy { pname = "allowed"; version = "1"; };
assert !(policy { pname = "other"; version = "1"; });
assert complete.available;
assert !partial.success;
assert !absent.available;
pkgs.runCommand "gallatin-composition-check" { } "touch $out"

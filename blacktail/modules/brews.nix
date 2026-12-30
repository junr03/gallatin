{
  lib,
  profiles,
}:
let
  select = (import ./profile-packages.nix { inherit lib; }).select;
in
select {
  inherit profiles;
  entries = [
    { name = "kvkenyon/slack-rex/slack-rex"; }
    { name = "macmon"; }
    { name = "xcodegen"; }
  ];
}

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
    { name = "awscli"; }
    { name = "git-spice"; }
    { name = "go"; }
    { name = "kvkenyon/slack-rex/slack-rex"; }
    {
      name = "libpq";
      profiles = [ "work" ];
    }
    { name = "macmon"; }
    { name = "watch"; }
    { name = "worktrunk"; }
    { name = "xcodegen"; }
    { name = "yq"; }
  ];
}

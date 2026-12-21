{
  lib,
  pkgs,
  profiles,
}:
let
  select = (import ./profile-packages.nix { inherit lib; }).select;
in
select {
  inherit profiles;
  entries = with pkgs; [
    { name = libfido2; }
    { name = ffmpeg; }
  ];
}
++ import ../../shared/base-packages { inherit pkgs; }

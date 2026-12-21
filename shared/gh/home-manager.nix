{ pkgs, ... }:
{
  home.packages = [
    pkgs.diffnav
    pkgs.tuicr
  ];

  programs.gh = {
    enable = true;
    extensions = [ pkgs.gh-dash ];
  };
}

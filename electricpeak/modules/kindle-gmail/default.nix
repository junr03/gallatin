{ pkgs, ... }:

let
  gam7 = pkgs.stdenvNoCC.mkDerivation {
    pname = "gam7";
    version = "7.53.04";
    src = pkgs.fetchurl {
      url = "https://github.com/GAM-team/GAM/releases/download/v7.53.04/gam-7.53.04-linux-x86_64-glibc2.35.tar.xz";
      hash = "sha256-ygcj7jldAqw04wBbyxOXRcVoY7qiDLbR5nUyAaJZzCA=";
    };
    sourceRoot = "gam7";
    installPhase = ''
      mkdir -p "$out"
      cp -a . "$out/"
    '';
  };
in
{
  environment.etc."electricpeak/gam7".source = gam7;
  environment.etc."electricpeak/kindle-gmail-send.py" = {
    source = ../../containers/source/media/kindle-gmail-send.py;
    mode = "0555";
  };
}

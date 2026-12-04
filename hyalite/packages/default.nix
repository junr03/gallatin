{ pkgs, rex }:
let
  inherit (pkgs) lib;
  binary =
    {
      pname,
      version,
      src,
      installPhase,
      patch ? false,
    }:
    pkgs.stdenvNoCC.mkDerivation {
      inherit
        pname
        version
        src
        installPhase
        ;
      dontUnpack = true;
      dontBuild = true;
      dontStrip = true;
      nativeBuildInputs = lib.optionals patch [ pkgs.autoPatchelfHook ];
      meta.platforms = [ "x86_64-linux" ];
    };
in
{
  codex = binary {
    pname = "codex-binary";
    version = "0.174.0";
    src = pkgs.fetchurl {
      url = "https://github.com/openai/codex/releases/download/rust-v0.174.0/codex-package-x86_64-unknown-linux-musl.tar.gz";
      sha256 = "04qhlnkmd81vh0g447v2xxr1dayf3q6f13gnnzqlj5aj2j3x0m63";
    };
    installPhase = ''
      mkdir -p "$out"
      tar xzf "$src" -C "$out"
    '';
  };
  rex-personal = rex.packages.x86_64-linux.default;
}

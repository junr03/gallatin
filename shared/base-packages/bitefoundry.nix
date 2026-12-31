{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
}:
let
  targets = {
    aarch64-darwin = "aarch64-apple-darwin";
    x86_64-linux = "x86_64-unknown-linux-gnu";
  };
  inherit (stdenvNoCC.hostPlatform) system isLinux;
  mkTool =
    {
      pname,
      version,
      hashes,
      aliases ? [ ],
    }:
    stdenvNoCC.mkDerivation {
      inherit pname version;
      src = fetchurl {
        url = "https://github.com/BiteFoundry/${pname}/releases/download/v${version}/${pname}-${version}-${targets.${system}}.tar.gz";
        hash = hashes.${system};
      };

      sourceRoot = ".";
      nativeBuildInputs = lib.optional isLinux autoPatchelfHook;
      dontStrip = true;

      installPhase = ''
        runHook preInstall
        install -Dm755 ${pname} "$out/bin/${pname}"
        install -Dm644 LICENSE "$out/share/licenses/${pname}/LICENSE"
        ${lib.concatMapStringsSep "\n" (alias: ''ln -s ${pname} "$out/bin/${alias}"'') aliases}
        runHook postInstall
      '';

      meta = {
        homepage = "https://github.com/BiteFoundry/${pname}";
        license = lib.licenses.mit;
        platforms = builtins.attrNames targets;
        mainProgram = pname;
        sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      };
    };
in
{
  notion = mkTool {
    pname = "notion";
    version = "0.8.3";
    hashes = {
      aarch64-darwin = "sha256-tqIlYPOdHSaAJnY0BEjut6M7LTRnhNaREIn3TnCzxUQ=";
      x86_64-linux = "sha256-itA3PoSqkkCDhhffGwfxdiSadTiKA5r8xWz81p5bm/s=";
    };
  };
  atlassian = mkTool {
    pname = "atlassian";
    version = "0.12.3";
    aliases = [
      "confluence"
      "conf"
    ];
    hashes = {
      aarch64-darwin = "sha256-BKEi1UNZD+2TvjqI7cJO/qxpCr1FxybQ8p4DGCamjec=";
      x86_64-linux = "sha256-XcArqRNNABSxRBsgrW/UAr7tdR8PoJtWX5CGwL9VSMY=";
    };
  };
}

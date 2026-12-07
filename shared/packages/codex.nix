{ stdenvNoCC, fetchurl, lib }:
let
  release = builtins.fromJSON (builtins.readFile ./codex-release.json);
  platform = stdenvNoCC.hostPlatform.system;
  asset = release.assets.${platform} or (throw "Unsupported Codex platform: ${platform}");
in
stdenvNoCC.mkDerivation {
  pname = "codex";
  inherit (release) version;
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${release.version}/${asset.name}";
    sha256 = asset.sha256;
  };
  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  installPhase = ''
    mkdir -p "$out"
    tar xzf "$src" -C "$out"
  '';
  meta = {
    description = "OpenAI Codex CLI official release";
    homepage = "https://github.com/openai/codex";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames release.assets;
    mainProgram = "codex";
  };
}

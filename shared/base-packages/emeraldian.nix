{ lib, stdenv, stdenvNoCC, fetchurl, autoPatchelfHook }:
let
  releases = {
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-8UBFYOnkeLX43N2l+Wp3LofSUlR4ZdM3RkkaHT5nxX0=";
    };
    x86_64-linux = {
      target = "x86_64-unknown-linux-gnu";
      hash = "sha256-VPirOjjd1UEwrBbdF1rpUvG9iJX+8xUWdqc75o1XbaA=";
    };
  };
  release = releases.${stdenv.hostPlatform.system};
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "emeraldian";
  version = "0.10.6";

  src = fetchurl {
    url = "https://github.com/iamrohithrnair/emeraldian/releases/download/v${finalAttrs.version}/emeraldian-${release.target}.tar.gz";
    inherit (release) hash;
  };

  nativeBuildInputs = lib.optional stdenv.hostPlatform.isLinux autoPatchelfHook;
  buildInputs = lib.optional stdenv.hostPlatform.isLinux stdenv.cc.cc.lib;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 emeraldian "$out/bin/emeraldian"
    runHook postInstall
  '';

  meta = {
    description = "Terminal interface for Obsidian vaults";
    homepage = "https://github.com/iamrohithrnair/emeraldian";
    license = lib.licenses.gpl3Plus;
    platforms = builtins.attrNames releases;
    mainProgram = "emeraldian";
  };
})

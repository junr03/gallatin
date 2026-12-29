{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:
let
  target = lib.replaceStrings [ "arm64-" ] [ "aarch64-" ] stdenv.hostPlatform.config;
  hashes = {
    aarch64-darwin = "e13d07bee8afde3226fafeb6f85aa5e90d3281c7bc6478af283feb64c62ebc5e";
    x86_64-darwin = "4dbd5109ff1adf272f024a3adbb290c62c519bde5c4ef520ac876832be418f26";
    aarch64-linux = "df181bb31023bd1e5d3ed5fc15656ce6cb6a0d107b942eb556865a51c90cc8a3";
    x86_64-linux = "46cd6377c629fc9b1ab3659d22683f37efdc8cfbc15dae6abb76d25fc823627b";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "postal";
  version = "0.28.0";

  src = fetchurl {
    url = "https://github.com/kryptamine/postal/releases/download/v${finalAttrs.version}/postal-${target}.tar.gz";
    sha256 = hashes.${stdenv.hostPlatform.system};
  };

  nativeBuildInputs = lib.optional stdenv.hostPlatform.isLinux autoPatchelfHook;
  buildInputs = lib.optional stdenv.hostPlatform.isLinux stdenv.cc.cc.lib;
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 postal "$out/bin/postal"
    runHook postInstall
  '';

  meta = {
    description = "Terminal mail client";
    homepage = "https://postalmail.dev";
    license = lib.licenses.mit;
    platforms = builtins.attrNames hashes;
    mainProgram = "postal";
  };
})

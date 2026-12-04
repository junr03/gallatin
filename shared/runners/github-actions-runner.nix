{
  autoPatchelfHook,
  curl,
  fetchurl,
  icu,
  krb5,
  lib,
  openssl,
  patchelf,
  stdenv,
  stdenvNoCC,
  zlib,
}:

let
  system = stdenvNoCC.hostPlatform.system;
  releases = {
    "x86_64-linux" = {
      version = "2.338.2";
      url = "https://github.com/actions/runner/releases/download/v2.338.2/actions-runner-linux-x64-2.338.2.tar.gz";
      sha256 = "baebf204307bac6193480852732f0aba2ae97b6c5597c244f4d5558390147c40";
    };
    "aarch64-darwin" = {
      version = "2.338.2";
      url = "https://github.com/actions/runner/releases/download/v2.338.2/actions-runner-osx-arm64-2.338.2.tar.gz";
      sha256 = "25a065af409ffa317ab4d5a3b614dd15fc9c40f2172bc1b35a1b1258e919a388";
    };
  };
  release = releases.${system} or (throw "Unsupported GitHub Actions runner platform: ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "gallatin-github-actions-runner";
  inherit (release) version;

  src = fetchurl {
    inherit (release) url sha256;
  };

  dontUnpack = true;
  dontBuild = true;
  dontConfigure = true;
  # System.Private.CoreLib.dll is a ready-to-run PE image. GNU strip recognizes
  # it, but stripping it makes CoreCLR reject the image with 0x8007000B.
  dontStrip = true;

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
    patchelf
  ];
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    stdenv.cc.cc
    curl
    icu
    krb5
    openssl
    zlib
  ];

  autoPatchelfIgnoreMissingDeps = lib.optionals stdenv.hostPlatform.isLinux [
    "libc.musl-x86_64.so.1"
    "liblttng-ust.so.0"
  ];

  installPhase = ''
    runHook preInstall
    install -d "$out"
    tar -xzf "$src" -C "$out"
    runHook postInstall
  '';

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    runner_rpath='$ORIGIN:${
      lib.makeLibraryPath [
        stdenv.cc.cc
        curl
        icu
        krb5
        openssl
        zlib
      ]
    }'
    for file in "$out"/bin/*.so "$out"/bin/Runner.Listener "$out"/bin/Runner.PluginHost "$out"/bin/Runner.Worker; do
      if [ -f "$file" ]; then
        ${patchelf}/bin/patchelf --add-rpath "$runner_rpath" "$file"
      fi
    done
  '';

  meta = {
    description = "Pinned GitHub Actions runner for supported Gallatin hosts";
    homepage = "https://github.com/junr03/gallatin";
    license = lib.licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
}

{
  aws-lc,
  pkg-config,
  rustPlatform,
  sqlite,
  src,
}:
rustPlatform.buildRustPackage {
  pname = "postal";
  version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).package.version;
  inherit src;
  cargoLock.lockFile = "${src}/Cargo.lock";
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    aws-lc
    sqlite
  ];
  cargoTestFlags = [
    "--bin"
    "postal"
  ];
}

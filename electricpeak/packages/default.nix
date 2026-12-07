{ inputs, pkgs }:
let
  inherit (pkgs) lib;
  inherit (inputs) opnix;
  upstreamModule = builtins.readFile (opnix + "/nix/module.nix");
  upstreamPackage = "import ./package.nix {pkgs = final;}";
  patchedOpnix = (import (opnix + "/nix/package.nix") { inherit pkgs; }).overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../modules/onepassword-secrets/opnix-client-lifetime.patch ];
    checkPhase = ''
      runHook preCheck
      go test ./...
      runHook postCheck
    '';
  });
  services = inputs.electricpeak-services.lib.mkRawbackupPackages { inherit pkgs; }
    // inputs.electricpeak-services.lib.mkStatusPackages { inherit pkgs; };
in
{
  opnixModule = assert lib.hasInfix upstreamPackage upstreamModule;
    import (builtins.toFile "electricpeak-opnix-module.nix" (builtins.replaceStrings
      [ upstreamPackage ] [ "config._module.args.electricpeakOpnix" ] upstreamModule));
  opnix = patchedOpnix;
  rawbackup-status-collector = services.rawbackup-status-collector;
  electricpeak-status-collector = services.electricpeak-status-collector;
}

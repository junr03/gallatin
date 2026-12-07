{ nixpkgs, systems }:
{
  apps = nixpkgs.lib.genAttrs systems (system:
    let
      pkgs = nixpkgs.legacyPackages.${system};
      contracts = pkgs.writeText "gallatin-family-contracts.json" (builtins.readFile ../family-contracts.json);
      app = action: {
        type = "app";
        program = "${pkgs.writeShellApplication {
          name = "gallatin-${action}";
          # Use the host Nix client that launched this app (including Determinate).
          runtimeInputs = [ pkgs.git pkgs.python3 ];
          text = ''export GALLATIN_FAMILY_CONTRACTS=${contracts}
            exec ${pkgs.python3}/bin/python3 ${./.}/gallatin ${action} "$@"'';
        }}/bin/gallatin-${action}";
      };
    in
    nixpkgs.lib.genAttrs [ "setup" "check" "build" "update" "switch" "rollback" "handoff" "acknowledge-recovery" ] app);
}

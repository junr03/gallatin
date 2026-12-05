{ nixpkgs, systems }:
{
  apps = nixpkgs.lib.genAttrs systems (system:
    let
      pkgs = nixpkgs.legacyPackages.${system};
      app = action: {
        type = "app";
        program = "${pkgs.writeShellApplication {
          name = "gallatin-${action}";
          # Use the host Nix client that launched this app (including Determinate).
          runtimeInputs = [ pkgs.git pkgs.python3 ];
          text = ''exec ${pkgs.python3}/bin/python3 ${./.}/gallatin ${action} "$@"'';
        }}/bin/gallatin-${action}";
      };
    in
    nixpkgs.lib.genAttrs [ "setup" "check" "build" "update" "switch" "rollback" "handoff" "acknowledge-recovery" ] app);
}

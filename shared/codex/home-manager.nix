{ config, lib, pkgs, ... }:
let
  cfg = config.gallatin.codex;
  codex = pkgs.callPackage ./default.nix { };
  toml = pkgs.formats.toml { };
  settings = toml.generate "gallatin-codex-config.toml" (
    lib.recursiveUpdate (builtins.fromTOML (builtins.readFile ./config.shared.toml)) cfg.settings
  );
  python = pkgs.python3.withPackages (ps: [ ps.tomlkit ]);
in
{
  imports = [ ./mcp/notion.nix ];

  options.gallatin.codex = {
    enable = lib.mkEnableOption "shared Codex configuration";
    settings = lib.mkOption {
      type = toml.type;
      default = { };
      description = "Host-specific Codex settings, recursively merged over shared defaults. Do not put credentials here.";
    };
  };
  config = lib.mkIf cfg.enable {
    home.file = {
      ".codex/AGENTS.md".source = "${codex}/AGENTS.md";
      ".codex/agents" = { source = "${codex}/agents"; recursive = true; };
      ".codex/keybindings.json".source = "${codex}/keybindings.json";
      ".codex/rules/gallatin.rules".source = "${codex}/rules/default.rules";
    };
    home.activation.mergeCodexConfig = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
      run ${python}/bin/python ${./merge-config.py} ${settings} "$HOME/.codex/config.toml"
    '';
  };
}

{
  config,
  lib,
  gallatin,
  pkgs,
  ...
}:
let
  cfg = config.hyalite;
  codex = pkgs.callPackage "${gallatin}/shared/codex/default.nix" { };
  toml = pkgs.formats.toml { };
  codexConfig = toml.generate "codex-config.toml" (
    lib.recursiveUpdate sharedSettings cfg.codex.settings
  );
  codexPython = pkgs.python3.withPackages (pythonPackages: [ pythonPackages.tomlkit ]);
  sharedSettings = builtins.fromTOML (builtins.readFile "${gallatin}/shared/codex/config.shared.toml");
in
{
  imports = [
    ./pkgs.nix
    ./user-services.nix
    "${gallatin}/shared/neovim/home-manager.nix"
    "${gallatin}/shared/skills/default.nix"
    "${gallatin}/shared/zsh/home-manager.nix"
  ];
  options.hyalite = {
    codex.settings = lib.mkOption {
      type = toml.type;
      default = { };
      description = "Host-specific Codex settings, recursively merged over Gallatin defaults. Do not put credentials here.";
    };
  };
  config = {
    gallatin.skills.enable = true;
    gallatin.neovim.enable = true;
    gallatin.zsh.enable = true;
    targets.genericLinux.enable = true;
    programs.home-manager.enable = true;
    home.file = {
      ".codex/AGENTS.md".source = "${codex}/AGENTS.md";
      ".codex/agents" = {
        source = "${codex}/agents";
        recursive = true;
      };
      ".codex/rules" = {
        source = "${codex}/rules";
        recursive = true;
      };
      ".codex/keybindings.json".source = "${codex}/keybindings.json";
    };
    home.activation.hyaliteCodexConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${
        lib.escapeShellArgs [
          "${codexPython}/bin/python"
          "${./codex-config-merge.py}"
          codexConfig
        ]
      } "$HOME/.codex/config.toml"
    '';
    home.packages = [ (pkgs.callPackage "${gallatin}/shared/rename-picture/rename-picture.nix" { }) ];
  };
}

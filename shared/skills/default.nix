{ config, lib, ... }:
{
  options.gallatin.skills = {
    enable = lib.mkEnableOption "shared agent skills";
    individual = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      description = "Named skill directories containing SKILL.md.";
    };
    repositories = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options.source = lib.mkOption { type = lib.types.path; };
          options.directories = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              ".agents/skills"
              "skills"
            ];
          };
        }
      );
      default = { };
    };
  };
  config = lib.mkIf config.gallatin.skills.enable {
    gallatin.skills.repositories = import ./repositories.nix;
    assertions = lib.mapAttrsToList (name: source: {
      assertion = builtins.match "[A-Za-z0-9._-]+" name != null && name != "." && name != ".." && builtins.pathExists (source + "/SKILL.md");
      message = "Skill ${name} must have a safe name and contain SKILL.md.";
    }) config.gallatin.skills.individual;
    home.file = import ./skill-files.nix {
      inherit lib;
      inherit (config.gallatin.skills) repositories individual;
    };
  };
}

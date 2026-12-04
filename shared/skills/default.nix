{ config, lib, ... }:
{
  options.gallatin.skills = {
    enable = lib.mkEnableOption "shared agent skills";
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
    home.file = import ./skill-files.nix {
      inherit lib;
      inherit (config.gallatin.skills) repositories;
    };
  };
}

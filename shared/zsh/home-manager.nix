{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Darwin Clang rejects git_config_entries ** for a void ** atomic store.
  # Remove once gitstatus's libgit2 fork uses a type-correct store.
  patchedLibgit2 = pkgs.gitstatus.romkatv_libgit2.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/config_file.c \
        --replace-fail '__atomic_store(&entry->payload, &entries, __ATOMIC_RELAXED)' \
                       '__atomic_store_n(&entry->payload, entries, __ATOMIC_RELAXED)'
    '';
  });
  gitstatus = pkgs.gitstatus.overrideAttrs (old: {
    buildInputs = map (
      dep: if dep == pkgs.gitstatus.romkatv_libgit2 then patchedLibgit2 else dep
    ) old.buildInputs;
  });
in
{
  options.gallatin.zsh.enable = lib.mkEnableOption "shared zsh configuration";
  config = lib.mkIf config.gallatin.zsh.enable {
    programs.atuin = {
      enable = true;
      enableBashIntegration = false;
      enableZshIntegration = true;
    };

    programs.zsh = {
      enable = true;
      shellAliases = lib.mapAttrs (_: lib.mkDefault) (import ./listing-aliases.nix);
      plugins = [
        {
          name = "powerlevel10k";
          src = pkgs.zsh-powerlevel10k.override (
            lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
              inherit gitstatus;
            }
          );
          file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
        }
        {
          name = "powerlevel10k-config";
          src = lib.cleanSource ./config;
          file = "p10k.zsh";
        }
      ];
    };
  };
}

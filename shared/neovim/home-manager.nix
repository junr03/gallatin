postalSrc:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  tools = with pkgs; [
    curl
    fd
    git
    gnutar
    gzip
    lazygit
    ripgrep
    stdenv.cc
    tree-sitter
    unzip
  ];
in
{
  options.gallatin.neovim.enable = lib.mkEnableOption "shared neovim configuration";
  config = lib.mkIf config.gallatin.neovim.enable {
    programs.neovim = {
      enable = true;
      defaultEditor = true;
      # Make the compatibility defaults explicit without changing any family.
      withRuby = lib.versionOlder config.home.stateVersion "26.05";
      withPython3 = lib.versionOlder config.home.stateVersion "26.05";
      viAlias = true;
      vimAlias = true;
      # Load Home Manager's provider setup without generating a second init.lua.
      sideloadInitLua = true;
    };

    home.packages = tools ++ [ (pkgs.callPackage ./postal.nix { src = postalSrc; }) ];

    # lazy.nvim treats a local directory as unmanaged, so only flake.lock
    # selects the revision for the plugin and the executable.
    xdg.configFile."nvim/lua/plugins/postal.lua".text = ''
      return {
        { name = "postal", dir = "${postalSrc}", main = "postal", opts = {} },
      }
    '';

    # Recursive links keep the parent directories writable for LazyVim metadata.
    xdg.configFile."nvim" = {
      source = ./config;
      recursive = true;
    };

    # Bootstrap can discover plugin specs in several rounds and rewrite the
    # writable lockfile before every plugin is known. Restore our lock again in
    # a fresh Neovim process, after bootstrap has finished discovering plugins.
    home.activation.lazyvimPlugins = lib.hm.dag.entryAfter [ "linkGeneration" ] (
      let
        lockfile = lib.escapeShellArg "${config.xdg.configHome}/nvim/lazy-lock.json";
        neovim = args: ''
          run env \
            PATH=${lib.makeBinPath tools}:"$PATH" \
            XDG_CONFIG_HOME=${lib.escapeShellArg config.xdg.configHome} \
            XDG_DATA_HOME=${lib.escapeShellArg config.xdg.dataHome} \
            XDG_STATE_HOME=${lib.escapeShellArg config.xdg.stateHome} \
            XDG_CACHE_HOME=${lib.escapeShellArg config.xdg.cacheHome} \
            GALLATIN_LAZYVIM_LOCKFILE=${./lazy-lock.json} \
            ${config.programs.neovim.finalPackage}/bin/nvim --headless ${args}
        '';
      in
      ''
        run install -m 644 ${./lazy-lock.json} ${lockfile}
        run install -m 644 ${./lazyvim.json} ${lib.escapeShellArg "${config.xdg.configHome}/nvim/lazyvim.json"}
        ${neovim "'+Lazy! install' +qa"}
        run install -m 644 ${./lazy-lock.json} ${lockfile}
        ${neovim "'+Lazy! restore' '+luafile ${./verify-plugins.lua}' +qa"}
        ${neovim "'+luafile ${./verify-completion.lua}' +qa"}
      ''
    );
  };
}

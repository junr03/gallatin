{ lib, pkgs }:
let
  # Render the real activation body without requiring a Home Manager checkout.
  module = import ../home-manager.nix {
    inherit pkgs;
    lib = lib // {
      hm.dag.entryAfter = _: data: { inherit data; };
    };
    config = {
      gallatin.neovim.enable = true;
      xdg = {
        configHome = "/test-home/config";
        dataHome = "/test-home/data";
        stateHome = "/test-home/state";
        cacheHome = "/test-home/cache";
      };
      programs.neovim.finalPackage = pkgs.neovim-unwrapped;
    };
  };
  activation = pkgs.writeText "lazyvim-activation.sh" (
    builtins.replaceStrings [ "${../lazy-lock.json}" ] [ "/test-shared-lock.json" ]
      module.config.content.home.activation.lazyvimPlugins.data
  );
in
pkgs.runCommand "lazyvim-activation-check"
  {
    nativeBuildInputs = [
      pkgs.git
      pkgs.python3
    ];
  }
  ''
    ${pkgs.neovim-unwrapped}/bin/nvim --clean --headless -u NONE \
      --cmd 'set rtp^=${../config}' \
      -c "lua dofile('${./test_colorscheme.lua}')" \
      -c 'qa!'
    python3 ${./test_activation.py} ${activation} ${pkgs.vimPlugins.lazy-nvim.src}
    touch "$out"
  ''

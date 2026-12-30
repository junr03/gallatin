{
  home-manager,
  pkgs,
  rex,
  self,
}:
let
  username = "editor-test";
  host = import ../modules/home-manager.nix {
    config.users.users.${username}.home = "/Users/${username}";
    config.homebrew.prefix = "/opt/homebrew";
    inherit pkgs rex self;
    inherit (pkgs) lib;
    hostProfile = {
      inherit username;
      ssh = { };
      rexHosts.studio = "https://studio.example.test";
      keysDirectory = ./fixtures;
      git = {
        signingKey = "editor-test";
        signer = "ssh-keygen";
        name = "Editor Test";
        email = "editor@example.test";
      };
    };
    hostProfileLineage = [ "personal" ];
  };
  home = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    extraSpecialArgs = host.home-manager.extraSpecialArgs;
    modules = host.home-manager.sharedModules ++ [
      host.home-manager.users.${username}
      {
        home.username = username;
        home.homeDirectory = "/Users/${username}";
        # This check exercises editor defaults without installing profile-specific files.
        home.file = pkgs.lib.mkForce { };
      }
    ];
  };
  cfg = home.config;
  rexActivation = cfg.home.activation.configureRex;
  testActivation = pkgs.writeText "rex-activation.sh" ''
    set -eu
    run() { "$@"; }
    ${builtins.replaceStrings [ "/opt/homebrew/bin/rex" ] [ "./rex" ] rexActivation.data}
    echo "continued" >> calls
  '';
in
assert cfg.home.sessionVariables.EDITOR == "nvim";
assert cfg.home.sessionVariables.VISUAL == "nvim";
assert cfg.programs.git.settings.core.editor == "nvim";
assert cfg.programs.neovim.enable && cfg.programs.neovim.viAlias && cfg.programs.neovim.vimAlias;
assert cfg.programs.neovim.withRuby && cfg.programs.neovim.withPython3;
assert !cfg.programs.vim.enable;
assert cfg.home.activation ? lazyvimPlugins;
assert pkgs.lib.hasInfix ''rex.host({ label = "studio", endpoints = { "https://studio.example.test" } })'' cfg.programs.rex.config;
assert cfg.programs.rex.package == null;
assert pkgs.lib.hasInfix ''rex.plugin({ name = "com.junr03.agents", module = "agents" })'' cfg.programs.rex.config;
assert pkgs.lib.hasInfix ''require("agents.return").setup({ shortcut = "cmd+shift+a" })'' cfg.programs.rex.config;
assert builtins.elem "/Users/${username}/.config/rex/ssh_config" cfg.programs.ssh.includes;
assert pkgs.lib.hasInfix "/opt/homebrew/bin/rex" rexActivation.data;
assert builtins.elem "linkGeneration" rexActivation.after;
assert pkgs.lib.hasInfix "--autostart=false server status" rexActivation.data;
assert pkgs.lib.hasInfix "--autostart=false config reload" rexActivation.data;
pkgs.runCommand "editor-configuration-check" { } ''
  agents=${cfg.xdg.configFile."rex/agents".source}
  test -f "$agents/init.lua"
  grep -F 'rex_executable = "/opt/homebrew/bin/rex"' "$agents/settings.lua"
  cat > rex <<'EOF'
  #!${pkgs.runtimeShell}
  echo "$*" >> calls
  test -z "$REX_SERVER" || exit 1
  case "$*" in
    "--autostart=false server status") exit "$status" ;;
    "server start --tailscale --restore") exit "$start" ;;
    "--autostart=false server tailscale on") exit "$tailscale" ;;
    "--autostart=false config reload") exit 0 ;;
    *) exit 1 ;;
  esac
  EOF
  chmod +x rex
  export REX_SERVER=remote status=0 start=0 tailscale=0
  check_activation() {
    : > calls
    ${pkgs.bash}/bin/bash ${testActivation}
    printf '%s\n' "$@" continued | diff -u - calls
  }
  probe="--autostart=false server status"
  enable="--autostart=false server tailscale on"
  check_activation "$probe" "--autostart=false config reload" "$enable"
  export status=1
  check_activation "$probe" "server start --tailscale --restore" "$enable"
  export tailscale=1
  check_activation "$probe" "server start --tailscale --restore" "$enable"
  export start=1
  check_activation "$probe" "server start --tailscale --restore"
  chmod -x rex
  check_activation
  touch "$out"
''

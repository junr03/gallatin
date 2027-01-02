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
      sessionVariables.TEST_PROFILE_VARIABLE = "enabled";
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
in
assert cfg.home.sessionVariables.EDITOR == "nvim";
assert cfg.home.sessionVariables.VISUAL == "nvim";
assert cfg.home.sessionVariables.TEST_PROFILE_VARIABLE == "enabled";
assert cfg.home.sessionVariables.HISTIGNORE == "pwd:ls:cd";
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
assert host.environment.etc."gallatin/rex".text == "/opt/homebrew/bin/rex";
assert !builtins.elem "1password" host.homebrew.casks;
assert !builtins.elem "1password-cli" host.homebrew.casks;
assert !builtins.elem 1569813296 (builtins.attrValues host.homebrew.masApps);
assert builtins.elem { name = "rex-app@snapshot"; greedy = true; } host.homebrew.casks;
pkgs.runCommand "editor-configuration-check" { } ''
  agents=${cfg.xdg.configFile."rex/agents".source}
  test -f "$agents/init.lua"
  grep -F 'rex_executable = "/opt/homebrew/bin/rex"' "$agents/settings.lua"
  touch "$out"
''

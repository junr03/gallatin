{
  pkgs,
  home,
  overrideHome,
  gallatin,
}:
let
  files = home.config.home.file;
  legacyShell = (home.extendModules {
    modules = [{
      programs.ssh.matchBlocks."github.com" = {
        hostname = "github.com";
        user = "git";
        identityFile = "/home/example/.ssh/host-key";
        identitiesOnly = true;
      };
    }];
  }).config;
  toml = pkgs.formats.toml { };
  sharedCodexSettings = builtins.fromTOML (builtins.readFile "${gallatin}/shared/codex/config.shared.toml");
  generatedConfig =
    config:
    toml.generate "codex-config.toml" (
      pkgs.lib.recursiveUpdate sharedCodexSettings config.config.hyalite.codex.settings
    );
  codexConfig = generatedConfig home;
  overrideConfig = generatedConfig overrideHome;
  pythonWithTomlkit = pkgs.python3.withPackages (pythonPackages: [ pythonPackages.tomlkit ]);
in
assert !(builtins.hasAttr ".codex/config.toml" files);
assert builtins.hasAttr ".codex/AGENTS.md" files;
assert builtins.hasAttr "mergeCodexConfig" home.config.home.activation;
assert builtins.hasAttr "nvim" home.config.xdg.configFile;
assert home.config.xdg.configFile."gh-dash/config.yml".force;
assert home.config.targets.genericLinux.enable;
assert home.config.systemd.user.startServices == false;
assert home.config.systemd.user.services.rex.Service.Delegate;
assert
  builtins.match "/nix/store/.*/bin/rex server run --log-format text --tailscale" (
    builtins.head home.config.systemd.user.services.rex.Service.ExecStart
  ) != null;
assert
  home.config.xdg.configFile."systemd/user/rex.service.d/extra-listen.conf".text
  == "# Listener configuration is managed in rex.service by Hyalite.\n";
assert legacyShell.programs.ssh.settings."github.com".data.IdentityFile == [ "/home/example/.ssh/host-key" ];
assert !home.config.programs.tmux.enable;
assert !(files ? ".tmux.conf") && !(home.config.xdg.configFile ? "tmux/tmux.conf");
assert !(home.config.programs.bash.shellAliases ? agents);
assert !(home.config.programs.zsh.shellAliases ? agents);
pkgs.runCommand "hyalite-adapter-checks"
  {
    nativeBuildInputs = [ pythonWithTomlkit ];
    inherit codexConfig overrideConfig;
    codexConfigMerge = "${gallatin}/shared/codex/merge-config.py";
  }
  ''
    (
      export HOME="$PWD/home"
      path="$HOME/.config/gh-dash/config.yml"
      mkdir -p "$(dirname "$path")"
      run() { "$@"; }
      migrate() {
        ${home.config.home.activation.backupGhDashConfig.data}
      }

      migrate
      echo original > "$path"
      migrate
      test ! -e "$path"
      test "$(cat "$path.before-gallatin")" = original
      echo second > "$path"
      if migrate; then exit 1; fi
      test "$(cat "$path")" = second
      test "$(cat "$path.before-gallatin")" = original

      ln -sfn local.yml "$path"
      if migrate; then exit 1; fi
      test "$(readlink "$path")" = local.yml
      ln -sfn /nix/store/example-home-manager-files/.config/gh-dash/config.yml "$path"
      migrate
      test -L "$path"
    )

    python3 - <<'PY'
    import os
    import tomllib
    from pathlib import Path

    config = tomllib.loads(Path(os.environ['codexConfig']).read_text())
    assert config['features']['multi_agent']
    assert config['model']
    overridden = tomllib.loads(Path(os.environ['overrideConfig']).read_text())
    assert overridden['model'] == 'host-model'
    assert overridden['features']['multi_agent'] is False
    assert overridden['features']['unified_exec'] == config['features']['unified_exec']
    PY

    config="$TMPDIR/codex-config.toml"
    cat > "$config" <<'TOML'
    model = "old-model"

    [projects."/home/example/projects/example"]
    trust_level = "trusted"
    TOML
    chmod 0444 "$config"

    python3 "$codexConfigMerge" "$codexConfig" "$config"
    python3 - "$config" "$codexConfig" <<'PY'
    import sys
    import tomllib
    from pathlib import Path

    config = tomllib.loads(Path(sys.argv[1]).read_text())
    defaults = tomllib.loads(Path(sys.argv[2]).read_text())
    assert config['model'] == defaults['model']
    assert config['projects']['/home/example/projects/example']['trust_level'] == 'trusted'
    assert Path(sys.argv[1]).stat().st_mode & 0o200
    PY

    python3 "$codexConfigMerge" "$overrideConfig" "$config"
    python3 - "$config" <<'PY'
    import sys
    import tomllib
    from pathlib import Path

    config = tomllib.loads(Path(sys.argv[1]).read_text())
    assert config['model'] == 'host-model'
    assert config['features']['multi_agent'] is False
    assert config['projects']['/home/example/projects/example']['trust_level'] == 'trusted'
    PY

    new_config="$TMPDIR/new-codex-config.toml"
    python3 "$codexConfigMerge" "$codexConfig" "$new_config"
    python3 - "$new_config" <<'PY'
    import sys
    import tomllib
    from pathlib import Path

    config_path = Path(sys.argv[1])
    config = tomllib.loads(config_path.read_text())
    assert config['model']
    assert config_path.is_file() and not config_path.is_symlink()
    assert config_path.stat().st_mode & 0o200
    PY

    store_link="$TMPDIR/store-linked-codex-config.toml"
    ln -s "$codexConfig" "$store_link"
    python3 "$codexConfigMerge" "$codexConfig" "$store_link"
    python3 - "$store_link" <<'PY'
    import sys
    from pathlib import Path

    config_path = Path(sys.argv[1])
    assert config_path.is_file() and not config_path.is_symlink()
    assert config_path.stat().st_mode & 0o200
    PY
    mkdir "$out"
  ''

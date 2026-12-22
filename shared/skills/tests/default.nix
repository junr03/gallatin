{ lib, pkgs, home-manager }:
let
  discover = repositories: import ../skill-files.nix { inherit lib repositories; };
  defaultFiles = discover { fixture.source = ./fixtures; };
  multipleFiles = discover {
    first = {
      source = ./fixtures;
      directories = [ "skills" ];
    };
    second = {
      source = ./fixtures;
      directories = [ ".agents/skills" ];
    };
  };
  customFiles = discover {
    fixture = {
      source = ./fixtures;
      directories = [ "custom" ];
    };
  };
  missingFiles = discover {
    fixture = {
      source = ./fixtures;
      directories = [ "missing" ];
    };
  };
  duplicateFiles = builtins.tryEval (discover {
    first.source = ./fixtures;
    second.source = ./fixtures;
  });
  repeatedFiles = builtins.tryEval (discover {
    fixture = {
      source = ./fixtures;
      directories = [
        "skills"
        "skills"
      ];
    };
  });
  sharedFiles = discover (import ../repositories.nix);
  mkHome = extra: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ../default.nix
      {
        home.username = "skills-test";
        home.homeDirectory = "/home/skills-test";
        home.stateVersion = "23.11";
        gallatin.skills = { enable = true; } // extra;
      }
    ];
  };
  moduleShared = (mkHome { }).config.home.file;
  moduleConfigured = (mkHome {
    repositories.local.source = ./fixtures;
    individual.materialized = ./fixtures/skills/nested/example;
  }).config.home.file;
  moduleDuplicate = builtins.tryEval (builtins.deepSeq (mkHome {
    repositories.local.source = ./fixtures;
    individual.example = ./fixtures/skills/nested/example;
  }).config.home.file true);
  sharedName = lib.removePrefix ".agents/skills/" (builtins.head (builtins.attrNames moduleShared));
  moduleSharedDuplicate = builtins.tryEval (builtins.deepSeq (mkHome {
    individual.${sharedName} = ./fixtures/skills/nested/example;
  }).config.home.file true);
  invalid = builtins.tryEval (builtins.deepSeq (mkHome {
    individual.".." = ./fixtures/skills/nested/example;
  }).activationPackage.drvPath true);
  codexConfig = pkgs.callPackage ../../codex { };
in
assert
  builtins.attrNames defaultFiles == [
    ".agents/skills/agent"
    ".agents/skills/example"
  ];
assert defaultFiles.".agents/skills/example".source == ./fixtures/skills/nested/example;
assert
  builtins.attrNames multipleFiles == [
    ".agents/skills/agent"
    ".agents/skills/example"
  ];
assert builtins.attrNames customFiles == [ ".agents/skills/fixture" ];
assert missingFiles == { };
assert !duplicateFiles.success;
assert !repeatedFiles.success;
assert moduleShared != { };
assert lib.all (name: builtins.hasAttr name moduleConfigured) (builtins.attrNames moduleShared);
assert moduleConfigured ? ".agents/skills/example";
assert moduleConfigured ? ".agents/skills/materialized";
assert !moduleDuplicate.success;
assert !moduleSharedDuplicate.success;
assert !invalid.success;
assert sharedFiles != { };
assert sharedFiles ? ".agents/skills/cloudflare";
assert sharedFiles ? ".agents/skills/cloudflare-one";
assert sharedFiles ? ".agents/skills/cf-cli";
assert sharedFiles ? ".agents/skills/wrangler";
assert sharedFiles ? ".agents/skills/diagram-design";
assert sharedFiles ? ".agents/skills/tdd";
assert sharedFiles ? ".agents/skills/philosopher";
assert builtins.pathExists (sharedFiles.".agents/skills/philosopher".source + "/okf/core/workflow.md");
assert lib.all (file: builtins.pathExists (file.source + "/SKILL.md")) (
  builtins.attrValues sharedFiles
);
pkgs.runCommand "shared-agent-skills-check"
  {
    nativeBuildInputs = [ pkgs.python3 ];
    inherit codexConfig;
  }
  ''
    python3 - <<'PYTEST'
    import os
    from pathlib import Path
    import tomllib

    codex = Path(os.environ["codexConfig"])
    assert "skills" not in {path.name for path in codex.iterdir()}
    for agent in (codex / "agents").glob("*.toml"):
        text = agent.read_text()
        assert "@CODEX_SKILLS_DIR@" not in text, agent
        config = tomllib.loads(text)
        for skill in config.get("skills", {}).get("config", []):
            assert Path(skill["path"]).is_file(), skill
    tomllib.loads((codex / "config.shared.toml").read_text())
    PYTEST
    mkdir -p "$out"
  ''

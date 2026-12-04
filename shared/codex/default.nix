{
  lib,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation {
  pname = "codex-shared-config";
  version = "0.1.0";

  src = ./.;

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -d "$out"
    cp -R agents "$out/agents"
    cp -R rules "$out/rules"
    install -m 0644 AGENTS.md "$out/AGENTS.md"
    install -m 0644 config.shared.toml "$out/config.shared.toml"
    install -m 0644 keybindings.json "$out/keybindings.json"

    runHook postInstall
  '';

  meta = {
    description = "Shareable Codex agents, instructions, and rules";
    homepage = "https://github.com/junr03/gallatin";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}

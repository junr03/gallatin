{ pkgs, self }:
let
  identity = config: config.home.file.".config/gallatin/prompt".text;
  user = host: host.config.home-manager.users.example;
  blacktail = user self.darwinConfigurations.blacktail-example-personal;
  electricpeak = user self.nixosConfigurations.electricpeak-public;
  hyalite = self.homeConfigurations.hyalite-example.config;
  fixture = import ./family.nix { outPath = ./.; rev = "abc123def456"; } "hyalite";
in
assert pkgs.lib.hasPrefix "blacktail " (identity blacktail);
assert pkgs.lib.hasPrefix "electricpeak " (identity electricpeak);
assert pkgs.lib.hasPrefix "hyalite " (identity hyalite);
assert identity fixture == "hyalite abc123\n";
pkgs.runCommand "gallatin-prompt" { } ''
  export HOME=$TMPDIR
  mkdir -p "$HOME/.config/gallatin"
  ${pkgs.zsh}/bin/zsh -f <<'ZSH'
  source ${./config/p10k.zsh}
  function p10k() { rendered=$argv[-1] }
  prompt_gallatin
  [[ $rendered == *'%m'* && $rendered != *·* ]] || exit 1
  for entry in 'hyalite abc123' 'electricpeak 123456' 'blacktail 00abcd'; do
    print -r -- "$entry" > "$HOME/.config/gallatin/prompt"
    prompt_gallatin
    [[ $rendered == *"''${entry% *}"*·"''${entry#* }"* ]] || exit 1
  done
  print 'hyalite unknown' > "$HOME/.config/gallatin/prompt"
  prompt_gallatin
  [[ $rendered == *hyalite* && $rendered != *·* ]] || exit 1
  ZSH
  touch "$out"
''

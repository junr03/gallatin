{ configuration, pkgs }:
let
  home = configuration.config.home-manager.users.example;
in
assert home.programs.gh.enable;
assert builtins.any (extension: extension.pname == "gh-dash") home.programs.gh.extensions;
assert !home.xdg.configFile."gh/config.yml".enable;
assert !(home.home.file ? ".config/gh/config.yml");
pkgs.runCommand "electricpeak-gh-test" { } "touch $out"

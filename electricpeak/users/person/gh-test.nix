{ configuration, pkgs }:
let
  home = configuration.config.home-manager.users.example;
in
assert home.programs.gh.enable;
assert builtins.any (extension: extension.pname == "gh-dash") home.programs.gh.extensions;
assert home.xdg.configFile."gh/config.yml".enable;
assert home.xdg.configFile."gh/config.yml".force;
assert home.home.file."${home.xdg.configHome}/gh/config.yml".force;
pkgs.runCommand "electricpeak-gh-test" { } "touch $out"

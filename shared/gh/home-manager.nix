{ pkgs, ... }:
{
  programs.gh = {
    enable = true;
    extensions = [ pkgs.gh-dash ];
  };

  xdg.configFile."gh-dash/config.yml".text = ''
    keybindings:
      prs:
        - key: d
          name: review PR with tuicr
          command: tuicr pr {{.RepoName}}#{{.PrNumber}}
  '';

  xdg.configFile."tuicr/config.toml".text = ''
    [keys.normal]
    "<leader>aa" = "address-drafts"
  '';
}

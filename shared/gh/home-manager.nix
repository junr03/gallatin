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
    "A" = "address-drafts"
    "<leader>a" = "edit-comment-at-end"
  '';
}

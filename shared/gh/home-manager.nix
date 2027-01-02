{ pkgs, ... }:
let
  guide = pkgs.writeShellScript "tuicr-guide" ''
    exec ${pkgs.python3}/bin/python3 ${./extensions/guide.py}
  '';
in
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
    [extensions]
    guide = "${guide}"

    [keys.normal]
    "<leader>ag" = "extension:guide"
    "]g" = "extension:next"
    "[g" = "extension:previous"
    "<leader>ad" = "extension:draft"
    "<leader>ah" = "extension:hide"
    "<leader>ax" = "extension:cancel"
    "<leader>aj" = "extension:down"
    "<leader>ak" = "extension:up"
    "<leader>aa" = "address-drafts"
  '';
}

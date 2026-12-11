{ config, lib, pkgs, electricpeakSettings, ... }:
let
  reference = config.services.notionMcp.credentialReference;
  user = electricpeakSettings.username;
  tokenFile = config.services.onepassword-secrets.secretPaths.notionMcpToken;
  version = "2.6.2";
  # The published CLI bundles its dependencies and loads the API schema relative to bin/.
  server = pkgs.runCommand "notion-mcp-server-${version}" {
    src = pkgs.fetchurl {
      url = "https://registry.npmjs.org/@notionhq/notion-mcp-server/-/notion-mcp-server-${version}.tgz";
      hash = "sha256-VbJf3XSASiwBLLKJm7TFQYJ4KXGJm80D6wUkc0QTCLM=";
    };
  } ''
    mkdir -p "$out"
    tar -xzf "$src" -C "$out" --strip-components=1 \
      package/bin/cli.mjs package/scripts/notion-openapi.json package/LICENSE
  '';
  launcher = pkgs.writeShellScript "notion-mcp" ''
    set -eu
    NOTION_TOKEN=$(<${lib.escapeShellArg tokenFile})
    : "''${NOTION_TOKEN:?Empty Notion integration token}"
    export NOTION_TOKEN
    exec ${pkgs.nodejs}/bin/node ${server}/bin/cli.mjs
  '';
in
{
  options.services.notionMcp.credentialReference = lib.mkOption {
    type = lib.types.nullOr (lib.types.strMatching "op://.+");
    default = null;
    description = "1Password field containing a Notion integration token with read, insert and update capabilities. Set to enable local Codex access.";
  };

  config = lib.mkIf (reference != null) {
    services.onepassword-secrets.secrets.notionMcpToken = {
      inherit reference;
      owner = user;
      group = config.users.users.${user}.group;
      mode = "0400";
      services = [ ];
    };
    home-manager.users.${user}.gallatin.codex.settings.mcp_servers.notion = {
      enabled = true;
      command = toString launcher;
      enabled_tools = [
        "API-post-search"
        "API-retrieve-a-page"
        "API-retrieve-page-markdown"
        "API-retrieve-a-page-property"
        "API-get-block-children"
        "API-retrieve-a-block"
        "API-retrieve-a-database"
        "API-retrieve-a-data-source"
        "API-query-data-source"
        "API-post-page"
        "API-patch-page"
        "API-update-page-markdown"
        "API-patch-block-children"
        "API-update-a-block"
      ];
    };
  };
}

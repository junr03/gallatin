{ configuration, lib, pkgs }:
let
  reference = "op://example/example/notion-token";
  fixture = (configuration.extendModules {
    modules = [{ services.notionMcp.credentialReference = reference; }];
  }).config;
  secret = fixture.services.onepassword-secrets.secrets.notionMcpToken;
  server = fixture.home-manager.users.example.gallatin.codex.settings.mcp_servers.notion;
  tokenFile = fixture.services.onepassword-secrets.secretPaths.notionMcpToken;
in
assert !(configuration.config.services.onepassword-secrets.secrets ? notionMcpToken);
assert !(configuration.config.home-manager.users.example.gallatin.codex.settings ? mcp_servers.notion);
assert lib.all (item: item.assertion) fixture.assertions;
assert secret.owner == "example" && secret.mode == "0400" && secret.reference == reference;
assert server.enabled && !(server ? env);
pkgs.runCommand "notion-mcp-test" { nativeBuildInputs = [ pkgs.jq ]; } ''
  substitute ${server.command} launcher --replace-fail ${lib.escapeShellArg tokenFile} "$PWD/token"
  chmod +x launcher
  : > token
  if ./launcher </dev/null; then exit 1; fi
  echo fixture > token
  ./launcher > responses <<'JSON'
  {"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}
  {"jsonrpc":"2.0","method":"notifications/initialized"}
  {"jsonrpc":"2.0","id":2,"method":"tools/list"}
  JSON
  jq -es --argjson allowed '${builtins.toJSON server.enabled_tools}' '
    [.[] | select(.id == 2) | .result.tools[].name] as $tools |
    ($allowed - $tools == []) and
    (["API-post-search", "API-retrieve-page-markdown", "API-query-data-source"] - $allowed == []) and
    (["API-post-page", "API-patch-page", "API-update-page-markdown",
      "API-patch-block-children", "API-update-a-block"] as $writes |
      ($writes - $allowed == []) and
      ($allowed - $writes | all(test("^API-(retrieve-|get-|post-search$|query-data-source$)"))))
  ' responses > "$out"
''

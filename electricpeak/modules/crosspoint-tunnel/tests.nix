{ configuration, lib, pkgs }:
let
  off = configuration.config;
  on = (configuration.extendModules {
    modules = [{ services.crosspointTunnel.enable = true; }];
  }).config;
  unit = on.systemd.services.docker-cloudflared;
  connector = on.virtualisation.oci-containers.containers.cloudflared;
in
assert !off.systemd.services.docker-cloudflared.enable;
assert !(off.services.onepassword-secrets.secrets ? crosspointTunnel);
# A missing connector token must never fail Envoy's shared secret batch.
assert !(on.services.onepassword-secrets.secrets ? crosspointTunnel);
assert on.systemd.services.opnix-secrets.script == off.systemd.services.opnix-secrets.script;
assert on.systemd.services.opnix-secrets.serviceConfig.ExecStartPost == off.systemd.services.opnix-secrets.serviceConfig.ExecStartPost;
assert lib.elem "opnix-secrets.service" on.systemd.services.docker-envoy.requires;
assert unit.enable && lib.elem "opnix-secrets.service" unit.requires;
assert lib.elem "opnix-secrets.service" unit.after;
assert lib.any (lib.hasInfix "/bin/opnix secret ") unit.serviceConfig.ExecCondition;
assert connector.ports == [ ] && lib.elem "--token-file" connector.cmd;
assert connector.volumes == [ "/run/crosspoint-tunnel/token:/run/secrets/tunnel-token:ro" ];
pkgs.runCommand "crosspoint-reader-test" { nativeBuildInputs = [ pkgs.luajit ]; } ''
  luajit - <<'LUA'
  dofile("${./reader.lua}")
  local function request(method, path)
    local headers = { [":method"] = method, [":path"] = path, get = rawget, replace = rawset }
    envoy_on_request({
      headers = function() return headers end,
      respond = function(_, response)
        assert(response[":status"] == "404")
        headers[":path"] = nil
      end,
    })
    return headers[":path"]
  end
  local root = "/opds/1?u=http%3A%2F%2Fopdshelf%3A3000%2F"
  assert(request("GET", "/opds/1") == root)
  local cases = {
    GET = {"/users/auth", "/syncs/progress/abc123?position_kinds=locator,percentage",
           "/opds", root .. "download%2Fbook.epub", root .. "cover%2Fbook.epub"},
    PUT = {"/syncs/progress", "/api/v1/stats/sessions"},
    both = {"/api/v1/bookmarks/abc123?cursor=0", "/api/v1/clippings/abc123"},
    neither = {"/", "/app/", "/users/create", "/users/auth/extra", "/api/v1/opds/sources",
               "/syncs/progress/a/b", "/api/v1/bookmarks/not-hex", "/opds/1?u=http://other/",
               root .. "admin", root .. "&u=other", root .. "download%2F%252e%252e%2Fadmin"},
  }
  for group, paths in pairs(cases) do
    for _, path in ipairs(paths) do
      for _, method in ipairs({"GET", "PUT", "POST", "DELETE", "HEAD"}) do
        local allowed = group == method or (group == "both" and (method == "GET" or method == "PUT"))
        assert(request(method, path) == (allowed and path or nil), method .. " " .. path)
      end
    end
  end
  LUA
  touch "$out"
''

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
assert unit.enable && lib.elem "opnix-secrets.service" unit.requires;
assert connector.ports == [ ] && lib.elem "--token-file" connector.cmd;
assert connector.volumes == [ "/run/crosspoint-tunnel/token:/run/secrets/tunnel-token:ro" ];
pkgs.runCommand "crosspoint-opds-test" { nativeBuildInputs = [ pkgs.luajit ]; } ''
  luajit - <<'LUA'
  dofile("${./opds.lua}")
  local function request(path)
    local headers = { get = function() return path end, replace = function(_, _, value) path = value end }
    envoy_on_request({ headers = function() return headers end, respond = function() path = nil end })
    return path
  end
  local root = "/opds/1?u=http%3A%2F%2Fopdshelf%3A3000%2F"
  assert(request("/opds/1") == root)
  for _, path in ipairs({"/app/", "/users/create", "/syncs/progress", "/opds", root .. "download%2Fbook.epub"}) do
    assert(request(path) == path)
  end
  for _, path in ipairs({"/api/v1/opds/sources", "/opds/1?u=http://other/", root .. "admin",
                         root .. "&u=other", root .. "download%2F%252e%252e%2Fadmin"}) do
    assert(request(path) == nil)
  end
  LUA
  touch "$out"
''

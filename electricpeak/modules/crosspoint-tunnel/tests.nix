{ configuration, lib, pkgs }:
let
  off = configuration.config;
  on = (configuration.extendModules {
    modules = [{ services.crosspointTunnel.enable = true; }];
  }).config;
  unit = on.systemd.services.crosspoint-tunnel;
  envoy = on.virtualisation.oci-containers.containers.envoy;
  fixture = pkgs.writeText "fixture.json" (builtins.toJSON {
    TunnelID = "00000000-0000-4000-8000-000000000000";
    AccountTag = lib.concatStrings (lib.replicate 32 "a");
    TunnelSecret = "c3ludGhldGlj";
    AccessTeam = "reader-test";
    AccessAudience = lib.concatStrings (lib.replicate 64 "b");
  });
in
assert !(off.systemd.services ? crosspoint-tunnel);
assert !(off.services.onepassword-secrets.secrets ? crosspointTunnel);
assert lib.all (item: item.assertion) on.assertions;
assert lib.elem "opnix-secrets.service" unit.after && lib.elem "opnix-secrets.service" unit.requires;
assert unit.serviceConfig.LoadCredential == [ "tunnel.json:/run/onepassword-secrets/crosspointTunnel" ];
assert on.services.onepassword-secrets.secrets.crosspointTunnel.mode == "0400";
assert envoy.ports == off.virtualisation.oci-containers.containers.envoy.ports;
assert lib.elem "--config-yaml" envoy.cmd;
assert lib.hasInfix "reader.example.invalid" (lib.last envoy.cmd);
pkgs.runCommand "crosspoint-tunnel-tests" {
  nativeBuildInputs = [ pkgs.cloudflared pkgs.jq pkgs.envoy-bin pkgs.python3 ];
} ''
  export HOME=$TMPDIR
  jq -e --arg host reader.example.invalid --arg credentials ${fixture} \
    -f ${./config.jq} ${fixture} >config.yml
  jq -e '(.ingress | length) == 2 and .ingress[0].originRequest.access.required and
    .ingress[0].originRequest.access.teamName == "reader-test" and
    .ingress[0].originRequest.access.audTag == [$fixture[0].AccessAudience] and
    .ingress[1].service == "http_status:404"' --slurpfile fixture ${fixture} config.yml
  if jq 'del(.AccessAudience)' ${fixture} | jq -e --arg host reader.example.invalid \
    --arg credentials ${fixture} -f ${./config.jq} 2>/dev/null; then exit 1; fi
  cloudflared tunnel --config "$PWD/config.yml" ingress validate
  cloudflared tunnel --config "$PWD/config.yml" ingress rule https://reader.example.invalid/opds \
    2>&1 | grep -F 'unix:/run/crosspoint-reader/envoy.sock'
  cloudflared tunnel --config "$PWD/config.yml" ingress rule https://other.example.invalid/opds \
    2>&1 | grep -F 'http_status:404'
  python3 ${./check-listener.py} ${pkgs.writeText "listener.yaml" (lib.last envoy.cmd)}
  touch "$out"
''

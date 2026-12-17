{ configuration, lib, pkgs }:
let
  off = configuration.config;
  on = (configuration.extendModules {
    modules = [{ services.crosspointTunnel.enable = true; }];
  }).config;
  unit = on.systemd.services.docker-cloudflared;
  connector = on.virtualisation.oci-containers.containers.cloudflared;
  envoy = on.virtualisation.oci-containers.containers.envoy;
  # Exercise the generated pre-start as the unprivileged Nix build user.
  stage = pkgs.writeShellScript "stage-crosspoint-test" (builtins.replaceStrings
    [ on.services.onepassword-secrets.secretPaths.crosspointTunnel connector.user ]
    [ "$PWD/input.json" "$(id -u):$(id -g)" ]
    ("set -eu\n" + unit.preStart));
  fixture = pkgs.writeText "fixture.json" (builtins.toJSON {
    TunnelID = "00000000-0000-4000-8000-000000000000";
    AccountTag = lib.concatStrings (lib.replicate 32 "a");
    TunnelSecret = "c3ludGhldGlj";
    AccessTeam = "reader-test";
    AccessAudience = lib.concatStrings (lib.replicate 64 "b");
  });
in
assert !off.systemd.services.docker-cloudflared.enable;
assert !off.systemd.services.docker-network-crosspoint-tunnel.enable;
assert !(on.systemd.services ? crosspoint-tunnel);
assert unit.enable && on.systemd.services.docker-network-crosspoint-tunnel.enable;
assert !(off.services.onepassword-secrets.secrets ? crosspointTunnel);
assert lib.all (item: item.assertion) on.assertions;
assert lib.elem "opnix-secrets.service" unit.after && lib.elem "opnix-secrets.service" unit.requires;
assert lib.elem "docker-envoy.service" unit.after && lib.elem "docker-envoy.service" unit.requires;
assert unit.serviceConfig.RuntimeDirectoryMode == "0700";
assert on.services.onepassword-secrets.secrets.crosspointTunnel.services == [ "docker-cloudflared" ];
assert lib.hasInfix "/run/onepassword-secrets/crosspointTunnel" unit.preStart;
assert lib.hasInfix connector.user unit.preStart;
assert lib.elem "/etc/cloudflared/config.yml" connector.cmd && lib.last connector.cmd == "run";
assert builtins.match "cloudflare/cloudflared:.*@sha256:[0-9a-f]{64}" connector.image != null;
assert connector.user == "65532:65532" && connector.ports == [ ];
assert lib.filter (lib.hasPrefix "--network=") connector.extraOptions == [ "--network=crosspoint-tunnel" ];
assert lib.all (flag: lib.elem flag connector.extraOptions) [
  "--read-only" "--cap-drop=ALL" "--security-opt=no-new-privileges:true"
];
assert connector.volumes == [
  "/run/crosspoint-reader/socket:/run/crosspoint-reader:ro"
  "/run/crosspoint-tunnel/config.yml:/etc/cloudflared/config.yml:ro"
  "/run/crosspoint-tunnel/tunnel.json:/etc/cloudflared/tunnel.json:ro"
];
assert on.services.onepassword-secrets.secrets.crosspointTunnel.mode == "0400";
assert envoy.ports == off.virtualisation.oci-containers.containers.envoy.ports;
assert lib.elem "--config-yaml" envoy.cmd;
assert lib.hasInfix "reader.example.invalid" (lib.last envoy.cmd);
pkgs.runCommand "crosspoint-tunnel-tests" {
  nativeBuildInputs = [ pkgs.cloudflared pkgs.jq pkgs.envoy-bin pkgs.python3 ];
} ''
  export HOME=$TMPDIR RUNTIME_DIRECTORY=$PWD
  jq 'del(.AccessAudience)' ${fixture} >input.json
  if ${stage} 2>/dev/null; then exit 1; fi
  cp ${fixture} input.json
  ${stage}
  cmp ${fixture} tunnel.json
  test "$(stat -c %a tunnel.json)" = 400
  jq -e '."credentials-file" == "/etc/cloudflared/tunnel.json" and
    (.ingress | length) == 2 and .ingress[0].originRequest.access.required and
    .ingress[0].originRequest.access.teamName == "reader-test" and
    .ingress[0].originRequest.access.audTag == [$fixture[0].AccessAudience] and
    .ingress[1].service == "http_status:404"' --slurpfile fixture ${fixture} config.yml
  cloudflared tunnel --config "$PWD/config.yml" ingress validate
  cloudflared tunnel --config "$PWD/config.yml" ingress rule https://reader.example.invalid/opds \
    2>&1 | grep -F 'unix:/run/crosspoint-reader/envoy.sock'
  cloudflared tunnel --config "$PWD/config.yml" ingress rule https://other.example.invalid/opds \
    2>&1 | grep -F 'http_status:404'
  python3 ${./check-listener.py} ${pkgs.writeText "listener.yaml" (lib.last envoy.cmd)}
  touch "$out"
''

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
umask 077
work=$(mktemp -d)
compose=(docker compose --project-name "mcp-test-$$" -f "$work/compose.json")
cleanup() {
  if [[ -s $work/compose.json ]]; then "${compose[@]}" down --timeout 3; fi
  rm -f "$work"/{generated.nix,integration,bearer,compose.json}
  rmdir "$work"
}
trap cleanup EXIT
compose2nix --runtime=docker --project=electricpeak --env_files=../.env --output="$work/generated.nix"
cmp docker-compose.nix "$work/generated.nix"
if [[ ${1:-} == --offline ]]; then exit 0; fi
docker compose config --quiet
service=$(docker compose config --format json | jq -ce '.services["notion-mcp"]')
jq -e '.ports[0].host_ip == "127.0.0.1" and (.ports | length == 1) and
       .read_only and (.image | test("@sha256:[a-f0-9]{64}$"))' <<<"$service" >/dev/null
head -c 32 /dev/urandom | base64 > "$work/bearer"
echo fixture > "$work/integration"
chmod 400 "$work/integration"
chmod 440 "$work/bearer"
# Isolate this test from all production mounts, names, networks and ports.
jq -e --arg work "$work" --arg user "$(id -u):$(id -g)" '
  select((.volumes | length) == 2 and (.volumes | all(.type == "bind" and .read_only)))
  | del(.container_name, .ports[0].published, .networks, .depends_on)
  | .restart = "no" | .user = $user
  | .volumes[] |= (.source = ($work + "/" + (.target | split("/") | last)))
  | {services: {fixture: .}}
' <<<"$service" > "$work/compose.json"
"${compose[@]}" up -d
url="http://$("${compose[@]}" port fixture 3000)/mcp"
status=$(curl --retry 5 --retry-all-errors --silent --show-error -o /dev/null \
  -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{}' "$url")
[[ $status == 401 ]]
coproc CLIENT {
  API_ACCESS_TOKEN=$(<"$work/bearer") timeout 20 mcp-proxy --log-level WARNING --transport streamablehttp "$url"
}
pid=$CLIENT_PID
printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}' >&"${CLIENT[1]}"
read -r -u "${CLIENT[0]}" -t 15 init
jq -e '.result.capabilities.tools != null' <<<"$init" >/dev/null
printf '%s\n' '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' >&"${CLIENT[1]}"
read -r -u "${CLIENT[0]}" -t 15 response
fd=${CLIENT[1]}
exec {fd}>&-
wait "$pid"
jq -e '[.result.tools[].name] as $tools |
  ["API-retrieve-page-markdown", "API-post-page", "API-patch-page",
   "API-update-page-markdown", "API-patch-block-children", "API-update-a-block"] - $tools == []' <<<"$response"

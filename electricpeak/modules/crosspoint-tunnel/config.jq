# Use the locally managed tunnel's credential file plus the Access application
# identity. Never copy the tunnel secret into the generated configuration.
def field($pattern): type == "string" and test($pattern);
if (.TunnelID | field("^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$"))
   and (.AccountTag | field("^[a-f0-9]{32}$"))
   and (.TunnelSecret | field("^[A-Za-z0-9+/]+={0,2}$"))
   and (.AccessTeam | field("^[a-z0-9-]+$"))
   and (.AccessAudience | field("^[a-f0-9]{64}$"))
then {
  "tunnel": .TunnelID,
  "credentials-file": $credentials,
  "ingress": [
    {
      hostname: $host,
      service: "unix:/run/crosspoint-reader/envoy.sock",
      originRequest: {
        access: {required: true, teamName: .AccessTeam, audTag: [.AccessAudience]}
      }
    },
    {service: "http_status:404"}
  ]
}
else error("Invalid tunnel credentials, Access team or application audience")
end

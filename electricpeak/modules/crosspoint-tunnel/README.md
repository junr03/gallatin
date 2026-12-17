# CrossPoint via Cloudflare Access

The reader uses one public hostname for sync and `/opds`. A valid device token
lets its holder reach the whole CrossPoint app, including registration.
CrossPoint still checks its own credentials. Only OPDS has an extra restriction.
Envoy limits catalog requests to OPDShelf and keeps catalog management private.

1. Over Tailscale, enable **CrossPoint OPDS** for the account and add
   `http://opdshelf:3000/` as the only source.
2. In Cloudflare Access, protect the entire public hostname with a **Service Auth**
   policy for a dedicated [reader service token](https://developers.cloudflare.com/cloudflare-one/access-controls/service-credentials/service-tokens/).
3. Create a [remotely managed tunnel](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/remote-tunnel-permissions/).
   Save its raw connector token as the concealed 1Password field
   `crosspoint-tunnel-token` before switching. The reader uses a separate token.
4. Set `services.crosspointTunnel.enable = true` on the host. After deployment check
   `systemctl is-active docker-cloudflared` and tunnel health. Publish only the
   reader hostname to `https://envoy:8081`. Set **Origin Server Name** to the
   public hostname and **HTTP Host Header** to `crosspoint-tunnel.internal`.
   Omitting this header bypasses the OPDS restriction. Enable **Protect with Access** for
   this application. Keep private DNS pointing at the normal HTTPS listener.
5. Enter the sync URL with `https://` and the catalog URL with `/opds` appended.
   Use the same CrossPoint login and set both custom headers in each screen.

   ```text
   CF-Access-Client-Id: <reader service token client ID>
   CF-Access-Client-Secret: <reader service token secret>
   ```

Verify off the tailnet that Access rejects requests without the token and that
`/api/v1/opds/sources` returns 404 with it. Test a download and progress sync.
Use trusted Wi-Fi on firmware that skips TLS certificate checks. To withdraw
access, revoke the reader token and remove the published route before disabling
the connector and removing its 1Password field.

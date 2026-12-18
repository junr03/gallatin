# CrossPoint via Cloudflare Access

One public hostname serves sync and `/opds`. After Cloudflare Access checks the
reader token, Envoy allows only the following requests. CrossPoint still checks
the account credentials.

| Method | Reader endpoints |
| --- | --- |
| GET | `/users/auth`, `/syncs/progress/{document}`, `/opds`, `/opds/{source}` |
| PUT | `/syncs/progress`, `/api/v1/stats/sessions` |
| GET and PUT | `/api/v1/bookmarks/{document}`, `/api/v1/clippings/{document}` |

Use Tailscale for the web app, registration and catalog management. Envoy limits
the initial catalog and download URLs to OPDShelf. It cannot inspect redirects
that CrossPoint follows. Use trusted Wi-Fi or a cellular hotspot on firmware
that skips TLS verification. A hostile network could capture both credentials
before a request reaches Cloudflare.

1. Over Tailscale, enable **CrossPoint OPDS** for the account and add
   `http://opdshelf:3000/` as the only source.
2. In Cloudflare Access, protect the entire public hostname with a **Service Auth**
   policy for a dedicated [reader service token](https://developers.cloudflare.com/cloudflare-one/access-controls/service-credentials/service-tokens/).
3. Create a [remotely managed tunnel](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/remote-tunnel-permissions/).
   Save its raw connector token as the concealed 1Password field
   `crosspoint-tunnel-token`. The reader uses a separate token.
4. Set `services.crosspointTunnel.enable = true` on the host. The connector
   fetches its own token at startup. A failed lookup or empty field leaves it
   inactive while Envoy and the shared secret service can still start. After
   adding or rotating the token, run `sudo systemctl restart docker-cloudflared`.
   Check `systemctl is-active docker-cloudflared` and tunnel health. Publish only the
   reader hostname to `https://envoy:8081`. Set **Origin Server Name** to the
   public hostname and **HTTP Host Header** to `crosspoint-tunnel.internal`.
   Enable **Protect with Access** for this application. Keep private DNS pointing
   at the normal HTTPS listener.
5. Enter the sync URL with `https://` and the catalog URL with `/opds` appended.
   Use the same CrossPoint login and set both custom headers in each screen.

   ```text
   CF-Access-Client-Id: <reader service token client ID>
   CF-Access-Client-Secret: <reader service token secret>
   ```

Off the tailnet, verify that Access rejects requests without the token. With
the token, check that `/app/` and `/api/v1/opds/sources` return 404 and that a
download and progress sync work. To withdraw access, revoke the reader token
and remove the published route before disabling the connector and removing
its 1Password field.

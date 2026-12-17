# CrossPoint reader access

One hostname serves the reader's catalog and sync API outside the tailnet.
Cloudflare Access checks a device service token. `cloudflared` verifies the Access
JWT and its audience before sending the request to an Envoy Unix socket.
The socket routes only to CrossPoint Sync. The regular HTTPS listener still
serves the private web app, registration and account settings.

The networking Compose stack runs the official `cloudflare/cloudflared` image
by digest on a separate bridge with no published ports. The non-root container
gets read-only mounts for the socket directory and two files staged under
`/run/crosspoint-tunnel`. OpNix refreshes the container when credentials change.

## Before activation

1. Over the tailnet, create or select a CrossPoint Sync account. Enable
   **CrossPoint OPDS** and add `http://opdshelf:3000/` as its only catalog.
   The library metadata setting alone does not register a catalog. Public
   requests for numeric catalog entries always use this local library.
   CrossPaper and other catalogs are outside the reader route.
2. In [Cloudflare Access](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/self-hosted-public-app/),
   create a self-hosted application covering the entire exact hostname.
   Give it a **Service Auth** policy including only a dedicated
   [service token](https://developers.cloudflare.com/cloudflare-one/access-controls/service-credentials/service-tokens/)
   for this reader. Save its client ID and secret separately for the device.
   Avoid browser challenges and cache overrides on this hostname.
3. On a trusted workstation, create a dedicated
   [locally managed tunnel](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/do-more-with-tunnels/local-management/create-local-tunnel/).

   ```sh
   cloudflared tunnel login
   cloudflared tunnel create crosspoint-reader
   ```

4. In a secure copy of the resulting tunnel credentials JSON, preserve
   `TunnelID`, `AccountTag` and `TunnelSecret`. Add two top-level string fields.
   Set `AccessTeam` to the team slug before `.cloudflareaccess.com` and
   `AccessAudience` to the application's 64-character AUD tag. Upload this
   JSON as the **file attachment** `crosspoint-tunnel.json` on the deployment's
   1Password item. Keep the account certificate (`cert.pem`) on the workstation.
   The device service token belongs only on the reader and in your password manager.
5. Set `services.crosspointTunnel.enable = true` and the exact
   `services.crosspointTunnel.hostname` in the private configuration. Add
   the matching attachment reference under `secretReferences`. Provision it
   before switching because a missing file can fail the shared OpNix service.

## Publish and verify

After the normal paired deployment, check `systemctl is-active docker-cloudflared`
and the tunnel health in Cloudflare. Preserve private DNS for the web interface.
From the trusted workstation, substitute the configured hostname in this command.

```sh
cloudflared tunnel route dns crosspoint-reader reader.example.invalid
```

Publish only this name. Keep the OPDShelf hostname and all other private names
off the tunnel. From outside the tailnet, a request without the service token
must be denied by Access. With only the service token, expect HTTP 401 at
`/opds` and HTTP 404 at `/app/`, `/users/create` and `/api/v1/opds/sources`.

Use the same CrossPoint account in both reader settings. Set the OPDS URL to
`https://reader.example.invalid/opds` and the sync server to
`https://reader.example.invalid` with server type **CrossPoint**.
Replace the example host and enter the following two custom headers in **each**
settings screen.

```text
CF-Access-Client-Id: <reader service token client ID>
CF-Access-Client-Secret: <reader service token secret>
```

Test search, cover loading, an EPUB download and progress sync off the tailnet.
CrossPoint builds that call `setInsecure()` skip TLS certificate validation.
Use trusted Wi-Fi or a trusted hotspot on those builds. An active attacker
could otherwise intercept both the account login and device token.

To withdraw access, revoke the reader token and remove the public tunnel DNS
record. Keep Access in place until the public route is gone. Disable the
module and switch before removing the OpNix attachment.

## Operations

Use `systemctl restart docker-cloudflared` to reload staged files. Update the
image digest in `containers/source/networking/docker-compose.yml` and regenerate
the networking module with compose2nix before deploying an image update.

## Local regression check

```sh
nix build --no-link .#checks.x86_64-linux.electricpeak-crosspoint-tunnel
```

The check uses synthetic credentials, the Cloudflare ingress matcher and an
Envoy listener with a local test backend. It needs no Cloudflare account.

# Inkdrop sync

Inkdrop's Advanced (CouchDB) sync uses a CouchDB database directly. The
`inkdrop-db` container stores databases in the `inkdrop-data` Docker volume
and is reachable as `inkdrop-db:5984` on the Electricpeak Docker network. It
does not publish a host port. Back up the volume independently of the
container; deleting the volume deletes the notes.

Before starting it:

1. Create `/var/lib/electricpeak/inkdrop/couchdb.env` as a root-owned mode
   0600 file with `COUCHDB_USER` and `COUCHDB_PASSWORD` entries. Use a strong,
   unique password and Docker env-file syntax. These values create a CouchDB
   server administrator; do not commit the file. Docker administrators can
   inspect container environment variables.
2. Configure the private Envoy deployment to route a TLS hostname to
   `inkdrop-db:5984`. Allow long-running `_changes` requests and disable
   response buffering. Do not expose CouchDB over plain HTTP. Verify TLS and
   access controls before using the endpoint. The Docker network itself is
   trusted: other containers on it can connect directly to CouchDB.
3. After deploying the configuration, start `docker-inkdrop-db.service`
   manually. It is deliberately not enabled at boot until the prerequisites
   are in place. To enable it after provisioning, add
   `systemd.services.docker-inkdrop-db.wantedBy = [ "multi-user.target" ];`
   to the private deployment configuration and deploy again.
4. Following [Inkdrop's setup guide](https://docs.inkdrop.app/reference/note-synchronization#how-to-set-up-your-own-sync-server),
   create a database using authenticated CouchDB requests and set its security
   policy. Create the `_design/mobile` document from that guide for mobile
   sync. Use a dedicated non-admin CouchDB user with access to that database
   for clients. Configure each client's Advanced (CouchDB) sync address to
   the HTTPS database URL, including its port as required by Inkdrop.

Keep credentials out of shell history and command arguments when making the
setup requests. Test desktop and mobile synchronization and a restore from
backup before relying on the service. The server does not automatically create
or secure the database, provision users, or configure the proxy.

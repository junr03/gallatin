{ ... }:
{
  # Runtime-only credentials; provision before manually starting the service.
  virtualisation.oci-containers.containers.inkdrop-db.environmentFiles = [
    "/var/lib/electricpeak/inkdrop/couchdb.env"
  ];
}

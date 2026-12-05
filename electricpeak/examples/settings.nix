{
  username = "example";
  vault = "example";
  item = "example";
  personalKeysResource = "personal-authorized-keys.txt";
  identity = { name = "Example User"; email = "example@example.invalid"; };
  secretReferences = {
    "cloudflare-dns-environment.env" = "op://example/example/cloudflare-dns-environment.env";
    "envoy-config.yaml" = "op://example/example/envoy-config.yaml";
    "foodlog-cronometer-password" = "op://example/example/foodlog-cronometer-password";
    "foodlog-cronometer-username" = "op://example/example/foodlog-cronometer-username";
    "foodlog-ghcr-token" = "op://example/example/foodlog-ghcr-token";
    "foodlog-ghcr-username" = "op://example/example/foodlog-ghcr-username";
    "foodlog-google-drive-folder-id" = "op://example/example/foodlog-google-drive-folder-id";
    "foodlog-google-drive-token.json" = "op://example/example/foodlog-google-drive-token.json";
    "github-actions-authorized-keys.txt" = "op://example/example/github-actions-authorized-keys.txt";
    "gluetun-environment.txt" = "op://example/example/gluetun-environment.txt";
    "homarr-environment.env" = "op://example/example/homarr-environment.env";
    "homarr-secret-encryption-key" = "op://example/example/homarr-secret-encryption-key";
    "home-assistant-automations.yaml" = "op://example/example/home-assistant-automations.yaml";
    "home-assistant-templates.yaml" = "op://example/example/home-assistant-templates.yaml";
    "internxt-email" = "op://example/example/internxt-email";
    "internxt-password" = "op://example/example/internxt-password";
    "jellystat-jwt-secret" = "op://example/example/jellystat-jwt-secret";
    "jellystat-postgres-password" = "op://example/example/jellystat-postgres-password";
    "personalAuthorizedKeys" = "op://example/example/personal-authorized-keys.txt";
    "opendashboards-private-destinations.json" = "op://example/example/opendashboards-private-destinations.json";
    "substack-digest-cookies.json" = "op://example/example/substack-digest-cookies.json";
    "substack-digest-remarkable-token" = "op://example/example/substack-digest-remarkable-token";
    "vdirsyncer-google-client-id" = "op://example/example/vdirsyncer-google-client-id";
    "vdirsyncer-google-client-secret" = "op://example/example/vdirsyncer-google-client-secret";
    "vdirsyncer-icloud-app-password" = "op://example/example/vdirsyncer-icloud-app-password";
    "vdirsyncer-icloud-username" = "op://example/example/vdirsyncer-icloud-username";
    "zerotier-network-cidr" = "op://example/example/zerotier-network-cidr";
    "zerotier-network-id" = "op://example/example/zerotier-network-id";
  };
}

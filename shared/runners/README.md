# GitHub Actions runner hosts

Gallatin provides the reusable host modules for private GitHub Actions runners.
The modules configure the runner account, service, pinned runner release, and
registration flow. They do not contain repository credentials or registration
tokens.

The root flake exports `nixosModules.github-actions-runner` and
`darwinModules.github-actions-runner`. Import the matching module in the family
configuration and supply the runner settings from the sensitive host profile.
For example:

```nix
services.gallatin.githubActionsRunners.example = {
  enable = true;
  repository = "https://github.com/example/project";
  labels = [ "example-linux" ];
  accessTokenFile = "/run/secrets/example-runner";
};
```

The macOS module creates a hidden non-admin account and uses a root-owned
launchd bootstrap daemon for registration and upgrades. The long-running
runner daemon has no registration token, personal SSH agent, or 1Password
agent environment. The access-token source must be root-readable; it is read
only when registration is needed, while the generated registration token and
temporary authorization header are removed afterward.
`preventSleep` runs a scoped `caffeinate` daemon while the runner host is
enabled, so normal sleep settings are restored when the module is disabled.

## Registration and health checks

Provide a GitHub access token that can create runner registration tokens for the
target repository. A fine-grained token needs repository Administration write
permission; a classic token needs the `repo` scope for private repositories.
Never commit it to Gallatin. After deployment, verify the services locally and
query GitHub:

```sh
gh api repos/OWNER/REPOSITORY/actions/runners \
  --jq '.runners[] | {name,status,busy,labels:[.labels[].name]}'
```

Repository-specific workflows, including health workflows, stay in the
private repository that owns the runners.

The Darwin and NixOS adapters share the registration options and command-line
arguments in `common.nix`; account creation, service lifecycle, and upgrades
remain platform-specific. `tests.nix` evaluates the generated Darwin bootstrap
and executes registration with stubbed system and network commands, including
checking token cleanup.

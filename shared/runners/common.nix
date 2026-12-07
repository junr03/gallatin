{ lib, runnerPackage }:
with lib;
{
  options = name: {
    enable = mkEnableOption "the Gallatin GitHub Actions runner ${name}";
    repository = mkOption { type = types.str; description = "The GitHub repository URL that owns this runner."; };
    runnerName = mkOption { type = types.str; default = name; description = "The name shown for this runner in GitHub."; };
    labels = mkOption { type = types.listOf types.str; default = [ ]; description = "Additional labels assigned during registration."; };
    accessTokenFile = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Root-readable GitHub access token file used to request registration tokens.";
    };
    package = mkOption { type = types.package; default = runnerPackage; description = "The pinned GitHub Actions runner package."; };
  };
  runnerConfig = runner: escapeShellArgs (
    [ "./config.sh" "--unattended" "--url" runner.repository "--name" runner.runnerName ]
    ++ optionals (runner.labels != [ ]) [ "--labels" (concatStringsSep "," runner.labels) ]
    ++ [ "--work" "_work" ]
  );
  serviceName = name: "gallatin-github-runner-${name}";
  bootstrapName = name: "gallatin-github-runner-${name}-bootstrap";
}

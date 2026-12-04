{ lib, usernameOverride ? "" }:
let
  example = {
    username = if usernameOverride == "" then "example" else usernameOverride;
    keysDirectory = ./.;
    authorizedKeyFiles = [ ];
    ssh = { };
    git = {
      signingKey = "example";
      signer = "ssh-keygen";
      name = "Example User";
      email = "example@example.invalid";
    };
    homeManager.backupFileExtension = "backup";
    runner = {
      repository = "https://github.com/example/example";
      labels = [ "blacktail-example" ];
      accessTokenFile = "/var/run/example-runner-token";
      user = "example-runner";
      uid = 502;
      workDirectory = "/Users/example-runner";
      preventSleep = true;
    };
  };
in
{ personal = example; work = example; }

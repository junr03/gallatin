{
  lib,
  profiles,
}:
let
  select = (import ./profile-packages.nix { inherit lib; }).select;
in
# Homebrew skips self-updating casks by default. Follow the pinned Rex snapshot.
[ { name = "rex-app@snapshot"; greedy = true; } ] ++ select {
  inherit profiles;
  entries = [
    { name = "1password"; }
    { name = "1password-cli"; }
    { name = "adobe-creative-cloud"; }
    { name = "bambu-studio"; }
    { name = "chatgpt"; }
    { name = "claude"; }
    { name = "claude-code"; }
    { name = "discord"; }
    {
      name = "docker-desktop";
      profiles = [ "work" ];
    }
    {
      name = "figma";
      profiles = [ "work" ];
    }
    { name = "google-drive"; }
    { name = "insta360-link-controller"; }
    { name = "junr03/homebrew-blacktail/muse"; }
    { name = "junr03/homebrew-blacktail/nuphy-io"; }
    { name = "microsoft-office"; }
    { name = "microsoft-teams"; }
    { name = "notion"; }
    { name = "notion-cli"; }
    { name = "notion-calendar"; }
    { name = "raycast"; }
    { name = "reader"; }
    { name = "saffsanity/sill/sill"; }
    { name = "search-browser"; }
    { name = "slack"; }
    { name = "tailscale-app"; }
    { name = "work-louder-input"; }
    { name = "zoom"; }
  ];
}

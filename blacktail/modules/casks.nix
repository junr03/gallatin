{
  lib,
  profiles,
}:
let
  select = (import ./profile-packages.nix { inherit lib; }).select;
in
select {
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
    { name = "greycard"; }
    { name = "inkdrop"; }
    { name = "insta360-link-controller"; }
    { name = "junr03/homebrew-blacktail/muse"; }
    { name = "junr03/homebrew-blacktail/nuphy-io"; }
    { name = "microsoft-office"; }
    { name = "microsoft-teams"; }
    { name = "monitorcontrol"; }
    { name = "notion"; }
    { name = "notion-cli"; }
    { name = "notion-calendar"; }
    { name = "obsidian"; }
    {
      name = "postico";
      profiles = [ "work" ];
    }
    { name = "raycast"; }
    { name = "reader"; }
    { name = "rex-app"; }
    { name = "saffsanity/sill/sill"; }
    { name = "slack"; }
    { name = "tailscale-app"; }
    { name = "work-louder-input"; }
    { name = "zoom"; }
  ];
}

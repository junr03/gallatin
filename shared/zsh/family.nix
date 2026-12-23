self: family:
let
  # Assembled path flakes lack Git metadata. Use only the public repository's revision.
  metadata = self.outPath + "/.gallatin-assembly.json";
  revision =
    if builtins.pathExists metadata then
      (builtins.fromJSON (builtins.readFile metadata)).publicRevision
    else
      self.rev or "";
in
{
  imports = [ ./home-manager.nix ];
  gallatin.zsh.enable = true;
  home.file.".config/gallatin/prompt".text = "${family} ${builtins.substring 0 6 revision}\n";
}

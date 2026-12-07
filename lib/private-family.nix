{ lib }:
{ family, root }:
let
  contract = (builtins.fromJSON (builtins.readFile ../family-contracts.json)).${family};
  present = builtins.pathExists root;
  missing = builtins.filter (file: !(builtins.pathExists (root + "/${file}"))) contract.privateFiles;
in
{
  available =
    if present && missing != [ ] then
      throw "Incomplete sensitive/${family}: missing ${lib.concatStringsSep ", " missing}. Assemble the pinned configuration with scripts/assemble."
    else present;
  inherit root;
}

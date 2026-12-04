{ lib }:
let
  parents = { runner = "personal"; };
  lineage = profile: [ profile ] ++ lib.optionals (builtins.hasAttr profile parents) (lineage parents.${profile});
  profiles = base: base // lib.optionalAttrs (base ? personal && !(base ? runner)) { runner = base.personal; };
in
{ inherit lineage profiles; }

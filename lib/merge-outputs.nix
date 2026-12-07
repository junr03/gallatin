{ lib }:
let
  merge = path: left: right:
    lib.genAttrs (lib.unique (builtins.attrNames left ++ builtins.attrNames right)) (
      name:
      let
        next = path ++ [ name ];
      in
      if !(left ? ${name}) then right.${name}
      else if !(right ? ${name}) then left.${name}
      else if builtins.isAttrs left.${name} && builtins.isAttrs right.${name}
        && !(lib.isDerivation left.${name}) && !(lib.isDerivation right.${name})
      then merge next left.${name} right.${name}
      else throw "Duplicate Gallatin output: ${lib.concatStringsSep "." next}"
    );
in
lib.foldl' (merge [ ]) { }

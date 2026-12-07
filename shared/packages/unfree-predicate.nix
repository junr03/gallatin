{ lib, names }:
package: builtins.elem (lib.getName package) names

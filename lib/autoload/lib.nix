{
  inputs,
  namespace,
  tree,
}:
let
  load =
    file:
    let
      imported = import file;
    in
    if builtins.isFunction imported then imported { inherit inputs namespace lib; } else imported;

  lib = inputs.nixpkgs.lib.extend (
    _final: prev: { ${namespace} = prev.mergeAttrsList (map load (tree.defaultNixFiles ../.)); }
  );
in
lib

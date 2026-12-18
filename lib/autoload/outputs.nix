{
  inputs,
  namespace,
  supportedSystems,
  nixpkgsConfig,
  nixosModules,
  homeModules,
}:
let
  tree = import ./tree.nix inputs.nixpkgs.lib;
  lib = import ./lib.nix { inherit inputs namespace tree; };

  packagesOverlay = final: _prev: {
    ${namespace} = lib.genAttrs (tree.directories ../../packages) (
      name: lib.callPackageWith (final // { inherit inputs namespace lib; }) ../../packages/${name} { }
    );
  };

  pkgsBySystem = lib.genAttrs supportedSystems (
    system:
    import inputs.nixpkgs {
      inherit system;
      config = nixpkgsConfig;
      overlays = [ packagesOverlay ] ++ map (name: import ../../overlays/${name} inputs) (tree.directories ../../overlays);
    }
  );

  args = {
    inherit
      inputs
      namespace
      tree
      lib
      pkgsBySystem
      nixosModules
      homeModules
      ;
  };
  homes = import ./homes.nix args;
in
import ./systems.nix (args // { inherit homes; })
// {
  inherit lib pkgsBySystem;
  homeConfigurations = homes.configurations;

  packages = lib.mapAttrs (system: pkgs: inputs.flake-utils.lib.filterPackages system pkgs.${namespace}) pkgsBySystem;

  checks = lib.mapAttrs (
    _system: pkgs:
    lib.genAttrs (tree.directories ../../checks) (name: pkgs.callPackage ../../checks/${name} { inherit inputs; })
  ) pkgsBySystem;
}

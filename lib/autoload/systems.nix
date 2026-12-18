{
  inputs,
  namespace,
  tree,
  lib,
  pkgsBySystem,
  nixosModules,
  homes,
  ...
}:
let
  moduleArgs = { inherit inputs namespace lib; };

  hostsIn = dir: tree.directories ../../systems/${dir};

  hostDefaults = system: name: {
    networking.hostName = name;
    nixpkgs.pkgs = pkgsBySystem.${system};
    system.configurationRevision = lib.mkIf (inputs.self ? rev) inputs.self.rev;
  };

  nixos =
    system: dir: name:
    lib.nixosSystem {
      specialArgs = moduleArgs;
      modules = [
        (hostDefaults system name)
        ../../systems/${dir}/${name}
      ]
      ++ tree.defaultNixFiles ../../modules/nixos
      ++ nixosModules;
    };
in
{
  nixosConfigurations =
    lib.genAttrs (hostsIn "x86_64-linux") (nixos "x86_64-linux" "x86_64-linux")
    // lib.genAttrs (hostsIn "aarch64-linux") (nixos "aarch64-linux" "aarch64-linux");

  isoImages = {
    x86_64-linux = lib.genAttrs (hostsIn "x86_64-install-iso") (
      name: (nixos "x86_64-linux" "x86_64-install-iso" name).config.system.build.isoImage
    );
    aarch64-linux = lib.genAttrs (hostsIn "aarch64-install-iso") (
      name: (nixos "aarch64-linux" "aarch64-install-iso" name).config.system.build.isoImage
    );
  };

  darwinConfigurations = lib.genAttrs (hostsIn "aarch64-darwin") (
    name:
    inputs.darwin.lib.darwinSystem {
      specialArgs = moduleArgs;
      modules = [
        (hostDefaults "aarch64-darwin" name)
        ../../systems/aarch64-darwin/${name}
      ]
      ++ tree.defaultNixFiles ../../modules/darwin
      ++ homes.darwinModulesFor name;
    }
  );
}

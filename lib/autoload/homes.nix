{
  inputs,
  namespace,
  tree,
  lib,
  pkgsBySystem,
  homeModules,
  ...
}:
let
  modules = tree.defaultNixFiles ../../modules/home ++ homeModules;

  homes = lib.concatMap (
    system:
    map (name: {
      inherit system name;
      user = builtins.head (lib.splitString "@" name);
      host = lib.last (lib.splitString "@" name);
      path = ../../homes/${system}/${name};
    }) (tree.directories ../../homes/${system})
  ) (tree.directories ../../homes);

  standalone =
    home:
    inputs.home-manager.lib.homeManagerConfiguration {
      inherit lib;
      extraSpecialArgs = { inherit namespace; };
      pkgs = pkgsBySystem.${home.system};
      modules = [
        ({ pkgs, ... }: {
          home.username = home.user;
          home.homeDirectory = if pkgs.stdenv.hostPlatform.isDarwin then "/Users/${home.user}" else "/home/${home.user}";
          nix.package = pkgs.nixVersions.latest;
          nix.extraOptions = "extra-experimental-features = nix-command flakes";
        })
        home.path
      ]
      ++ modules;
    };

  darwinModules = home: [
    inputs.home-manager.darwinModules.home-manager
    {
      home-manager.sharedModules = modules;
      home-manager.users.${home.user}.imports = [ home.path ];
    }
  ];
in
{
  configurations = lib.listToAttrs (map (home: lib.nameValuePair home.name (standalone home)) homes);

  darwinModulesFor = host: lib.concatMap darwinModules (builtins.filter (home: home.host == host) homes);
}

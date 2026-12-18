{ inputs, ... }:
let
  inherit (inputs) deploy-rs;
in
{
  mkDeploy =
    { self, fleetRegistry }:
    let
      # rimo is retired; its config stays in the repo until it is deleted.
      hosts = builtins.removeAttrs self.nixosConfigurations [ "rimo" ];
      nodes = builtins.deepSeq fleetRegistry.volumes (
        builtins.mapAttrs (_: machine: {
          hostname = machine.config.networking.hostName;
          fastConnection = false;
          remoteBuild = false;
          autoRollback = true;
          magicRollback = true;
          profiles.system = {
            user = "root";
            sshUser = "ishan";
            path = deploy-rs.lib.${machine.pkgs.stdenv.hostPlatform.system}.activate.nixos machine;
          };
        }) hosts
      );
    in
    {
      activationTimeout = 900;
      confirmTimeout = 240;
      inherit nodes;
    };
}

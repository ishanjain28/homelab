{ inputs, ... }:
let
  inherit (inputs) deploy-rs;
in
{
  mkDeploy =
    { self, fleetRegistry }:
    let
      nodes = builtins.deepSeq fleetRegistry.volumes (
        builtins.mapAttrs (_: machine: {
          hostname = machine.config.networking.hostName;
          fastConnection = false;
          sshOpts = [ "-A" ];
          remoteBuild = false;
          autoRollback = true;
          magicRollback = true;
          profiles.system = {
            user = "root";
            sshUser = "ishan";
            path = deploy-rs.lib.${machine.pkgs.stdenv.hostPlatform.system}.activate.nixos machine;
          };
        }) self.nixosConfigurations
      );
    in
    {
      activationTimeout = 900;
      confirmTimeout = 240;
      inherit nodes;
    };
}

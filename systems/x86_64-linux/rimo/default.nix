{ lib, namespace, ... }:
with lib.${namespace};
let
  workloads = import ./workloads.nix { inherit lib namespace; };
in
{
  imports = [
    ./disk-config.nix
    ./hardware-configuration.nix
  ];

  homelab = {
    profiles.server = enabled;
    logging = enabled // {
      hostVlan = 50;
      batchWait = "5m";
    };
    metrics = enabled // {
      sensors = disabled;
      batchWait = "5m";
    };
    services = workloads;

    hardware.networking = enabled // {
      hostName = "rimo";
      domain = "ams.direct.ishanjain.me";
      links = {
        "10-public" = {
          matchConfig.MACAddress = "ae:3c:5d:2e:94:cc";
          linkConfig.Name = "eth0";
        };
        "10-ixp" = {
          matchConfig.MACAddress = "f6:dd:72:4d:8e:ea";
          linkConfig.Name = "ixp";
        };
      };
      networks = {
        "20-public" = {
          matchConfig.Name = "eth0";
          address = [
            "193.148.248.194/26"
            "2a0c:9a40:1072::457/48"
          ];
          gateway = [
            "193.148.248.193"
            "2a0c:9a40:1072::1"
          ];
          networkConfig = {
            DNS = [ "9.9.9.9" ];
            IPv6AcceptRA = false;
          };
        };
        "20-ixp" = {
          matchConfig.Name = "ixp";
          address = [ "2001:7f8:ca:1:0:19:9347:1/64" ];
          networkConfig = {
            LinkLocalAddressing = "ipv6";
            IPv6AcceptRA = false;
          };
        };
      };
      tcpPorts = [ 22 ];
    };
  };

  networking.firewall.interfaces.ixp.allowedTCPPorts = [ 179 ];

  system.stateVersion = "26.11";
}

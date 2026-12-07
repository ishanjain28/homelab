{
  lib,
  namespace,
  pkgs,
  ...
}:
with lib;
with lib.${namespace};
let
  hostName = "manaslu";
  homeVxlan = false;
  backups = import ./backups.nix;
  volumes = import ./volumes.nix;
  workloads = import ./workloads.nix { inherit lib namespace; };
in
{
  imports = [
    ./disk-config.nix
    ./hardware-configuration.nix
  ];

  homelab = {
    inherit backups;
    inherit volumes;

    profiles.server = enabled;
    services = workloads;
    logging = enabled // {
      hostVlan = 50;
      hostJournal = false;
      services = [ "caddy" ];
      batchWait = "5m";
    };
    metrics = enabled // {
      sensors = disabled;
      batchWait = "5m";
    };

    shares.dl = {
      hostPath = "/srv/dl";
      gid = 30393;
      readOnly = true;
    };

    hardware.networking = enabled // {
      inherit hostName;
      domain = "del.direct.ishanjain.me";
      links = {
        "10-public" = {
          matchConfig.MACAddress = "56:00:04:5a:55:50";
          linkConfig.Name = "eth0";
        };
      };

      networks = {
        "20-public" = {
          matchConfig.Name = "eth0";
          networkConfig = {
            DHCP = "ipv4";
            DNS = [ "127.0.0.1" ];
            IPv6AcceptRA = true;
            IPv6PrivacyExtensions = false;
            LinkLocalAddressing = "ipv6";
            IPv6LinkLocalAddressGenerationMode = "eui64";
          };
          address = optional homeVxlan "2401:c080:3400:2e43:5400:4ff:fe5a:5551/128";
          dhcpV4Config.UseDNS = false;
          ipv6AcceptRAConfig = {
            Token = "eui64";
            DHCPv6Client = false;
            UseDNS = false;
          };
        };
      }
      // optionalAttrs homeVxlan {
        "30-vxlan-home" = {
          matchConfig.Name = "vxlan-home";
          address = [ "2a0a:6040:4004:1::1/64" ];
          networkConfig = {
            LinkLocalAddressing = "ipv6";
            IPv6AcceptRA = false;
          };
          routingPolicyRules = [
            {
              From = "2a0a:6040:4004:1::1/128";
              Table = 4004;
              Priority = 100;
            }
          ];
          routes = [
            {
              Destination = "2a0a:6040:4004::/48";
              Gateway = "2a0a:6040:4004:1::2";
              Table = 4004;
            }
          ];
        };
      };

      netdevs = optionalAttrs homeVxlan {
        "30-vxlan-home" = {
          netdevConfig = {
            Name = "vxlan-home";
            Kind = "vxlan";
            MTUBytes = "1430";
            MACAddress = mkMacAddress "${hostName}:vxlan-home";
          };
          vxlanConfig = {
            VNI = 4004;
            Local = "2401:c080:3400:2e43:5400:4ff:fe5a:5551";
            Remote = "2405:201:6848:2849:4aa9:8aff:fed7:6ee1";
            DestinationPort = 4789;
            Independent = true;
          };
        };
      };

      tcpPorts = [
        22
        40000
      ];

    };
  };

  networking = {
    firewall = {
      filterForward = true;
      extraForwardRules = ''
        iifname { "wg-home-vpn", "wg-ipv6" } accept
        oifname { "wg-home-vpn", "wg-ipv6" } accept
      '';
      # Loose validation is needed for the existing routed WireGuard prefixes.
      checkReversePath = "loose";
      extraInputRules =
        optionalString homeVxlan ''
          ip6 saddr 2405:201:6848:2849:4aa9:8aff:fed7:6ee1 udp dport 4789 accept
        ''
        + ''
          tcp dport 10080 ct status dnat accept
          meta l4proto { tcp, udp } th dport 10443 ct status dnat accept
          meta l4proto { tcp, udp } th dport 8853 ct status dnat accept
          iifname "wg-home-vpn" meta l4proto { tcp, udp } th dport 5353 ct status dnat accept
        '';
      interfaces = {
        wg-home-vpn.allowedTCPPorts = [
          5432
          25000
        ];
        wg-route64.allowedTCPPorts = [ 179 ];
      };
    };
  };

  # Caddy and AdGuard Home run unprivileged, so they listen on high ports and the host
  # redirects the standard ports there. Clients keep their source address; the services
  # bind all addresses because redirect rewrites the destination to the interface's primary address.
  networking.nftables.tables.port-redirect = {
    family = "inet";
    content = ''
      chain prerouting {
        type nat hook prerouting priority dstnat;
        fib daddr type local tcp dport 80 redirect to :10080
        fib daddr type local meta l4proto { tcp, udp } th dport 443 redirect to :10443
        fib daddr type local meta l4proto { tcp, udp } th dport 53 redirect to :5353
        fib daddr type local meta l4proto { tcp, udp } th dport 853 redirect to :8853
      }
      chain output {
        type nat hook output priority dstnat;
        fib daddr type local tcp dport 80 redirect to :10080
        fib daddr type local meta l4proto { tcp, udp } th dport 443 redirect to :10443
        fib daddr type local meta l4proto { tcp, udp } th dport 53 redirect to :5353
        fib daddr type local meta l4proto { tcp, udp } th dport 853 redirect to :8853
      }
      # The host's own connections to its public or VPN addresses were redirected to loopback;
      # use a loopback source too, so replies match no matter which address the service answers from.
      chain postrouting {
        type nat hook postrouting priority srcnat;
        oifname "lo" ct status dnat meta l4proto { tcp, udp } th dport { 5353, 8853, 10080, 10443 } meta nfproto ipv4 snat ip to 127.0.0.1
        oifname "lo" ct status dnat meta l4proto { tcp, udp } th dport { 5353, 8853, 10080, 10443 } meta nfproto ipv6 snat ip6 to ::1
      }
    '';
  };

  networking.nftables.tables.wg-clients = {
    family = "ip";
    content = ''
      chain postrouting {
        type nat hook postrouting priority srcnat;
        oifname "wg-home-vpn" ip saddr != 10.1.1.0/24 masquerade
      }
    '';
  };

  networking.nftables.tables.wg-rimo = disabled // {
    family = "inet";
    content = ''
      chain forward {
        type filter hook forward priority filter - 1;
        iifname "wg-rimo" ip6 daddr . tcp dport { ${mkIpv6Address "victoriametrics" 50} . 8428, ${mkIpv6Address "victorialogs" 50} . 9428 } accept
        iifname "wg-rimo" drop
      }
      chain postrouting {
        type nat hook postrouting priority srcnat;
        iifname "wg-rimo" oifname "wg-ipv6" masquerade
      }
    '';
  };

  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "net.ipv6.conf.all.forwarding" = 1;
  };

  systemd.services = genAttrs' [ "adguardhome" "postgresql-del-primary" "znc" ] (
    name:
    nameValuePair "container@${name}" rec {
      after = [
        "network-online.target"
        "wg-quick-wg-home-vpn.service"
      ];
      wants = after;
    }
  );

  environment.systemPackages = [ pkgs.wireguard-tools ];

  users.users.ishan.extraGroups = [ "homelab-share-dl" ];

  system.stateVersion = "26.05";
}

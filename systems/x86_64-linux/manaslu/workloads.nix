{ lib, namespace }: with lib.${namespace};
{
  tailscale = {
    advertiseRoutes = [ ];
    encryptState = false;
  };

  postgresql-del-primary = enabled // {
    monitor = {
      group = "DEL";
      name = "PostgreSQL Primary";
    };
    volumes = [ "postgresql-del-primary" ];
    networking.hostNetwork = true;
    runtimeId = 36934;
    authentication = ''
      host all all 127.0.0.1/32 scram-sha-256
      host replication replica 10.1.1.0/24 scram-sha-256
    '';
    settings = {
      listen_addresses = "127.0.0.1,10.1.1.3";
      shared_buffers = "128MB";
      effective_cache_size = "1GB";
      random_page_cost = 1.1;
      wal_level = "replica";
      max_wal_senders = 10;
      max_slot_wal_keep_size = "1GB";
      wal_compression = "zstd";
      checkpoint_timeout = "30min";
      timezone = "Asia/Kolkata";
    };
  };
  caddy = enabled // {
    networking = {
      hostNetwork = true;
      endpoints = {
        http.port = 10080;
        https = {
          port = 10443;
          transport = "tcp-and-udp";
        };
      };
    };
    runtimeId = 30352;
    configFile = "secrets/caddy/delhi.json";
    shares = [ "dl" ];
    monitor = {
      endpoint = "http";
      group = "DEL";
      name = "Public Proxy IPv4";
    };
  };
  adguardhome = enabled // {
    monitor = {
      name = "Public DNS";
      group = "DEL";
      endpoint = "tls";
      protocol = "tls";
      address = "dns.vax.ovh";
      client = {
        dns-resolver = "tcp://1.1.1.1:53";
        network = "ip4";
      };
      conditions = [
        "[CONNECTED] == true"
        "[CERTIFICATE_EXPIRATION] > 96h"
        # "[IP] == 139.84.164.110"
      ];
    };
    networking = {
      hostNetwork = true;
      endpoints = {
        dns = {
          port = 5353;
          transport = "tcp-and-udp";
        };
        tls = {
          port = 8853;
          transport = "tcp-and-udp";
        };
        https.port = 8443;
        web = {
          port = 1030;
          expose = false;
        };
      };
    };
    runtimeId = 30373;
    configFile = "secrets/adguardhome/delhi.yml";
    certificates = [ "adguard-home" ];
  };
  gatus = enabled // {
    networking.hostNetwork = true;
    runtimeId = 36924;
    database = {
      instance = "postgresql-del-primary";
      name = "gatus";
    };
    envFile = "secrets/gatus/delhi.env";
    endpointsFile = "secrets/gatus/delhi.yml";
    hostChecks = true;
  };
  vaultwarden = enabled // {
    monitor.group = "DEL";
    volumes = [ "vaultwarden" ];
    networking.hostNetwork = true;
    runtimeId = 30390;
    database = {
      instance = "postgresql-del-primary";
      name = "vaultwarden";
    };
  };
  freshrss = enabled // {
    monitor.group = "DEL";
    volumes = [ "freshrss" ];
    networking.hostNetwork = true;
    runtimeId = 30391;
    database = {
      instance = "postgresql-del-primary";
      name = "freshrss";
    };
    baseUrl = "https://rss.ishanjain.me";
  };
  bird = enabled // {
    config = builtins.readFile ./bird.conf;
    secretFile = "secrets/bgp/del.vultr.password";
  };
  znc = enabled // {
    monitor.group = "DEL";
    volumes = [ "znc" ];
    runtimeId = 30392;
    networking.hostNetwork = true;
  };
  wireguard = enabled // {
    interfaces = {
      wg-home-vpn = enabled // {
        configFile = "secrets/wireguard/del-home-vpn.conf";
        listenPort = 51820;
      };
      wg-ipv6 = enabled // {
        configFile = "secrets/wireguard/del-ipv6.conf";
        listenPort = 51377;
      };
      wg-rimo = disabled // {
        configFile = "secrets/wireguard/del-ams.conf";
        listenPort = 51378;
      };
      wg-route64 = enabled // {
        configFile = "secrets/wireguard/del-route64.conf";
      };
    };
  };
}

{ lib, namespace }: with lib.${namespace};
{
  postgresql-home-primary = enabled // {
    monitor.name = "PostgreSQL Primary";
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      internet = false;
      endpoints.postgres.from = [
        "airtrail"
        "attic"
        "atuin"
        "authelia"
        "bazarr"
        "bazarr-4k"
        "garmin-sync"
        "gitea"
        "grafana"
        "home-assistant"
        "huawei-sms"
        "koito"
        "lidarr"
        "lldap"
        "mathesar"
        "paperless"
        "prowlarr"
        "radarr"
        "radarr-4k"
        "seerr"
        "sonarr"
        "sonarr-4k"
        "stalwart"
        "tracearr"
        "windmill"
      ];
    };
    runtimeId = 36932;
    volumes = [ "postgresql-home-primary" ];
    resources = {
      CPUQuota = "400%";
      MemoryMax = "4G";
      TasksMax = 1024;
    };
    extensions = [ "timescaledb" ];
    maintainers = [
      "lidarr"
      "prowlarr"
      "radarr"
      "radarr4k"
      "sonarr"
      "sonarr4k"
    ];
    authentication = ''
      host all all 2a0a:6040:4004:50::/64 scram-sha-256
      host all ishan 2a0a:6040:4004:10::/64 scram-sha-256
    '';
    settings = {
      max_connections = 200;
      shared_buffers = "1GB";
      effective_cache_size = "3GB";
      work_mem = "8MB";
      maintenance_work_mem = "512MB";
      dynamic_shared_memory_type = "posix";
      effective_io_concurrency = 256;
      max_worker_processes = 24;
      max_parallel_workers_per_gather = 2;
      max_parallel_workers = 4;
      wal_buffers = "16MB";
      wal_level = "replica";
      max_wal_senders = 10;
      wal_keep_size = "128MB";
      checkpoint_completion_target = 0.9;
      max_wal_size = "1GB";
      min_wal_size = "512MB";
      random_page_cost = 1.1;
      default_statistics_target = 100;
      max_locks_per_transaction = 2048;
      autovacuum_worker_slots = 8;
      autovacuum_max_workers = 4;
      autovacuum_naptime = 10;
      default_toast_compression = "lz4";
      datestyle = "iso, mdy";
      timezone = "Asia/Kolkata";
      log_timezone = "Asia/Kolkata";
      default_text_search_config = "pg_catalog.english";
      shared_preload_libraries = "timescaledb";
      "timescaledb.max_background_workers" = 12;
    };
  };

  postgresql-del-mirror = enabled // {
    monitor.name = "PostgreSQL Secondary";
    networking = {
      vlans = [ 50 ];
      internet = false;
      endpoints.postgres.from = [ "grafana" ];
    };
    runtimeId = 36933;
    volumes = [ "postgresql-del-mirror" ];
    resources = {
      CPUQuota = "200%";
      MemoryMax = "2G";
      TasksMax = 512;
    };
    replicaOf = "10.1.1.3";
    authentication = ''
      host all all 10.0.50.0/24 scram-sha-256
      host all ishan 10.0.10.0/24 scram-sha-256
      host crowdsec crowdsec 2a0a:6040:4004:50::/64 scram-sha-256
    '';
    settings = {
      max_connections = 100;
      shared_buffers = "128MB";
      random_page_cost = 1.1;
      dynamic_shared_memory_type = "posix";
      wal_level = "replica";
      wal_compression = true;
      max_wal_size = "1GB";
      min_wal_size = "80MB";
      datestyle = "iso, mdy";
      timezone = "Asia/Kolkata";
      log_timezone = "Asia/Kolkata";
      default_text_search_config = "pg_catalog.english";
    };
  };

  karakeep = enabled // {
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 30348;
    volumes = [
      "karakeep"
      "karakeep-meilisearch"
    ];
  };

  attic = enabled // {
    database.instance = "postgresql-home-primary";
    monitor.name = "Nix Cache";
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      internet = false;
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 30403;
  };

  bentopdf = enabled // {
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      internet = false;
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 50715;
  };

  tracearr = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "tracearr";
    };
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      internet = false;
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 30342;
  };

  omada = enabled // {
    monitor.name = "Omada Controller";
    networking = {
      vlans = [ 99 ];
      internet = false;
      endpoints = {
        adopt-v1.from = [ "@mgmt" ];
        app-discovery.from = [ "@mgmt" ];
        device-monitor.from = [ "@mgmt" ];
        discovery.from = [ "@mgmt" ];
        manager-v1.from = [ "@mgmt" ];
        manager-v2.from = [ "@mgmt" ];
        olt-discovery.from = [ "@mgmt" ];
        portal-https.from = [ "@mgmt" ];
        rtty.from = [ "@mgmt" ];
        transfer-v2.from = [ "@mgmt" ];
        upgrade-v1.from = [ "@mgmt" ];
        web-http.from = [ "@mgmt" ];
        web-https.from = [
          "@mgmt"
          "caddy"
        ];
      };
    };
    runtimeId = 30349;
    volumes = [ "omada" ];
  };

  prowlarr = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "prowlarr-main";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "radarr"
        "radarr-4k"
        "sonarr"
        "sonarr-4k"
        "lidarr"
      ];
    };
    runtimeId = 30350;
  };

  radarr = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "radarrmain";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "prowlarr"
        "bazarr"
        "unpackerr"
        "seerr"
      ];
    };
    runtimeId = 30354;
    shares = [ "wd-4tb" ];
  };

  sonarr = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "sonarrmain";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "prowlarr"
        "bazarr"
        "unpackerr"
        "seerr"
      ];
    };
    runtimeId = 30355;
    shares = [ "wd-4tb" ];
  };

  radarr-4k = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "radarr4kmain";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "prowlarr"
        "bazarr-4k"
        "unpackerr"
        "seerr"
      ];
    };
    runtimeId = 30366;
    shares = [
      "wd-4tb"
      "media"
    ];
  };

  sonarr-4k = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "sonarr4kmain";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "prowlarr"
        "bazarr-4k"
        "unpackerr"
        "seerr"
      ];
    };
    runtimeId = 30367;
    shares = [
      "wd-4tb"
      "media"
    ];
  };

  bazarr = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "bazarr";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 30356;
    volumes = [ "bazarr" ];
    shares = [ "wd-4tb" ];
  };

  bazarr-4k = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "bazarr4k";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 30368;
    volumes = [ "bazarr-4k" ];
    shares = [
      "wd-4tb"
      "media"
    ];
  };

  lidarr = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "lidarrmain";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "prowlarr"
        "unpackerr"
      ];
    };
    runtimeId = 30358;
    shares = [ "music" ];
  };

  unpackerr = enabled // {
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      internet = false;
    };
    runtimeId = 30359;
    shares = [
      "wd-4tb"
      "media"
    ];
  };

  qbittorrent = enabled // {
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "radarr"
        "radarr-4k"
        "sonarr"
        "sonarr-4k"
        "lidarr"
      ];
    };
    runtimeId = 30361;
    volumes = [ "qbittorrent" ];
    shares = [
      "wd-4tb"
      "media"
    ];
  };

  jellyfin = enabled // {
    networking = {
      vlans = [ 50 ];
      endpoints = {
        web.from = [
          "caddy"
          "seerr"
          "tracearr"
          "netflector"
          "koito"
          "@all_lan"
        ];
        ssdp.from = [
          "@all_lan"
          "@link-local"
        ];
      };
    };
    runtimeId = 30360;
    volumes = [ "jellyfin" ];
    shares = [
      "wd-4tb"
      "media"
      "music"
    ];
    devices = [ "render" ];
  };

  gitea = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "gitea";
    };
    networking = {
      vlans = [ 50 ];
      endpoints = {
        web.from = [
          "caddy"
          "gitea-runner"
          "openvscode-server"
        ];
        # null: not firewalled, reachable from anywhere
        ssh.from = null;
      };
    };
    runtimeId = 36930;
    volumes = [ "gitea" ];
  };

  victoriametrics = enabled // {
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      internet = false;
      endpoints.web.from = [
        "grafana"
        "telegraf-snmp"
        "vlan50-debug"
        "@mgmt"
        "@manaslu"
      ];
    };
    runtimeId = 36929;
    volumes = [ "victoriametrics" ];
  };

  victorialogs = enabled // {
    networking = {
      vlans = [
        50
        99
      ];
      mode = "ipv6";
      internet = false;
      endpoints.web.from = [
        "grafana"
        "alloy-syslog"
        "vlan50-debug"
        "@mgmt"
        "@manaslu"
      ];
    };
    runtimeId = 36935;
    volumes = [ "victorialogs" ];
  };

  grafana = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "grafana";
    };
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 31918;
    volumes = [ "grafana" ];
  };

  paperless = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "paperless";
    };
    networking = {
      vlans = [ 50 ];
      mode = "ipv6";
      internet = false;
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 30387;
    volumes = [ "paperless" ];
  };

  samba = enabled // {
    monitor.name = "NAS";
    networking = {
      vlans = [ 50 ];
      internet = false;
      endpoints = {
        smb.from = [
          "@lan"
          "@trusted"
          "@vpn"
        ];
        wsdd-discovery.from = [
          "@all_lan"
          "@link-local"
        ];
        wsdd-http.from = [
          "@all_lan"
          "@link-local"
        ];
      };
    };
    runtimeId = 30363;
    shares = [
      "ishan"
      "yogesh"
      "suman"
      "deshna"
      "music"
      "wd-4tb"
      "shared"
      "emeraldbackups"
      "asterisk-data"
    ];
  };

  caddy = enabled // {
    monitor.name = "Ingress Proxy IPv4";
    networking = {
      vlans = [
        50
        140
      ];
      endpoints = {
        # null: not firewalled, reachable from anywhere
        http.from = null;
        https.from = null;
        healthcheck.from = [
          "@all_lan"
          "@manaslu"
        ];
      };
    };
    runtimeId = 30352;
    configFile = "secrets/caddy/home.json";
  };

  adguardhome = enabled // {
    monitor = {
      name = "Home DNS";
      endpoint = "tls";
      protocol = "tls";
      client.insecure = true;
      conditions = [
        "[CONNECTED] == true"
        "[CERTIFICATE_EXPIRATION] > 96h"
      ];
    };
    networking = {
      vlans = [ 99 ];
      endpoints = {
        dns = {
          port = 53;
          transport = "tcp-and-udp";
          from = [
            "@all_lan"
            "@manaslu"
            "@vpn"
          ];
        };
        tls = {
          port = 853;
          transport = "tcp-and-udp";
          from = [
            "@all_lan"
            "@manaslu"
          ];
        };
        https = {
          port = 443;
          from = [
            "@all_lan"
            "@manaslu"
          ];
        };
        web = {
          port = 80;
          expose = true;
          from = [ "caddy" ];
        };
      };
    };
    runtimeId = 30373;
    configFile = "secrets/adguardhome/home.yaml";
    certificates = [ "adguard-home" ];
  };

  asterisk = enabled // {
    networking = {
      vlans = [
        140
        50
      ];
      endpoints = {
        sip-tcp.from = [
          "@vlan140"
          "@vpn"
          "@jio"
        ];
        sip-udp.from = [
          "@vlan140"
          "@vpn"
          "@jio"
        ];
        metrics.from = [
          "@vlan140"
          "victoriametrics"
          "victorialogs"
        ];
      };
    };
    runtimeId = 30362;
    shares = [ "asterisk-data" ];
  };

  lldap = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "ldap";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.ldap.from = [
        "authelia"
        "grafana"
        "jellyfin"
        "stalwart"
      ];
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 25457;
  };

  authelia = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "authelia";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "@manaslu"
      ];
    };
    runtimeId = 20001;
  };

  stalwart = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "stalwart";
    };
    networking = {
      vlans = [ 50 ];
      endpoints = {
        # null: not firewalled, reachable from anywhere
        smtp.from = null;
        http.from = [ "caddy" ];
      };
    };
    runtimeId = 30364;
    volumes = [ "stalwart" ];
    certificates = [ "mail-home" ];
  };

  windmill = enabled // {
    database = {
      instance = "postgresql-home-primary";
      name = "windmill";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [ "caddy" ];
    };
    runtimeId = 30353;
  };

  gatus = enabled // {
    networking = {
      vlans = [
        50
        10
        99
        70
        140
      ];
      endpoints.web.from = [
        "caddy"
        "@manaslu"
      ];
    };
    runtimeId = 36924;
    database = {
      instance = "postgresql-home-primary";
      name = "gatus";
    };
    envFile = "secrets/gatus/home.env";
    endpointsFile = "secrets/gatus/home.yml";
  };

  vlan10-debug = enabled // {
    networking.vlans = [ 10 ];
    runtimeId = 31010;
  };

  vlan20-debug = enabled // {
    networking.vlans = [ 20 ];
    runtimeId = 31020;
  };

  vlan30-debug = enabled // {
    networking.vlans = [ 30 ];
    runtimeId = 31030;
  };

  vlan40-debug = enabled // {
    networking.vlans = [ 40 ];
    runtimeId = 31040;
  };

  vlan50-debug = enabled // {
    networking.vlans = [ 50 ];
    runtimeId = 31050;
  };

  vlan99-debug = enabled // {
    networking.vlans = [ 99 ];
    runtimeId = 31099;
  };

  vlan140-debug = enabled // {
    networking.vlans = [ 140 ];
    runtimeId = 31140;
  };

  vlan150-debug = enabled // {
    networking.vlans = [ 150 ];
    runtimeId = 31150;
  };

  vlan160-debug = enabled // {
    networking.vlans = [ 160 ];
    runtimeId = 31160;
  };

  seerr = enabled // {
    monitor.name = "Jellyseerr";
    database = {
      instance = "postgresql-home-primary";
      name = "jellyseerr";
    };
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "tracearr"
      ];
    };
    runtimeId = 30340;
  };

  alloy-syslog = enabled // {
    monitor.name = "Syslog";
    networking = {
      vlans = [
        50
        99
      ];
      internet = false;
      endpoints = {
        omada.from = [ "@mgmt" ];
        rfc3164.from = [ "@mgmt" ];
        rfc5424.from = [ "@mgmt" ];
      };
    };
    runtimeId = 30346;
  };

  telegraf-snmp = enabled // {
    networking = {
      vlans = [
        50
        99
      ];
      internet = false;
    };
    runtimeId = 36931;
  };

  koito = enabled // {
    database.instance = "postgresql-home-primary";
    networking = {
      vlans = [ 50 ];
      endpoints.web.from = [
        "caddy"
        "jellyfin"
      ];
    };
    runtimeId = 30402;
  };

  restic-server = enabled // {
    networking = {
      vlans = [ 99 ];
      mode = "ipv6";
      internet = false;
      endpoints.web.from = [
        "@mgmt"
        "@manaslu"
      ];
    };
    shares = [ "homelab-backups" ];
    runtimeId = 30401;
  };

}

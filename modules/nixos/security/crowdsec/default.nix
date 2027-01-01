{
  config,
  lib,
  namespace,
  ...
}:
with lib;
with lib.${namespace};
let
  cfg = config.${namespace}.security.crowdsec;
  databaseEnv = config.sops.secrets.crowdsec-database.path;

  journal = filters: {
    source = "journalctl";
    journalctl_filter = filters;
    labels.type = "syslog";
  };
in
{
  options.${namespace}.security.crowdsec.enable =
    mkEnableOption "CrowdSec, blocking abusive clients with the nftables bouncer";

  config = mkIf cfg.enable {
    services.crowdsec = enabled // {
      autoUpdateService = true;
      hub.collections = [
        "crowdsecurity/linux"
        "crowdsecurity/sshd"
        "crowdsecurity/caddy"
      ];
      settings = {
        config = {
          api.server = {
            listen_uri = "localhost:8090";
            online_client.credentials_path = "/var/lib/crowdsec/data/online_api_credentials.yaml";
          };
          prometheus = {
            enabled = true;
            level = "full";
            listen_addr = "localhost";
            listen_port = 6060;
          };
          db_config = {
            type = "postgresql";
            host = "localhost";
            port = 5432;
            user = "crowdsec";
            password = "\${CROWDSEC_DB_PASSWORD}";
            db_name = "crowdsec";
            sslmode = "disable";
          };
        };
        acquisitions = [
          (journal [ "SYSLOG_IDENTIFIER=sshd-session" ])
          (journal [
            "--directory=/var/lib/nixos-containers/caddy/var/log/journal"
            "_SYSTEMD_UNIT=caddy.service"
          ])
        ];
        parsers.s02Enrich = [
          {
            name = "homelab/whitelist";
            description = "Never block homelab networks";
            whitelist = {
              reason = "homelab network";
              cidr = [
                "2a0a:6040:4000::/40"
                "10.0.0.0/16"
                "10.1.0.0/16"
              ];
            };
          }
        ];
      };
    };

    sops.secrets.crowdsec-database = {
      sopsFile = repoFile "secrets/crowdsec/database.env";
      format = "dotenv";
      key = "";
      restartUnits = [ "crowdsec.service" ];
    };

    systemd.services = {
      crowdsec-setup = {
        after = [ "container@postgresql-del-primary.service" ];
        requires = [ "container@postgresql-del-primary.service" ];
        serviceConfig.EnvironmentFile = databaseEnv;
      };
      crowdsec.serviceConfig = {
        EnvironmentFile = databaseEnv;
        AmbientCapabilities = [ "CAP_DAC_READ_SEARCH" ];
        CPUQuota = "50%";
        MemoryHigh = "384M";
        MemoryMax = "512M";
      };
      crowdsec-firewall-bouncer-register.serviceConfig = {
        EnvironmentFile = databaseEnv;
        RestrictAddressFamilies = mkForce [
          "AF_INET"
          "AF_INET6"
        ];
      };
    };

    services.crowdsec-firewall-bouncer = enabled;
  };
}

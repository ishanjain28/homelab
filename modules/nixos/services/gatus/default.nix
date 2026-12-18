{
  config,
  lib,
  namespace,
  pkgs,
  ...
}:
with lib;
with lib.${namespace};
let
  srv = config.${namespace}.services;
  cfg = srv.gatus;
  containerSecretPath = "/run/container-secrets/gatus.env";
  configDir = "/run/gatus";
in
{
  options.${namespace}.services.gatus =
    mkServiceOptions {
      name = "gatus";
      description = "Monitoring service for homelab";
      endpoints.web.port = 8080;
    }
    // {
      envFile = mkOption { type = types.nonEmptyStr; };
      endpointsFile = mkOption { type = types.nonEmptyStr; };
      hostChecks = mkBoolOpt false "Whether this instance pings every fleet host.";
    };

  config = mkIf cfg.enable (mkMerge [
    {
      services.gatus = {
        settings = {
          web = {
            address = "[::]";
            port = cfg.networking.endpoints.web.port;
          };

          ui = {
            title = "Health Dashboard";
            header = "Ishan's Homelab Status";
            description = "Status of my infra in Delhi & at Home";
            logo = "\${GATUS_ASSETS_URL}/homelab-icon.svg";
            favicon = {
              default = "\${GATUS_ASSETS_URL}/homelab-icon-32.png";
              size16x16 = "\${GATUS_ASSETS_URL}/homelab-icon-16.png";
              size32x32 = "\${GATUS_ASSETS_URL}/homelab-icon-32.png";
            };
            default-sort-by = "name";
          };

          maintenance = {
            start = "04:00";
            duration = "15m";
            timezone = timeZone;
            every = [ "Wednesday" ];
          };

          storage = {
            type = "postgres";
            caching = true;
            path = "\${POSTGRES_URL}";
            maximum-number-of-results = 20160;
            maximum-number-of-events = 2000;
          };

          alerting = {
            telegram = {
              token = "\${TELEGRAM_BOT_TOKEN}";
              id = "\${TELEGRAM_CHAT_ID}";
            };
            pushover = {
              application-token = "\${PUSHOVER_APPLICATION_TOKEN}";
              user-key = "\${PUSHOVER_USER_KEY}";
              default-alert = {
                description = "healthcheck failed";
                send-on-resolved = true;
                failure-threshold = 2;
                success-threshold = 2;
              };
            };
          };
        };
      };
    }

    {
      containers.gatus.bindMounts."${configDir}/config.yaml" = {
        hostPath = "${config.services.gatus.configFile}";
        isReadOnly = true;
      };
    }

    (mkSingleServiceContainer {
      service = cfg;
      resources = {
        CPUQuota = "100%";
        MemoryMax = "256M";
        TasksMax = 256;
      };
      package = pkgs.gatus;
      secrets = {
        env = {
          file = cfg.envFile;
          format = "dotenv";
          mountPath = containerSecretPath;
        };
        endpoints = {
          file = cfg.endpointsFile;
          format = "yaml";
          mountPath = "${configDir}/endpoints.yaml";
        };
      };
      environment = {
        GATUS_CONFIG_PATH = configDir;
        GATUS_LOG_LEVEL = "WARN";
      };
      serviceConfig = {
        StateDirectory = "gatus";
        EnvironmentFile = containerSecretPath;
      };
    })
  ]);
}

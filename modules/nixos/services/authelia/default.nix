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
  cfg = srv.authelia;
  containerConfPath = "/run/container-secrets/authelia.yml";

  # Authelia will not follow symlinks outside of assets directory so files need to be copied.
  assets = pkgs.runCommand "authelia-assets" { } ''
    install -D -m 0444 ${repoFile "assets/icons/logo.png"} $out/logo.png
    install -D -m 0444 ${repoFile "assets/icons/favicon.ico"} $out/favicon.ico
  '';
in
{
  options.${namespace}.services.authelia = mkServiceOptions {
    name = "authelia";
    description = "Authelia authentication and authorization server";
    endpoints.web.port = 9091;
    monitor = enabled // {
      endpoint = "web";
      protocol = "http";
      path = "/api/health";
      conditions = [
        "[STATUS] == 200"
        "[BODY].status == OK"
      ];
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      homelab.services.authelia.runtimeUser = {
        name = mkDefault "authelia-main";
        group = mkDefault "authelia-main";
      };
    }

    (mkServiceContainer {
      service = cfg;
      databaseUnits = [ "authelia-main" ];
      secrets = {
        conf = {
          file = "secrets/authelia.yml";
          format = "yaml";
          mountPath = containerConfPath;
        };
      };
      resources = {
        CPUQuota = "400%";
        MemoryMax = "512M";
        TasksMax = 256;
      };

      containerConfig = {
        services.authelia.instances.main = enabled // {
          settingsFiles = [ containerConfPath ];
          secrets.manual = true;
          environmentVariables = {
            AUTHELIA_SERVER_ADDRESS = "tcp://0.0.0.0:${toString cfg.networking.endpoints.web.port}";
            AUTHELIA_SERVER_TIMEOUTS_IDLE = "3m";
            AUTHELIA_SERVER_TIMEOUTS_READ = "3m";
            AUTHELIA_SERVER_ASSET_PATH = "${assets}/";
          };
        };

        services.redis.servers."" = enabled // {
          settings = {
            protected-mode = "yes";
            maxmemory = "256mb";
            maxmemory-policy = "allkeys-lru";
            appendonly = "no";
          };
        };
      };
    })
  ]);
}

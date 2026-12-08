{
  config,
  lib,
  namespace,
  ...
}:
with lib;
with lib.${namespace};
let
  srv = config.${namespace}.services;
  cfg = srv.paperless;
  environmentFile = "/run/container-secrets/paperless.env";
in
{
  options.${namespace}.services.paperless = mkServiceOptions {
    name = "paperless";
    description = "Paperless-ngx document management";
    endpoints.web.port = 8000;
    monitor = enabled // {
      endpoint = "web";
      protocol = "http";
      path = "/accounts/login/";
    };
  };

  config = mkIf cfg.enable (mkServiceContainer {
    service = cfg;
    databaseUnits = [
      "paperless-web"
      "paperless-task-queue"
      "paperless-scheduler"
      "paperless-consumer"
    ];

    secrets.env = {
      file = "secrets/paperless.env";
      format = "dotenv";
      mountPath = environmentFile;
    };

    resources = {
      CPUQuota = "400%";
      MemoryMax = "3G";
      TasksMax = 1024;
    };

    containerConfig = {
      services.redis.servers.paperless.logLevel = "warning";

      services.paperless = enabled // {
        user = cfg.runtimeUser.name;
        address = "::";
        port = cfg.networking.endpoints.web.port;
        inherit environmentFile;
        settings = {
          PAPERLESS_DBENGINE = "postgresql";
          PAPERLESS_DBNAME = cfg.database.name;
          PAPERLESS_DBUSER = cfg.database.name;
          PAPERLESS_TIME_ZONE = "Asia/Kolkata";
          PAPERLESS_OCR_LANGUAGE = "eng";
          PAPERLESS_TRASH_DIR = "/var/lib/paperless/trash";
          PAPERLESS_CONSUMER_RECURSIVE = true;
          PAPERLESS_ENABLE_HTTP_REMOTE_USER = true;
        };
      };
    };
  });
}

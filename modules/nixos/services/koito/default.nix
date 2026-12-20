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
  cfg = config.${namespace}.services.koito;
  envPath = "/run/container-secrets/koito.env";
in
{
  options.${namespace}.services.koito = mkServiceOptions {
    name = "koito";
    description = "Koito music listening stats";
    endpoints.web.port = 4110;
    monitor = enabled // {
      endpoint = "web";
      protocol = "http";
      path = "/apis/web/v1/health";
    };
  };

  config = mkIf cfg.enable (mkSingleServiceContainer {
    service = cfg;
    package = pkgs.${namespace}.koito;
    exec = "/bin/koito";
    secrets.env = {
      file = "secrets/koito.env";
      format = "dotenv";
      mountPath = envPath;
    };
    resources = {
      CPUQuota = "200%";
      MemoryMax = "1024M";
      TasksMax = 256;
    };
    environment = {
      KOITO_LISTEN_PORT = toString cfg.networking.endpoints.web.port;
      KOITO_CONFIG_DIR = "/var/lib/koito";
      KOITO_FORCE_TZ = timeZone;
      KOITO_DEFAULT_PERIOD = "year";
      KOITO_JELLYFIN_URL = "http://jellyfin:8080";
      KOITO_JELLYFIN_USER = "ishan";
    };
    serviceConfig = {
      EnvironmentFile = envPath;
      StateDirectory = "koito";
      StateDirectoryMode = "0700";
    };
  });
}

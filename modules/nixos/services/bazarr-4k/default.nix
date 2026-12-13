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
  cfg = srv.bazarr-4k;
  settingsPath = "/run/container-secrets/bazarr-4k.yml";
in
{
  options.${namespace}.services.bazarr-4k = mkServiceOptions {
    name = "bazarr-4k";
    description = "Bazarr 4K subtitle manager";
    endpoints.web.port = 6767;
    monitor = enabled // {
      endpoint = "web";
      protocol = "http";
      path = "/ping";
    };
  };

  config = mkIf cfg.enable (mkServiceContainer {
    service = cfg;
    databaseUnits = [ "bazarr" ];
    serviceProfiles.bazarr = "default";
    secrets.config = {
      file = "secrets/bazarr-4k.yml";
      format = "yaml";
      mountPath = settingsPath;
    };
    resources = {
      CPUQuota = "200%";
      MemoryMax = "2G";
      TasksMax = 512;
    };

    containerConfig = {
      services.bazarr = enabled // {
        settings.general.port = cfg.networking.endpoints.web.port;
        user = cfg.runtimeUser.name;
        group = cfg.runtimeUser.group;
      };

      systemd.services.bazarr = {
        preStart = "install -Dm600 ${settingsPath} /var/lib/bazarr/config/config.yaml";
        serviceConfig.UMask = "0007";
      };
    };
  });
}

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
  cfg = srv.attic;
  environmentFile = "/run/container-secrets/attic.env";
in
{
  options.${namespace}.services.attic = mkServiceOptions {
    name = "attic";
    description = "Attic Nix binary cache";
    endpoints.web.port = 8080;
    monitor = enabled // {
      endpoint = "web";
      protocol = "http";
    };
  };

  config = mkIf cfg.enable (mkServiceContainer {
    service = cfg;
    databaseUnits = [ "atticd" ];
    resources = {
      CPUQuota = "200%";
      MemoryMax = "1G";
      TasksMax = 512;
    };
    secrets.env = {
      file = "secrets/attic.env";
      format = "dotenv";
      mountPath = environmentFile;
    };
    containerConfig = {
      services.atticd = enabled // {
        inherit environmentFile;
        user = cfg.runtimeUser.name;
        group = cfg.runtimeUser.group;
        settings = {
          listen = "[::]:${toString cfg.networking.endpoints.web.port}";
          database = mkForce { };
          garbage-collection.default-retention-period = "14 days";
        };
      };
      systemd.services.atticd.serviceConfig.DynamicUser = mkForce false;
    };
  });
}

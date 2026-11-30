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
  cfg = config.${namespace}.services.restic-server;
  share = config.${namespace}.shares.${head cfg.shares};
in
{
  options.${namespace}.services.restic-server = mkServiceOptions {
    name = "restic-server";
    description = "Restic REST server storing other hosts' backups in its share";
    endpoints.web.port = 8000;
  };

  config = mkIf cfg.enable (mkSingleServiceContainer {
    service = cfg;
    resources = {
      CPUQuota = "200%";
      MemoryMax = "512M";
      TasksMax = 256;
    };
    command = "${getExe pkgs.restic-rest-server} --listen [::]:${toString cfg.networking.endpoints.web.port} --path ${share.hostPath} --no-auth";
  });
}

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
  secret = key: {
    sopsFile = repoFile "secrets/nix-cache.yaml";
    inherit key;
  };
in
{
  config = mkIf config.${namespace}.secrets.enable {
    sops.secrets = {
      nix-cache-conf = secret "nix-conf";
      nix-cache-netrc = secret "netrc" // {
        path = "/etc/nix/netrc";
      };
      nix-cache-attic = secret "attic-config" // {
        path = "/etc/attic/config.toml";
        restartUnits = [ "attic-watch-store.service" ];
      };
    };

    nix = {
      extraOptions = "!include ${config.sops.secrets.nix-cache-conf.path}";
      settings.extra-trusted-public-keys = [ "homelab:K3HipdL9aJ3DU0h9L6aaf0xIvddEf3rnXosdwM0NMwI=" ];
    };

    systemd.services.attic-watch-store = {
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      environment.XDG_CONFIG_HOME = "/etc";
      serviceConfig = {
        ExecStart = "${getExe' pkgs.attic-client "attic"} watch-store homelab";
        Restart = "always";
        RestartSec = "30s";
      };
    };
  };
}

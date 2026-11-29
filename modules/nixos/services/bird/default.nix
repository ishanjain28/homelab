{
  config,
  lib,
  pkgs,
  namespace,
  ...
}:
with lib.${namespace};
let
  cfg = config.${namespace}.services.bird;
  secret = config.sops.secrets.bird-config;
in
{
  options.${namespace}.services.bird = with lib; {
    enable = mkEnableOption "BIRD BGP routing daemon";
    package = mkPackageOption pkgs "bird3" { };
    config = mkOption {
      type = types.lines;
      description = "BIRD configuration.";
    };
    secretFile = mkOpt (types.nullOr types.str) null "Secret file included before the configuration.";
  };
  config = lib.mkIf cfg.enable {
    sops.secrets.bird-config = lib.mkIf (cfg.secretFile != null) {
      sopsFile = repoFile cfg.secretFile;
      format = "binary";
      owner = "bird";
      group = "bird";
      mode = "0400";
      restartUnits = [ "bird.service" ];
    };
    services.bird = enabled // {
      inherit (cfg) package;
      config = ''
        ${lib.optionalString (cfg.secretFile != null) ''include "${secret.path}";''}
        ${cfg.config}
      '';
      checkConfig = false;
    };
  };
}

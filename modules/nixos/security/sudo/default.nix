{
  config,
  lib,
  namespace,
  ...
}:
with lib;
with lib.${namespace};
let
  cfg = config.${namespace}.security.sudo;
  origin = "pam://ishanjain.me";
  agentAuth = {
    security.sudo-rs = enabled // {
      execWheelOnly = true;
    };
    security.pam.rssh = enabled;
    security.pam.services.sudo.rssh = true;
  };
in
{
  options.${namespace}.security.sudo = {
    enable = mkEnableOption "sudo-rs with ssh-agent and YubiKey authentication";
    u2f = mkBoolOpt true "Accept a locally plugged in YubiKey and its PIN in place of the password";
  };

  options.containers = mkOption {
    type = types.attrsOf (types.submodule { config.config = mkIf cfg.enable agentAuth; });
  };

  config = mkIf cfg.enable (mkMerge [
    agentAuth
    (mkIf cfg.u2f {
      sops.secrets.u2f-keys = {
        sopsFile = repoFile "secrets/users/u2f-keys";
        format = "binary";
      };

      security.pam.u2f = enabled // {
        settings = {
          authfile = config.sops.secrets.u2f-keys.path;
          inherit origin;
          appid = origin;
          pinverification = 1;
          cue = true;
        };
      };
      security.pam.services.sshd.u2fAuth = false;
    })
  ]);
}

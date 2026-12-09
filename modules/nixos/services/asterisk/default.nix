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
  cfg = srv.asterisk;
in
{
  options.${namespace}.services.asterisk = mkServiceOptions {
    name = "asterisk";
    description = "Asterisk SIP PBX";
    endpoints = {
      sip-udp = {
        port = 5060;
        transport = "udp";
      };
      sip-tcp.port = 5060;
      metrics.port = 8088;
    };
    monitor = enabled // {
      endpoint = "metrics";
      protocol = "http";
      path = "/metrics";
      conditions = [
        "[STATUS] == 200"
        ''[BODY] == pat(*asterisk_pjsip_outbound_registration_status{eid=*,username=*,domain=*,channel_type="PJSIP"} 1*)''
      ];
    };
  };

  config = mkIf cfg.enable (mkServiceContainer {
    service = cfg;
    secrets =
      genAttrs
        [
          "cdr"
          "cdr_custom"
          "extensions"
          "indications"
          "logger"
          "modules"
          "musiconhold"
          "pjsip"
          "pjsip_jio"
          "rtp"
        ]
        (name: {
          file = "secrets/asterisk.yaml";
          format = "yaml";
          key = "${name}.conf";
          mountPath = "/etc/asterisk/${name}.conf";
        });

    resources = {
      CPUQuota = "200%";
      MemoryMax = "256M";
      TasksMax = 1024;
    };

    containerConfig = {
      services.asterisk = enabled // {
        package = pkgs.${namespace}.asterisk-jio;
        useTheseDefaultConfFiles = [ ];
        extraConfig = "astdatadir => ${pkgs.${namespace}.asterisk-jio}/var/lib/asterisk";
        confFiles = {
          "http.conf" = ''
            [general]
            enabled = yes
            bindaddr = ::
            bindport = ${toString cfg.networking.endpoints.metrics.port}
          '';
          "confbridge.conf" = ''
            [general]

            [default_bridge]
            type = bridge

            [default_user]
            type = user
          '';
          "prometheus.conf" = ''
            [general]
            enabled = yes
            core_metrics_enabled = no
            uri = metrics
          '';
        };
      };

      systemd.services.asterisk.serviceConfig.ExecStop =
        "${pkgs.${namespace}.asterisk-jio}/bin/asterisk -C /etc/asterisk/asterisk.conf -rx 'core stop gracefully'";

      networking.firewall.rejectPackets = true;

      networking.firewall.allowedUDPPortRanges = [
        {
          # Keep this in sync with rtp.conf in secrets/asterisk.yaml.
          from = 52000;
          to = 52200;
        }
      ];
    };
  });
}

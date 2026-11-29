{
  config,
  inputs,
  lib,
  namespace,
  pkgs,
  ...
}:
with lib;
with lib.${namespace};
let
  registry = config.system.homelab.registry;
  allServices = registry.services;
  enabledServices = filterAttrs (_name: service: service.enable) allServices;
  logging = config.${namespace}.logging;
  loggedServices = filterAttrs (
    name: service: service.enable && service.logging.enable && (logging.services == null || elem name logging.services)
  ) allServices;
  metrics = config.${namespace}.metrics;

  intelGpuSample = pkgs.writeShellScript "intel-gpu-sample" ''
    ${pkgs.coreutils}/bin/timeout 6 ${pkgs.intel-gpu-tools}/bin/intel_gpu_top -c -s 2000 | ${pkgs.gnused}/bin/sed -n 3p
  '';

  intelGpuTelegrafConfig = (pkgs.formats.toml { }).generate "telegraf-intel-gpu.toml" {
    agent = {
      interval = "30s";
      flush_interval = "30s";
    };
    inputs.exec = [
      {
        commands = [ [ "${intelGpuSample}" ] ];
        timeout = "10s";
        name_override = "intel_gpu";
        data_format = "csv";
        csv_header_row_count = 0;
        csv_column_names = [
          "frequency_requested_mhz"
          "frequency_actual_mhz"
          "interrupts_per_s"
          "rc6_pct"
          "power_gpu_w"
          "power_package_w"
          "render_busy_pct"
          "render_sema_pct"
          "render_wait_pct"
          "blitter_busy_pct"
          "blitter_sema_pct"
          "blitter_wait_pct"
          "video_busy_pct"
          "video_sema_pct"
          "video_wait_pct"
          "video_enhance_busy_pct"
          "video_enhance_sema_pct"
          "video_enhance_wait_pct"
        ];
        fieldinclude = [
          "frequency_actual_mhz"
          "power_gpu_w"
          "render_busy_pct"
          "video_busy_pct"
          "video_enhance_busy_pct"
        ];
      }
    ];
    outputs.influxdb_v2 = [
      {
        urls = [ metrics.victoriaMetricsUrl ];
        bucket = "telegraf";
        organization = "homelab";
        token = "";
      }
    ];
  };
  vethServiceMap = listToAttrs (
    concatLists (
      mapAttrsToList (
        name: service: map (vlan: nameValuePair (mkContainerVethName name vlan) name) service.networking.vlans
      ) enabledServices
    )
  );

  hostVictoriaLogsPushUrl =
    logging.victoriaLogsPushUrls.${toString logging.hostVlan}
    or (throw "No VictoriaLogs push URL configured for host VLAN ${toString logging.hostVlan}");

  alloyComponentName = name: replaceStrings [ "-" ] [ "_" ] name;

  journalSource =
    id: container: path:
    concatStringsSep "\n" (
      [ "loki.source.journal \"${id}\" {" ]
      ++ optional (path != null) "  path          = \"${path}\""
      ++ [
        "  forward_to    = [loki.write.local.receiver]"
        "  relabel_rules = loki.relabel.journal.rules"
        "  labels        = {container = \"${container}\", host = \"${config.networking.hostName}\", source = \"journald\"}"
        "  max_age       = \"24h\""
        "}"
        ""
      ]
    );

  containerJournalSources = concatStringsSep "\n" (
    mapAttrsToList (
      name: _service:
      journalSource "container_${alloyComponentName name}" name "/var/lib/nixos-containers/${name}/var/log/journal"
    ) loggedServices
  );

  alloyConfig = ''
    logging {
      level = "warn"
    }

    loki.relabel "journal" {
      forward_to = []

      rule {
        source_labels = ["__journal__systemd_unit"]
        regex         = "([a-zA-Z0-9_.@-]+\\.service)"
        target_label  = "unit"
      }

      rule {
        source_labels = ["__journal_priority_keyword"]
        target_label  = "priority"
      }

      rule {
        source_labels = ["__journal__transport"]
        target_label  = "transport"
      }

      rule {
        action = "labeldrop"
        regex  = "syslog_identifier|job|service_name"
      }
    }

    ${optionalString logging.hostJournal (journalSource "systemd" "host" null)}
    ${containerJournalSources}
    loki.write "local" {
      endpoint {
        url = "${hostVictoriaLogsPushUrl}"
        ${optionalString (logging.batchWait != null) "batch_wait = \"${logging.batchWait}\""}
      }
    }
  '';

  fleet = inputs.self.lib.homelabRegistry;
  site = config.${namespace}.hardware.networking.domain;
  hostChecks = config.${namespace}.services.gatus.hostChecks;
  hostEndpoints = mapAttrsToList (_id: host: {
    inherit (host) name;
    group = "Hosts";
    interval = "30s";
    url = "icmp://${host.name}${optionalString (host.domain != "") ".${host.domain}"}";
    conditions = [ "[CONNECTED] == true" ];
    alerts = [ { type = "pushover"; } ];
  }) (optionalAttrs hostChecks fleet.hosts);
  serviceEndpoints = mapAttrsToList (
    _id: srv:
    let
      inherit (srv) monitor;
      inherit (monitor)
        endpoint
        group
        protocol
        path
        conditions
        ;
      inherit (monitor) name;
      inherit (fleet.hosts.${srv.host}) domain;
      defaultAddress = if domain != "" then "${srv.name}.${domain}" else srv.name;
      address = if monitor.address != "" then monitor.address else defaultAddress;
      port = srv.networking.endpoints.${endpoint}.port;
      url =
        if protocol == "http" || protocol == "https" then
          "${protocol}://${address}:${toString port}${path}"
        else if protocol == "icmp" || protocol == "icmpv6" then
          "${protocol}://${address}"
        else
          "${protocol}://${address}:${toString port}";
    in
    {
      inherit name group url;
      inherit (monitor) interval alerts client;
      inherit conditions;
    }
  ) (filterAttrs (_id: srv: srv.monitor.enable && fleet.hosts.${srv.host}.domain == site) fleet.services);

  invalidMonitorEndpoints = mapAttrsToList (serviceName: srv: "${serviceName}:${toString srv.monitor.endpoint}") (
    filterAttrs (
      _name: srv:
      srv.monitor.enable
      && srv.monitor.protocol != "icmp"
      && (srv.monitor.endpoint == null || !(hasAttr srv.monitor.endpoint srv.networking.endpoints))
    ) enabledServices
  );

  gatusSettings.endpoints = hostEndpoints ++ serviceEndpoints;
in
{
  options.${namespace} = {
    logging = {
      enable = mkBoolOpt false "Whether to collect homelab logs with Alloy and push them to VictoriaLogs.";
      victoriaLogsPushUrls = mkOpt (types.attrsOf types.nonEmptyStr) {
        "50" = "http://[${mkIpv6Address "victorialogs" 50}]:9428/insert/loki/api/v1/push?_msg_field=msg,message";
        "99" = "http://[${mkIpv6Address "victorialogs" 99}]:9428/insert/loki/api/v1/push?_msg_field=msg,message";
      } "VictoriaLogs push API URLs keyed by VLAN.";
      hostVlan =
        mkOpt types.ints.positive 99
          "VLAN the host itself is reachable on; selects the host's VictoriaLogs push URL.";
      hostJournal = mkBoolOpt true "Whether to ship the host's own journal.";
      services = mkOpt (types.nullOr (
        types.listOf types.str
      )) null "Service containers whose journals are shipped; null ships all logged services.";
      batchWait =
        mkOpt (types.nullOr types.str) null
          "How long Alloy batches log lines before pushing them, such as 5m; null keeps Alloy's default.";
    };

    metrics = {
      enable = mkBoolOpt false "Whether to enable metrics collection.";
      victoriaMetricsUrl =
        mkOpt types.nonEmptyStr "http://[${mkIpv6Address "victoriametrics" 50}]:8428"
          "VictoriaMetrics URL";
      intelGpu.enable = mkBoolOpt false "Whether to collect Intel GPU video engine, frequency and power metrics on this host.";
      sensors.enable = mkBoolOpt true "Whether to collect lm_sensors hardware sensor readings on this host.";
      batchWait =
        mkOpt types.nonEmptyStr "30s"
          "How long telegraf batches metrics before pushing them to VictoriaMetrics, such as 5m.";
    };
  };

  config = mkMerge [
    {
      assertions = [
        {
          assertion = invalidMonitorEndpoints == [ ];
          message = "Monitored services reference missing endpoints: ${concatStringsSep ", " invalidMonitorEndpoints}";
        }
      ];
    }

    (mkIf logging.enable {
      services.alloy = enabled // {
        extraFlags = [
          "--disable-reporting"
          "--server.http.enable-pprof=false"
        ];
      };

      systemd.services.alloy = {
        after = mapAttrsToList (name: _service: "container@${name}.service") loggedServices;
        serviceConfig = {
          SupplementaryGroups = mkAfter [ "adm" ];
          AmbientCapabilities = [ "CAP_DAC_READ_SEARCH" ];
          CapabilityBoundingSet = [ "CAP_DAC_READ_SEARCH" ];
        };
      };

      environment.etc."alloy/config.alloy".text = alloyConfig;
    })

    (mkIf metrics.enable {
      # Host-only: reads host /proc and /sys directly, and walks each
      # container's cgroup from the outside (machine.slice/container@<name>.service),
      # so it covers host and per-service CPU/mem/disk/net/temp without an
      # agent inside every container.
      services.telegraf = enabled // {
        extraConfig = {
          agent = {
            interval = "30s";
            flush_interval = metrics.batchWait;
          };

          inputs = {
            system = [
              {
                include = [
                  "cpus"
                  "load"
                  "uptime"
                ];
              }
            ];
            cpu = [
              {
                percpu = false;
                totalcpu = true;
                collect_cpu_time = false;
                report_active = false;
              }
            ];
            mem = [ { } ];
            disk = [
              {
                ignore_fs = [
                  "tmpfs"
                  "devtmpfs"
                  "overlay"
                  "squashfs"
                  "iso9660"
                ];
                tagdrop.path = [ "/run/homelab-backup/*" ];
                tagexclude = [ "device" ];
              }
            ];
            diskio = [ { } ];
            net = [ { } ];
            smart = [
              {
                path_smartctl = "${pkgs.smartmontools}/bin/smartctl";
                path_nvme = "${pkgs.nvme-cli}/bin/nvme";
                interval = "45s";
                tagexclude = [
                  "device"
                  "power"
                ];
              }
            ];
            cgroup = [
              {
                paths = [
                  "/sys/fs/cgroup/machine.slice/container@*.service"
                  "/sys/fs/cgroup/system.slice/vm-*.service"
                  "/sys/fs/cgroup/system.slice/alloy.service"
                  "/sys/fs/cgroup/system.slice/bird.service"
                  "/sys/fs/cgroup/system.slice/tailscaled.service"
                  "/sys/fs/cgroup/system.slice/telegraf.service"
                  "/sys/fs/cgroup/system.slice/telegraf-intel-gpu.service"
                ];
                files = [
                  "cpu.stat"
                  "memory.current"
                  "memory.max"
                  "memory.stat"
                  "memory.swap.current"
                  "pids.current"
                ];
              }
            ];
          }
          // optionalAttrs metrics.sensors.enable {
            sensors = [
              {
                fieldinclude = [
                  "temp_input"
                  "fan_input"
                ];
                metricpass = "!(has(fields.temp_input) && fields.temp_input == 0.0)";
              }
            ];
          }
          // optionalAttrs config.boot.zfs.enabled {
            zfs = [
              {
                kstatMetrics = [ "arcstats" ];
                poolMetrics = false;
              }
            ];
          };

          processors.enum = [
            {
              mapping = [
                {
                  tags = [ "interface" ];
                  dest = "service";
                  value_mappings = vethServiceMap;
                }
              ];
            }
          ];

          processors.regex = [
            {
              tags = [
                {
                  key = "path";
                  pattern = ".*/(?:container@)?([^/@]+)\\.service$";
                  replacement = "$\{1}";
                  result_key = "service";
                }
              ];
            }
          ];

          outputs.influxdb_v2 = [
            {
              urls = [ metrics.victoriaMetricsUrl ];
              bucket = "telegraf";
              organization = "homelab";
              token = "";
            }
          ];
        };
      };

      # The sensors input execs `sensors` from lm_sensors via $PATH.
      systemd.services.telegraf.path = optionals metrics.sensors.enable [ pkgs.lm_sensors ];

      # smartctl/nvme need raw device access: `disk` group for SATA/SAS SG_IO,
      # CAP_SYS_ADMIN/CAP_SYS_RAWIO for NVMe admin passthrough commands.
      systemd.services.telegraf.serviceConfig = {
        SupplementaryGroups = [ "disk" ];
        AmbientCapabilities = [
          "CAP_SYS_ADMIN"
          "CAP_SYS_RAWIO"
        ];
      };

      services.udev.extraRules = ''
        SUBSYSTEM=="nvme", KERNEL=="nvme[0-9]*", GROUP="disk", MODE="0660"
      '';
    })

    (mkIf (metrics.enable && metrics.intelGpu.enable) {
      systemd.services.telegraf-intel-gpu = {
        description = "Telegraf Intel GPU collector";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        serviceConfig = {
          ExecStart = "${getExe pkgs.telegraf} --config ${intelGpuTelegrafConfig}";
          DynamicUser = true;
          AmbientCapabilities = [ "CAP_PERFMON" ];
          CapabilityBoundingSet = [ "CAP_PERFMON" ];
          Restart = "on-failure";
          RestartSec = "10s";
        };
      };
    })

    {
      # Gatus runs in its dedicated nspawn container, never directly on the host.
      services.gatus = disabled // {
        settings = gatusSettings;
      };
    }
  ];
}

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
  cfg = config.${namespace}.backups;
  inherit (cfg) targets;
  groups = {
    hourly = {
      frequency = "hourly";
      keepLast = 24;
      targets = [ "local" ];
    };
    six-hourly = {
      frequency = "00/6:00";
      keepLast = 20;
      targets = [
        "local"
        "nas"
      ];
    };
    daily = {
      frequency = "02:00";
      keepLast = 14;
      targets = [
        "nas"
        "offsite"
      ];
    };
    daily-nas = {
      frequency = "02:00";
      keepLast = 4;
      targets = [ "nas" ];
    };
    weekly = {
      frequency = "Sun 03:00";
      keepLast = 8;
      targets = [
        "nas"
        "offsite"
      ];
    };
    monthly = {
      frequency = "*-*-01 04:00";
      keepLast = 12;
      targets = [
        "nas"
        "offsite"
      ];
    };
  };
  registry = config.system.homelab.registry;
  volumes = config.${namespace}.volumes;
  volumeTool = getExe pkgs.${namespace}.volume;
  restic = getExe pkgs.restic;

  backedUpVolumes = filterAttrs (
    _volumeId: volume: volume.backup.groups != [ ] && registry.services.${volume.ownerService}.enable
  ) volumes;
  groupVolumes =
    groupName:
    mapAttrsToList (volumeId: volume: volume // { id = volumeId; }) (
      filterAttrs (_volumeId: volume: elem groupName volume.backup.groups) backedUpVolumes
    );
  activeGroups = filterAttrs (groupName: _group: groupVolumes groupName != [ ]) groups;

  missingGroups = unique (
    flatten (
      mapAttrsToList (_volumeId: volume: filter (group: !(hasAttr group groups)) volume.backup.groups) backedUpVolumes
    )
  );
  missingTargets = unique (
    concatMap (group: filter (target: !(hasAttr target targets)) group.targets) (attrValues activeGroups)
  );

  resticEnvironment = targetName: {
    RESTIC_REPOSITORY = targets.${targetName}.repository;
    RESTIC_PASSWORD_FILE = config.sops.secrets.homelab-backups-restic-password.path;
    RESTIC_CACHE_DIR = "/var/cache/restic/${targetName}";
    # rclone writes refreshed OAuth tokens back to its config; root can write the secret in place.
    RCLONE_CONFIG = config.sops.secrets.homelab-backups-rclone.path;
  };

  useTarget = targetName: ''
    ${toShellVars (resticEnvironment targetName)}
    export ${concatStringsSep " " (attrNames (resticEnvironment targetName))}
  '';

  forEachTarget =
    targetNames: command: concatMapStrings (targetName: "${useTarget targetName}${command} || failed=1\n") targetNames;

  mkResticService =
    {
      targetNames,
      description,
      script,
      serviceConfig ? { },
    }:
    {
      inherit description;
      script = ''
        failed=0
        ${forEachTarget targetNames "{ ${restic} cat config > /dev/null 2>&1 || ${restic} init; } && ${restic} unlock"}
      ''
      + script;
      path = [ pkgs.rclone ];
      inherit (cfg) onFailure;
      restartIfChanged = false;
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.RequiresMountsFor = concatMap (targetName: targets.${targetName}.requiresMountsFor) targetNames;
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "2h";
        CacheDirectory = map (targetName: "restic/${targetName}") targetNames;
        Nice = 19;
        IOSchedulingClass = "idle";
      }
      // serviceConfig;
    };

  mkTimer =
    name: onCalendar:
    nameValuePair name {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = onCalendar;
        RandomizedDelaySec = "15m";
        Persistent = true;
      };
    };

  backupCommand =
    groupName: volume:
    let
      mount = "/run/homelab-backup/${groupName}/${volume.id}";
    in
    concatStringsSep " " (
      [
        restic
        "backup"
        "--retry-lock=1h"
        "--one-file-system"
        "--tag=group:${groupName}"
        "--tag=volume:${volume.id}"
        "--tag=uuid:${volume.uuid}"
      ]
      ++ map (pattern: "--exclude=${escapeShellArg "${mount}/${pattern}"}") volume.backup.exclude
      ++ [ mount ]
    );

  mkGroupRunner =
    groupName: group:
    let
      volumesByOwner = groupBy (volume: volume.ownerService) (groupVolumes groupName);
      runOwner = owner: ownerVolumes: ''
        if ${volumeTool} backup-prepare --group ${groupName} --owner ${owner}; then
          ${concatMapStrings (volume: forEachTarget group.targets (backupCommand groupName volume)) ownerVolumes}
        else
          failed=1
        fi
        ${volumeTool} backup-cleanup --group ${groupName} --owner ${owner} || failed=1
      '';
    in
    nameValuePair "homelab-backup-${groupName}" (mkResticService {
      targetNames = group.targets;
      description = "Run backup group '${groupName}'";
      script = ''
        ${concatStringsSep "\n" (mapAttrsToList runOwner volumesByOwner)}
        ${forEachTarget group.targets "${restic} forget --quiet --retry-lock=1h --tag=group:${groupName} --group-by=tags,paths --keep-last=${toString group.keepLast}"}
        exit "$failed"
      '';
      serviceConfig.ExecStopPost = map (
        owner: "-${volumeTool} backup-cleanup --wait 60 --group ${groupName} --owner ${owner}"
      ) (attrNames volumesByOwner);
    });

  mkMaintenance =
    targetName: target:
    nameValuePair "homelab-backup-maintenance-${targetName}" (mkResticService {
      targetNames = [ targetName ];
      description = "Prune and check backup target '${targetName}'";
      script = ''
        ${restic} prune --retry-lock=1h
        ${restic} check --retry-lock=1h --read-data-subset=${target.maintenance.readDataSubset}
      '';
    });

  mkWrapper =
    targetName:
    pkgs.writeShellScriptBin "restic-${targetName}" ''
      ${useTarget targetName}
      export PATH=${pkgs.rclone}/bin:$PATH
      exec ${restic} "$@"
    '';

in
{
  options.${namespace}.backups = {
    targets = mkOption {
      type = types.attrsOf (
        types.submodule {
          options = {
            repository = mkOption {
              type = types.nonEmptyStr;
              description = "Restic repository location.";
            };
            requiresMountsFor = mkOpt (types.listOf types.str) [ ] "Mount points that must be present before this target is used.";
            maintenance = {
              onCalendar = mkOption {
                type = types.nonEmptyStr;
                description = "Prune and check schedule.";
              };
              readDataSubset = mkOpt types.nonEmptyStr "5%" "Restic data subset read per check.";
            };
          };
        }
      );
      default = { };
      description = "Named Restic repositories.";
    };

    onFailure = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "systemd units started when a backup or maintenance job fails.";
    };
  };

  config = {
    assertions = [
      {
        assertion = missingGroups == [ ];
        message = "Volumes reference missing homelab backup groups: ${concatStringsSep ", " missingGroups}";
      }
      {
        assertion = missingTargets == [ ];
        message = "Backup groups reference missing homelab backup targets: ${concatStringsSep ", " missingTargets}";
      }
    ];

    sops.secrets = mkIf (targets != { }) {
      homelab-backups-restic-password = {
        sopsFile = repoFile "secrets/backups/restic.password";
        format = "binary";
      };
      homelab-backups-rclone = {
        sopsFile = repoFile "secrets/backups/rclone.conf";
        format = "binary";
      };
    };
    environment.systemPackages = optional (targets != { }) pkgs.restic ++ map mkWrapper (attrNames targets);

    systemd.services = (mapAttrs' mkGroupRunner activeGroups) // (mapAttrs' mkMaintenance targets);
    systemd.timers =
      (mapAttrs' (groupName: group: mkTimer "homelab-backup-${groupName}" group.frequency) activeGroups)
      // (mapAttrs' (
        targetName: target: mkTimer "homelab-backup-maintenance-${targetName}" target.maintenance.onCalendar
      ) targets);
  };
}

{
  targets.local = {
    repository = "/var/lib/backups/restic";
    requiresMountsFor = [ "/var/lib/backups" ];
    maintenance.onCalendar = "Sun 00:30";
  };

  targets.offsite = {
    repository = "rclone:gdrive:annapurna";
    maintenance = {
      onCalendar = "Sun 06:00";
      readDataSubset = "1%";
    };
  };

  targets.nas = {
    repository = "/main/homelab-backups/annapurna";
    requiresMountsFor = [ "/main/homelab-backups" ];
    maintenance.onCalendar = "Sun 01:30";
  };
}

{
  targets.local = {
    repository = "/var/lib/backups/restic";
    maintenance.onCalendar = "Sun 00:30";
  };

  targets.offsite = {
    repository = "rclone:gdrive:manaslu";
    maintenance = {
      onCalendar = "Sun 06:00";
      readDataSubset = "1%";
    };
  };

  targets.nas = {
    repository = "rest:http://restic-server:8000/manaslu";
    maintenance.onCalendar = "Sun 01:30";
  };
}

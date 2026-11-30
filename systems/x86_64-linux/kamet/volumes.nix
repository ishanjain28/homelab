{
  actual-server = {
    uuid = "7adaa473-69d9-46cd-9328-0ad971095e62";
    size = "512M";
    backup.groups = [
      "hourly"
      "six-hourly"
      "daily"
      "weekly"
      "monthly"
    ];
  };

  changedetection = {
    uuid = "3aa2b73b-be43-4239-85e5-933ed3559282";
    mountPath = "/var/lib/changedetection-io";
    size = "1G";
    backup.groups = [
      "six-hourly"
      "daily"
      "weekly"
      "monthly"
    ];
  };

  openvscode-server = {
    uuid = "6baec4af-fa52-4153-9e1d-c612777fdf9e";
    size = "20G";
    backup.groups = [
      "six-hourly"
      "daily"
      "weekly"
    ];
  };

  cups = {
    uuid = "e564a94b-273c-4e42-a918-184648476394";
    size = "5G";
    mode = "0755";
    backup.groups = [
      "six-hourly"
      "daily"
      "weekly"
      "monthly"
    ];
  };

  ripe-atlas-primary = {
    uuid = "ce89f069-d9bf-49be-b318-f409d1162fae";
    mountPath = "/var/lib/ripe-atlas";
    size = "64M";
    backup.groups = [ "weekly" ];
  };

  ripe-atlas-lte = {
    uuid = "a6a437a0-cb17-46c5-bd8b-c0a5ce983325";
    mountPath = "/var/lib/ripe-atlas";
    size = "64M";
    backup.groups = [ "weekly" ];
  };

  kavita = {
    uuid = "8b4e4265-3fab-44f6-961f-062f8816c487";
    size = "10G";
    backup.groups = [
      "weekly"
      "monthly"
    ];
  };

  copyparty = {
    uuid = "8595b15e-58cf-4e7a-919f-509efdf4e927";
    mountPath = "/srv/copyparty";
    size = "50G";
  };

  obsidian-livesync = {
    uuid = "0cb8ca0d-b2aa-4645-95ad-ca0f48c35e2d";
    mountPath = "/var/lib/couchdb";
    size = "512M";
    backup.groups = [
      "hourly"
      "six-hourly"
      "daily"
      "weekly"
      "monthly"
    ];
  };

  airtrail = {
    uuid = "da354e11-8228-4432-8065-95f2b10357e7";
    size = "1G";
    backup.groups = [
      "daily"
      "weekly"
    ];
  };

  home-assistant = {
    uuid = "c502ef1d-7ae4-4b1c-a73f-f61317d4f4a3";
    mountPath = "/var/lib/hass";
    size = "5G";
    backup.groups = [
      "six-hourly"
      "daily"
      "weekly"
      "monthly"
    ];
  };
}

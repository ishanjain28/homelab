{
  config,
  inputs,
  lib,
  ...
}:
let
  hosts = lib.concatMapAttrs (
    name: service:
    lib.concatMapAttrs (
      site: records: lib.genAttrs records.v6 (_: [ "${name}.${site}.direct.ishanjain.me" ])
    ) service.direct
  ) inputs.self.dnsDirect.services;
in
{
  options.containers = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule { config.config.networking.hosts = hosts; });
  };

  config.networking.hosts = lib.filterAttrs (_: names: names != [ config.networking.fqdn ]) hosts;
}

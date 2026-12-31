{
  config,
  inputs,
  lib,
  namespace,
  ...
}:
with lib;
with lib.${namespace};
let
  cfg = config.${namespace}.nix.builders;
  keyFile = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
  peers = filterAttrs (
    name: host: name != config.networking.hostName && host.config.${namespace}.nix.builders.enable
  ) inputs.self.nixosConfigurations;
  fqdn = host: "${host.config.networking.hostName}.${host.config.networking.domain}";
in
{
  options.${namespace}.nix.builders = {
    enable = mkEnableOption "remote builds with the other hosts that enable this";
    hostKey = mkOpt types.nonEmptyStr null "Public key of ${keyFile}";
  };

  config = mkIf cfg.enable {
    nix = {
      distributedBuilds = true;
      buildMachines = mapAttrsToList (_: host: {
        hostName = fqdn host;
        protocol = "ssh-ng";
        sshUser = "nix-builder";
        sshKey = keyFile;
        systems = [ host.pkgs.stdenv.hostPlatform.system ];
        supportedFeatures = host.config.nix.settings.system-features;
      }) peers;
      settings.trusted-users = [ "nix-builder" ];
    };

    programs.ssh.knownHosts = mapAttrs (_: host: {
      hostNames = [ (fqdn host) ];
      publicKey = host.config.${namespace}.nix.builders.hostKey;
    }) peers;

    users.groups.nix-builder = { };
    users.users.nix-builder = {
      isSystemUser = true;
      group = "nix-builder";
      useDefaultShell = true;
      openssh.authorizedKeys.keys = mapAttrsToList (
        _: host:
        ''restrict,command="${config.nix.package}/bin/nix-daemon --stdio" ${
          host.config.${namespace}.nix.builders.hostKey
        }''
      ) peers;
    };
  };
}

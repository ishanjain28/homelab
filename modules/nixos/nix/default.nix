{
  inputs,
  lib,
  namespace,
  pkgs,
  ...
}:
with lib.${namespace};
{
  programs.nh = enabled // {
    clean = enabled // {
      extraArgs = "--keep 10";
    };
  };

  systemd.services.nh-clean.serviceConfig.LogLevelMax = "warning";

  nix = {
    package = pkgs.nixVersions.latest;
    registry = lib.mapAttrs (_name: flake: { inherit flake; }) (lib.filterAttrs (_name: input: input ? outputs) inputs);
    optimise.automatic = true;

    settings = {
      accept-flake-config = true;
      allowed-users = [ "ishan" ];
      builders-use-substitutes = true;
      experimental-features = lib.mkForce [
        "auto-allocate-uids"
        "ca-derivations"
        "cgroups"
        "flakes"
        "nix-command"
      ];
      flake-registry = "/etc/nix/registry.json";
      http-connections = 50;
      keep-derivations = false;
      keep-going = true;
      keep-outputs = false;
      log-lines = 20;
      max-jobs = "auto";
      substitute = true;
      trusted-users = [
        "root"
        "ishan"
      ];
      warn-dirty = false;
    };
  };

  environment.etc = lib.mapAttrs' (
    name: input: lib.nameValuePair "nix/inputs/${name}" { source = input.outPath; }
  ) inputs;
}

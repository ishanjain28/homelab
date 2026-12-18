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
  cfg = srv.openvscode-server;
  stateDir = "/var/lib/openvscode-server";
  connectionTokenPath = "/run/container-secrets/openvscode-server.token";
  hostNixUser = "openvscode-server-nix";
  hostNixUid = containerUidOffset + cfg.runtimeId;
  shellPackages = with pkgs; [
    bashInteractive
    cargo
    clippy
    cmake
    coreutils
    curl
    fd
    file
    findutils
    fish
    gcc
    git
    gnugrep
    gnumake
    gnused
    gnutar
    go
    gopls
    gzip
    jq
    just
    less
    nano
    nix
    nixd
    nixfmt
    openssh
    pkg-config
    python3
    ripgrep
    rsync
    rust-analyzer
    rustc
    rustfmt
    unzip
    wget
    zip
  ];
  devLibraries = with pkgs; [
    openssl
    sqlite
    z3
    zlib
  ];
in
{
  options.${namespace}.services.openvscode-server = mkServiceOptions {
    name = "openvscode-server";
    description = "OpenVSCode Server";
    endpoints.web.port = 3000;
    monitor = enabled // {
      endpoint = "web";
      protocol = "tcp";
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      users.groups.${hostNixUser}.gid = hostNixUid;
      users.users.${hostNixUser} = {
        isSystemUser = true;
        uid = hostNixUid;
        group = hostNixUser;
      };

      nix.settings.allowed-users = [ hostNixUser ];
    }

    (mkSingleServiceContainer {
      service = cfg;
      serviceProfile = "minimal";
      command = concatStringsSep " " [
        "${pkgs.openvscode-server}/bin/openvscode-server"
        "--accept-server-license-terms"
        "--host=::"
        "--port=${toString cfg.networking.endpoints.web.port}"
        "--connection-token-file=${connectionTokenPath}"
        "--telemetry-level=off"
        "--log=warn"
        "--user-data-dir=${stateDir}/user-data"
        "--server-data-dir=${stateDir}/server-data"
        "--extensions-dir=${stateDir}/extensions"
        "/projects"
      ];

      secrets.connection-token = {
        file = "secrets/openvscode-server.token";
        format = "binary";
        mountPath = connectionTokenPath;
      };

      secrets.settings = {
        file = "secrets/openvscode-settings.json";
        format = "json";
        mountPath = "${stateDir}/user-data/Machine/settings.json";
      };

      resources = {
        CPUQuota = "1000%";
        MemoryMax = "12G";
        TasksMax = 1024;
      };

      environment = {
        HOME = stateDir;
        SHELL = "${pkgs.fish}/bin/fish";
        RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
        LIBCLANG_PATH = "${getLib pkgs.rustc.llvmPackages.libclang}/lib";
        BINDGEN_EXTRA_CLANG_ARGS = "-isystem ${getDev pkgs.stdenv.cc.libc}/include";
        CPATH = makeSearchPathOutput "dev" "include" devLibraries;
        LIBRARY_PATH = makeLibraryPath devLibraries;
        PKG_CONFIG_PATH = makeSearchPathOutput "dev" "lib/pkgconfig" devLibraries;
      };

      serviceConfig = {
        StateDirectory = "openvscode-server";
        StateDirectoryMode = "0700";
      };

      containerConfig = {
        systemd.services.openvscode-server.path = shellPackages;

        environment.systemPackages = shellPackages;
        systemd.tmpfiles.rules = [ "L+ /projects - - - - ${stateDir}/repos" ];

        nix = {
          enable = mkForce true;
          nixPath = [ "nixpkgs=${pkgs.path}" ];
          settings.nix-path = [ "nixpkgs=${pkgs.path}" ];
        };
        programs.fish = enabled // {
          interactiveShellInit = fishKeyBindings;
        };
        programs.nix-ld = enabled;
        users.users.${cfg.runtimeUser.name}.shell = pkgs.bashInteractive;
      };
    })
  ]);
}

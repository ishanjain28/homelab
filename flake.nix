{
  description = "Ishan's homelab configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    asterisk-jio.url = "github:yash-garg/asterisk-jio/v0.2.0";

    flake-compat = {
      url = "github:nix-community/flake-compat";
      flake = false;
    };

    flake-utils.url = "github:numtide/flake-utils";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.flake-compat.follows = "flake-compat";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.utils.follows = "flake-utils";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    openwrt-imagebuilder = {
      url = "github:astro/nix-openwrt-imagebuilder";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ self, ... }:
    let
      namespace = "homelab";
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      autoload = import ./lib/autoload/outputs.nix {
        inherit inputs namespace supportedSystems;
        nixpkgsConfig.allowUnfreePredicate =
          package:
          builtins.elem (inputs.nixpkgs.lib.getName package) [
            "browserless"
            "cmp-calc"
            "mongodb-ce"
            "omada-controller"
            "ookla-speedtest"
            "timescaledb"
            "windmill"
          ];
        nixosModules = with inputs; [
          disko.nixosModules.disko
          lanzaboote.nixosModules.lanzaboote
          sops-nix.nixosModules.sops
        ];
        homeModules = with inputs; [
          sops-nix.homeManagerModules.sops
          stylix.homeModules.stylix
        ];
      };
      inherit (autoload) lib;
      inherit (lib.${namespace})
        mkDeploy
        mkFleetRegistry
        shellAliases
        editorVariables
        ipv6Vlans
        mkIpv6Address
        ;
      treefmtModule = inputs.treefmt-nix.lib.evalModule;
      hostRegistries = builtins.mapAttrs (
        _hostName: machine: machine.config.system.homelab.registry
      ) self.nixosConfigurations;
      fleetRegistry = mkFleetRegistry hostRegistries;
      configCommand =
        pkgs:
        pkgs.writeShellApplication {
          name = "config";
          runtimeInputs = with pkgs; [
            coreutils
            nix
          ];
          text = ''
            path="$(nix --option eval-cache false build --no-link --print-out-paths "''${HOMELAB_FLAKE:-.}#configs.''${1:?usage: config gatus|gatus-home}")"
            cat "$path"
          '';
        };
      firewallCommand =
        pkgs:
        pkgs.writeShellApplication {
          name = "firewall";
          runtimeInputs = [ pkgs.nix ];
          text = ''
            nix eval --raw "''${HOMELAB_FLAKE:-.}#firewall.''${1:?usage: firewall <host>}"
          '';
        };
      shellAliasHook = lib.concatStringsSep "\n" (
        lib.mapAttrsToList (name: command: "alias ${name}=${lib.escapeShellArg command}") shellAliases
      );
      mkDevShell =
        system:
        let
          pkgs = autoload.pkgsBySystem.${system};
        in
        pkgs.mkShell {
          packages = [
            (configCommand pkgs)
            (firewallCommand pkgs)
            pkgs.age
            pkgs.atuin
            pkgs.deploy-rs
            pkgs.git
            pkgs.home-manager
            pkgs.sops
            pkgs.ssh-to-age
            pkgs.neovim
            pkgs.age-plugin-yubikey
            (treefmtModule pkgs ./treefmt.nix).config.build.wrapper
          ];
          env = editorVariables // {
            SOPS_AGE_KEY_CMD = "age-plugin-yubikey --identity";
          };
          shellHook = ''
            ${shellAliasHook}
            if [[ $- == *i* ]] && ! declare -F __atuin_preexec >/dev/null; then
              source ${pkgs.bash-preexec}/share/bash/bash-preexec.sh
              eval "$(atuin init bash)"
            fi
            # Show sops secrets decrypted in git diff/log; falls back to ciphertext without a key.
            git config diff.sops.textconv "sh -c 'sops -d \"\$0\" 2>/dev/null || cat \"\$0\"'"
            git config core.pager "less --tabs=2"
            git config blame.ignoreRevsFile .git-blame-ignore-revs
          '';
        };
    in
    {
      inherit (autoload)
        nixosConfigurations
        darwinConfigurations
        isoImages
        homeConfigurations
        packages
        checks
        ;

      deploy = mkDeploy { inherit self fleetRegistry; };

      openwrtImages = import ./infra/openwrt {
        inherit inputs;
        # Build host only: OpenWrt's ImageBuilder runs on x86_64 Linux. Target arch comes from each AP's profile.
        pkgs = autoload.pkgsBySystem.x86_64-linux;
      };

      devShells = lib.genAttrs supportedSystems (system: {
        default = mkDevShell system;
      });

      formatter = lib.mapAttrs (_system: pkgs: (treefmtModule pkgs ./treefmt.nix).config.build.wrapper) autoload.pkgsBySystem;

      templates.rust = {
        description = "devshell for Rust projects";
        path = ./templates/rust;
      };

      firewall = lib.mapAttrs (
        _host: system:
        let
          nftables = system.config.networking.nftables;
        in
        lib.concatMapStrings (table: ''
          table ${table.family} ${table.name} {
          ${table.content}}

        '') (lib.filter (table: table.enable) (lib.attrValues nftables.tables))
        + nftables.ruleset
      ) self.nixosConfigurations;
      configs = {
        gatus = self.nixosConfigurations.manaslu.config.services.gatus.configFile;
        gatus-home = self.nixosConfigurations.annapurna.config.services.gatus.configFile;
      };
      lib.homelabRegistry = fleetRegistry;
      dnsDirect.services =
        let
          entries =
            lib.mapAttrs (_key: service: {
              inherit (service) name host;
              inherit (service.networking) vlans;
            }) fleetRegistry.services
            // lib.mapAttrs (name: host: host // { host = name; }) fleetRegistry.hosts;
        in
        lib.foldl' lib.recursiveUpdate { } (
          lib.mapAttrsToList (_key: entry: {
            ${entry.name}.direct.${lib.head (lib.splitString "." fleetRegistry.hosts.${entry.host}.domain)}.v6 =
              map (mkIpv6Address entry.name) (ipv6Vlans entry.vlans);
          }) (lib.filterAttrs (_key: entry: ipv6Vlans entry.vlans != [ ]) entries)
        );
    };
}

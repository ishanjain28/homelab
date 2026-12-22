{ inputs, pkgs }:
let
  release = "24.10.8";
  imagebuilder = inputs.openwrt-imagebuilder.lib;
  profiles = imagebuilder.profiles { inherit pkgs release; };

  accessPoints = {
    ap2 = {
      profile = "tplink_archer-a7-v5";
      packages = [ ];
    };
    ap3 = {
      profile = "tplink_archer-a6-v3";
      packages = [ ];
    };
    ap4 = {
      profile = "tplink_archer-a6-v3";
      packages = [
        "iperf3"
        "tcpdump"
      ];
    };
  };

  files =
    name:
    pkgs.runCommand "openwrt-${name}-files" { } ''
      cp -r ${./${name}/files} $out
      chmod -R u+w $out
      install -Dm644 ${./disable-unset-psk} $out/etc/uci-defaults/99-disable-unset-psk
    '';

  image =
    name: accessPoint:
    imagebuilder.build (
      profiles.identifyProfile accessPoint.profile
      // {
        packages = [
          "luci-mod-admin-full"
          "luci-theme-bootstrap"
          "luci-proto-ipv6"
          "luci-app-package-manager"
          "rpcd-mod-rrdns"
          "uhttpd"
          "uhttpd-mod-ubus"
          "libustream-mbedtls"
          "px5g-mbedtls"
          "usteer"
          "wpad-wolfssl"
          "-wpad-basic-mbedtls"
          "-dnsmasq"
          "-firewall4"
          "-nftables"
          "-kmod-nft-offload"
          "-odhcpd-ipv6only"
          "-ppp"
          "-ppp-mod-pppoe"
        ]
        ++ accessPoint.packages;
        files = files name;
        extraImageName = name;
      }
    );
in
builtins.mapAttrs image accessPoints

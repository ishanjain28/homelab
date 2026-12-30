{ pkgs, ... }:
pkgs.koito.overrideAttrs (
  finalAttrs: old: {
    version = "0.3.2-unstable-2026-12-26";

    src = pkgs.fetchFromGitea {
      domain = "git.ishanjain.me";
      owner = "ishan";
      repo = "koito";
      rev = "79506922c8fdf9340b069a01f7d38509db05e7b9";
      hash = "sha256-o7ZWGEIp7EE/yZ1qrfI3/6eMLxkxYfqD5AbBxGBzwjg=";
      postFetch = ''
        cd $out/client
        patch -p1 < ${
          pkgs.replaceVars "${pkgs.path}/pkgs/by-name/ko/koito/yarn-fix.patch" {
            YARN_LOCKFILE_VERSION_PLACEHOLDER = pkgs.yarn-berry_4.lockfileVersion;
          }
        }
      '';
    };

    vendorHash = "sha256-DMWbslWDgR7ZuCGw9XET9XdDLbkxfwGDy0RSTElWyFs=";

    doCheck = false;

    passthru = old.passthru // {
      client = old.passthru.client.overrideAttrs (
        clientAttrs: _: {
          offlineCache = pkgs.yarn-berry_4.fetchYarnBerryDeps {
            inherit (clientAttrs) src sourceRoot missingHashes;
            hash = "sha256-+1OY80a/A/sEjEqtAUtQwpISK00/uTcK9uhQ8FiErAY=";
          };
        }
      );
    };

    ldflags = [
      "-s"
      "-w"
      "-X main.Version=${finalAttrs.version}"
    ];

    # CVE-2026-72591 is in the album image PATCH endpoint, which this read-only fork removes.
    meta = old.meta // {
      knownVulnerabilities = [ ];
    };
  }
)

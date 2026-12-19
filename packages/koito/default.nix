{ pkgs, ... }:
pkgs.koito.overrideAttrs (
  finalAttrs: _old: {
    version = "0.3.2-unstable-2026-12-18";

    src = pkgs.fetchFromGitea {
      domain = "git.ishanjain.me";
      owner = "ishan";
      repo = "koito";
      rev = "37e0d875b9b746f1081190dd1f9cdfc6a15ae5fb";
      hash = "sha256-blp/9labQcqlN9pGN0uot2UeVcDdp2G5JzAuh/fPUH0=";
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

    ldflags = [
      "-s"
      "-w"
      "-X main.Version=${finalAttrs.version}"
    ];
  }
)

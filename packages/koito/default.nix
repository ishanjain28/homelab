{ pkgs, ... }:
pkgs.koito.overrideAttrs (
  finalAttrs: _old: {
    version = "0.3.2-unstable-2026-12-18";

    src = pkgs.fetchFromGitea {
      domain = "git.ishanjain.me";
      owner = "ishan";
      repo = "koito";
      rev = "9ef90b50d8a8502ebc410b48d9e4a8f16127cf7b";
      hash = "sha256-89IqGJYPHfKDCw7/OlTvFJisgVXl0QLFllwpSlafYAk=";
      postFetch = ''
        cd $out/client
        patch -p1 < ${
          pkgs.replaceVars "${pkgs.path}/pkgs/by-name/ko/koito/yarn-fix.patch" {
            YARN_LOCKFILE_VERSION_PLACEHOLDER = pkgs.yarn-berry_4.lockfileVersion;
          }
        }
      '';
    };

    vendorHash = "sha256-deubFnPy4pmWlvBUaswLqR14dPcIvl/vFnzAGbsRUVQ=";

    doCheck = false;

    ldflags = [
      "-s"
      "-w"
      "-X main.Version=${finalAttrs.version}"
    ];
  }
)

{ pkgs, ... }:
pkgs.buildNpmPackage rec {
  pname = "browserless";
  version = "2.66.0";

  src = pkgs.fetchFromGitHub {
    owner = "browserless";
    repo = "browserless";
    tag = "v${version}";
    hash = "sha256-S0ofZ9ihXjbTnyfZmUgaQFER2zo9H80f2KuLhfPIb4M=";
  };

  npmDepsHash = "sha256-MAkZ/keDP7EFEZ8PhImKyQJiSiLuv75xdmHPwxgJWJI=";

  nativeBuildInputs = [
    pkgs.makeWrapper
    pkgs.jq
  ];

  npmPackFlags = [ "--ignore-scripts" ];

  env = {
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";
    PUPPETEER_SKIP_DOWNLOAD = "true";
    HUSKY = "0";
  };

  buildPhase = ''
    runHook preBuild
    npm run build:ts
    npm run build:schemas
    npm run build:openapi
    runHook postBuild
  '';

  postInstall = ''
    app="$out/lib/node_modules/@browserless.io/browserless"
    rm -r "$app"/build/routes/{chrome,edge,firefox,webkit}
    revision=$(jq -r '.browsers[] | select(.name == "chromium") | .revision' "$app/node_modules/playwright-core/browsers.json")
    browsers="$out/share/playwright-browsers"
    install -d "$browsers/chromium-$revision/chrome-linux64" "$browsers/chromium_headless_shell-$revision/chrome-headless-shell-linux64"
    ln -s ${pkgs.chromium}/bin/chromium "$browsers/chromium-$revision/chrome-linux64/chrome"
    ln -s ${pkgs.chromium}/bin/chromium "$browsers/chromium_headless_shell-$revision/chrome-headless-shell-linux64/chrome-headless-shell"

    makeWrapper ${pkgs.nodejs}/bin/node "$out/bin/browserless" \
      --chdir "$app" \
      --add-flags "$app/build/index.js" \
      --set PLAYWRIGHT_BROWSERS_PATH "$browsers"
  '';

  meta = {
    description = "Headless Chromium as a service";
    homepage = "https://github.com/browserless/browserless";
    license = pkgs.lib.licenses.sspl;
    mainProgram = "browserless";
    platforms = pkgs.lib.platforms.linux;
  };
}

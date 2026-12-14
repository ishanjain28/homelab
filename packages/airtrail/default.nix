{ pkgs, ... }:
let
  pname = "airtrail";
  version = "3.15.0";
  nodejs = pkgs.nodejs-slim_22;

  src = pkgs.fetchFromGitHub {
    owner = "johanohly";
    repo = "AirTrail";
    rev = "v${version}";
    hash = "sha256-cZJksAlrDs5fQwqRCNQGLWsq4Bsgc0YUjhVvMIfN4qA=";
  };

  nodeModules =
    {
      suffix,
      flags,
      hash,
    }:
    pkgs.stdenvNoCC.mkDerivation {
      name = "${pname}-node-modules-${suffix}-${version}";
      inherit src;
      nativeBuildInputs = [ pkgs.bun ];
      dontConfigure = true;
      dontFixup = true;
      buildPhase = ''
        runHook preBuild
        export HOME=$TMPDIR
        bun install --frozen-lockfile --ignore-scripts --no-progress ${flags}
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        rm -rf node_modules/.cache
        cp -r node_modules $out
        runHook postInstall
      '';
      outputHashMode = "recursive";
      outputHashAlgo = "sha256";
      outputHash = hash;
    };

  buildModules = nodeModules {
    suffix = "build";
    flags = "";
    hash = "sha256-Z6nr8km3es0EUbY5wuA2MwCdjUH6TMwcQ71JmYJSuQU=";
  };

  prodModules = nodeModules {
    suffix = "prod";
    flags = "--production";
    hash = "sha256-719fEkAOAzJQIQ+jRPf4EzDcblXauo+4IsaopsYDv4c=";
  };
in
pkgs.stdenv.mkDerivation {
  inherit pname version src;

  nativeBuildInputs = [
    nodejs
    pkgs.bun
    pkgs.makeWrapper
  ];

  configurePhase = ''
    runHook preConfigure
    cp -r ${buildModules} node_modules
    chmod -R u+w node_modules
    patchShebangs node_modules
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    export HOME=$TMPDIR
    NODE_ENV=production bun run build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    runtimeRoot="$out/share/${pname}"
    mkdir -p "$out/bin" "$runtimeRoot/prisma" "$runtimeRoot/docker"
    cp -r build package.json "$runtimeRoot/"
    cp -r prisma/migrations "$runtimeRoot/prisma/"
    cp docker/migrate.js docker/admin.js "$runtimeRoot/docker/"
    cp -r ${prodModules} "$runtimeRoot/node_modules"

    makeWrapper ${nodejs}/bin/node $out/bin/${pname} \
      --chdir "$runtimeRoot" \
      --add-flags "$runtimeRoot/build"
    makeWrapper ${nodejs}/bin/node $out/bin/${pname}-migrate \
      --chdir "$runtimeRoot" \
      --add-flags "$runtimeRoot/docker/migrate.js"
    makeWrapper ${nodejs}/bin/node $out/bin/${pname}-admin \
      --chdir "$runtimeRoot" \
      --add-flags "$runtimeRoot/docker/admin.js"

    runHook postInstall
  '';

  meta = {
    description = "Personal flight tracking system";
    homepage = "https://github.com/johanohly/AirTrail";
    mainProgram = pname;
    platforms = pkgs.lib.platforms.linux;
  };
}

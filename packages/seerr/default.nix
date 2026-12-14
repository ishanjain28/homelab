{ pkgs, ... }:
let
  pname = "seerr";
  version = "0.1.0";
  nodejs = pkgs.nodejs-slim_22;
  pnpm = pkgs.pnpm_10.override { nodejs-slim = nodejs; };

  src = pkgs.fetchFromGitHub {
    owner = "ishanjain28";
    repo = "jellyseerr";
    rev = "d5ec5ed15044e52f83c5c5337563d32a07003ed7";
    hash = "sha256-ZWF/y1J487pLZxeJ+4jWWWJ5294QhbliCB5dQ4M37bM=";
  };
in
pkgs.stdenv.mkDerivation {
  inherit pname version src;

  pnpmDeps = pkgs.fetchPnpmDeps {
    inherit pname version src;
    inherit pnpm;
    fetcherVersion = 3;
    hash = "sha256-t4HoEFBWXEITNWo2KSYC8OU9VUxY3vg398mjzlHP/f8=";
  };

  nativeBuildInputs = [
    nodejs
    pkgs.makeWrapper
    pkgs.pnpmConfigHook
    pnpm
  ];

  buildPhase = ''
    runHook preBuild
    pnpm build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    pnpm prune --prod --ignore-scripts

    mkdir -p $out/share/${pname} $out/bin
    cp -r package.json dist node_modules $out/share/${pname}/

    # All the extra files it asks for to work properly
    rm -rf .next/cache
    cp -r seerr-api.yml .next $out/share/${pname}/

    cp -r public $out/share/${pname}/

    makeWrapper ${nodejs}/bin/node $out/bin/${pname} \
      --chdir "$out/share/${pname}" \
      --add-flags "$out/share/${pname}/dist/index.js"

    runHook postInstall
  '';

  meta = {
    description = "Jellyseerr";
    homepage = "https://github.com/ishanjain28/jellyseerr";
    mainProgram = pname;
    platforms = pkgs.lib.platforms.linux;
  };
}

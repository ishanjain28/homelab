{ lib, pkgs, ... }:
let
  rev = "9a309eb2966da2659ea581470470b6396a114859";

  pcre = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "pcre";
    version = "8.45";
    src = pkgs.fetchurl {
      url = "mirror://sourceforge/project/pcre/pcre/${finalAttrs.version}/pcre-${finalAttrs.version}.tar.bz2";
      hash = "sha256-Ta5v3NK7C7bDe1+Xwzwr6VTadDmFNpzdrDVG4yGL/7g=";
    };
    configureFlags = [
      "--enable-utf"
      "--enable-unicode-properties"
    ];
  });

  jester = pkgs.applyPatches {
    src = pkgs.fetchFromGitHub {
      owner = "dom96";
      repo = "jester";
      rev = "2dfac077170c62cd6ffc73e3dcfa29d29c641dcf";
      hash = "sha256-F/zWWGipJ4lBE3njceXn5HBFTYEXB4l2rk6+FfqqZTQ=";
    };
    patches = [ ./jester-ipv6.patch ];
  };
in
pkgs.buildNimPackage (finalAttrs: {
  pname = "nitter";
  version = "0-unstable-2026-12-12";

  src = pkgs.fetchgit {
    url = "https://codeberg.org/shitter/shitter.git";
    inherit rev;
    hash = "sha256-yr7KGAR4gdhHGxjLK2HQa5Kr0lk8ekwTHP/bRWyoU+E=";
  };

  lockFile = ./lock.json;

  buildInputs = [
    pcre
    pkgs.openssl
  ];

  nimFlags = [
    "--path:${jester}"
    "-d:usePcre"
  ];

  postBuild = ''
    nim compile ${toString finalAttrs.nimFlags} -r tools/gencss
    nim compile ${toString finalAttrs.nimFlags} -r tools/rendermd
  '';

  postInstall = ''
    mkdir -p $out/share/nitter
    cp -r public $out/share/nitter/public
  '';

  meta = {
    homepage = "https://codeberg.org/shitter/shitter";
    license = lib.licenses.agpl3Only;
    mainProgram = "nitter";
  };
})

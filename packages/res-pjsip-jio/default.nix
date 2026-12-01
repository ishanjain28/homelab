{ pkgs, ... }:
let
  src = pkgs.fetchFromGitea {
    domain = "git.ishanjain.me";
    owner = "ishan";
    repo = "pjsip-jio-plugin";
    rev = "13df4c25a91717f4c9d5a3c02ec9f8661d621a0d";
    hash = "sha256-n8WkX83jvdZ6SNAoOCh+tS4lAv0+KNc/5NBCje8X43w=";
  };
in
pkgs.asterisk.overrideAttrs (old: {
  pname = "res-pjsip-jio";

  postPatch = old.postPatch + ''
    cp ${src}/res_pjsip_jio.c res/
    cp ${pkgs.asterisk}/include/asterisk/buildopts.h include/asterisk/
  '';

  buildPhase = ''
    runHook preBuild
    make -C res ASTTOPDIR=$PWD SUBDIR=res ASTCFLAGS=-I$PWD/include SOLINK=-shared res_pjsip_jio.so
    runHook postBuild
  '';

  installPhase = ''
    install -Dm555 res/res_pjsip_jio.so -t $out/lib/asterisk/modules
  '';
})

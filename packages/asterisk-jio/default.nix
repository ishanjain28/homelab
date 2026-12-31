{ inputs, pkgs, ... }: inputs.asterisk-jio.packages.${pkgs.stdenv.hostPlatform.system}.asterisk-with-jio or null

{ lib, pkgs, ... }:
let
  versions = ''
    hosts:
    with builtins;
    let
      units = cfg: attrNames (getContext (toJSON (mapAttrs (_: s: s.serviceConfig) cfg.systemd.services)));
      names = cfg: map (p: p.name) cfg.environment.systemPackages ++ map (substring 44 (-1)) (units cfg);
      host = cfg: [ cfg.boot.kernelPackages.kernel.name ] ++ names cfg ++ concatMap (c: names c.config) (attrValues cfg.containers);
      pkgs = map (n: parseDrvName (replaceStrings [ ".drv" ] [ "" ] n)) (concatMap (h: host h.config) (attrValues hosts));
      wanted = p: p.version != "" && substring 0 5 p.name != "unit-";
    in
    listToAttrs (map (p: { inherit (p) name; value = p.version; }) (filter wanted pkgs))
  '';
in
pkgs.writeShellApplication {
  name = "update-diff";
  runtimeInputs = with pkgs; [
    jq
    util-linux
  ];
  text = ''
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    cp flake.nix flake.lock "$tmp"
    nix flake update --flake "path:$tmp" 2>/dev/null

    versions() {
      nix eval --json .#nixosConfigurations --apply ${lib.escapeShellArg versions} "$@"
    }

    jq -rn --argjson a "$(versions)" --argjson b "$(versions --reference-lock-file "$tmp/flake.lock")" \
      '($a + $b | keys[]) as $k | select($a[$k] != $b[$k]) | [$k, $a[$k] // "-", $b[$k] // "-"] | @tsv' | column -t
  '';
}

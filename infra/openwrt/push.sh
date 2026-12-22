#!/usr/bin/env bash
set -euo pipefail

ap=${1:?usage: push.sh ap2|ap3|ap4 [host]}
case "$ap" in
  ap2) host=${2:-10.0.99.20} ;;
  ap3) host=${2:-10.0.99.21} ;;
  ap4) host=${2:-10.0.99.22} ;;
  *) echo "unknown access point: $ap" >&2; exit 1 ;;
esac

here=$(cd "$(dirname "$0")" && pwd)
secrets=$here/../../secrets/openwrt/secrets.yaml

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
umask 077

sops -d --output-type json "$secrets" > "$work/secrets.json"
mkdir "$work/root"
cp -r "$here/$ap/files/." "$work/root/"
chmod -R u+w "$work/root"

for name in $(jq -r '.psk | keys[]' "$work/secrets.json"); do
  value=$(jq -r --arg n "$name" '.psk[$n]' "$work/secrets.json")
  PLACEHOLDER="@PSK_${name}@" VALUE="$value" awk '
    { p = ENVIRON["PLACEHOLDER"]; while ((i = index($0, p)) > 0) $0 = substr($0, 1, i - 1) ENVIRON["VALUE"] substr($0, i + length(p)); print }
  ' "$work/root/etc/config/wireless" > "$work/wireless"
  mv "$work/wireless" "$work/root/etc/config/wireless"
done

if grep -q '@PSK_' "$work/root/etc/config/wireless"; then
  echo "unfilled placeholder in wireless config" >&2
  exit 1
fi

jq -r '.ethers' "$work/secrets.json" > "$work/root/etc/ethers"
chmod 644 "$work/root/etc/ethers" "$work/root/etc/config/"*
chmod 600 "$work/root/etc/config/wireless" "$work/root/etc/dropbear/authorized_keys"
hash=$(jq -r --arg ap "$ap" '.root_password_hash[$ap]' "$work/secrets.json")

(cd "$work/root" && find etc -type f | tar --owner=0 --group=0 --numeric-owner -cf - -T -) | ssh "root@$host" 'tar -xf - -C /'
printf '%s\n' "$hash" | ssh "root@$host" 'read -r h; awk -F: -v OFS=: -v h="$h" "\$1 == \"root\" { \$2 = h } 1" /etc/shadow > /tmp/shadow.new && cat /tmp/shadow.new > /etc/shadow && rm /tmp/shadow.new'
ssh "root@$host" 'for s in firewall dnsmasq odhcpd; do [ -x /etc/init.d/$s ] && /etc/init.d/$s stop && /etc/init.d/$s disable; done; rm -f /etc/config/firewall /etc/config/dhcp; reload_config'

#!/usr/bin/env bash
# Configure WireGuard site-to-site and road-warrior peers in namespaces.
# Run as root after topology.sh up. Private keys stay in artifacts/keys (chmod 700).
set -euo pipefail
cd "$(dirname "$0")/.."
KEYDIR="$PWD/artifacts/keys"
mkdir -p "$KEYDIR"; chmod 700 "$KEYDIR"
key(){ local n=$1; if [ ! -s "$KEYDIR/$n" ]; then wg genkey > "$KEYDIR/$n"; chmod 600 "$KEYDIR/$n"; fi; }
pub(){ wg pubkey < "$KEYDIR/$1"; }
case "${1:-}" in
 up)
  for n in gwa gwb road; do ip netns exec "$n" ip link add wg0 type wireguard; ip -n "$n" addr add "$(case $n in gwa) echo 10.99.0.1/24;; gwb) echo 10.99.0.2/24;; road) echo 10.99.0.10/24;; esac)" dev wg0; ip -n "$n" link set wg0 up; done
  key gwa; key gwb; key road
  ip netns exec gwa wg set wg0 private-key "$KEYDIR/gwa" listen-port 51820
  ip netns exec gwa wg set wg0 peer "$(pub gwb)" allowed-ips 10.2.0.0/24,10.99.0.2/32 endpoint 192.0.2.2:51820 persistent-keepalive 20
  ip netns exec gwa wg set wg0 peer "$(pub road)" allowed-ips 10.99.0.10/32
  ip netns exec gwb wg set wg0 private-key "$KEYDIR/gwb" listen-port 51820
  ip netns exec gwb wg set wg0 peer "$(pub gwa)" allowed-ips 10.1.0.0/24,10.99.0.1/32 endpoint 203.0.113.2:51820 persistent-keepalive 20
  ip netns exec road wg set wg0 private-key "$KEYDIR/road"
  ip netns exec road wg set wg0 peer "$(pub gwa)" allowed-ips 10.1.0.0/24,10.99.0.0/24 endpoint 203.0.113.2:51820 persistent-keepalive 20
  ip -n gwa route replace 10.2.0.0/24 dev wg0
  ip -n gwb route replace 10.1.0.0/24 dev wg0
  ip -n road route replace 10.1.0.0/24 dev wg0
  ip -n gwa route replace 10.99.0.2/32 dev wg0; ip -n gwa route replace 10.99.0.10/32 dev wg0
  ip -n gwb route replace 10.99.0.1/32 dev wg0
  ip -n road route replace 10.99.0.0/24 dev wg0
  echo 'WireGuard configured. Check: sudo ip netns exec gwa wg show'
  echo 'Test site-to-site: sudo ip netns exec a1 ping -c 3 10.2.0.10'
  echo 'Test remote access: sudo ip netns exec road ping -c 3 10.1.0.10'
  ;;
 show)
  for n in gwa gwb road; do echo "=== $n ==="; ip netns exec "$n" wg show; done
  ;;
 down)
  for n in gwa gwb road; do ip -n "$n" link del wg0 2>/dev/null || true; done
  echo 'WireGuard interfaces removed; private keys retained.'
  ;;
 *) echo "Usage: sudo $0 {up|show|down}"; exit 2;;
esac

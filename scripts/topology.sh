#!/usr/bin/env bash
# Project 6 namespace topology. Requires Ubuntu, root, iproute2 and traceroute.
# Creates the routed baseline only; WireGuard is configured by wireguard.sh.
set -euo pipefail
N=(r1 r2 gwa gwb r3 a1 b1 road)
link(){
  local a=$1 ia=$2 aa=$3 b=$4 ib=$5 ab=$6
  ip link add "$ia" type veth peer name "$ib"
  ip link set "$ia" netns "$a"; ip link set "$ib" netns "$b"
  ip -n "$a" addr add "$aa" dev "$ia"; ip -n "$b" addr add "$ab" dev "$ib"
  ip -n "$a" link set "$ia" up; ip -n "$b" link set "$ib" up
}
case "${1:-}" in
 up)
  for n in "${N[@]}"; do ip netns add "$n" 2>/dev/null || { echo "Namespace $n exists; run down first" >&2; exit 1; }; ip -n "$n" link set lo up; done
  link r1 r1gw 203.0.113.1/30 gwa wan 203.0.113.2/30
  link r1 r1r2 198.51.100.1/30 r2 r2r1 198.51.100.2/30
  link r2 r2gb 192.0.2.1/30 gwb wan 192.0.2.2/30
  link r2 r2home 198.18.0.1/30 r3 wan 198.18.0.2/30
  link gwa lan 10.1.0.1/24 a1 eth0 10.1.0.10/24
  link gwb lan 10.2.0.1/24 b1 eth0 10.2.0.10/24
  link r3 lan 192.168.50.1/24 road eth0 192.168.50.10/24
  for n in r1 r2 gwa gwb r3; do ip netns exec "$n" sysctl -qw net.ipv4.ip_forward=1; done
  ip -n a1 route add default via 10.1.0.1
  ip -n b1 route add default via 10.2.0.1
  ip -n road route add default via 192.168.50.1
  ip -n r1 route add 192.0.2.0/30 via 198.51.100.2
  # Return route for R3's WAN/NAT address; required for road-warrior replies.
  ip -n r1 route add 198.18.0.0/30 via 198.51.100.2
  ip -n r1 route add 10.1.0.0/24 via 203.0.113.2
  ip -n r1 route add 10.2.0.0/24 via 198.51.100.2
  ip -n r1 route add 192.168.50.0/24 via 198.51.100.2
  ip -n r2 route add 203.0.113.0/30 via 198.51.100.1
  ip -n r2 route add 10.1.0.0/24 via 198.51.100.1
  ip -n r2 route add 10.2.0.0/24 via 192.0.2.2
  ip -n r2 route add 192.168.50.0/24 via 198.18.0.2
  ip -n gwa route add default via 203.0.113.1
  ip -n gwa route add 10.2.0.0/24 via 203.0.113.1
  ip -n gwb route add default via 192.0.2.1
  ip -n gwb route add 10.1.0.0/24 via 192.0.2.1
  ip -n r3 route add default via 198.18.0.1
  # NAT remote client's ordinary traffic out toward core; WG peer traffic still works through this path.
  ip netns exec r3 nft add table ip nat
  ip netns exec r3 nft 'add chain ip nat postrouting { type nat hook postrouting priority 100; }'
  ip netns exec r3 nft add rule ip nat postrouting oifname wan masquerade
  echo 'Routed topology created. Verify routes/traceroute; then run sudo ./scripts/wireguard.sh up.'
  ;;
 verify)
  for n in "${N[@]}"; do echo "===== $n ====="; ip -n "$n" -br addr; ip -n "$n" route; done
  echo 'Traceroute A1 -> B1:'; ip netns exec a1 traceroute -n -m 8 -w 1 10.2.0.10 || true
  ;;
 down)
  for n in "${N[@]}"; do ip netns del "$n" 2>/dev/null || true; done
  echo 'Namespaces removed.'
  ;;
 *) echo "Usage: sudo $0 {up|verify|down}"; exit 2;;
esac

#!/usr/bin/env bash
# Usage: sudo ./scripts/capture.sh start|stop [label]
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p captures
case "${1:-}" in
 start)
  label=${2:-trial};
  # Record outer WireGuard UDP in the routed core and inner LAN traffic separately.
  ip netns exec r1 tcpdump -U -ni r1r2 -w "captures/${label}-outer.pcapng" 'udp port 51820' >/dev/null 2>&1 & echo $! > "captures/${label}-outer.pid"
  ip netns exec gwa tcpdump -U -ni lan -w "captures/${label}-siteA-inner.pcapng" 'icmp or tcp or udp' >/dev/null 2>&1 & echo $! > "captures/${label}-inner.pid"
  echo "Captures started. Generate traffic now; stop with sudo $0 stop $label";;
 stop)
  label=${2:-trial}; for part in outer inner; do f="captures/${label}-${part}.pid"; if [ -f "$f" ]; then kill -INT "$(cat "$f")" 2>/dev/null || true; rm -f "$f"; fi; done
  echo "Capture stopped. Review captures/${label}-*.pcapng in Wireshark.";;
 *) echo "Usage: sudo $0 {start|stop} [label]"; exit 2;;
esac

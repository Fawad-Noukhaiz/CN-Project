#!/usr/bin/env bash
# Configure symmetric delay/loss on the R1-R2 core link; run as root.
set -euo pipefail
case "${1:-}" in
 clear) ip netns exec r1 tc qdisc del dev r1r2 root 2>/dev/null || true; ip netns exec r2 tc qdisc del dev r2r1 root 2>/dev/null || true; echo 'Core impairments cleared.';;
 set) delay=${2:?delay ms, e.g. 10}; loss=${3:-0};
  ip netns exec r1 tc qdisc replace dev r1r2 root netem delay "${delay}ms" loss "${loss}%"
  ip netns exec r2 tc qdisc replace dev r2r1 root netem delay "${delay}ms" loss "${loss}%"
  ip netns exec r1 tc qdisc show dev r1r2; ip netns exec r2 tc qdisc show dev r2r1;;
 *) echo "Usage: sudo $0 set <one-way-delay-ms> [loss-percent] | clear"; exit 2;;
esac

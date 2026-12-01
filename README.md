# Project 6 — WireGuard VPN lab package

This package implements what can be prepared without claiming a run in this hosted workspace: a Linux-namespace routed topology script, WireGuard configuration script, capture helper, impairment helper, blank results template, report template, and beginner explainer PDF. The sandbox cannot run this privileged kernel-networking project or create genuine experiment traces. **No measurements or `.pcapng` evidence are fabricated.** Run on an Ubuntu 22.04/24.04 VM.

## Files
- `scripts/topology.sh`: create/verify/remove namespace topology (R1/R2, GW-A/GW-B, R3, A1/B1, road-warrior).
- `scripts/wireguard.sh`: create WireGuard interfaces/peers and site-to-site + remote-access routes. Private keys are generated locally in `artifacts/keys/`; do not share them.
- `scripts/capture.sh`: capture outer WireGuard UDP at core and inner traffic at Site A.
- `scripts/impair.sh`: symmetric delay/loss on the R1–R2 core link, or clear it.
- `results/template.csv`: blank original results template.
- `results/summary.csv`: compiled trial summaries from user-reported VM measurements; see provenance/limitations in `FINAL_REPORT_DRAFT.md`.
- `REPORT_TEMPLATE.md`: original technical report outline.
- `FINAL_REPORT_DRAFT.md`: results-led report draft; add and verify local evidence/screenshots, references and required AI-use disclosure before submission.
- `docs/EXPLAINER.pdf`: beginner-level explanation of concepts and evidence.

## Ubuntu install
On a disposable Ubuntu 22.04/24.04 VM with internet:
```bash
sudo apt update
sudo apt install -y iproute2 wireguard-tools tcpdump wireshark iperf3 traceroute nftables openvpn python3
cd ~/VPN_Lab
```
All lab commands below require sudo. If an existing topology is present, clean it first: `sudo ./scripts/topology.sh down`.

## Routed baseline and WireGuard POC
```bash
sudo ./scripts/topology.sh up
sudo ./scripts/topology.sh verify
```
The baseline connects Site A and Site B through two core routers and assigns a third router/home LAN for the roaming client. It uses static routes. The script also adds NAT on R3 for the remote client. Check router tables and run baseline probes:
```bash
sudo ip -n r1 route; sudo ip -n r2 route
sudo ip netns exec a1 traceroute -n 10.2.0.10
sudo ip netns exec a1 ping -c 3 10.2.0.10
```
Now configure WireGuard:
```bash
sudo ./scripts/wireguard.sh up
sudo ./scripts/wireguard.sh show
sudo ip netns exec a1 ping -c 3 10.2.0.10
sudo ip netns exec road ping -c 3 10.1.0.10
```
The first ping may trigger a handshake. Check `latest handshake` and transfer counters with `wg show`. The WG script uses generated private keys that remain in `artifacts/keys` (mode 600). Do not upload/share that directory. Public keys are not secret. This is a lab example; review firewall and security policy before use outside an isolated VM.

## Captures
Start the captures before sending traffic:
```bash
sudo ./scripts/capture.sh start demo
sudo ip netns exec a1 ping -c 5 10.2.0.10
sudo ip netns exec road ping -c 5 10.1.0.10
sudo ./scripts/capture.sh stop demo
```
Open `captures/demo-outer.pcapng` and `captures/demo-inner.pcapng` in Wireshark. Outer capture filters UDP/51820 on R1's core interface; inner capture observes Site A LAN traffic. The true first handshake packets are only captured if capture starts before the first peer traffic; repeat after restarting peers or use a fresh label if needed. Verify capture contents and save screenshots with packet details. For application testing, start `iperf3 -s` in B1 and capture client output, e.g. `sudo ip netns exec b1 iperf3 -s` (run in a separate terminal), then `sudo ip netns exec a1 iperf3 -c 10.2.0.10 -t 20`.

## Controlled impairment
`impair.sh set` accepts one-way delay and optional loss. It applies the same values to both directions so a configured 10 ms each way is approximately 20 ms added RTT:
```bash
sudo ./scripts/impair.sh set 10 0
sudo ./scripts/impair.sh set 50 2
sudo ./scripts/impair.sh set 100 5
sudo ./scripts/impair.sh clear
```
Record `tc qdisc show` output for each condition. Run each condition at least three times and place all actual trial values and settings into `results/template.csv`. Calculate mean and sample standard deviation (or range); include timeouts/failures. Keep all other settings constant. These commands only implement delay/loss, not bandwidth shaping; use `tc tbf` if your experiment includes bandwidth and document the exact rate/burst/latency.

## MTU and remaining deliverables
WireGuard is configured with interface MTUs from the kernel default; systematic MTU/PMTUD comparison is not automated yet. Perform controlled DF-ping tests only after validating the topology and add explicit interface MTU values, record test payload sizes, capture any ICMP type 3/code 4, and compare with an adjusted WG MTU / TCP MSS clamp. Avoid claiming a PMTU black hole unless the packet evidence and transfer behavior support it.

OpenVPN was subsequently configured and tested by the student in the Ubuntu VM using a temporary static-key site-to-site tunnel (UDP/1194, AES-256-CBC/SHA-256, tun MTU 1420); both processes reported `Initialization Sequence Completed`, and repeated A1→B1 throughput and ping trials were reported. This minimal configuration emits deprecation warnings and is for lab comparison only, not production. Results reported in chat are compiled in `results/summary.csv` and `FINAL_REPORT_DRAFT.md`; the hosted workspace cannot verify the student's local raw files or captures. Before submission, confirm raw files, attach screenshots/packet analysis, add OS/kernel/package versions and references, verify personal/course details, and include the course-required AI-use disclosure. Do not claim incomplete evidence has been attached.

## Troubleshooting and cleanup
- `Operation not permitted`: run with sudo; if still present, use a full Ubuntu VM rather than an unprivileged container.
- `wg: command not found`: `sudo apt install wireguard-tools`.
- `Namespace exists`: `sudo ./scripts/topology.sh down` and recreate.
- No handshake: check `wg show`, route tables, and that interfaces are up; generate traffic to trigger the remote peer. Ensure the topology script completed successfully.
- Ping fails: check routes in both directions (`ip -n NAME route`), forwarding (`ip netns exec NAME sysctl net.ipv4.ip_forward`), and WG peer AllowedIPs.
- Remove all lab namespaces: `sudo ./scripts/wireguard.sh down; sudo ./scripts/topology.sh down`. Keep/remove private keys consciously; `sudo rm -rf artifacts/keys` permanently deletes them.

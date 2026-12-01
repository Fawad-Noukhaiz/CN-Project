# Project 6 — Architecture Diagram and Addressing Plan

**Project:** Remote-Access and Site-to-Site VPN with WireGuard: Tunneling, Overhead and MTU  
**Course:** CS3001 Computer Networks  
**Status note:** WireGuard site-to-site and road-warrior, OpenVPN static-key site-to-site, and MTU/PMTUD experiments were reported as completed in the Ubuntu namespace lab. OpenVPN was a minimal temporary comparison configuration, not a production profile. See `FINAL_REPORT_DRAFT.md` for reported results and evidence limitations.

## Topology

```text
                         Site A LAN: 10.1.0.0/24
                  +--------------------------------+
                  |                                |
             A1 eth0                           GW-A lan
          10.1.0.10/24                         10.1.0.1/24
                  |                                |
                  +--------------------------------+
                                                   GW-A wan 203.0.113.2/30
                                                        |
                                             203.0.113.1/30
                                                       R1
                         198.51.100.1/30  R1--R2  198.51.100.2/30
                                                       R2
                   +-------------------------------+--+------------------------+
                   |                               |                           |
           GW-B wan .2/30                 R3 wan 198.18.0.2/30       (R2 r2home .1/30)
           192.0.2.0/30                   NAT / Home router
                   |                               |
          GW-B wan 192.0.2.2/30            R3 lan 192.168.50.1/24
                   |                               |
          GW-B lan 10.2.0.1/24              Road client 192.168.50.10/24
                   |
          B1 eth0 10.2.0.10/24
          Site B LAN: 10.2.0.0/24

WireGuard overlay (wg0): 10.99.0.0/24
  GW-A 10.99.0.1; GW-B 10.99.0.2; Road client 10.99.0.10
  Site A <-> Site B and Road <-> GW-A outer transport: UDP/51820
```

> The ASCII layout is conceptual; the interface/address table below is authoritative. All namespaces run on one Ubuntu host but have independent network stacks and are connected by virtual Ethernet pairs. R1 and R2 are the two routed core routers; R3 provides the remote user's NAT/home LAN.

## Devices, interfaces and IP addressing

| Node/device | Interface | Address/prefix | Purpose / connected peer |
|---|---|---|---|
| A1 (Site A host) | eth0 | 10.1.0.10/24 | LAN host; default gateway 10.1.0.1 |
| GW-A | lan | 10.1.0.1/24 | Site A LAN gateway |
| GW-A | wan | 203.0.113.2/30 | Link to R1 at 203.0.113.1 |
| GW-A | wg0 | 10.99.0.1/24 | WireGuard hub/interface; UDP listen port 51820 |
| R1 | r1gw | 203.0.113.1/30 | Link to GW-A |
| R1 | r1r2 | 198.51.100.1/30 | Impaired core link to R2 |
| R2 | r2r1 | 198.51.100.2/30 | Impaired core link to R1 |
| R2 | r2gb | 192.0.2.1/30 | Link to GW-B at 192.0.2.2 |
| GW-B | wan | 192.0.2.2/30 | Link to R2 |
| GW-B | lan | 10.2.0.1/24 | Site B LAN gateway |
| GW-B | wg0 | 10.99.0.2/24 | WireGuard site peer; UDP listen port 51820 |
| B1 (Site B host) | eth0 | 10.2.0.10/24 | iperf3 server TCP/5201; default gateway 10.2.0.1 |
| R2 | r2home | 198.18.0.1/30 | Link to R3 WAN at 198.18.0.2 |
| R3 (home/NAT router) | wan | 198.18.0.2/30 | Upstream link to R2; masquerades Home LAN traffic |
| R3 | lan | 192.168.50.1/24 | Home LAN gateway and NAT boundary |
| Road client | eth0 | 192.168.50.10/24 | Home-side client; default gateway 192.168.50.1 |
| Road client | wg0 | 10.99.0.10/24 | WireGuard remote-access address; ephemeral outer UDP source port |

The script also installs a required R1 static route for `198.18.0.0/30` via `198.51.100.2`. This route provides a return path to R3's WAN/NAT address.

## Subnets

| Subnet | Prefix | Use |
|---|---|---|
| Site A LAN | 10.1.0.0/24 | A1 and GW-A LAN |
| Site B LAN | 10.2.0.0/24 | B1 and GW-B LAN |
| GW-A–R1 WAN | 203.0.113.0/30 | GW-A/R1 routed link |
| R1–R2 core | 198.51.100.0/30 | Routed core; impairment applied on both egress sides |
| R2–GW-B WAN | 192.0.2.0/30 | GW-B/R2 routed link |
| R2–R3 home WAN | 198.18.0.0/30 | R3 uplink and NAT source address |
| Home LAN | 192.168.50.0/24 | Road-warrior client behind R3 NAT |
| WireGuard overlay | 10.99.0.0/24 | WG peer interface addresses |

## Ports and protocols

| Flow/service | Protocol/port | Notes |
|---|---|---|
| WireGuard site-to-site outer tunnel | UDP/51820 | GW-A and GW-B exchange encrypted tunnel packets across routed core |
| WireGuard remote-access outer tunnel | UDP/51820 destination at GW-A | Road client initiates from behind R3 NAT; source UDP port is dynamically assigned (e.g., 59086) |
| iperf3 throughput test | TCP/5201 | B1 server; A1 client for Site A–Site B tests |
| Ping | ICMP Echo Request/Reply | Inner test traffic between hosts or road client and Site A |
| Traceroute | UDP probes / ICMP Time Exceeded | A1 to B1 shows routed hops in baseline |
| OpenVPN comparison | Proposed UDP/1194 | Not configured/verified in the current POC; mark as planned unless completed |
| SSH/management | Not configured | No management service is required by the namespace POC |

## Communication flows

1. **Plain routed A1-to-B1 baseline:** A1 `10.1.0.10` → GW-A `10.1.0.1` → R1 → R2 → GW-B `10.2.0.1` → B1 `10.2.0.10`; response follows static return routes.
2. **WireGuard site-to-site:** inner A1/B1 traffic is routed into wg0 using peer AllowedIPs; GW-A and GW-B carry it as encrypted UDP/51820 over the R1–R2 underlay. GW-B decrypts and forwards to Site B LAN.
3. **WireGuard remote access:** Road `10.99.0.10` sends inner traffic to Site A via wg0. Outer UDP/51820 travels from the client's home-side namespace through R3 NAT (`198.18.0.2`) → R2 → R1 → GW-A (`203.0.113.2`). GW-A decrypts and forwards to A1. Reply traffic returns through the tunnel; PersistentKeepalive is configured on the roaming peer.
4. **Impairments:** `tc netem` delay/loss is installed on R1 `r1r2` and R2 `r2r1` egresses to affect the core in both directions. Record qdisc settings and measured outcomes separately.
5. **Captures:** Outer capture on R1 `r1r2` shows underlay IP/UDP/51820 and encrypted WireGuard payload. Inner capture on GW-A `lan` shows decrypted LAN-side ICMP/TCP/UDP traffic.

## Static routing summary

- A1, B1, Road use their local gateway as default route.
- R1 routes Site A via GW-A; Site B, GW-B WAN, Home WAN and Home LAN via R2.
- R2 routes Site A and GW-A WAN via R1; Site B via GW-B; Home LAN via R3.
- GW-A and GW-B use their connected WAN routers as next hops for underlay and their WG peers for tunnel prefixes when WireGuard is active.
- R3 routes upstream via R2 and applies masquerade to the Home LAN on its WAN interface.

## Diagram/evidence checklist for submission

- Capture a screenshot of this topology/address plan in a Markdown viewer or export the Markdown to PDF/image if required.
- Include `ip -n r1 route`, `ip -n r2 route` and the successful A1→B1 traceroute.
- Label which flows are observed inside the tunnel versus as encrypted outer UDP.
- Keep private WireGuard key files out of submitted materials.

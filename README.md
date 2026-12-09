<div align="center">

# Hunnter-UI `v2.0.1`

### Next-Generation Multi-Protocol VPN Control Panel — Engineered for Speed, Precision & Cyber-Glass Aesthetics

[![Version](https://img.shields.io/badge/Release-v2.0.1-7c3aed?style=for-the-badge)](https://t.me/hunnter_vpn)
[![Platform](https://img.shields.io/badge/Ubuntu-amd64-06b6d4?style=for-the-badge&logo=ubuntu&logoColor=white)](https://t.me/hunnter_vpn)
[![Telegram](https://img.shields.io/badge/Telegram-@hunnter__vpn-229ED9?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/hunnter_vpn)
[![License](https://img.shields.io/badge/License-GPL--3.0-84cc16?style=for-the-badge)](#license)

**V2Ray (Xray-core) · OpenVPN · L2TP/IPsec · IKEv2 Outbound · Iran-Only IP Limit · Fail2ban**

</div>

---

## Overview

**Hunnter-UI** is an independent, high-performance Linux VPN management panel built around a single lightweight Go binary and a **Cyber-Glass** web interface. It unifies **V2Ray (Xray-core)**, **OpenVPN**, **L2TP/IPsec**, and **IKEv2 XFRM outbounds** under one dashboard with strict single-device controls, Iran-aware IP enforcement, live telemetry, and full atomic backup/restore.

---

## Key Capabilities

### Multi-Protocol Architecture
- **V2Ray / Xray-core Engine:** Full support for `VLESS`, `VMess`, `Trojan`, `Shadowsocks`, `WireGuard`, `Hysteria`, `TUIC`, `MTProto`, `REALITY`, `XHTTP`, routing rules, balancers, and subscription links.
- **Managed OpenVPN Inbound:** Automatic ECDSA P-256 PKI & `tls-crypt` generation, one-click downloadable `.ovpn` client profiles, strict **1-device-per-user** atomic session locking, and direct or IKEv2 egress steering.
- **Managed L2TP/IPsec Inbound:** strongSwan + `xl2tpd` + `pppd` (MS-CHAPv2) with strict **1-device-per-user** enforcement and policy-routed egress (direct or through an IKEv2 outbound).
- **IKEv2 Outbound (XFRM Bridge):** Native strongSwan (`swanctl`) client tunnels (`EAP-MSCHAPv2`, `PSK`, `X.509 Certificate`) exposed as interface-bound Xray outbounds — fully compatible with Routing Rules, Balancers, Ping tests, and a **Shared Certificate Manager**.

### Smart Security & Connection Control
- **Iran-Only IP Limit (`geoip:ir`) + Fail2ban (5m Ban):** V2Ray IP limits monitor live connections via Xray's online-stats API, count **Iranian IPs only** (foreign/VPN IPs are exempt), and ban excess IPs via `Fail2ban` (`3x-ipl` jail, default **5 minutes**) while keeping SSH and panel ports exempt.
- **Strict Single-Device Enforcement (OpenVPN & L2TP):** Rejects any second simultaneous device immediately at connection time without disrupting the active user session.
- **Zero-Loss Backup & Restore:** Database exports and imports preserve every inbound, client, routing rule, shared IKEv2 certificate set, and OpenVPN PKI automatically.

### Cyber-Glass Interface & Live Telemetry
- **Dual-Theme Engine:** Signature **Cyber-Glass** theme (animated lightweight neon cable flow, crystal translucent cards & modals) plus a clean **Dark** theme.
- **Real-Time Overview Dashboard:** Live CPU, RAM, SWAP, Storage gauges, throughput & TCP/UDP connection charts (`Live`, `5m`, `6h`, `12h`), live `Ping` indicator, per-protocol **Online Users** counter (`V2Ray`, `OpenVPN`, `L2TP`), and interactive world radar map.

---

## Quick Install (Ubuntu `amd64`)

### Option 1 — Private GitHub Repo (One-Line Install)
Generate a read-only GitHub Personal Access Token (`Contents: Read-only`) and run as `root` on Ubuntu `20.04 / 22.04 / 24.04`:

```bash
GH_TOKEN="YOUR_GITHUB_TOKEN" GH_REPO="hunntervpn/hunnter-ui" \
  bash <(curl -fsSL -H "Authorization: Bearer YOUR_GITHUB_TOKEN" -H "Accept: application/vnd.github.raw+json" \
  https://api.github.com/repos/hunntervpn/hunnter-ui/contents/install-hunnter.sh)
```

### Option 2 — Local Install
Upload `hunnter-ui-linux-amd64.tar.gz` (or `hunnter-ui-linux-amd64`) and `install-hunnter.sh` to the same folder on your Ubuntu server and run:

```bash
sudo bash install-hunnter.sh
```

The installer automatically provisions:
- `strongSwan` (`swanctl` + `charon-systemd`), `OpenVPN`, `xl2tpd`, `ppp`, `iptables`, `Fail2ban`
- `Xray-core` (`linux-amd64`) + `geoip.dat` & `geosite.dat`
- Kernel tuning (`net.ipv4.ip_forward=1`, `rp_filter=0`)
- `Fail2ban` jail `3x-ipl` (`bantime = 5m`, SSH & panel ports exempt)
- `systemd` service (`hunnter-ui`) & CLI manager (`hunnter-ui`)

---

## Server CLI & Interactive Menu

Type `hunnter` (or `hunnter-ui`) in SSH to open the full **26-option interactive Hunnter-UI Management Menu** (Install/Update/Uninstall, Reset Credentials/Base Path/Port, Start/Stop/Restart/Logs, SSL ACME & Cloudflare DNS-01, IP Limit & Fail2ban Management, UFW Firewall, SSH Port Forwarding, PostgreSQL Management, BBR, Geo Files Update, Speedtest by Ookla, and live IKEv2/OpenVPN/L2TP status):

```bash
hunnter                # Launch full interactive management menu (aliases: hunnter-ui, x-ui)
hunnter status         # Service status
hunnter restart        # Restart panel & runtime
hunnter info           # Show panel port, path & SSL state
hunnter logs           # Live service logs
hunnter fail2ban       # Live Fail2ban 3x-ipl jail status
hunnter bans           # Recent IP-limit ban/unban log
hunnter unban <IP>     # Unban a specific IP (or omit IP to unban all)
hunnter vpn            # Live IKEv2 / OpenVPN / L2TP runtime status
hunnter bbr            # Enable TCP BBR
hunnter geo            # Update geoip.dat & geosite.dat
```

---

## Community & Updates

- **Official Telegram Channel:** [t.me/hunnter_vpn](https://t.me/hunnter_vpn)

## License

Released under the **GNU General Public License v3.0 (GPL-3.0)**.

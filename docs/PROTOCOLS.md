# Supported Protocols & Security Architecture

## 1. V2Ray / Xray-core (`v26.11.9`)
- Supports VLESS (including REALITY & XHTTP), VMess, Trojan, Shadowsocks, WireGuard, Hysteria, TUIC, and MTProto.
- Bundled directly inside every architecture archive with `geoip.dat` and `geosite.dat`.

## 2. Managed OpenVPN Inbound
- Automatic ECDSA P-256 PKI and `tls-crypt` key generation per inbound.
- One-click `.ovpn` client profile downloads (panel + `/sub/:subId`), live `status.log` + disconnect-hook traffic & `Last Online` tracking, strict single-device-per-user session locking, and immediate `mgmt.sock` eviction on disable or quota exhaustion.
- Automatic `tun` provisioning, NAT masquerading, and optional egress via an IKEv2 outbound.

## 3. Managed L2TP/IPsec Inbound
- Runs on `strongSwan` (`charon-systemd` / `swanctl`), `xl2tpd`, and `pppd` (MS-CHAPv2).
- Uses modern `swanctl` transport selectors (`local_ts = dynamic[udp/1701]`, `remote_ts = dynamic[udp]`), enforces strict single-device session locking, tracks live PPP traffic & `Last Online`, and terminates active sessions immediately on disable or quota exhaustion.

## 4. IKEv2 Outbound (XFRM Bridge)
- Establishes strongSwan client tunnels (`EAP-MSCHAPv2`, `PSK`, `X.509`) over Linux kernel XFRM interfaces.
- Exposed inside Routing Rules, Balancers, and Ping diagnostics, with a Shared Certificate Manager.

## 5. Iran-Only IP Limit & Opt-In Fail2ban
- Counts active Iranian IPs (`geoip:ir`) via Xray's online-stats API.
- Fail2ban (`3x-ipl` jail) is opt-in and can be installed, tuned (ban duration in minutes), inspected, or removed directly in **Routing → Fail2ban** or via `hunnter` → Option `19`.

# Changelog

## v2.0.3
### Bug Fixes (Resolved from v2.0.1)
- **OpenVPN & L2TP Subscription 404 Fixed (#1):** Subscription URLs (`/sub/:subId`) for OpenVPN-only and L2TP-only clients previously returned `404 Not Found` because `loadInboundsBySubId` excluded `openvpn`/`l2tp` and empty V2Ray link slices triggered a 404. Both protocols are now first-class subscribers.
- **OpenVPN & L2TP Live Traffic & Online Tracking Fixed (#2):** Previously OpenVPN and L2TP clients showed `0 B` usage and never updated `Last Online` or `Online` status. Added live delta polling (`status.log` + disconnect hooks for OpenVPN, `/sys/class/net/pppX/statistics` + `ip-down` hooks for L2TP) charging both client and inbound traffic counters and updating `Last Online` immediately on connect.
- **Immediate Session Eviction on Disable / Quota Depletion (#2):** OpenVPN (`mgmt.sock` `kill <user>`) and L2TP (`pppd` `SIGTERM`) now immediately disconnect active sessions when a client is disabled, deleted, or exceeds traffic/expiry limits—without interrupting other connected users.
- **Multi-Protocol Credential Consistency Fixed (#3):** Creating or updating a client attached to multiple protocols (e.g. OpenVPN + L2TP) now normalizes credentials across all target inbounds before serialization so passwords never desync.
- **Subscription Security & Hygiene (#1):** Disabled and quota-depleted clients are now excluded from OpenVPN `.ovpn` downloads and active credential cards; `.ovpn` `Content-Disposition` filenames are sanitized.
- **Client & Inbound Modal Improvements (#3):** Auto-preselects single OpenVPN/L2TP inbounds when adding clients from their protocol tab, exposes the Password field with Regenerate directly on Tab 1 (Basics), adds copyable Server/Username/Password + direct `.ovpn` download to Client Info, QR, and Inbound Info (Client tab), hides irrelevant `Flow: None` rows, and fixes misleading "No Sub ID" banners in QR modal.

### Visual & UX Enhancements (#4)
- **Cyber-Glass Subscription Page:** Redesigned `/sub/:subId` with dark frosted Cyber-Glass styling, live usage/remaining/expiry hero (Jalali Shamsi dates rendered in crisp English digits `0-9` across both panel and subscription page), one-click `.ovpn` profile download, OpenVPN/L2TP/V2Ray credential cards with Copy buttons, smart protocol-aware tabs, responsive mobile layout, and header links (`@hunnter_vpn`, Support `@Tarsidia`, and `GitHub`).
- **Panel & Login Polish:** Darker frosted modals (`blur(26px)`) and sponsor cards (`blur(18px)`), added **Hunnter-UI GitHub** sponsor card with Octocat logo, GitHub quick links in sidebar header, version badge (`v2.0.3`), overview action bar, and login footer, plus refined Login neon cable pulses aligned along the server-room cables alongside the signature wave ribbon.

## v2.0.1
- Added full in-panel **Fail2ban** management tab under **Routing → Fail2ban** (install/uninstall, ban duration, manual ban/unban, unban all, allowlist, live & ban logs, service restart).
- Made Fail2ban opt-in during installation (enable anytime via Web Panel or `hunnter` CLI).
- Added interactive username, password, and port setup prompts (defaults: `admin` / `admin` / `2053`) with direct IP login summary and `hunnter` CLI menu guide.
- Bundled all-in-one multi-architecture archives (`linux-amd64`, `linux-arm64`, `linux-386`, `linux-armv7`, `linux-armv6`, `linux-armv5`, `linux-s390x`, `windows-amd64`) with matching `Xray-core v26.11.9`, `geoip.dat`, `geosite.dat`, CLI menu, and `.sha256` verification files.
- Fixed strongSwan 5.9+ L2TP transport selector (`remote_ts = dynamic[udp]`), isolated legacy `strongswan-starter` & stock `xl2tpd`, and added automatic free subscription port selection when `2096` is occupied.
- Refined Cyber-Glass UI with frosted pinnable sidebar (`16px`/`22px`) and crystal translucent dashboard cards (`0.3px`).
- Added official Ookla Speedtest auto-download to `hunnter` CLI option `25`.

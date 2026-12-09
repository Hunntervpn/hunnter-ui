# Changelog

## v2.0.1
- Added full in-panel **Fail2ban** management tab under **Routing → Fail2ban** (install/uninstall, ban duration, manual ban/unban, unban all, allowlist, live & ban logs, service restart).
- Made Fail2ban opt-in during installation (enable anytime via Web Panel or `hunnter` CLI).
- Added interactive username, password, and port setup prompts (defaults: `admin` / `admin` / `2053`) with direct IP login summary and `hunnter` CLI menu guide.
- Bundled all-in-one multi-architecture archives (`linux-amd64`, `linux-arm64`, `linux-386`, `linux-armv7`, `linux-armv6`, `linux-armv5`, `linux-s390x`, `windows-amd64`) with matching `Xray-core v26.11.9`, `geoip.dat`, `geosite.dat`, CLI menu, and `.sha256` verification files.
- Fixed strongSwan 5.9+ L2TP transport selector (`remote_ts = dynamic[udp]`), isolated legacy `strongswan-starter` & stock `xl2tpd`, and added automatic free subscription port selection when `2096` is occupied.
- Refined Cyber-Glass UI with frosted pinnable sidebar (`16px`/`22px`) and crystal translucent dashboard cards (`0.3px`).
- Added official Ookla Speedtest auto-download to `hunnter` CLI option `25`.

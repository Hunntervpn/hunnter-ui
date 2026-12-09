# Hunnter-UI v2.0.3 — Installation Guide

## Requirements
- Ubuntu `20.04 / 22.04 / 24.04` or Debian `11 / 12` (`root` access)
- Supported CPU architectures: `amd64`, `arm64`, `386`, `armv7`, `armv6`, `armv5`, `s390x` (plus standalone `windows-amd64` zip)

## One-Line Installation
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Hunntervpn/hunnter-ui/main/install-hunnter.sh)
```

During initial installation, the script prompts for:
- **Username** (press Enter for `admin`)
- **Password** (press Enter for `admin`)
- **Panel Port** (press Enter for `2053`)

At completion, it prints your direct `http://<SERVER_IP>:<PORT>` login URL, credentials, subscription port, and CLI shortcut.

## Interactive Terminal Menu
Type `hunnter` (or `hunnter-ui`) in SSH to manage the panel, SSL certificates (ACME & Cloudflare DNS-01), Fail2ban/IP Limit, UFW Firewall, BBR, Geo databases, Ookla Speedtest, and live VPN runtimes.

## Migrating from an Existing SQLite Backup
Export your `x-ui.db` backup, keep a spare copy, import it from **Panel Settings → Backup**, and restart the service (`hunnter restart`).

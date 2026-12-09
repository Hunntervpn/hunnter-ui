# Security Policy

## Recommended Hardening
- Change default panel credentials immediately after first login (or supply strong credentials during installation).
- Enable HTTPS/TLS via `hunnter` → Option `17` (ACME Domain / 6-day IP certificate) or Option `18` (Cloudflare DNS-01).
- Restrict exposed ports using `hunnter` → Option `20` (UFW Firewall).
- Verify release downloads against the published `.sha256` checksum files.

## Reporting Issues
Contact the Hunnter-UI maintainers via the official Telegram channel: https://t.me/hunnter_vpn

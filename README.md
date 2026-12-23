<div align="center">

# Hunnter-UI `v3.0.6`

**All-in-One Multi-Protocol VPN Control Panel — Online & 100% Offline Ready**  
**پنل جامع مدیریت چندپروتکلی VPN — نصب کامل آنلاین و آفلاین با تمام پیش‌نیازها در یک پکیج**

[![Release](https://img.shields.io/badge/Release-v3.0.6-22d3ee?style=for-the-badge&logo=github)](https://github.com/Hunntervpn/hunnter-ui/releases/tag/v3.0.6)
[![Xray-core](https://img.shields.io/badge/Xray--core-v26.11.9-a855f7?style=for-the-badge)](https://github.com/XTLS/Xray-core)
[![Telegram](https://img.shields.io/badge/Telegram-@hunnter__vpn-26A5E4?style=for-the-badge&logo=telegram)](https://t.me/hunnter_vpn)

</div>

---

## 1. Quick Online Install & Upgrade (One-Click)

Run as `root` on **Ubuntu / Debian** — automatically installs **Hunnter-UI + Xray-core v26.11.9 + GeoIP/GeoSite + OpenVPN + Easy-RSA + L2TP/IPsec (strongSwan & xl2tpd & ppp) + IKEv2 + Fail2ban + `tc` Bandwidth Control**:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Hunntervpn/hunnter-ui/main/install-hunnter.sh)
```

---

## 2. Offline / SFTP All-in-One Installation (Zero Internet Required)

Every `hunnter-ui-linux-amd64.tar.gz` release archive bundles the **Panel binary + Xray-core + GeoIP/GeoSite + `install-hunnter.sh` + `hunnter-ui.sh` + `offline-debs/` (all OpenVPN, strongSwan/L2TP/IKEv2, xl2tpd, ppp, Easy-RSA & Fail2ban `.deb` packages)**:

1. Download **`hunnter-ui-linux-amd64.tar.gz`** from [Releases (`v3.0.6`)](https://github.com/Hunntervpn/hunnter-ui/releases/tag/v3.0.6).
2. Upload it to your server via SFTP (e.g. into `/root/`).
3. Extract and run the bundled installer:

```bash
mkdir -p /root/hunnter-offline && tar -xzf /root/hunnter-ui-linux-amd64.tar.gz -C /root/hunnter-offline
cd /root/hunnter-offline
sudo bash install-hunnter.sh
```

> The installer automatically detects `offline-debs/`, `bin/`, and the local binary — installing **every single prerequisite and VPN service** cleanly without needing external downloads!

---

## ۱. نصب و آپدیت سریع آنلاین (تک‌دستوری با تمام پیش‌نیازها)

دستور زیر را با دسترسی `root` روی **Ubuntu / Debian** اجرا کنید تا **پنل + هسته Xray + GeoIP/GeoSite + پیش‌نیازهای کامل OpenVPN، L2TP/IPsec، IKEv2، Fail2ban و محدودیت سرعت (`tc`)** به‌صورت خودکار و یکجا نصب شوند:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Hunntervpn/hunnter-ui/main/install-hunnter.sh)
```

---

## ۲. راهنمای نصب کاملاً آفلاین از طریق SFTP (همه‌چیز در یک فایل)

فایل `hunnter-ui-linux-amd64.tar.gz` در صفحه ریلیز شامل **باینری پنل + هسته Xray + فایل‌های GeoIP/GeoSite + اسکریپت `install-hunnter.sh` + منوی `hunnter` + پوشه `offline-debs/` (تمام پکیج‌های اصلی و بدون دستکاری OpenVPN، strongSwan، xl2tpd، ppp، Easy-RSA و Fail2ban)** است:

1. فایل **`hunnter-ui-linux-amd64.tar.gz`** را از صفحه [Releases (`v3.0.6`)](https://github.com/Hunntervpn/hunnter-ui/releases/tag/v3.0.6) دانلود کنید.
2. فایل را با **SFTP** به سرور (مثلاً پوشه `/root/`) منتقل کنید.
3. دستورات زیر را در ترمینال سرور اجرا کنید:

```bash
mkdir -p /root/hunnter-offline && tar -xzf /root/hunnter-ui-linux-amd64.tar.gz -C /root/hunnter-offline
cd /root/hunnter-offline
sudo bash install-hunnter.sh
```

> اسکریپت به‌صورت خودکار بسته‌های آفلاین موجود در `offline-debs/` و فایل‌های Xray را شناسایی و **صفر تا صد پنل، OpenVPN، L2TP/IPsec و Fail2ban** را یکجا نصب و فعال می‌کند.

---

## Key Features (`v3.0.6`)

- **All-in-One Prerequisites Included (Online & Offline)**: OpenVPN, Easy-RSA, strongSwan (`charon-systemd` + extra plugins), `xl2tpd`, `ppp`, Fail2ban (`3x-ipl`), `iproute2`/`tc`, `iptables`, `sqlite3`, and `jq`.
- **Live Client IP Logging for All Users (Including Unlimited `Limit IP = 0`)**: Graphical Fail2ban Event Logs show live connected IPs with timestamps, usernames, and offline SVG country flags — without banning unlimited users.
- **Full `webBasePath` Support**: Cyber-Glass backgrounds, animations, and assets load identically with zero 404s under any secret panel path.
- **Per-Client Bandwidth Limits (`Mbps`)**: Independent speed caps for V2Ray/Xray, OpenVPN, and L2TP inside the client form.
- **Direct + Tunnel VPN Modes**: Deliver both direct and tunneled configs (`Both`, `Direct`, `Tunnel`) for OpenVPN & L2TP on the subscription page.
- **Modern Subscription Portal**: Live Online/Offline badge, customizable Support & Channel URL, and official App Store / Google Play client cards (**Happ**, **Hiddify**, **V2Box**, **Sing-box**, **V2RayNG**, **Npv Tunnel**).
- **HWID Device Management**: Unique SHA-256 hardware fingerprint tracking and per-device blocking.

---

## CLI Management Commands

| Command | Description |
| --- | --- |
| `hunnter` | Open interactive management menu |
| `hunnter status` / `restart` | Check service status or restart panel |
| `hunnter info` / `version` | Show panel URL, database & version |
| `hunnter update` | Update to the latest release |
| `hunnter fail2ban` / `bans` | Manage Fail2ban & view banned IPs |
| `hunnter logs` | View live panel logs |

---

<div align="center">

**Telegram Channel / کانال تلگرام:** [@hunnter_vpn](https://t.me/hunnter_vpn) · **Releases:** [All Versions](https://github.com/Hunntervpn/hunnter-ui/releases)

</div>

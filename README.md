<div align="center">

# Hunnter-UI `v3.0.5`

**Modern Multi-Protocol VPN Control Panel — Cyber-Glass UI, Smart Security & Multi-Node Ready**  
**پنل حرفه‌ای مدیریت چندپروتکلی VPN با رابط کاربری Cyber-Glass، امنیت هوشمند و کنترل پهنای باند**

[![Release](https://img.shields.io/badge/Release-v3.0.5-22d3ee?style=for-the-badge&logo=github)](https://github.com/Hunntervpn/hunnter-ui/releases/tag/v3.0.5)
[![Xray-core](https://img.shields.io/badge/Xray--core-v26.11.9-a855f7?style=for-the-badge)](https://github.com/XTLS/Xray-core)
[![Telegram](https://img.shields.io/badge/Telegram-@hunnter__vpn-26A5E4?style=for-the-badge&logo=telegram)](https://t.me/hunnter_vpn)

</div>

---

## Quick Install & Upgrade (One-Click)

Run this command as `root` on **Ubuntu / Debian** (auto-detects architecture `amd64`, `arm64`, `armv7`, `386`, etc.):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Hunntervpn/hunnter-ui/main/install-hunnter.sh)
```

After installation, manage the panel anytime from the terminal with:

```bash
hunnter
```

> **Note:** Source code is maintained in a private repository; this public repository publishes verified multi-architecture release binaries and installation scripts.

---

## نصب و آپدیت سریع (تک‌دستوری)

دستور زیر را با دسترسی `root` روی سرور **Ubuntu / Debian** اجرا کنید (معماری سرور به‌صورت خودکار تشخیص داده می‌شود):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Hunntervpn/hunnter-ui/main/install-hunnter.sh)
```

پس از نصب، هر زمان خواستید منوی مدیریت پنل را باز کنید کافیست بزنید:

```bash
hunnter
```

---

## Key Features (`v3.0.5`)

- **Multi-Protocol Core**: Full **Xray-core (v26.11.9)** support (`VLESS`, `VMess`, `Trojan`, `Shadowsocks`, `Reality`, `WireGuard`) alongside native single-user **OpenVPN**, **L2TP/IPsec**, and **IKEv2**.
- **Per-Client Bandwidth Limits**: Independent download/upload speed caps (Mbps) for **V2Ray/Xray**, **OpenVPN**, and **L2TP** directly inside the client creation/edit modal.
- **Direct + Tunnel VPN Modes**: Deliver both direct and tunneled configs (`Both`, `Direct`, or `Tunnel`) for OpenVPN (TCP/UDP) and L2TP directly on the client subscription page.
- **Modern Subscription Portal**: Live **Online / Offline** indicator, customizable **Support** & **Channel URL**, and official App Store / Google Play client cards (**Happ**, **Hiddify**, **V2Box**, **Sing-box**, **V2RayNG**, **Npv Tunnel**) with smart deep-link import.
- **Smart Security & Graphical Fail2ban**: Live Threat Activity chart, one-click IP Ban/Unban, Allowlist chips, global all-country IP limit with offline SVG GeoIP flags, and real-time event logs.
- **HWID Device Management**: Unique SHA-256 hardware fingerprint tracking and per-device blocking without colliding with identical phone models.
- **Cyber-Glass Ultra-Dark UI**: Clean glassmorphism design, high-contrast controls, and per-tab routing save buttons.

---

## قابلیت‌های کلیدی نسخه `v3.0.5`

- **هسته چندپروتکلی:** پشتیبانی کامل از **Xray-core (v26.11.9)** و پروتکل‌های بومی **OpenVPN**، **L2TP/IPsec** و **IKEv2**.
- **محدودیت پهنای باند (سقف سرعت) برای هر کاربر:** تعیین مستقل سقف سرعت دانلود/آپلود (بر حسب Mbps) برای **V2Ray**، **OpenVPN** و **L2TP** مستقیماً در فرم افزودن/ویرایش کلاینت.
- **ارائه هم‌زمان کانفیگ مستقیم و تانل‌شده:** پشتیبانی از حالت‌های `Direct`، `Tunnel` و `Both` برای OpenVPN (TCP/UDP) و L2TP در صفحه اشتراک کاربر.
- **صفحه اشتراک (Subscription) مدرن:** نمایش زنده وضعیت **آنلاین / آفلاین** کاربر، امکان تنظیم لینک **پشتیبانی** و **کانال** اختصاصی، و کارت اپلیکیشن‌ها (**Happ**، **Hiddify**، **V2Box**، **Sing-box**، **V2RayNG**، **Npv Tunnel**) با آیکون رسمی و لینک هوشمند ورود مستقیم به اپ.
- **امنیت هوشمند و داشبورد گرافیکی Fail2ban:** مانیتورینگ زنده، محدودیت IP سراسری با پرچم‌های SVG آفلاین، بن/آنبن دستی و لاگ زنده.
- **مدیریت دستگاه‌های HWID:** شناسایی یکتا با اثر انگشت سخت‌افزاری و مسدودسازی دقیق هر دستگاه بدون تداخل با گوشی‌های هم‌مدل.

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

## Offline / Manual Installation

1. Download the archive for your architecture from [Releases](https://github.com/Hunntervpn/hunnter-ui/releases) (e.g., `hunnter-ui-linux-amd64.tar.gz`).
2. Extract it into `/usr/local/x-ui/` (Xray-core and `geoip.dat` / `geosite.dat` are bundled inside).

---

<div align="center">

**Telegram Channel / کانال تلگرام:** [@hunnter_vpn](https://t.me/hunnter_vpn) · **Releases:** [All Versions](https://github.com/Hunntervpn/hunnter-ui/releases)

</div>

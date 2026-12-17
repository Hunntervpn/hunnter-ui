# Hunnter-UI v3.0.1

**Multi-Protocol VPN Control Panel** with Cyber-Glass UI, Smart Security, Graphical Fail2ban, Offline GeoIP Flags & HWID Device Management.  
**پنل مدیریت چندپروتکلی VPN** با رابط کاربری شیشه‌ای (Cyber-Glass)، امنیت هوشمند، داشبورد گرافیکی Fail2ban، پرچم‌های GeoIP آفلاین و مدیریت دستگاه‌های HWID.

> Source code is kept private in a dedicated repository; this public repository publishes verified multi-architecture release binaries and installation packages only.  
> سورس‌کد در مخزن خصوصی نگهداری می‌شود و در این مخزن عمومی صرفاً باینری‌های نهایی و پکیج‌های نصبی (قابل استفاده حتی به‌صورت آفلاین) منتشر می‌شوند.

---

## English — Overview & Key Capabilities

### Cyber-Glass UI & Per-Tab Routing Controls
- Modern dark Cyber-Glass dashboard with smooth glassmorphism cards and live telemetry.
- Dedicated glass **Save** controls placed directly inside **Basic Routing**, **Routing Rules**, and **Route Tester** (no cluttered top bar).

### Smart Security & Graphical Fail2ban (v3.0.1)
- **Live Service Monitor**: Real-time RUNNING / STOPPED status, exact live **Uptime**, and direct **Install & Configure**, **Restart**, **Stop**, and **Uninstall** buttons.
- **Threat Activity & Ban Controls**: Live Threat Activity sparkline, Ban Duration gauge (5 min to 24 hours), manual IP Ban/Unban, interactive Allowlist chips, and **Unban Everyone**.
- **Global All-Country IP Limit & Offline SVG GeoIP Flags**: Enforces IP limits across all countries using local geoip.dat with crisp offline **SVG country flags** and UTC-accurate live countdown progress bars.
- **Silent 600ms Live Event Logs**: Deduplicated single-row-per-IP status updates (Active Ban / Completed), instant filtering, **Export Logs CSV**, and **Clear Screen**.

### HWID Device Management
- **Dedicated HWID Devices & Hardware Bans Card**: Displays registered iOS & Android devices (Device Model, OS version, Client App such as Happ / Hiddify, Sub ID).
- **Zero Device Collision**: Each device is identified by a unique SHA-256 hardware fingerprint — blocking one iPhone 16 never affects another iPhone 16.

### Multi-Protocol VPN Core
- **Xray-core (26.11.9)**: VLESS, VMess, Trojan, Shadowsocks, Reality, WireGuard.
- **Native VPN Protocols**: Single-user **OpenVPN**, **L2TP/IPsec**, and **IKEv2**.

### Quick Offline / SFTP Installation
1. Download the archive for your architecture from [Releases](https://github.com/Hunntervpn/hunnter-ui/releases) (e.g. hunnter-ui-linux-amd64.tar.gz).
2. Upload to your server via SFTP and extract into /usr/local/x-ui/ (Xray-core and geoip.dat / geosite.dat are bundled inside).

---

## فارسی — معرفی و قابلیت‌های کلیدی (نسخه v3.0.1)

### رابط کاربری شیشه‌ای (Cyber-Glass UI)
- طراحی مدرن و شیشه‌ای با نمایش زنده و بدون پرش اطلاعات.
- حذف نوار بزرگ Save در بخش Routing و قرار دادن دکمه‌های شیشه‌ای **Save** به‌صورت مجزا در **Basic Routing**، **Routing Rules** و **Route Tester**.

### امنیت هوشمند و داشبورد گرافیکی Fail2ban
- **مانیتورینگ زنده‌ی سرویس:** نمایش وضعیت RUNNING همراه با **آپتایم دقیق لحظه‌ای** و دکمه‌های مستقیم **Install & Configure**، **Restart**، **Stop** و **Uninstall**.
- **نمودار Threat Activity و کنترل مدت بن:** نمودار فعالیت تهدیدها، عقربه‌ی گرافیکی مدت بن (۵ دقیقه تا ۲۴ ساعت)، بن/آنبن دستی IP، لیست استثنا (Allowlist) و دکمه‌ی **Unban Everyone**.
- **محدودیت IP سراسری + پرچم‌های SVG آفلاین:** مسدودسازی IPهای مازاد از **همه‌ی کشورها** با دیتابیس محلی geoip.dat، نمایش پرچم رنگی آفلاین و شمارش معکوس دقیق.
- **به‌روزرسانی زنده و بی‌صدا (۶۰۰ میلی‌ثانیه):** آپدیت خودکار پس‌زمینه بدون دکمه‌ی Refresh، نمایش هر IP در یک ردیف یکتا (Active Ban / Completed) همراه با **Export Logs CSV** و **Clear Screen**.

### مدیریت دستگاه‌های HWID
- **کارت اختصاصی HWID Devices & Hardware Bans:** نمایش دقیق مدل گوشی، سیستم‌عامل و اپ کلاینت (Happ، Hiddify و...) برای iOS و اندروید با دکمه‌ی مستقیم **Block / Unblock**.
- **تفکیک دقیق دستگاه‌های هم‌مدل:** هر گوشی با هش سخت‌افزاری منحصربه‌فرد شناسایی می‌شود و مسدود کردن یک گوشی، هیچ اثری روی گوشی هم‌مدل دیگر ندارد.

### هسته‌ی چندپروتکلی
- پشتیبانی کامل از **Xray-core (26.11.9)**، **OpenVPN تک‌کاربره**، **L2TP/IPsec** و **IKEv2**.

### نصب آفلاین (از طریق SFTP)
1. پکیج متناسب با معماری سرور خود را از صفحه‌ی [Releases](https://github.com/Hunntervpn/hunnter-ui/releases) دانلود کنید (مثلاً hunnter-ui-linux-amd64.tar.gz).
2. فایل را با SFTP به سرور منتقل کرده و در مسیر /usr/local/x-ui/ استخراج کنید (تمام پیش‌نیازهای Xray و GeoIP/GeoSite داخل بسته موجود است).

---

**Telegram Channel / کانال تلگرام:** [t.me/hunnter_vpn](https://t.me/hunnter_vpn)

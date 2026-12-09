#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Hunnter-UI v2.0.1 - Independent Ubuntu (amd64) Installer
# Supports:
#   1) One-line remote install:
#      HUNNTER_BIN_URL="https://YOUR-DOMAIN-OR-GITHUB-RELEASE/hunnter-ui-linux-amd64" \
#        bash <(curl -Ls https://YOUR-DOMAIN-OR-GITHUB-RAW/install-hunnter.sh)
#   2) Local install (upload hunnter-ui-linux-amd64 & install-hunnter.sh together):
#      sudo bash install-hunnter.sh
# ==============================================================================

HUNNTER_VERSION="2.0.1"
INSTALL_DIR="/usr/local/x-ui"
BIN_DIR="${INSTALL_DIR}/bin"
DB_DIR="/etc/x-ui"
LOG_DIR="/var/log/x-ui"
ENV_FILE="/etc/default/x-ui"
SERVICE_NAME="hunnter-ui"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

# Set a default release URL here before hosting this script for zero-arg one-line installs,
# OR use GH_REPO + GH_TOKEN for a 100% Private GitHub repository:
HUNNTER_BIN_URL="${HUNNTER_BIN_URL:-}"
HUNNTER_MENU_URL="${HUNNTER_MENU_URL:-}"
HUNNTER_BIN_FILE="${HUNNTER_BIN_FILE:-}"
GH_REPO="${GH_REPO:-}"
GH_TAG="${GH_TAG:-v${HUNNTER_VERSION}}"
GH_TOKEN="${GH_TOKEN:-}"
XRAY_VERSION="${XRAY_VERSION:-latest}"
PANEL_PORT="${PANEL_PORT:-2053}"
PANEL_USER="${PANEL_USER:-}"
PANEL_PASS="${PANEL_PASS:-}"
FAIL2BAN_BANTIME_MINUTES="${FAIL2BAN_BANTIME_MINUTES:-5}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

info()  { echo -e "${CYAN}[Hunnter-UI]${NC} $*"; }
ok()    { echo -e "${GREEN}[OK]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
fatal() { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    fatal "Please run as root (e.g. sudo bash install-hunnter.sh)."
  fi
}

check_system() {
  local arch
  arch="$(uname -m)"
  if [[ "${arch}" != "x86_64" && "${arch}" != "amd64" ]]; then
    fatal "Unsupported architecture: ${arch}. This binary is built for linux/amd64 (x86_64)."
  fi
  if ! command -v apt-get >/dev/null 2>&1; then
    fatal "This installer targets Ubuntu/Debian (apt-get not found)."
  fi
  ok "Detected Linux ${arch} (Ubuntu/Debian)."
}

install_dependencies() {
  info "Installing system & VPN runtime dependencies..."
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq \
    curl wget unzip tar ca-certificates jq iproute2 iptables sqlite3 fail2ban \
    strongswan strongswan-swanctl charon-systemd libcharon-extra-plugins \
    libstrongswan-extra-plugins openvpn xl2tpd ppp

  # Prevent stock xl2tpd from holding UDP 1701; Hunnter-UI manages xl2tpd directly.
  systemctl disable --now xl2tpd >/dev/null 2>&1 || true

  # Ensure strongSwan / charon-systemd is enabled and loads /etc/swanctl/conf.d/*.conf.
  mkdir -p /etc/swanctl/conf.d /etc/swanctl/x509 /etc/swanctl/private /etc/swanctl/x509ca \
           /etc/strongswan.d/charon /etc/ppp/ip-pre-up.d /etc/ppp/ip-down.d
  if [[ -f /etc/swanctl/swanctl.conf ]]; then
    if ! grep -qE '^\s*include\s+conf\.d/\*\.conf' /etc/swanctl/swanctl.conf; then
      printf '\ninclude conf.d/*.conf\n' >> /etc/swanctl/swanctl.conf
    fi
  else
    printf 'include conf.d/*.conf\n' > /etc/swanctl/swanctl.conf
  fi
  systemctl enable --now strongswan >/dev/null 2>&1 \
    || systemctl enable --now strongswan-starter >/dev/null 2>&1 \
    || true
  ok "Dependencies installed and strongSwan ready."
}

configure_sysctl() {
  info "Configuring kernel forwarding and rp_filter for OpenVPN / L2TP / IKEv2..."
  cat > /etc/sysctl.d/99-hunnter-ui.conf <<'EOF'
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
net.ipv4.conf.all.rp_filter = 0
net.ipv4.conf.default.rp_filter = 0
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
EOF
  sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/99-hunnter-ui.conf >/dev/null 2>&1 || true
  ok "Kernel networking parameters applied."
}

extract_and_install_binary() {
  local src_file="$1"
  local tmp_extract
  tmp_extract="$(mktemp -d)"
  if tar -tzf "${src_file}" >/dev/null 2>&1; then
    tar -xzf "${src_file}" -C "${tmp_extract}"
    local extracted
    extracted="$(find "${tmp_extract}" -maxdepth 2 -type f \( -name 'hunnter-ui-linux-amd64' -o -name 'x-ui' \) | head -n 1)"
    if [[ -z "${extracted}" ]]; then
      rm -rf "${tmp_extract}"
      fatal "Archive ${src_file} did not contain hunnter-ui-linux-amd64."
    fi
    install -m 0755 "${extracted}" "${INSTALL_DIR}/x-ui"
  else
    install -m 0755 "${src_file}" "${INSTALL_DIR}/x-ui"
  fi
  rm -rf "${tmp_extract}"
}

install_binary() {
  mkdir -p "${INSTALL_DIR}" "${BIN_DIR}" "${DB_DIR}" "${LOG_DIR}"
  chmod 700 "${DB_DIR}"

  local script_dir=""
  if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  fi

  local src=""
  for candidate in \
    "${HUNNTER_BIN_FILE}" \
    "${script_dir:+${script_dir}/hunnter-ui-linux-amd64}" \
    "${script_dir:+${script_dir}/hunnter-ui-linux-amd64.tar.gz}" \
    "./hunnter-ui-linux-amd64" \
    "./hunnter-ui-linux-amd64.tar.gz"
  do
    if [[ -n "${candidate}" && -f "${candidate}" ]]; then
      src="${candidate}"
      break
    fi
  done

  systemctl stop "${SERVICE_NAME}" >/dev/null 2>&1 || true
  systemctl stop x-ui >/dev/null 2>&1 || true

  if [[ -n "${src}" ]]; then
    info "Installing Hunnter-UI v${HUNNTER_VERSION} from local file: ${src}"
    extract_and_install_binary "${src}"
  elif [[ -n "${GH_REPO}" && -n "${GH_TOKEN}" ]]; then
    info "Downloading Hunnter-UI ${GH_TAG} from Private GitHub repo (${GH_REPO})..."
    local release_json asset_id asset_name tmp_bin
    release_json="$(curl -fsSL \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/vnd.github+json" \
      "https://api.github.com/repos/${GH_REPO}/releases/tags/${GH_TAG}")"
    asset_id="$(echo "${release_json}" | jq -r '.assets[] | select(.name == "hunnter-ui-linux-amd64.tar.gz") | .id' | head -n 1)"
    asset_name="hunnter-ui-linux-amd64.tar.gz"
    if [[ -z "${asset_id}" || "${asset_id}" == "null" ]]; then
      asset_id="$(echo "${release_json}" | jq -r '.assets[] | select(.name == "hunnter-ui-linux-amd64") | .id' | head -n 1)"
      asset_name="hunnter-ui-linux-amd64"
    fi
    if [[ -z "${asset_id}" || "${asset_id}" == "null" ]]; then
      fatal "Asset 'hunnter-ui-linux-amd64(.tar.gz)' not found in ${GH_REPO} release ${GH_TAG}."
    fi
    info "Fetching release asset ${asset_name} (id=${asset_id})..."
    tmp_bin="$(mktemp)"
    curl -fL --retry 3 --connect-timeout 15 \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/octet-stream" \
      -o "${tmp_bin}" \
      "https://api.github.com/repos/${GH_REPO}/releases/assets/${asset_id}"
    extract_and_install_binary "${tmp_bin}"
    rm -f "${tmp_bin}"
  elif [[ -n "${HUNNTER_BIN_URL}" ]]; then
    info "Downloading Hunnter-UI v${HUNNTER_VERSION} from ${HUNNTER_BIN_URL} ..."
    local tmp_bin
    tmp_bin="$(mktemp)"
    curl -fL --retry 3 --connect-timeout 15 -o "${tmp_bin}" "${HUNNTER_BIN_URL}"
    extract_and_install_binary "${tmp_bin}"
    rm -f "${tmp_bin}"
  else
    fatal "No binary found. Place 'hunnter-ui-linux-amd64(.tar.gz)' beside this script, set HUNNTER_BIN_URL, or set GH_REPO + GH_TOKEN for a private repo."
  fi

  local ver
  ver="$("${INSTALL_DIR}/x-ui" -v 2>/dev/null || echo "${HUNNTER_VERSION}")"
  ok "Installed Hunnter-UI binary (version ${ver}) at ${INSTALL_DIR}/x-ui."
}

install_xray_and_geodata() {
  local xray_bin="${BIN_DIR}/xray-linux-amd64"
  if [[ ! -x "${xray_bin}" ]]; then
    info "Installing Xray-core (linux-64)..."
    local tag="${XRAY_VERSION}"
    if [[ "${tag}" == "latest" ]]; then
      tag="$(curl -fsSL https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -r '.tag_name // empty' || true)"
      if [[ -z "${tag}" ]]; then
        tag="v26.11.9"
        warn "Could not query GitHub latest tag; falling back to ${tag}."
      fi
    fi
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    curl -fL --retry 3 --connect-timeout 15 \
      -o "${tmp_dir}/xray.zip" \
      "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-linux-64.zip"
    unzip -qo "${tmp_dir}/xray.zip" -d "${tmp_dir}"
    install -m 0755 "${tmp_dir}/xray" "${xray_bin}"
    [[ -f "${tmp_dir}/geoip.dat" ]] && install -m 0644 "${tmp_dir}/geoip.dat" "${BIN_DIR}/geoip.dat"
    [[ -f "${tmp_dir}/geosite.dat" ]] && install -m 0644 "${tmp_dir}/geosite.dat" "${BIN_DIR}/geosite.dat"
    rm -rf "${tmp_dir}"
    ok "Installed Xray-core ${tag} at ${xray_bin}."
  else
    ok "Existing Xray binary kept at ${xray_bin}."
  fi

  if [[ ! -f "${BIN_DIR}/geoip.dat" ]]; then
    info "Downloading geoip.dat (required for Iran-only IP limit & routing)..."
    curl -fL --retry 3 -o "${BIN_DIR}/geoip.dat" \
      "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat" || true
  fi
  if [[ ! -f "${BIN_DIR}/geosite.dat" ]]; then
    info "Downloading geosite.dat..."
    curl -fL --retry 3 -o "${BIN_DIR}/geosite.dat" \
      "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat" || true
  fi
}

write_env_and_service() {
  info "Writing systemd unit (${SERVICE_FILE}) and CLI helper (/usr/local/bin/hunnter-ui)..."
  if [[ ! -f "${ENV_FILE}" ]]; then
    cat > "${ENV_FILE}" <<EOF
XUI_DB_FOLDER=${DB_DIR}
XUI_BIN_FOLDER=${BIN_DIR}
XUI_LOG_FOLDER=${LOG_DIR}
XUI_IP_LIMIT_IRAN_ONLY=true
GH_REPO=${GH_REPO:-hunntervpn/hunnter-ui}
GH_TAG=${GH_TAG}
EOF
    chmod 600 "${ENV_FILE}"
  else
    grep -q '^GH_REPO=' "${ENV_FILE}" || printf 'GH_REPO=%s\n' "${GH_REPO:-hunntervpn/hunnter-ui}" >> "${ENV_FILE}"
    grep -q '^GH_TAG=' "${ENV_FILE}" || printf 'GH_TAG=%s\n' "${GH_TAG}" >> "${ENV_FILE}"
  fi

  cat > "${SERVICE_FILE}" <<EOF
[Unit]
Description=Hunnter-UI VPN Management Panel (v${HUNNTER_VERSION})
After=network-online.target strongswan.service
Wants=network-online.target
StartLimitIntervalSec=180
StartLimitBurst=10

[Service]
Type=simple
EnvironmentFile=-${ENV_FILE}
Environment="XRAY_VMESS_AEAD_FORCED=false"
WorkingDirectory=${INSTALL_DIR}
ExecStart=${INSTALL_DIR}/x-ui run
ExecReload=/bin/kill -USR1 \$MAINPID
Restart=on-failure
RestartSec=5s
KillMode=mixed
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
Alias=x-ui.service
EOF

  # Install full interactive Hunnter-UI management menu (/usr/local/bin/hunnter-ui & x-ui)
  local script_dir="" menu_installed="false"
  if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  fi
  if [[ -n "${script_dir}" && -f "${script_dir}/hunnter-ui.sh" ]]; then
    install -m 0755 "${script_dir}/hunnter-ui.sh" /usr/local/bin/hunnter-ui
    menu_installed="true"
  elif [[ -f "./hunnter-ui.sh" ]]; then
    install -m 0755 "./hunnter-ui.sh" /usr/local/bin/hunnter-ui
    menu_installed="true"
  elif [[ -n "${GH_REPO}" && -n "${GH_TOKEN}" ]]; then
    local tmp_menu
    tmp_menu="$(mktemp)"
    if curl -fsSL \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/vnd.github.raw+json" \
      -o "${tmp_menu}" \
      "https://api.github.com/repos/${GH_REPO}/contents/hunnter-ui.sh"; then
      install -m 0755 "${tmp_menu}" /usr/local/bin/hunnter-ui
      menu_installed="true"
    fi
    rm -f "${tmp_menu}"
  elif [[ -n "${HUNNTER_MENU_URL}" ]]; then
    local tmp_menu
    tmp_menu="$(mktemp)"
    if curl -fsSL -o "${tmp_menu}" "${HUNNTER_MENU_URL}"; then
      install -m 0755 "${tmp_menu}" /usr/local/bin/hunnter-ui
      menu_installed="true"
    fi
    rm -f "${tmp_menu}"
  fi

  if [[ "${menu_installed}" != "true" ]]; then
    cat > /usr/local/bin/hunnter-ui <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
case "${1:-status}" in
  start)    systemctl start hunnter-ui ;;
  stop)     systemctl stop hunnter-ui ;;
  restart)  systemctl restart hunnter-ui ;;
  status)   systemctl status hunnter-ui --no-pager ;;
  logs)     journalctl -u hunnter-ui -f -n 100 ;;
  info)     /usr/local/x-ui/x-ui setting -show ;;
  version)  /usr/local/x-ui/x-ui -v ;;
  fail2ban) fail2ban-client status 3x-ipl ;;
  bans)     tail -n 30 /var/log/x-ui/3xipl-banned.log 2>/dev/null || echo "No ban log yet." ;;
  unban)
    if [[ -n "${2:-}" ]]; then
      fail2ban-client set 3x-ipl unbanip "$2"
    else
      fail2ban-client reload --restart --unban 3x-ipl
    fi
    ;;
  *)
    echo "Usage: hunnter-ui {start|stop|restart|status|logs|info|version|fail2ban|bans|unban [ip]}"
    exit 1
    ;;
esac
EOF
    chmod 0755 /usr/local/bin/hunnter-ui
  fi
  ln -sf /usr/local/bin/hunnter-ui /usr/local/bin/hunnter
  ln -sf /usr/local/bin/hunnter-ui /usr/local/bin/hunter
  ln -sf /usr/local/bin/hunnter-ui /usr/local/bin/x-ui

  systemctl daemon-reload
  systemctl enable "${SERVICE_NAME}" >/dev/null 2>&1
}

configure_fail2ban_iplimit() {
  info "Configuring Fail2ban 3x-ipl jail (bantime=${FAIL2BAN_BANTIME_MINUTES}m, Iran-only IP limit)..."
  mkdir -p /etc/fail2ban/jail.d /etc/fail2ban/filter.d /etc/fail2ban/action.d "${LOG_DIR}"
  touch "${LOG_DIR}/3xipl.log" "${LOG_DIR}/3xipl-banned.log"

  local ssh_ports
  ssh_ports="$(grep -oP '^[[:space:]]*Port[[:space:]]+\K[0-9]+' /etc/ssh/sshd_config 2>/dev/null | paste -sd, - || true)"
  [[ -z "${ssh_ports}" ]] && ssh_ports="22"
  local exempt_ports="${ssh_ports},${PANEL_PORT}"

  cat > /etc/fail2ban/jail.d/3x-ipl.conf <<EOF
[3x-ipl]
enabled=true
backend=auto
filter=3x-ipl
action=3x-ipl
logpath=${LOG_DIR}/3xipl.log
maxretry=1
findtime=32
bantime=${FAIL2BAN_BANTIME_MINUTES}m
EOF

  cat > /etc/fail2ban/filter.d/3x-ipl.conf <<'EOF'
[Definition]
datepattern = ^%%Y/%%m/%%d %%H:%%M:%%S
failregex   = \[LIMIT_IP\]\s*Email\s*=\s*<F-USER>.+</F-USER>\s*\|\|\s*Disconnecting OLD IP\s*=\s*<ADDR>\s*\|\|\s*Timestamp\s*=\s*\d+
ignoreregex =
EOF

  cat > /etc/fail2ban/action.d/3x-ipl.conf <<EOF
[INCLUDES]
before = iptables-allports.conf

[Definition]
actionstart = <iptables> -N f2b-<name>
              <iptables> -A f2b-<name> -j <returntype>
              <iptables> -I <chain> -j f2b-<name>

actionstop = <iptables> -D <chain> -j f2b-<name>
             <actionflush>
             <iptables> -X f2b-<name>

actioncheck = <iptables> -n -L <chain> | grep -q 'f2b-<name>[ \t]'

actionban = <iptables> -I f2b-<name> 1 -s <ip> -p tcp -m multiport ! --dports <exemptports> -j <blocktype>
            <iptables> -I f2b-<name> 1 -s <ip> -p udp -m multiport ! --dports <exemptports> -j <blocktype>
            echo "\$(date +"%%Y/%%m/%%d %%H:%%M:%%S")   BAN   [Email] = <F-USER> [IP] = <ip> banned for <bantime> seconds." >> ${LOG_DIR}/3xipl-banned.log

actionunban = <iptables> -D f2b-<name> -s <ip> -p tcp -m multiport ! --dports <exemptports> -j <blocktype>
              <iptables> -D f2b-<name> -s <ip> -p udp -m multiport ! --dports <exemptports> -j <blocktype>
              echo "\$(date +"%%Y/%%m/%%d %%H:%%M:%%S")   UNBAN   [Email] = <F-USER> [IP] = <ip> unbanned." >> ${LOG_DIR}/3xipl-banned.log

[Init]
name = default
chain = INPUT
exemptports = ${exempt_ports}
EOF

  systemctl enable --now fail2ban >/dev/null 2>&1 || true
  fail2ban-client reload 3x-ipl >/dev/null 2>&1 || systemctl restart fail2ban >/dev/null 2>&1 || true
  ok "Fail2ban jail '3x-ipl' configured (${FAIL2BAN_BANTIME_MINUTES}m ban; SSH & panel ports exempt)."
}

configure_initial_panel() {
  local first_install="false"
  if [[ ! -f "${DB_DIR}/x-ui.db" ]]; then
    first_install="true"
  fi

  if [[ "${first_install}" == "true" ]]; then
    info "Initializing fresh Hunnter-UI database..."
    local args=("-port" "${PANEL_PORT}")
    if [[ -n "${PANEL_USER}" ]]; then args+=("-username" "${PANEL_USER}"); fi
    if [[ -n "${PANEL_PASS}" ]]; then args+=("-password" "${PANEL_PASS}"); fi
    XUI_DB_FOLDER="${DB_DIR}" XUI_BIN_FOLDER="${BIN_DIR}" XUI_LOG_FOLDER="${LOG_DIR}" \
      "${INSTALL_DIR}/x-ui" setting "${args[@]}" >/dev/null || true
  fi

  systemctl restart "${SERVICE_NAME}"
  sleep 2
  if systemctl is-active --quiet "${SERVICE_NAME}"; then
    ok "Hunnter-UI service is active and running."
  else
    journalctl -u "${SERVICE_NAME}" -n 40 --no-pager
    fatal "Hunnter-UI failed to start. See journal output above."
  fi
}

print_summary() {
  local ip
  ip="$(curl -fsS --max-time 4 https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')"
  echo ""
  echo -e "${GREEN}==============================================================${NC}"
  echo -e "${GREEN}  Hunnter-UI v${HUNNTER_VERSION} Installed Successfully!${NC}"
  echo -e "${GREEN}==============================================================${NC}"
  XUI_DB_FOLDER="${DB_DIR}" XUI_BIN_FOLDER="${BIN_DIR}" XUI_LOG_FOLDER="${LOG_DIR}" \
    "${INSTALL_DIR}/x-ui" setting -show || true
  echo ""
  echo -e "  Panel URL : ${CYAN}http://${ip}:${PANEL_PORT}${NC}"
  echo -e "  Menu CLI  : ${CYAN}hunnter${NC} (or ${CYAN}hunnter-ui${NC}) for interactive management menu"
  echo -e "  Quick CLI : ${CYAN}hunnter {status|restart|logs|info|fail2ban|bans|unban|vpn}${NC}"
  echo -e "  First Login (if auto-generated): check ${YELLOW}journalctl -u hunnter-ui -n 30${NC}"
  echo -e "${GREEN}==============================================================${NC}"
}

main() {
  require_root
  check_system
  install_dependencies
  configure_sysctl
  install_binary
  install_xray_and_geodata
  write_env_and_service
  configure_fail2ban_iplimit
  configure_initial_panel
  print_summary
}

main "$@"

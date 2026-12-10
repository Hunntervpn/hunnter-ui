#!/usr/bin/env bash
set -uo pipefail

# ==============================================================================
# Hunnter-UI Panel Management Script (Ubuntu / Debian)
# Interactive SSH menu + non-interactive CLI subcommands.
# Invoked as: hunnter-ui  (or x-ui)
# ==============================================================================

INSTALL_DIR="/usr/local/x-ui"
BIN_PATH="${INSTALL_DIR}/x-ui"
BIN_DIR="${INSTALL_DIR}/bin"
DB_DIR="/etc/x-ui"
LOG_DIR="/var/log/x-ui"
ENV_FILE="/etc/default/x-ui"
SERVICE_NAME="hunnter-ui"
IPLIMIT_LOG="${LOG_DIR}/3xipl.log"
IPLIMIT_BANNED_LOG="${LOG_DIR}/3xipl-banned.log"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
PLAIN='\033[0m'

# Load persisted environment (GH_REPO, GH_TOKEN, HUNNTER_BIN_URL, XUI_* paths)
if [[ -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}" 2>/dev/null || true
  set +a
fi

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    echo -e "${RED}[ERROR]${PLAIN} Please run as root (sudo hunnter-ui)."
    exit 1
  fi
}

pause_and_return() {
  echo ""
  read -rp "Press Enter to return to the menu..." _
  show_menu
}

confirm_prompt() {
  local msg="$1"
  local default="${2:-n}"
  local reply
  if [[ "${default}" == "y" ]]; then
    read -rp "${msg} [Y/n]: " reply
    [[ -z "${reply}" || "${reply}" =~ ^[Yy]$ ]]
  else
    read -rp "${msg} [y/N]: " reply
    [[ "${reply}" =~ ^[Yy]$ ]]
  fi
}

gen_random_str() {
  local len="${1:-12}"
  tr -dc 'A-Za-z0-9' </dev/urandom | head -c "${len}" || true
}

get_panel_port() {
  "${BIN_PATH}" setting -show 2>/dev/null | awk -F': ' '/^port:/{print $2; exit}' || echo "2053"
}

get_server_ip() {
  local ip=""
  for url in "https://api4.ipify.org" "https://ipv4.icanhazip.com" "https://ifconfig.me/ip"; do
    ip="$(curl -4fsS --max-time 3 "${url}" 2>/dev/null | tr -d '[:space:]' || true)"
    if [[ "${ip}" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      echo "${ip}"
      return 0
    fi
  done
  hostname -I 2>/dev/null | awk '{print $1}'
}

get_ssh_ports() {
  local ports
  ports="$(grep -oP '^[[:space:]]*Port[[:space:]]+\K[0-9]+' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null | sort -u | paste -sd, - || true)"
  echo "${ports:-22}"
}

panel_state_label() {
  if [[ ! -x "${BIN_PATH}" ]]; then
    echo -e "${RED}Not Installed${PLAIN}"
  elif systemctl is-active --quiet "${SERVICE_NAME}" 2>/dev/null; then
    echo -e "${GREEN}Running${PLAIN}"
  else
    echo -e "${YELLOW}Stopped${PLAIN}"
  fi
}

autostart_label() {
  if systemctl is-enabled --quiet "${SERVICE_NAME}" 2>/dev/null; then
    echo -e "${GREEN}Yes${PLAIN}"
  else
    echo -e "${RED}No${PLAIN}"
  fi
}

xray_state_label() {
  if pgrep -f "xray-linux" >/dev/null 2>&1; then
    echo -e "${GREEN}Running${PLAIN}"
  else
    echo -e "${RED}Stopped${PLAIN}"
  fi
}

fail2ban_state_label() {
  if command -v fail2ban-client >/dev/null 2>&1 && fail2ban-client status 3x-ipl >/dev/null 2>&1; then
    local bt
    bt="$(awk -F= '/^bantime=/{print $2; exit}' /etc/fail2ban/jail.d/3x-ipl.conf 2>/dev/null || echo "5m")"
    echo -e "${GREEN}Active${PLAIN} (bantime: ${bt})"
  else
    echo -e "${YELLOW}Inactive${PLAIN}"
  fi
}

set_env_kv() {
  local key="$1"
  local val="$2"
  touch "${ENV_FILE}"
  chmod 600 "${ENV_FILE}"
  if grep -qE "^${key}=" "${ENV_FILE}"; then
    sed -i "s|^${key}=.*|${key}=${val}|" "${ENV_FILE}"
  else
    printf '%s=%s\n' "${key}" "${val}" >> "${ENV_FILE}"
  fi
}

# ==============================================================================
# Core Actions
# ==============================================================================

action_install_or_update() {
  local mode="${1:-update}"
  echo -e "${CYAN}--- Hunnter-UI ${mode} ---${PLAIN}"
  local repo="${GH_REPO:-Hunntervpn/hunnter-ui}"
  local token="${GH_TOKEN:-}"
  local tag="${GH_TAG:-v2.0.5}"

  if [[ -f "${INSTALL_DIR}/install-hunnter.sh" && -f "${INSTALL_DIR}/hunnter-ui-linux-amd64.tar.gz" ]] && confirm_prompt "Use local cached installer in ${INSTALL_DIR}?" "n"; then
    bash "${INSTALL_DIR}/install-hunnter.sh"
    return
  fi

  if [[ -n "${token}" ]]; then
    if confirm_prompt "Use saved GitHub Token from ${ENV_FILE} for ${repo} (${tag})?" "y"; then
      GH_TOKEN="${token}" GH_REPO="${repo}" GH_TAG="${tag}" \
        bash <(curl -fsSL \
          -H "Authorization: Bearer ${token}" \
          -H "Accept: application/vnd.github.raw+json" \
          "https://api.github.com/repos/${repo}/contents/install-hunnter.sh")
      return
    fi
  fi

  if confirm_prompt "Auto-update to the latest official Hunnter-UI release from GitHub (${repo})?" "y"; then
    local latest_tag=""
    latest_tag="$(curl -fsSL --max-time 8 "https://api.github.com/repos/${repo}/releases/latest" 2>/dev/null | sed -n 's/.*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1 || true)"
    [[ -n "${latest_tag}" ]] && tag="${latest_tag}"
    echo -e "${GREEN}[Hunnter-UI]${PLAIN} Updating to ${CYAN}${tag}${PLAIN}..."
    GH_REPO="${repo}" GH_TAG="${tag}" \
      bash <(curl -fsSL "https://raw.githubusercontent.com/${repo}/main/install-hunnter.sh")
    return
  fi

  read -rp "GitHub Repo [${repo}]: " in_repo
  [[ -n "${in_repo}" ]] && repo="${in_repo}"
  read -rp "Release Tag [${tag}]: " in_tag
  [[ -n "${in_tag}" ]] && tag="${in_tag}"
  read -rsp "GitHub Token (leave blank if public repo): " in_token
  echo ""
  token="${in_token}"

  if [[ -n "${token}" ]]; then
    GH_TOKEN="${token}" GH_REPO="${repo}" GH_TAG="${tag}" \
      bash <(curl -fsSL \
        -H "Authorization: Bearer ${token}" \
        -H "Accept: application/vnd.github.raw+json" \
        "https://api.github.com/repos/${repo}/contents/install-hunnter.sh")
  else
    GH_REPO="${repo}" GH_TAG="${tag}" \
      bash <(curl -fsSL "https://raw.githubusercontent.com/${repo}/main/install-hunnter.sh")
  fi
}

action_postgres_menu() {
  local db_type="${XUI_DB_TYPE:-sqlite}"
  echo -e "${CYAN}=== PostgreSQL & Database Management ===${PLAIN}"
  echo -e "  Current Backend : ${GREEN}${db_type}${PLAIN}"
  echo -e "  SQLite Path     : ${CYAN}${DB_DIR}/x-ui.db${PLAIN}"
  echo ""
  echo "  1. Dump Portable SQLite Backup (.dump)"
  echo "  2. Migrate SQLite Data into PostgreSQL (--dsn)"
  echo "  3. Switch Panel Backend to PostgreSQL"
  echo "  4. Switch Panel Backend Back to SQLite"
  echo "  0. Back"
  read -rp "Select [0-4]: " c
  case "${c}" in
    1)
      local out_file="${DB_DIR}/backup-$(date +%Y%m%d-%H%M%S).dump"
      "${BIN_PATH}" migrate-db --dump "${out_file}" && echo -e "${GREEN}[OK]${PLAIN} Saved dump: ${CYAN}${out_file}${PLAIN}"
      ;;
    2)
      local dsn
      read -rp "PostgreSQL DSN (postgres://user:pass@host:5432/db?sslmode=disable): " dsn
      [[ -z "${dsn}" ]] && return
      "${BIN_PATH}" migrate-db --dsn "${dsn}"
      ;;
    3)
      local dsn
      read -rp "PostgreSQL DSN: " dsn
      [[ -z "${dsn}" ]] && return
      set_env_kv "XUI_DB_TYPE" "postgres"
      set_env_kv "XUI_DB_DSN" "${dsn}"
      systemctl restart "${SERVICE_NAME}"
      echo -e "${GREEN}[OK]${PLAIN} Switched to PostgreSQL and restarted panel."
      ;;
    4)
      set_env_kv "XUI_DB_TYPE" "sqlite"
      set_env_kv "XUI_DB_DSN" ""
      systemctl restart "${SERVICE_NAME}"
      echo -e "${GREEN}[OK]${PLAIN} Switched back to SQLite and restarted panel."
      ;;
    *) return ;;
  esac
}

action_uninstall() {
  if ! confirm_prompt "Are you sure you want to uninstall Hunnter-UI?" "n"; then
    return
  fi
  systemctl stop "${SERVICE_NAME}" 2>/dev/null || true
  systemctl disable "${SERVICE_NAME}" 2>/dev/null || true
  rm -f "/etc/systemd/system/${SERVICE_NAME}.service"
  systemctl daemon-reload
  rm -rf "${INSTALL_DIR}"
  rm -f /usr/local/bin/hunnter /usr/local/bin/hunter /usr/local/bin/hunnter-ui /usr/local/bin/x-ui
  if confirm_prompt "Also remove database and settings (${DB_DIR})?" "n"; then
    rm -rf "${DB_DIR}" "${ENV_FILE}"
  fi
  if confirm_prompt "Also remove Fail2ban 3x-ipl jail files?" "n"; then
    fail2ban-client stop 3x-ipl 2>/dev/null || true
    rm -f /etc/fail2ban/jail.d/3x-ipl.conf /etc/fail2ban/filter.d/3x-ipl.conf /etc/fail2ban/action.d/3x-ipl.conf
    systemctl reload fail2ban 2>/dev/null || true
  fi
  echo -e "${GREEN}[OK]${PLAIN} Hunnter-UI uninstalled."
  exit 0
}

action_reset_credentials() {
  local user pass
  read -rp "New Username (leave blank for random): " user
  read -rp "New Password (leave blank for random): " pass
  [[ -z "${user}" ]] && user="hunnter_$(gen_random_str 5)"
  [[ -z "${pass}" ]] && pass="$(gen_random_str 14)"
  "${BIN_PATH}" setting -username "${user}" -password "${pass}" -resetTwoFactor
  systemctl restart "${SERVICE_NAME}"
  echo -e "${GREEN}[OK]${PLAIN} Credentials updated:"
  echo -e "  Username: ${CYAN}${user}${PLAIN}"
  echo -e "  Password: ${CYAN}${pass}${PLAIN}"
}

action_reset_base_path() {
  local base
  read -rp "New Web Base Path (leave blank for random, '/' for root): " base
  if [[ -z "${base}" ]]; then
    base="/$(gen_random_str 12)/"
  fi
  "${BIN_PATH}" setting -webBasePath "${base}"
  systemctl restart "${SERVICE_NAME}"
  echo -e "${GREEN}[OK]${PLAIN} Web base path set to: ${CYAN}${base}${PLAIN}"
}

action_reset_settings() {
  if ! confirm_prompt "Reset ALL panel settings to defaults (users and inbounds are kept)?" "n"; then
    return
  fi
  "${BIN_PATH}" setting -reset
  systemctl restart "${SERVICE_NAME}"
  echo -e "${GREEN}[OK]${PLAIN} Settings reset."
}

action_change_port() {
  local port
  read -rp "Enter new panel port [1-65535]: " port
  if [[ ! "${port}" =~ ^[0-9]+$ ]] || (( port < 1 || port > 65535 )); then
    echo -e "${RED}[ERROR]${PLAIN} Invalid port number."
    return
  fi
  "${BIN_PATH}" setting -port "${port}"
  # Keep Fail2ban exemptports aligned with the new panel port
  if [[ -f /etc/fail2ban/action.d/3x-ipl.conf ]]; then
    local ssh_ports
    ssh_ports="$(get_ssh_ports)"
    sed -i "s|^exemptports = .*|exemptports = ${ssh_ports},${port}|" /etc/fail2ban/action.d/3x-ipl.conf
    fail2ban-client reload 3x-ipl >/dev/null 2>&1 || true
  fi
  systemctl restart "${SERVICE_NAME}"
  echo -e "${GREEN}[OK]${PLAIN} Panel port changed to ${CYAN}${port}${PLAIN}."
}

action_view_settings() {
  local info ip port base cert_file scheme host db_label
  info="$("${BIN_PATH}" setting -show 2>/dev/null || true)"
  port="$(echo "${info}" | awk -F': ' '/^port:/{print $2; exit}')"
  base="$(echo "${info}" | awk -F': ' '/^webBasePath:/{print $2; exit}')"
  port="${port:-2053}"
  base="${base:-/}"
  [[ "${base}" != /* ]] && base="/${base}"

  cert_file="$("${BIN_PATH}" setting -getCert 2>/dev/null | awk -F': ' '/^cert:/{print $2; exit}')"
  scheme="http"
  host="$(get_server_ip)"
  if [[ -n "${cert_file}" && -f "${cert_file}" ]]; then
    scheme="https"
    local cn=""
    if command -v openssl >/dev/null 2>&1; then
      cn="$(openssl x509 -in "${cert_file}" -noout -subject 2>/dev/null | sed -n 's/.*CN\s*=\s*//p' | cut -d, -f1 | tr -d '[:space:]' || true)"
    fi
    [[ -n "${cn}" && "${cn}" != *"*"* ]] && host="${cn}"
  fi

  if [[ "${XUI_DB_TYPE:-sqlite}" == "postgres" || "${XUI_DB_TYPE:-sqlite}" == "postgresql" ]]; then
    db_label="PostgreSQL"
  else
    db_label="SQLite (${DB_DIR}/x-ui.db)"
  fi

  echo -e "${CYAN}=== Hunnter-UI Current Settings ===${PLAIN}"
  echo "${info}"
  echo -e "Version   : ${CYAN}$("${BIN_PATH}" -v 2>/dev/null || echo '2.0.5')${PLAIN}"
  echo -e "Database  : ${GREEN}${db_label}${PLAIN}"
  echo -e "Access URL: ${GREEN}${scheme}://${host}:${port}${base}${PLAIN}"
}

action_logs_menu() {
  echo -e "${CYAN}=== Logs Management ===${PLAIN}"
  echo "  1. Live Panel Logs (Ctrl+C to exit)"
  echo "  2. Last 100 Panel Log Lines"
  echo "  3. Xray Error Log (last 60 lines)"
  echo "  4. IP Limit / Fail2ban Ban Log (last 40 lines)"
  echo "  5. Clear Log Files"
  echo "  0. Back"
  read -rp "Select [0-5]: " c
  case "${c}" in
    1) journalctl -u "${SERVICE_NAME}" -f -n 100 ;;
    2) journalctl -u "${SERVICE_NAME}" -n 100 --no-pager ;;
    3) tail -n 60 "${LOG_DIR}/error.log" 2>/dev/null || echo "No Xray error log yet." ;;
    4) tail -n 40 "${IPLIMIT_BANNED_LOG}" 2>/dev/null || echo "No ban entries yet." ;;
    5)
      truncate -s 0 "${LOG_DIR}"/*.log 2>/dev/null || true
      echo -e "${GREEN}[OK]${PLAIN} Log files cleared."
      ;;
    *) return ;;
  esac
}

# ==============================================================================
# SSL Certificates (ACME Standalone & Cloudflare DNS-01)
# ==============================================================================

ensure_acme() {
  if [[ ! -x "${HOME}/.acme.sh/acme.sh" ]]; then
    echo -e "${CYAN}Installing acme.sh...${PLAIN}"
    apt-get install -y -qq socat cron >/dev/null 2>&1 || true
    curl -fsSL https://get.acme.sh | sh -s email="admin@$(hostname -f 2>/dev/null || echo hunnter.local)"
  fi
}

apply_ssl_cert() {
  local domain="$1"
  local cert_dir="/root/cert/${domain}"
  mkdir -p "${cert_dir}"
  "${HOME}/.acme.sh/acme.sh" --installcert -d "${domain}" \
    --key-file "${cert_dir}/privkey.pem" \
    --fullchain-file "${cert_dir}/fullchain.pem" \
    --reloadcmd "systemctl restart ${SERVICE_NAME}"
  echo -e "${GREEN}[OK]${PLAIN} SSL certificate installed (auto-renewal enabled):"
  echo -e "  Cert: ${CYAN}${cert_dir}/fullchain.pem${PLAIN}"
  echo -e "  Key : ${CYAN}${cert_dir}/privkey.pem${PLAIN}"
  if confirm_prompt "Set this certificate for the Hunnter-UI web panel now?" "y"; then
    "${BIN_PATH}" cert -webCert "${cert_dir}/fullchain.pem" -webCertKey "${cert_dir}/privkey.pem"
    systemctl restart "${SERVICE_NAME}"
    echo -e "${GREEN}[OK]${PLAIN} Panel SSL updated and restarted."
  fi
}

action_ssl_acme() {
  echo -e "${CYAN}=== SSL Certificate Management ===${PLAIN}"
  echo "  1. Get SSL (Domain)"
  echo "  2. Revoke & Remove"
  echo "  3. Force Renew"
  echo "  4. Show Existing Domains"
  echo "  5. Set Cert paths for the panel"
  echo "  6. Get SSL for IP Address (6-day cert, auto-renews)"
  echo "  0. Back to Main Menu"
  read -rp "Select [0-6]: " c
  case "${c}" in
    1)
      ensure_acme
      local domain
      read -rp "Enter domain pointing to this server (e.g. panel.example.com): " domain
      [[ -z "${domain}" ]] && return
      echo -e "${YELLOW}Note: Port 80 must be free during standalone verification.${PLAIN}"
      "${HOME}/.acme.sh/acme.sh" --set-default-ca --server letsencrypt
      if "${HOME}/.acme.sh/acme.sh" --issue -d "${domain}" --standalone --httpport 80 --force; then
        apply_ssl_cert "${domain}"
      else
        echo -e "${RED}[ERROR]${PLAIN} Certificate issuance failed. Check DNS A record and port 80."
      fi
      ;;
    2)
      ensure_acme
      "${HOME}/.acme.sh/acme.sh" --list
      local domain
      read -rp "Domain/IP to revoke & remove: " domain
      [[ -z "${domain}" ]] && return
      "${HOME}/.acme.sh/acme.sh" --revoke -d "${domain}" 2>/dev/null || true
      "${HOME}/.acme.sh/acme.sh" --remove -d "${domain}" 2>/dev/null || true
      rm -rf "/root/cert/${domain}"
      echo -e "${GREEN}[OK]${PLAIN} Certificate for ${domain} revoked and removed."
      ;;
    3)
      ensure_acme
      local domain
      read -rp "Domain/IP to force renew (leave blank to renew all): " domain
      if [[ -n "${domain}" ]]; then
        "${HOME}/.acme.sh/acme.sh" --renew -d "${domain}" --force
      else
        "${HOME}/.acme.sh/acme.sh" --renew-all --force
      fi
      ;;
    4)
      ensure_acme
      echo -e "${CYAN}--- Issued Certificates (acme.sh) ---${PLAIN}"
      "${HOME}/.acme.sh/acme.sh" --list
      echo -e "${CYAN}--- Installed Folders (/root/cert) ---${PLAIN}"
      ls -la /root/cert 2>/dev/null || echo "  (empty)"
      ;;
    5)
      local cert_p key_p
      read -rp "Fullchain certificate path (e.g. /root/cert/example.com/fullchain.pem): " cert_p
      read -rp "Private key path (e.g. /root/cert/example.com/privkey.pem): " key_p
      if [[ ! -f "${cert_p}" || ! -f "${key_p}" ]]; then
        echo -e "${RED}[ERROR]${PLAIN} Certificate or key file does not exist."
        return
      fi
      "${BIN_PATH}" cert -webCert "${cert_p}" -webCertKey "${key_p}"
      systemctl restart "${SERVICE_NAME}"
      echo -e "${GREEN}[OK]${PLAIN} Panel SSL paths updated and service restarted."
      ;;
    6)
      ensure_acme
      local ip_addr
      ip_addr="$(get_server_ip)"
      read -rp "Server Public IPv4 [${ip_addr}]: " in_ip
      [[ -n "${in_ip}" ]] && ip_addr="${in_ip}"
      echo -e "${YELLOW}Note: Port 80 must be free during standalone HTTP-01 verification.${PLAIN}"
      "${HOME}/.acme.sh/acme.sh" --set-default-ca --server letsencrypt
      if "${HOME}/.acme.sh/acme.sh" --issue -d "${ip_addr}" --standalone --httpport 80 --certificate-profile shortlived --days 6 --force; then
        apply_ssl_cert "${ip_addr}"
      else
        echo -e "${RED}[ERROR]${PLAIN} Short-lived IP SSL issuance failed. Verify port 80 is open and acme.sh is up to date."
      fi
      ;;
    *) return ;;
  esac
}

action_ssl_cloudflare() {
  echo -e "${CYAN}****** Instructions for Use ******${PLAIN}"
  echo -e "${GREEN}Follow the steps below to complete the process:${PLAIN}"
  echo "  1. A Cloudflare API Token (recommended, scoped to Zone:DNS:Edit) or the Global API Key + registered email."
  echo "  2. The Domain Name."
  echo "  3. Once the certificate is issued, you will be prompted to set the certificate for the panel (optional)."
  echo "  4. Automatic SSL certificate renewal is enabled after installation."
  echo ""
  if ! confirm_prompt "Continue?" "y"; then
    return
  fi
  ensure_acme
  local domain cf_token cf_email cf_key
  read -rp "Enter domain (e.g. panel.example.com or *.example.com): " domain
  [[ -z "${domain}" ]] && return
  echo "  1. Cloudflare API Token (Recommended - Zone:DNS:Edit)"
  echo "  2. Cloudflare Global API Key + Email"
  read -rp "Select auth method [1-2]: " m
  "${HOME}/.acme.sh/acme.sh" --set-default-ca --server letsencrypt
  if [[ "${m}" == "2" ]]; then
    read -rp "Cloudflare Account Email: " cf_email
    read -rsp "Cloudflare Global API Key: " cf_key
    echo ""
    if CF_Email="${cf_email}" CF_Key="${cf_key}" "${HOME}/.acme.sh/acme.sh" --issue --dns dns_cf -d "${domain}" --force; then
      apply_ssl_cert "${domain}"
    else
      echo -e "${RED}[ERROR]${PLAIN} Cloudflare DNS issuance failed."
    fi
  else
    read -rsp "Cloudflare API Token: " cf_token
    echo ""
    if CF_Token="${cf_token}" "${HOME}/.acme.sh/acme.sh" --issue --dns dns_cf -d "${domain}" --force; then
      apply_ssl_cert "${domain}"
    else
      echo -e "${RED}[ERROR]${PLAIN} Cloudflare DNS issuance failed."
    fi
  fi
}

# ==============================================================================
# IP Limit & Fail2ban Management
# ==============================================================================

write_fail2ban_jail() {
  local bantime="${1:-5}"
  mkdir -p /etc/fail2ban/jail.d /etc/fail2ban/filter.d /etc/fail2ban/action.d "${LOG_DIR}"
  touch "${IPLIMIT_LOG}" "${IPLIMIT_BANNED_LOG}"

  local ssh_ports panel_port exempt_ports
  ssh_ports="$(get_ssh_ports)"
  panel_port="$(get_panel_port)"
  exempt_ports="${ssh_ports}"
  [[ -n "${panel_port}" ]] && exempt_ports="${exempt_ports},${panel_port}"

  cat > /etc/fail2ban/jail.d/3x-ipl.conf <<EOF
[3x-ipl]
enabled=true
backend=auto
filter=3x-ipl
action=3x-ipl
logpath=${IPLIMIT_LOG}
maxretry=1
findtime=32
bantime=${bantime}m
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
            echo "\$(date +"%%Y/%%m/%%d %%H:%%M:%%S")   BAN   [Email] = <F-USER> [IP] = <ip> banned for <bantime> seconds." >> ${IPLIMIT_BANNED_LOG}

actionunban = <iptables> -D f2b-<name> -s <ip> -p tcp -m multiport ! --dports <exemptports> -j <blocktype>
              <iptables> -D f2b-<name> -s <ip> -p udp -m multiport ! --dports <exemptports> -j <blocktype>
              echo "\$(date +"%%Y/%%m/%%d %%H:%%M:%%S")   UNBAN   [Email] = <F-USER> [IP] = <ip> unbanned." >> ${IPLIMIT_BANNED_LOG}

[Init]
name = default
chain = INPUT
exemptports = ${exempt_ports}
EOF

  systemctl enable --now fail2ban >/dev/null 2>&1 || true
  fail2ban-client reload 3x-ipl >/dev/null 2>&1 || systemctl restart fail2ban >/dev/null 2>&1 || true
}

action_iplimit_menu() {
  local iran_only="${XUI_IP_LIMIT_IRAN_ONLY:-true}"
  echo -e "${CYAN}=== IP Limit & Fail2ban Management ===${PLAIN}"
  echo -e "  Fail2ban 3x-ipl : $(fail2ban_state_label)"
  echo -e "  Iran-Only Mode  : ${GREEN}${iran_only}${PLAIN} (geoip:ir)"
  echo ""
  echo "  1.  Install Fail2ban and configure IP Limit"
  echo "  2.  Change Ban Duration"
  echo "  3.  Unban Everyone"
  echo "  4.  Ban Logs"
  echo "  5.  Ban an IP Address"
  echo "  6.  Unban an IP Address"
  echo "  7.  Real-Time Logs"
  echo "  8.  Service Status"
  echo "  9.  Service Restart"
  echo "  10. Uninstall Fail2ban and IP Limit"
  echo "  11. Toggle Iran-Only IP Limit (true/false)"
  echo "  0.  Back to Main Menu"
  read -rp "Select [0-11]: " c
  case "${c}" in
    1)
      apt-get update -qq && apt-get install -y -qq fail2ban iptables >/dev/null 2>&1 || true
      write_fail2ban_jail 5
      echo -e "${GREEN}[OK]${PLAIN} Fail2ban 3x-ipl jail installed and running (default bantime: 5m)."
      ;;
    2)
      local mins
      read -rp "Ban duration in minutes [5]: " mins
      mins="${mins:-5}"
      if [[ ! "${mins}" =~ ^[0-9]+$ ]] || (( mins < 1 )); then
        echo -e "${RED}Invalid number.${PLAIN}"
        return
      fi
      write_fail2ban_jail "${mins}"
      echo -e "${GREEN}[OK]${PLAIN} Ban duration updated to ${mins} minutes."
      ;;
    3)
      fail2ban-client reload --restart --unban 3x-ipl 2>/dev/null || true
      truncate -s 0 "${IPLIMIT_BANNED_LOG}" 2>/dev/null || true
      echo -e "${GREEN}[OK]${PLAIN} All users unbanned."
      ;;
    4)
      echo -e "${CYAN}--- Recent Ban/Unban Log (${IPLIMIT_BANNED_LOG}) ---${PLAIN}"
      tail -n 30 "${IPLIMIT_BANNED_LOG}" 2>/dev/null || echo "No ban entries yet."
      ;;
    5)
      local ip
      read -rp "IP address to ban: " ip
      [[ -n "${ip}" ]] && fail2ban-client set 3x-ipl banip "${ip}"
      ;;
    6)
      local ip
      read -rp "IP address to unban: " ip
      [[ -n "${ip}" ]] && fail2ban-client set 3x-ipl unbanip "${ip}"
      ;;
    7)
      echo -e "${CYAN}Streaming IP Limit & Ban Logs (Ctrl+C to stop)...${PLAIN}"
      touch "${IPLIMIT_LOG}" "${IPLIMIT_BANNED_LOG}"
      tail -f "${IPLIMIT_LOG}" "${IPLIMIT_BANNED_LOG}"
      ;;
    8)
      fail2ban-client status 3x-ipl || echo -e "${YELLOW}Jail 3x-ipl is not running.${PLAIN}"
      echo ""
      systemctl status fail2ban --no-pager -l | head -n 20
      ;;
    9)
      systemctl restart fail2ban && echo -e "${GREEN}[OK]${PLAIN} Fail2ban restarted."
      ;;
    10)
      if confirm_prompt "Stop and remove Fail2ban 3x-ipl jail?" "n"; then
        fail2ban-client stop 3x-ipl 2>/dev/null || true
        rm -f /etc/fail2ban/jail.d/3x-ipl.conf /etc/fail2ban/filter.d/3x-ipl.conf /etc/fail2ban/action.d/3x-ipl.conf
        if confirm_prompt "Also uninstall the fail2ban system package?" "n"; then
          systemctl disable --now fail2ban 2>/dev/null || true
          apt-get remove -y -qq fail2ban >/dev/null 2>&1 || true
        else
          systemctl reload fail2ban 2>/dev/null || true
        fi
        echo -e "${GREEN}[OK]${PLAIN} Fail2ban IP Limit removed."
      fi
      ;;
    11)
      if [[ "${iran_only}" == "false" || "${iran_only}" == "0" ]]; then
        set_env_kv "XUI_IP_LIMIT_IRAN_ONLY" "true"
        XUI_IP_LIMIT_IRAN_ONLY="true"
        echo -e "${GREEN}[OK]${PLAIN} Iran-Only IP Limit enabled."
      else
        set_env_kv "XUI_IP_LIMIT_IRAN_ONLY" "false"
        XUI_IP_LIMIT_IRAN_ONLY="false"
        echo -e "${YELLOW}[OK]${PLAIN} Iran-Only IP Limit disabled (all IPs counted)."
      fi
      systemctl restart "${SERVICE_NAME}"
      ;;
    *) return ;;
  esac
}

# ==============================================================================
# Firewall (UFW), SSH Forwarding, BBR, Geo Files, Speedtest, VPN Status
# ==============================================================================

action_firewall_menu() {
  echo -e "${CYAN}=== Firewall Management (UFW) ===${PLAIN}"
  echo "  1. Install Firewall"
  echo "  2. Port List [numbered]"
  echo "  3. Open Ports"
  echo "  4. Delete Ports from List"
  echo "  5. Enable Firewall"
  echo "  6. Disable Firewall"
  echo "  7. Firewall Status"
  echo "  0. Back to Main Menu"
  read -rp "Select [0-7]: " c
  case "${c}" in
    1)
      apt-get update -qq && apt-get install -y -qq ufw
      echo -e "${GREEN}[OK]${PLAIN} UFW installed."
      ;;
    2)
      command -v ufw >/dev/null 2>&1 || { echo -e "${RED}UFW is not installed (choose 1 first).${PLAIN}"; return; }
      ufw status numbered
      ;;
    3)
      command -v ufw >/dev/null 2>&1 || { echo -e "${RED}UFW is not installed (choose 1 first).${PLAIN}"; return; }
      local ports proto p
      read -rp "Enter port(s) comma-separated (e.g. 443,1194,8443): " ports
      read -rp "Protocol (tcp/udp/both) [both]: " proto
      [[ -z "${ports}" ]] && return
      for p in ${ports//,/ }; do
        case "${proto:-both}" in
          tcp) ufw allow "${p}/tcp" ;;
          udp) ufw allow "${p}/udp" ;;
          *)   ufw allow "${p}" ;;
        esac
      done
      ;;
    4)
      command -v ufw >/dev/null 2>&1 || { echo -e "${RED}UFW is not installed (choose 1 first).${PLAIN}"; return; }
      ufw status numbered
      local rule
      read -rp "Enter rule number to delete (e.g. 3) or port (e.g. 8080/tcp): " rule
      [[ -z "${rule}" ]] && return
      if [[ "${rule}" =~ ^[0-9]+$ ]]; then
        ufw --force delete "${rule}"
      else
        ufw delete allow "${rule}"
      fi
      ;;
    5)
      command -v ufw >/dev/null 2>&1 || apt-get install -y -qq ufw
      local ssh_ports panel_port p
      ssh_ports="$(get_ssh_ports)"
      panel_port="$(get_panel_port)"
      for p in ${ssh_ports//,/ }; do ufw allow "${p}/tcp" >/dev/null; done
      [[ -n "${panel_port}" ]] && ufw allow "${panel_port}/tcp" >/dev/null
      ufw allow 500/udp >/dev/null
      ufw allow 4500/udp >/dev/null
      ufw allow 1701/udp >/dev/null
      ufw --force enable
      ufw status numbered
      ;;
    6)
      command -v ufw >/dev/null 2>&1 && ufw disable
      ;;
    7)
      command -v ufw >/dev/null 2>&1 && ufw status verbose || echo -e "${YELLOW}UFW is not installed.${PLAIN}"
      ;;
    *) return ;;
  esac
}

action_ssh_forwarding() {
  local ip port ssh_port
  ip="$(get_server_ip)"
  port="$(get_panel_port)"
  ssh_port="$(get_ssh_ports | cut -d, -f1)"
  echo -e "${CYAN}=== SSH Port Forwarding ===${PLAIN}"
  echo -e "Run this command on your local computer to access Hunnter-UI privately:"
  echo ""
  echo -e "  ${GREEN}ssh -L ${port}:127.0.0.1:${port} root@${ip} -p ${ssh_port}${PLAIN}"
  echo ""
  echo -e "Then open in your browser: ${CYAN}http://127.0.0.1:${port}${PLAIN}"
}

action_enable_bbr() {
  echo -e "${CYAN}Enabling TCP BBR congestion control...${PLAIN}"
  cat > /etc/sysctl.d/99-hunnter-bbr.conf <<'EOF'
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
EOF
  sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/99-hunnter-bbr.conf
  echo -e "Current congestion control: ${GREEN}$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)${PLAIN}"
}

action_disable_bbr() {
  echo -e "${YELLOW}Disabling TCP BBR congestion control (restoring cubic)...${PLAIN}"
  rm -f /etc/sysctl.d/99-hunnter-bbr.conf
  sed -i '/net\.core\.default_qdisc/d;/net\.ipv4\.tcp_congestion_control/d' /etc/sysctl.conf 2>/dev/null || true
  sysctl -w net.core.default_qdisc=fq_codel >/dev/null 2>&1 || true
  sysctl -w net.ipv4.tcp_congestion_control=cubic >/dev/null 2>&1 || true
  echo -e "Current congestion control: ${YELLOW}$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)${PLAIN}"
}

action_bbr_menu() {
  echo -e "${CYAN}=== BBR Management ===${PLAIN}"
  echo -e "  Current Congestion Control: ${GREEN}$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo unknown)${PLAIN}"
  echo ""
  echo "  1. Enable BBR"
  echo "  2. Disable BBR"
  echo "  0. Back to Main Menu"
  read -rp "Select [0-2]: " c
  case "${c}" in
    1) action_enable_bbr ;;
    2) action_disable_bbr ;;
    *) return ;;
  esac
}

action_update_geo() {
  echo -e "${CYAN}Updating geoip.dat, geosite.dat, geoip_IR.dat, geosite_IR.dat...${PLAIN}"
  mkdir -p "${BIN_DIR}"
  curl -fL --retry 3 -o "${BIN_DIR}/geoip.dat" \
    "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat"
  curl -fL --retry 3 -o "${BIN_DIR}/geosite.dat" \
    "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat"
  curl -fL --retry 2 -o "${BIN_DIR}/geoip_IR.dat" \
    "https://github.com/chocolate4u/Iran-v2ray-rules/releases/latest/download/geoip.dat" 2>/dev/null || true
  curl -fL --retry 2 -o "${BIN_DIR}/geosite_IR.dat" \
    "https://github.com/chocolate4u/Iran-v2ray-rules/releases/latest/download/geosite.dat" 2>/dev/null || true
  systemctl reload "${SERVICE_NAME}" 2>/dev/null || systemctl restart "${SERVICE_NAME}"
  echo -e "${GREEN}[OK]${PLAIN} Geo files updated and Xray reloaded."
}

action_speedtest() {
  if ! command -v speedtest >/dev/null 2>&1; then
    echo -e "${CYAN}Downloading official Ookla Speedtest CLI...${PLAIN}"
    local arch ookla_arch tmp_st
    arch="$(uname -m)"
    case "${arch}" in
      x86_64|amd64) ookla_arch="x86_64" ;;
      aarch64|arm64) ookla_arch="aarch64" ;;
      i386|i686) ookla_arch="i386" ;;
      armv7*) ookla_arch="armhf" ;;
      armv6*|armv5*) ookla_arch="armel" ;;
      *) ookla_arch="" ;;
    esac
    if [[ -n "${ookla_arch}" ]]; then
      tmp_st="$(mktemp -d)"
      if curl -fsSL --retry 2 --connect-timeout 15 \
        "https://install.speedtest.net/app/cli/ookla-speedtest-1.2.0-linux-${ookla_arch}.tgz" \
        -o "${tmp_st}/st.tgz" && tar -xzf "${tmp_st}/st.tgz" -C "${tmp_st}" speedtest 2>/dev/null; then
        install -m 0755 "${tmp_st}/speedtest" /usr/local/bin/speedtest
      fi
      rm -rf "${tmp_st}"
    fi
  fi
  if ! command -v speedtest >/dev/null 2>&1 && ! command -v speedtest-cli >/dev/null 2>&1; then
    echo -e "${CYAN}Fallback: installing speedtest-cli via apt...${PLAIN}"
    apt-get update -qq && apt-get install -y -qq speedtest-cli >/dev/null 2>&1 || true
  fi
  if command -v speedtest >/dev/null 2>&1; then
    speedtest --accept-license --accept-gdpr
  elif command -v speedtest-cli >/dev/null 2>&1; then
    speedtest-cli
  else
    echo -e "${RED}[ERROR]${PLAIN} Could not install speedtest."
  fi
}

action_vpn_services_status() {
  echo -e "${CYAN}=== Multi-Protocol VPN Runtime Status ===${PLAIN}"
  echo -e "${PURPLE}[Kernel]${PLAIN} ip_forward=$(sysctl -n net.ipv4.ip_forward 2>/dev/null) | rp_filter=$(sysctl -n net.ipv4.conf.all.rp_filter 2>/dev/null)"
  echo ""
  echo -e "${PURPLE}[IKEv2 / strongSwan SAs]${PLAIN}"
  swanctl --list-sas 2>/dev/null | head -n 25 || echo "  swanctl unavailable or no active SAs"
  echo -e "${PURPLE}[XFRM Interfaces]${PLAIN}"
  ip -br addr show type xfrm 2>/dev/null || echo "  none"
  echo ""
  echo -e "${PURPLE}[OpenVPN Processes & TUNs]${PLAIN}"
  pgrep -a openvpn 2>/dev/null || echo "  no openvpn running"
  ip -br addr show | grep -E '^hxo[0-9]+' || true
  echo ""
  echo -e "${PURPLE}[L2TP / xl2tpd & PPP Sessions]${PLAIN}"
  pgrep -a xl2tpd 2>/dev/null || echo "  no xl2tpd running"
  ip -br addr show | grep -E '^ppp[0-9]+' || echo "  no active ppp sessions"
}

# ==============================================================================
# Interactive Menu
# ==============================================================================

show_menu() {
  clear 2>/dev/null || true
  echo -e "${CYAN}┌──────────────────────────────────────────────┐${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}Hunnter-UI Panel Management Script${PLAIN}  ${PURPLE}v2.0.3${PLAIN}  ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}0.${PLAIN}  Exit Script                             ${CYAN}│${PLAIN}"
  echo -e "${CYAN}├──────────────────────────────────────────────┤${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}1.${PLAIN}  Install                                 ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}2.${PLAIN}  Update                                  ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}3.${PLAIN}  Uninstall                               ${CYAN}│${PLAIN}"
  echo -e "${CYAN}├──────────────────────────────────────────────┤${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}4.${PLAIN}  Reset Username & Password               ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}5.${PLAIN}  Reset Web Base Path                     ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}6.${PLAIN}  Reset Settings                          ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}7.${PLAIN}  Change Port                             ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}8.${PLAIN}  View Current Settings                   ${CYAN}│${PLAIN}"
  echo -e "${CYAN}├──────────────────────────────────────────────┤${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}9.${PLAIN}  Start                                   ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}10.${PLAIN} Stop                                    ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}11.${PLAIN} Restart                                 ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}12.${PLAIN} Restart Xray                            ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}13.${PLAIN} Check Status                            ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}14.${PLAIN} Logs Management                         ${CYAN}│${PLAIN}"
  echo -e "${CYAN}├──────────────────────────────────────────────┤${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}15.${PLAIN} Enable Autostart                        ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}16.${PLAIN} Disable Autostart                       ${CYAN}│${PLAIN}"
  echo -e "${CYAN}├──────────────────────────────────────────────┤${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}17.${PLAIN} SSL Certificate Management              ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}18.${PLAIN} Cloudflare SSL Certificate              ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}19.${PLAIN} IP Limit & Fail2ban Management          ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}20.${PLAIN} Firewall Management                     ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}21.${PLAIN} SSH Port Forwarding Management          ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}22.${PLAIN} PostgreSQL Management                   ${CYAN}│${PLAIN}"
  echo -e "${CYAN}├──────────────────────────────────────────────┤${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}23.${PLAIN} Enable BBR                              ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}24.${PLAIN} Update Geo Files                        ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}25.${PLAIN} Speedtest by Ookla                      ${CYAN}│${PLAIN}"
  echo -e "${CYAN}│${PLAIN}  ${GREEN}26.${PLAIN} VPN Services Status (IKEv2/OVPN/L2TP)   ${CYAN}│${PLAIN}"
  echo -e "${CYAN}└──────────────────────────────────────────────┘${PLAIN}"
  echo ""
  echo -e "  Panel state        : $(panel_state_label)"
  echo -e "  Start automatically: $(autostart_label)"
  echo -e "  Xray state         : $(xray_state_label)"
  echo -e "  Fail2ban (3x-ipl)  : $(fail2ban_state_label)"
  echo -e "  Channel            : ${CYAN}https://t.me/hunnter_vpn${PLAIN}"
  echo ""
  read -rp "Please enter your selection [0-26]: " num
  case "${num}" in
    0)  exit 0 ;;
    1)  action_install_or_update "install" ; pause_and_return ;;
    2)  action_install_or_update "update" ; pause_and_return ;;
    3)  action_uninstall ;;
    4)  action_reset_credentials ; pause_and_return ;;
    5)  action_reset_base_path ; pause_and_return ;;
    6)  action_reset_settings ; pause_and_return ;;
    7)  action_change_port ; pause_and_return ;;
    8)  action_view_settings ; pause_and_return ;;
    9)  systemctl start "${SERVICE_NAME}" && echo -e "${GREEN}[OK]${PLAIN} Started." ; pause_and_return ;;
    10) systemctl stop "${SERVICE_NAME}" && echo -e "${YELLOW}[OK]${PLAIN} Stopped." ; pause_and_return ;;
    11) systemctl restart "${SERVICE_NAME}" && echo -e "${GREEN}[OK]${PLAIN} Restarted." ; pause_and_return ;;
    12) systemctl reload "${SERVICE_NAME}" && echo -e "${GREEN}[OK]${PLAIN} Xray reloaded." ; pause_and_return ;;
    13) systemctl status "${SERVICE_NAME}" --no-pager ; pause_and_return ;;
    14) action_logs_menu ; pause_and_return ;;
    15) systemctl enable "${SERVICE_NAME}" && echo -e "${GREEN}[OK]${PLAIN} Autostart enabled." ; pause_and_return ;;
    16) systemctl disable "${SERVICE_NAME}" && echo -e "${YELLOW}[OK]${PLAIN} Autostart disabled." ; pause_and_return ;;
    17) action_ssl_acme ; pause_and_return ;;
    18) action_ssl_cloudflare ; pause_and_return ;;
    19) action_iplimit_menu ; pause_and_return ;;
    20) action_firewall_menu ; pause_and_return ;;
    21) action_ssh_forwarding ; pause_and_return ;;
    22) action_postgres_menu ; pause_and_return ;;
    23) action_bbr_menu ; pause_and_return ;;
    24) action_update_geo ; pause_and_return ;;
    25) action_speedtest ; pause_and_return ;;
    26) action_vpn_services_status ; pause_and_return ;;
    *)
      echo -e "${RED}Invalid selection. Please enter a number between 0 and 26.${PLAIN}"
      sleep 1
      show_menu
      ;;
  esac
}

# ==============================================================================
# Entrypoint (Interactive Menu OR Direct CLI Subcommand)
# ==============================================================================

require_root

if [[ $# -eq 0 ]]; then
  show_menu
  exit 0
fi

case "$1" in
  start)    systemctl start "${SERVICE_NAME}" ;;
  stop)     systemctl stop "${SERVICE_NAME}" ;;
  restart)  systemctl restart "${SERVICE_NAME}" ;;
  reload)   systemctl reload "${SERVICE_NAME}" ;;
  status)   systemctl status "${SERVICE_NAME}" --no-pager ;;
  logs)     journalctl -u "${SERVICE_NAME}" -f -n 100 ;;
  info)     action_view_settings ;;
  version)  "${BIN_PATH}" -v ;;
  fail2ban) fail2ban-client status 3x-ipl ;;
  bans)     tail -n 30 "${IPLIMIT_BANNED_LOG}" 2>/dev/null || echo "No ban log yet." ;;
  unban)
    if [[ -n "${2:-}" ]]; then
      fail2ban-client set 3x-ipl unbanip "$2"
    else
      fail2ban-client reload --restart --unban 3x-ipl
    fi
    ;;
  bbr)      action_enable_bbr ;;
  geo)      action_update_geo ;;
  vpn)      action_vpn_services_status ;;
  update)   action_install_or_update "update" ;;
  *)
    echo "Usage: hunnter-ui [start|stop|restart|reload|status|logs|info|version|fail2ban|bans|unban [ip]|bbr|geo|vpn|update]"
    echo "Run 'hunnter-ui' with no arguments for the interactive management menu."
    exit 1
    ;;
esac

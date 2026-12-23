#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Hunnter-UI v3.0.6 - Independent Ubuntu/Debian Multi-Arch All-in-One Installer
# Supports:
#   1) Zero-arg Public GitHub One-Line Install:
#      bash <(curl -fsSL https://raw.githubusercontent.com/Hunntervpn/hunnter-ui/main/install-hunnter.sh)
#   2) Private GitHub Repo Install:
#      GH_TOKEN="YOUR_TOKEN" GH_REPO="Hunntervpn/hunnter-ui" bash <(curl -fsSL -H "Authorization: Bearer YOUR_TOKEN" -H "Accept: application/vnd.github.raw+json" https://api.github.com/repos/Hunntervpn/hunnter-ui/contents/install-hunnter.sh)
#   3) Local Offline Install (upload hunnter-ui-linux-amd64.tar.xz/.tar.gz & install-hunnter.sh together):
#      sudo bash install-hunnter.sh
# ==============================================================================

HUNNTER_VERSION="3.0.6"
INSTALL_DIR="/usr/local/x-ui"
BIN_DIR="${INSTALL_DIR}/bin"
DB_DIR="/etc/x-ui"
LOG_DIR="/var/log/x-ui"
ENV_FILE="/etc/default/x-ui"
SERVICE_NAME="hunnter-ui"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

# Support web-panel self-update status reporting (PanelService.StartUpdate)
write_panel_update_status() {
  local rc=$?
  if [[ -n "${XUI_UPDATE_STATUS_FILE:-}" && -n "${XUI_UPDATE_RUN_ID:-}" ]]; then
    local st="failed"
    [[ "${rc}" -eq 0 ]] && st="success"
    mkdir -p "$(dirname "${XUI_UPDATE_STATUS_FILE}")" 2>/dev/null || true
    printf '{"runId":"%s","state":"%s","exitCode":%d,"finishedAt":%d}\n' \
      "${XUI_UPDATE_RUN_ID}" "${st}" "${rc}" "$(date +%s)" > "${XUI_UPDATE_STATUS_FILE}" 2>/dev/null || true
  fi
}
trap write_panel_update_status EXIT

HUNNTER_BIN_URL="${HUNNTER_BIN_URL:-}"
HUNNTER_MENU_URL="${HUNNTER_MENU_URL:-}"
HUNNTER_BIN_FILE="${HUNNTER_BIN_FILE:-}"
GH_REPO="${GH_REPO:-Hunntervpn/hunnter-ui}"
GH_TAG="${GH_TAG:-v${HUNNTER_VERSION}}"
GH_TOKEN="${GH_TOKEN:-}"
XRAY_VERSION="${XRAY_VERSION:-latest}"
PANEL_PORT="${PANEL_PORT:-2053}"
PANEL_USER="${PANEL_USER:-}"
PANEL_PASS="${PANEL_PASS:-}"
FAIL2BAN_BANTIME_MINUTES="${FAIL2BAN_BANTIME_MINUTES:-5}"
INSTALL_FAIL2BAN="${INSTALL_FAIL2BAN:-true}"
BUNDLE_MENU_INSTALLED="false"
OFFLINE_DEPS_INSTALLED="false"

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

detect_arch() {
  local raw
  raw="$(uname -m)"
  case "${raw}" in
    x86_64|amd64)   HUNNTER_ARCH="amd64"; XRAY_BIN_NAME="xray-linux-amd64"; XRAY_ZIP_ARCH="64" ;;
    aarch64|arm64)  HUNNTER_ARCH="arm64"; XRAY_BIN_NAME="xray-linux-arm64"; XRAY_ZIP_ARCH="arm64-v8a" ;;
    i386|i686)      HUNNTER_ARCH="386";   XRAY_BIN_NAME="xray-linux-386";   XRAY_ZIP_ARCH="32" ;;
    armv7*)         HUNNTER_ARCH="armv7"; XRAY_BIN_NAME="xray-linux-arm32"; XRAY_ZIP_ARCH="arm32-v7a" ;;
    armv6*)         HUNNTER_ARCH="armv6"; XRAY_BIN_NAME="xray-linux-arm32"; XRAY_ZIP_ARCH="arm32-v6" ;;
    armv5*)         HUNNTER_ARCH="armv5"; XRAY_BIN_NAME="xray-linux-arm32"; XRAY_ZIP_ARCH="arm32-v5" ;;
    s390x)          HUNNTER_ARCH="s390x"; XRAY_BIN_NAME="xray-linux-s390x"; XRAY_ZIP_ARCH="s390x" ;;
    *) fatal "Unsupported architecture: ${raw}. Supported: amd64, arm64, 386, armv7, armv6, armv5, s390x." ;;
  esac
}

check_system() {
  detect_arch
  if ! command -v apt-get >/dev/null 2>&1; then
    fatal "This installer targets Ubuntu/Debian (apt-get not found)."
  fi
  ok "Detected Linux ${HUNNTER_ARCH} ($(uname -m), Ubuntu/Debian)."
}

install_offline_debs_dir() {
  local deb_dir="$1"
  if [[ -d "${deb_dir}" ]] && compgen -G "${deb_dir}/*.deb" >/dev/null 2>&1; then
    info "Installing bundled offline prerequisite packages from ${deb_dir} (OpenVPN, strongSwan, xl2tpd, ppp, Fail2ban)..."
    export DEBIAN_FRONTEND=noninteractive
    dpkg -i --force-confold --force-depends "${deb_dir}"/*.deb >/dev/null 2>&1 || true
    apt-get -f install -y -qq >/dev/null 2>&1 || true
    OFFLINE_DEPS_INSTALLED="true"
    ok "Offline prerequisite packages installed."
    return 0
  fi
  return 1
}

finalize_vpn_services() {
  # Prevent legacy strongswan-starter & stock xl2tpd from colliding on UDP 500/4500/1701.
  systemctl stop strongswan-starter xl2tpd >/dev/null 2>&1 || true
  systemctl disable strongswan-starter xl2tpd >/dev/null 2>&1 || true
  systemctl mask strongswan-starter xl2tpd >/dev/null 2>&1 || true
  pkill -x starter >/dev/null 2>&1 || true
  pkill -x charon >/dev/null 2>&1 || true
  pkill -x xl2tpd >/dev/null 2>&1 || true

  # Ensure strongSwan charon-systemd loads /etc/swanctl/conf.d/*.conf cleanly.
  mkdir -p /etc/swanctl/conf.d /etc/swanctl/x509 /etc/swanctl/private /etc/swanctl/x509ca \
           /etc/strongswan.d /etc/ppp/ip-pre-up.d /etc/ppp/ip-down.d
  rm -f /etc/strongswan.d/charon/hunnter-ikev2.conf 2>/dev/null || true
  if [[ -f /etc/swanctl/swanctl.conf ]]; then
    if ! grep -qE '^\s*include\s+conf\.d/\*\.conf' /etc/swanctl/swanctl.conf; then
      printf '\ninclude conf.d/*.conf\n' >> /etc/swanctl/swanctl.conf
    fi
  else
    printf 'include conf.d/*.conf\n' > /etc/swanctl/swanctl.conf
  fi
  systemctl enable --now strongswan >/dev/null 2>&1 || true
}

install_dependencies() {
  export DEBIAN_FRONTEND=noninteractive
  local script_dir=""
  if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  fi

  info "Updating apt package lists..."
  if apt-get update -qq 2>/dev/null; then
    info "Installing all system, VPN & security packages (OpenVPN, Easy-RSA, strongSwan, xl2tpd, ppp, Fail2ban)..."
    if ! apt-get install -y -qq \
      curl wget unzip tar xz-utils ca-certificates jq iproute2 iptables sqlite3 \
      strongswan-swanctl charon-systemd libcharon-extra-plugins \
      libstrongswan-extra-plugins openvpn easy-rsa xl2tpd ppp fail2ban; then
      warn "Online apt install partially failed; checking for bundled offline packages..."
      install_offline_debs_dir "${script_dir}/offline-debs" || install_offline_debs_dir "./offline-debs" || true
    fi
  else
    warn "No internet / apt repository unreachable — switching to 100% OFFLINE package installation..."
    install_offline_debs_dir "${script_dir}/offline-debs" || install_offline_debs_dir "./offline-debs" || \
      warn "No local offline-debs folder found yet; will check inside local archive if present."
  fi

  finalize_vpn_services
  ok "All VPN & security prerequisites ready (OpenVPN, L2TP/IPsec, IKEv2, Fail2ban, tc)."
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

render_download_progress() {
  local done_bytes="${1:-0}"
  local total_bytes="${2:-0}"
  local start_ts="${3:-0}"
  local is_done="${4:-0}"

  local now elapsed elapsed_safe cols bar_w fill_ch empty_ch
  now="$(date +%s)"
  elapsed=$(( now - start_ts ))
  if (( elapsed < 0 )); then elapsed=0; fi
  elapsed_safe=$(( elapsed < 1 ? 1 : elapsed ))

  cols="$(tput cols 2>/dev/null || echo 80)"
  if [[ ! "${cols}" =~ ^[0-9]+$ ]] || (( cols < 60 )); then
    cols=80
  fi
  if (( cols >= 106 )); then
    bar_w=34
  elif (( cols >= 92 )); then
    bar_w=26
  elif (( cols >= 78 )); then
    bar_w=20
  else
    bar_w=14
  fi

  if [[ "${LANG:-}${LC_ALL:-}" == *UTF-8* || "${LANG:-}${LC_ALL:-}" == *utf8* ]]; then
    fill_ch='█'
    empty_ch='░'
  else
    fill_ch='#'
    empty_ch='-'
  fi

  local bps speed_str done_mb time_str
  bps=$(( done_bytes / elapsed_safe ))
  speed_str="$(awk -v b="${bps}" 'BEGIN{
    if (b >= 1048576) printf "%.2f MB/s", b/1048576;
    else printf "%.0f KB/s", b/1024;
  }')"
  done_mb="$(awk -v b="${done_bytes}" 'BEGIN{printf "%.1f", b/1048576}')"
  printf -v time_str "%02d:%02d" $(( elapsed / 60 )) $(( elapsed % 60 ))

  if (( total_bytes > 0 )); then
    if (( done_bytes > total_bytes )); then done_bytes="${total_bytes}"; fi
    local pct filled_len empty_len total_mb eta_str bar_filled="" bar_empty="" j
    if (( is_done == 1 )); then
      pct=100
      done_bytes="${total_bytes}"
      done_mb="$(awk -v b="${total_bytes}" 'BEGIN{printf "%.1f", b/1048576}')"
    else
      pct=$(( done_bytes * 100 / total_bytes ))
      if (( pct > 99 )); then pct=99; fi
    fi
    total_mb="$(awk -v b="${total_bytes}" 'BEGIN{printf "%.1f", b/1048576}')"
    filled_len=$(( pct * bar_w / 100 ))
    empty_len=$(( bar_w - filled_len ))
    for ((j = 0; j < filled_len; j++)); do bar_filled+="${fill_ch}"; done
    for ((j = 0; j < empty_len; j++)); do bar_empty+="${empty_ch}"; done

    if (( is_done == 1 )); then
      printf '\r\033[K %bDownload%b [%b%s%b] %b100%%%b | %s/%s MB | %s | %s | Done\n' \
        "${GREEN}" "${NC}" "${GREEN}" "${bar_filled}" "${NC}" "${GREEN}" "${NC}" \
        "${done_mb}" "${total_mb}" "${speed_str}" "${time_str}"
    else
      if (( bps > 0 && done_bytes < total_bytes )); then
        local eta_sec=$(( (total_bytes - done_bytes) / bps ))
        if (( eta_sec > 5999 )); then
          eta_str=">99m"
        else
          printf -v eta_str "%02d:%02d" $(( eta_sec / 60 )) $(( eta_sec % 60 ))
        fi
      else
        eta_str="--:--"
      fi
      printf '\r\033[K %bDownload%b [%b%s%b%s] %b%3d%%%b | %s/%s MB | %s | %s | ETA %s' \
        "${CYAN}" "${NC}" "${GREEN}" "${bar_filled}" "${NC}" "${bar_empty}" \
        "${YELLOW}" "${pct}" "${NC}" "${done_mb}" "${total_mb}" "${speed_str}" "${time_str}" "${eta_str}"
    fi
  else
    local pos=$(( elapsed % bar_w ))
    local bar_str="" j
    for ((j = 0; j < bar_w; j++)); do
      if (( j == pos || j == (pos + 1) % bar_w || j == (pos + 2) % bar_w )); then
        bar_str+="${fill_ch}"
      else
        bar_str+="${empty_ch}"
      fi
    done
    if (( is_done == 1 )); then
      local full_bar=""
      for ((j = 0; j < bar_w; j++)); do full_bar+="${fill_ch}"; done
      printf '\r\033[K %bDownload%b [%b%s%b] %b100%%%b | %s MB | %s | %s | Done\n' \
        "${GREEN}" "${NC}" "${GREEN}" "${full_bar}" "${NC}" "${GREEN}" "${NC}" \
        "${done_mb}" "${speed_str}" "${time_str}"
    else
      printf '\r\033[K %bDownload%b [%b%s%b] %s MB | %s | %s' \
        "${CYAN}" "${NC}" "${GREEN}" "${bar_str}" "${NC}" "${done_mb}" "${speed_str}" "${time_str}"
    fi
  fi
}

fast_download() {
  local url="$1"
  local out_file="$2"
  shift 2
  local hdrs=("$@")
  local final_url="" size=0 accept_ranges="" parts=8 hdr_tmp

  hdr_tmp="$(mktemp)"
  final_url="$(curl -fsSLI --connect-timeout 15 ${hdrs[@]+"${hdrs[@]}"} -D "${hdr_tmp}" -o /dev/null -w '%{url_effective}' "${url}" 2>/dev/null || true)"
  if [[ -s "${hdr_tmp}" ]]; then
    size="$({ grep -i '^content-length:' "${hdr_tmp}" || true; } | tail -n 1 | awk '{print $2}' | tr -d '\r')"
    if grep -qi '^accept-ranges:.*bytes' "${hdr_tmp}"; then
      accept_ranges="bytes"
    fi
  fi
  rm -f "${hdr_tmp}"
  if [[ ! "${size:-0}" =~ ^[0-9]+$ ]]; then size=0; fi

  local start_ts
  start_ts="$(date +%s)"

  if [[ -n "${final_url}" && "${size}" -gt 4194304 ]] && \
     [[ "${accept_ranges}" == "bytes" || "${final_url}" == *githubusercontent.com* || "${final_url}" == *github.com* ]]; then
    local tmp_dir chunk i start end idx failed=0
    local -a pids=()
    tmp_dir="$(mktemp -d)"
    chunk=$(( (size + parts - 1) / parts ))

    for ((i = 0; i < parts; i++)); do
      start=$(( i * chunk ))
      end=$(( start + chunk - 1 ))
      if (( end >= size )); then end=$(( size - 1 )); fi
      printf -v idx "%02d" "${i}"
      curl -fsSL --retry 4 --retry-delay 1 --connect-timeout 15 -r "${start}-${end}" \
        -o "${tmp_dir}/p_${idx}" "${final_url}" &
      pids+=("$!")
    done

    trap 'for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done; rm -rf "${tmp_dir}"; echo ""; exit 130' INT TERM

    render_download_progress 0 "${size}" "${start_ts}" 0
    while true; do
      local alive=0 p cur_bytes=0
      for p in "${pids[@]}"; do
        if kill -0 "${p}" 2>/dev/null; then
          alive=1
          break
        fi
      done
      cur_bytes="$({ stat -c%s "${tmp_dir}"/p_* 2>/dev/null || true; } | awk '{s+=$1} END{print s+0}')"
      if (( alive == 0 )); then
        break
      fi
      render_download_progress "${cur_bytes}" "${size}" "${start_ts}" 0
      sleep 0.25
    done

    for p in "${pids[@]}"; do
      wait "${p}" || failed=1
    done
    trap - INT TERM

    if [[ "${failed}" -eq 0 ]]; then
      cat "${tmp_dir}"/p_* > "${out_file}"
      local actual
      actual="$(stat -c%s "${out_file}" 2>/dev/null || echo 0)"
      rm -rf "${tmp_dir}"
      if [[ "${actual}" -eq "${size}" ]]; then
        render_download_progress "${size}" "${size}" "${start_ts}" 1
        return 0
      fi
    else
      rm -rf "${tmp_dir}"
    fi
    echo ""
    warn "Multi-stream download interrupted; falling back to single-stream download..."
  fi

  # Single-stream fallback with identical live progress bar
  rm -f "${out_file}"
  start_ts="$(date +%s)"
  curl -fsSL --retry 3 --connect-timeout 15 ${hdrs[@]+"${hdrs[@]}"} -o "${out_file}" "${url}" &
  local dl_pid=$!
  trap 'kill "${dl_pid}" 2>/dev/null || true; rm -f "${out_file}"; echo ""; exit 130' INT TERM

  render_download_progress 0 "${size}" "${start_ts}" 0
  while kill -0 "${dl_pid}" 2>/dev/null; do
    local cur_bytes
    cur_bytes="$(stat -c%s "${out_file}" 2>/dev/null || echo 0)"
    render_download_progress "${cur_bytes}" "${size}" "${start_ts}" 0
    sleep 0.25
  done

  local rc=0
  wait "${dl_pid}" || rc=$?
  trap - INT TERM
  if [[ "${rc}" -eq 0 ]]; then
    local final_bytes tot_bytes="${size}"
    final_bytes="$(stat -c%s "${out_file}" 2>/dev/null || echo 0)"
    if (( tot_bytes <= 0 )); then tot_bytes="${final_bytes}"; fi
    render_download_progress "${final_bytes}" "${tot_bytes}" "${start_ts}" 1
    return 0
  fi
  echo ""
  return "${rc}"
}

extract_and_install_binary() {
  local src_file="$1"
  local tmp_extract
  tmp_extract="$(mktemp -d)"
  if tar -tf "${src_file}" >/dev/null 2>&1; then
    info "Extracting all-in-one bundle (Hunnter-UI + Xray-core + GeoData + CLI)..."
    tar -xf "${src_file}" -C "${tmp_extract}"
    local extracted
    extracted="$(find "${tmp_extract}" -maxdepth 3 -type f \( -name "hunnter-ui-linux-${HUNNTER_ARCH}" -o -name 'hunnter-ui-linux-*' -o -name 'x-ui' \) | head -n 1)"
    if [[ -z "${extracted}" ]]; then
      rm -rf "${tmp_extract}"
      fatal "Archive ${src_file} did not contain hunnter-ui binary."
    fi
    install -m 0755 "${extracted}" "${INSTALL_DIR}/x-ui"

    # Extract bundled Xray-core, geodata, and CLI menu if present in the all-in-one package.
    local bxray bgeoip bgeosite bmenu
    bxray="$(find "${tmp_extract}" -maxdepth 3 -type f \( -name "${XRAY_BIN_NAME}" -o -name 'xray-linux-*' -o -name 'xray' \) | head -n 1 || true)"
    bgeoip="$(find "${tmp_extract}" -maxdepth 3 -type f -name 'geoip.dat' | head -n 1 || true)"
    bgeosite="$(find "${tmp_extract}" -maxdepth 3 -type f -name 'geosite.dat' | head -n 1 || true)"
    bmenu="$(find "${tmp_extract}" -maxdepth 3 -type f -name 'hunnter-ui.sh' | head -n 1 || true)"
    if [[ -n "${bxray}" ]]; then
      install -m 0755 "${bxray}" "${BIN_DIR}/${XRAY_BIN_NAME}"
      ok "Installed bundled Xray-core (${XRAY_BIN_NAME}) from all-in-one package."
    fi
    if [[ -n "${bgeoip}" ]]; then
      install -m 0644 "${bgeoip}" "${BIN_DIR}/geoip.dat"
    fi
    if [[ -n "${bgeosite}" ]]; then
      install -m 0644 "${bgeosite}" "${BIN_DIR}/geosite.dat"
    fi
    if [[ -n "${bmenu}" ]]; then
      install -m 0755 "${bmenu}" /usr/local/bin/hunnter
      BUNDLE_MENU_INSTALLED="true"
    fi
    if [[ -d "${tmp_extract}/offline-debs" ]] && { ! command -v openvpn >/dev/null 2>&1 || ! command -v swanctl >/dev/null 2>&1 || ! command -v xl2tpd >/dev/null 2>&1 || ! command -v fail2ban-client >/dev/null 2>&1; }; then
      install_offline_debs_dir "${tmp_extract}/offline-debs" && finalize_vpn_services
    fi
  else
    install -m 0755 "${src_file}" "${INSTALL_DIR}/x-ui"
    local src_dir
    src_dir="$(cd "$(dirname "${src_file}")" && pwd)"
    if [[ -f "${src_dir}/bin/${XRAY_BIN_NAME}" ]]; then
      install -m 0755 "${src_dir}/bin/${XRAY_BIN_NAME}" "${BIN_DIR}/${XRAY_BIN_NAME}"
      ok "Installed local Xray-core (${XRAY_BIN_NAME}) from extracted package."
    fi
    [[ -f "${src_dir}/bin/geoip.dat" ]] && install -m 0644 "${src_dir}/bin/geoip.dat" "${BIN_DIR}/geoip.dat"
    [[ -f "${src_dir}/bin/geosite.dat" ]] && install -m 0644 "${src_dir}/bin/geosite.dat" "${BIN_DIR}/geosite.dat"
    if [[ -f "${src_dir}/hunnter-ui.sh" ]]; then
      install -m 0755 "${src_dir}/hunnter-ui.sh" /usr/local/bin/hunnter
      BUNDLE_MENU_INSTALLED="true"
    fi
    if [[ -d "${src_dir}/offline-debs" ]] && { ! command -v openvpn >/dev/null 2>&1 || ! command -v swanctl >/dev/null 2>&1 || ! command -v xl2tpd >/dev/null 2>&1 || ! command -v fail2ban-client >/dev/null 2>&1; }; then
      install_offline_debs_dir "${src_dir}/offline-debs" && finalize_vpn_services
    fi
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
  local base="hunnter-ui-linux-${HUNNTER_ARCH}"
  for candidate in \
    "${HUNNTER_BIN_FILE}" \
    "${script_dir:+${script_dir}/${base}.tar.gz}" \
    "${script_dir:+${script_dir}/${base}.tar.xz}" \
    "${script_dir:+${script_dir}/${base}}" \
    "./${base}.tar.gz" \
    "./${base}.tar.xz" \
    "./${base}"
  do
    if [[ -n "${candidate}" && -f "${candidate}" ]]; then
      src="${candidate}"
      break
    fi
  done

  systemctl stop "${SERVICE_NAME}" >/dev/null 2>&1 || true
  systemctl stop x-ui >/dev/null 2>&1 || true

  if [[ -n "${src}" ]]; then
    info "Installing Hunnter-UI v${HUNNTER_VERSION} (${HUNNTER_ARCH}) from local file: ${src}"
    extract_and_install_binary "${src}"
  elif [[ -n "${HUNNTER_BIN_URL}" ]]; then
    info "Downloading Hunnter-UI v${HUNNTER_VERSION} from ${HUNNTER_BIN_URL} ..."
    local tmp_bin
    tmp_bin="$(mktemp)"
    fast_download "${HUNNTER_BIN_URL}" "${tmp_bin}"
    extract_and_install_binary "${tmp_bin}"
    rm -f "${tmp_bin}"
  elif [[ -n "${GH_REPO}" && -n "${GH_TOKEN}" ]]; then
    info "Downloading Hunnter-UI ${GH_TAG} (${HUNNTER_ARCH}) from Private GitHub repo (${GH_REPO})..."
    local release_json asset_id asset_name tmp_bin
    release_json="$(curl -fsSL \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/vnd.github+json" \
      "https://api.github.com/repos/${GH_REPO}/releases/tags/${GH_TAG}")"
    for name in "${base}.tar.gz" "${base}.tar.xz" "${base}"; do
      asset_id="$(echo "${release_json}" | jq -r --arg n "${name}" '.assets[] | select(.name == $n) | .id' | head -n 1)"
      if [[ -n "${asset_id}" && "${asset_id}" != "null" ]]; then
        asset_name="${name}"
        break
      fi
    done
    if [[ -z "${asset_id:-}" || "${asset_id}" == "null" ]]; then
      fatal "Release asset ${base}.tar.gz not found in ${GH_REPO} release ${GH_TAG}."
    fi
    info "Fetching release asset ${asset_name} (id=${asset_id})..."
    tmp_bin="$(mktemp)"
    fast_download \
      "https://api.github.com/repos/${GH_REPO}/releases/assets/${asset_id}" \
      "${tmp_bin}" \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/octet-stream"
    extract_and_install_binary "${tmp_bin}"
    rm -f "${tmp_bin}"
  elif [[ -n "${GH_REPO}" ]]; then
    info "Downloading Hunnter-UI ${GH_TAG} (${HUNNTER_ARCH}) All-in-One bundle from GitHub (${GH_REPO})..."
    local tmp_bin downloaded="false"
    tmp_bin="$(mktemp)"
    for name in "${base}.tar.gz" "${base}.tar.xz" "${base}"; do
      local url="https://github.com/${GH_REPO}/releases/download/${GH_TAG}/${name}"
      info "Checking release package ${name}..."
      if curl -fsSLI --connect-timeout 10 "${url}" >/dev/null 2>&1; then
        info "Fetching ${name} (8-stream accelerated download)..."
        fast_download "${url}" "${tmp_bin}"
        downloaded="true"
        break
      fi
    done
    if [[ "${downloaded}" != "true" ]]; then
      rm -f "${tmp_bin}"
      fatal "Could not download ${base}.tar.gz (${GH_TAG}) from https://github.com/${GH_REPO}. If the repo is private, pass GH_TOKEN."
    fi
    extract_and_install_binary "${tmp_bin}"
    rm -f "${tmp_bin}"
  else
    fatal "No binary source found."
  fi

  local ver
  ver="$("${INSTALL_DIR}/x-ui" -v 2>/dev/null || echo "${HUNNTER_VERSION}")"
  ok "Installed Hunnter-UI binary (version ${ver}) at ${INSTALL_DIR}/x-ui."
}

install_xray_and_geodata() {
  local xray_bin="${BIN_DIR}/${XRAY_BIN_NAME}"
  if [[ ! -x "${xray_bin}" ]]; then
    info "Installing Xray-core (linux-${XRAY_ZIP_ARCH})..."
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
    fast_download \
      "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-linux-${XRAY_ZIP_ARCH}.zip" \
      "${tmp_dir}/xray.zip"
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
    fast_download \
      "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat" \
      "${BIN_DIR}/geoip.dat" || true
  fi
  if [[ ! -f "${BIN_DIR}/geosite.dat" ]]; then
    info "Downloading geosite.dat..."
    fast_download \
      "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat" \
      "${BIN_DIR}/geosite.dat" || true
  fi
}

write_env_and_service() {
  info "Writing systemd unit (${SERVICE_FILE}) and CLI command (/usr/local/bin/hunnter)..."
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
    grep -q '^GH_REPO=' "${ENV_FILE}" || printf 'GH_REPO=%s\n' "${GH_REPO:-Hunntervpn/hunnter-ui}" >> "${ENV_FILE}"
    if grep -q '^GH_TAG=' "${ENV_FILE}"; then
      sed -i "s|^GH_TAG=.*|GH_TAG=${GH_TAG}|" "${ENV_FILE}"
    else
      printf 'GH_TAG=%s\n' "${GH_TAG}" >> "${ENV_FILE}"
    fi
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
EOF
  rm -f /etc/systemd/system/x-ui.service

  # Install full interactive Hunnter-UI management menu (/usr/local/bin/hunnter ONLY — no x-ui CLI alias)
  local script_dir="" menu_installed="${BUNDLE_MENU_INSTALLED}"
  if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  fi
  if [[ "${menu_installed}" == "true" ]]; then
    ok "Installed bundled interactive CLI menu (/usr/local/bin/hunnter)."
  elif [[ -n "${script_dir}" && -f "${script_dir}/hunnter-ui.sh" ]]; then
    install -m 0755 "${script_dir}/hunnter-ui.sh" /usr/local/bin/hunnter
    menu_installed="true"
  elif [[ -f "./hunnter-ui.sh" ]]; then
    install -m 0755 "./hunnter-ui.sh" /usr/local/bin/hunnter
    menu_installed="true"
  elif [[ -n "${GH_REPO}" && -n "${GH_TOKEN}" ]]; then
    local tmp_menu
    tmp_menu="$(mktemp)"
    if curl -fsSL \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/vnd.github.raw+json" \
      -o "${tmp_menu}" \
      "https://api.github.com/repos/${GH_REPO}/contents/hunnter-ui.sh"; then
      install -m 0755 "${tmp_menu}" /usr/local/bin/hunnter
      menu_installed="true"
    fi
    rm -f "${tmp_menu}"
  elif [[ -n "${HUNNTER_MENU_URL}" ]]; then
    local tmp_menu
    tmp_menu="$(mktemp)"
    if curl -fsSL -o "${tmp_menu}" "${HUNNTER_MENU_URL}"; then
      install -m 0755 "${tmp_menu}" /usr/local/bin/hunnter
      menu_installed="true"
    fi
    rm -f "${tmp_menu}"
  elif [[ -n "${GH_REPO}" ]]; then
    local tmp_menu
    tmp_menu="$(mktemp)"
    if curl -fsSL -o "${tmp_menu}" "https://raw.githubusercontent.com/${GH_REPO}/main/hunnter-ui.sh"; then
      install -m 0755 "${tmp_menu}" /usr/local/bin/hunnter
      menu_installed="true"
    fi
    rm -f "${tmp_menu}"
  fi

  if [[ "${menu_installed}" != "true" ]]; then
    cat > /usr/local/bin/hunnter <<'EOF'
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
    echo "Usage: hunnter {start|stop|restart|status|logs|info|version|fail2ban|bans|unban [ip]}"
    exit 1
    ;;
esac
EOF
    chmod 0755 /usr/local/bin/hunnter
  fi
  # Remove any legacy x-ui / hunter / hunnter-ui CLI symlinks so ONLY 'hunnter' launches the menu.
  rm -f /usr/local/bin/x-ui /usr/bin/x-ui /usr/local/bin/hunter /usr/local/bin/hunnter-ui

  systemctl daemon-reload
  systemctl enable "${SERVICE_NAME}" >/dev/null 2>&1
}

configure_fail2ban_iplimit() {
  info "Configuring Fail2ban 3x-ipl jail (bantime=${FAIL2BAN_BANTIME_MINUTES}m, All-Country IP limit)..."
  if ! command -v fail2ban-client >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq fail2ban >/dev/null 2>&1 || true
  fi
  if ! command -v fail2ban-client >/dev/null 2>&1; then
    warn "fail2ban-client not available offline; skipping Fail2ban jail activation for now."
    return 0
  fi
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

PANEL_FRESH_INSTALL="false"
SUB_PORT_ACTUAL="2096"

configure_initial_panel() {
  local first_install="false"
  if [[ ! -f "${DB_DIR}/x-ui.db" ]]; then
    first_install="true"
    PANEL_FRESH_INSTALL="true"
  fi

  if [[ "${first_install}" == "true" ]]; then
    if [[ -z "${PANEL_USER}" && -z "${PANEL_PASS}" && -r /dev/tty ]]; then
      echo ""
      echo -e "${CYAN}==============================================================${NC}"
      echo -e "${CYAN}  Panel Access Setup (Press Enter to keep defaults)${NC}"
      echo -e "${CYAN}==============================================================${NC}"
      local in_user="" in_pass="" in_port=""
      read -rp "  Panel Username [default: admin]: " in_user </dev/tty || true
      read -rp "  Panel Password [default: admin]: " in_pass </dev/tty || true
      read -rp "  Panel Port     [default: ${PANEL_PORT}]: " in_port </dev/tty || true
      [[ -n "${in_user}" ]] && PANEL_USER="${in_user}"
      [[ -n "${in_pass}" ]] && PANEL_PASS="${in_pass}"
      if [[ -n "${in_port}" ]]; then
        if [[ "${in_port}" =~ ^[0-9]+$ ]] && (( in_port >= 1 && in_port <= 65535 )); then
          PANEL_PORT="${in_port}"
        else
          warn "Invalid port '${in_port}'; keeping default port ${PANEL_PORT}."
        fi
      fi
    fi

    [[ -z "${PANEL_USER}" ]] && PANEL_USER="admin"
    [[ -z "${PANEL_PASS}" ]] && PANEL_PASS="admin"

    info "Initializing fresh Hunnter-UI database (port=${PANEL_PORT}, user=${PANEL_USER})..."
    XUI_DB_FOLDER="${DB_DIR}" XUI_BIN_FOLDER="${BIN_DIR}" XUI_LOG_FOLDER="${LOG_DIR}" \
      "${INSTALL_DIR}/x-ui" setting \
      -port "${PANEL_PORT}" \
      -username "${PANEL_USER}" \
      -password "${PANEL_PASS}" >/dev/null || true

    # Avoid startup failure if default subscription port 2096 is already used by another service.
    if ss -tln | grep -qE '[:.]2096\b' || [[ "${PANEL_PORT}" == "2096" ]]; then
      local free_sub=2097
      while { ss -tln | grep -qE "[:.]${free_sub}\b" || [[ "${free_sub}" == "${PANEL_PORT}" ]]; } && (( free_sub < 2150 )); do
        ((free_sub++))
      done
      warn "Port 2096 is in use; assigning Hunnter-UI subscription server to port ${free_sub}."
      sqlite3 "${DB_DIR}/x-ui.db" "DELETE FROM settings WHERE key='subPort'; INSERT INTO settings(key, value) VALUES('subPort', '${free_sub}');" >/dev/null 2>&1 || true
      SUB_PORT_ACTUAL="${free_sub}"
    fi
  else
    local db_port db_sub
    db_port="$(sqlite3 "${DB_DIR}/x-ui.db" "SELECT value FROM settings WHERE key='webPort' LIMIT 1;" 2>/dev/null || true)"
    db_sub="$(sqlite3 "${DB_DIR}/x-ui.db" "SELECT value FROM settings WHERE key='subPort' LIMIT 1;" 2>/dev/null || true)"
    [[ -n "${db_port}" ]] && PANEL_PORT="${db_port}"
    [[ -n "${db_sub}" ]] && SUB_PORT_ACTUAL="${db_sub}"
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
  [[ -z "${ip}" ]] && ip="YOUR_SERVER_IP"
  echo ""
  echo -e "${GREEN}==============================================================${NC}"
  echo -e "${GREEN}  Hunnter-UI v${HUNNTER_VERSION} Installed Successfully!${NC}"
  echo -e "${GREEN}==============================================================${NC}"
  echo -e "  Panel URL       : ${CYAN}http://${ip}:${PANEL_PORT}${NC}"
  echo -e "  Panel Port      : ${CYAN}${PANEL_PORT}${NC}"
  echo -e "  Sub Port        : ${CYAN}${SUB_PORT_ACTUAL}${NC}"
  if [[ "${PANEL_FRESH_INSTALL}" == "true" ]]; then
    echo -e "  Username        : ${YELLOW}${PANEL_USER}${NC}"
    echo -e "  Password        : ${YELLOW}${PANEL_PASS}${NC}"
  else
    echo -e "  Credentials     : ${YELLOW}(kept from existing database)${NC}"
  fi
  echo -e "--------------------------------------------------------------"
  echo -e "  Management Menu : Type ${GREEN}hunnter${NC} to open the menu"
  echo -e "  Quick Commands  : ${CYAN}hunnter {status|restart|logs|info|fail2ban|vpn}${NC}"
  echo -e "  VPN & Security  : ${GREEN}OpenVPN, L2TP/IPsec, IKEv2 & Fail2ban Ready${NC}"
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
  if [[ "${INSTALL_FAIL2BAN}" == "true" ]]; then
    configure_fail2ban_iplimit
  else
    info "Fail2ban IP-Limit skipped (optional — install anytime via Web Panel: Routing -> Fail2ban or CLI: hunnter -> 19)."
  fi
  configure_initial_panel
  print_summary
}

main "$@"

#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon Server Essentials — Uninstaller
# Version: v1.2
# ==============================================================================

set -uo pipefail

readonly INSTALL_DIR="/opt/bluefalcon/essentials"
readonly BIN_CMD="/usr/local/bin/bf-essentials"
readonly PANEL_SERVICE="bluefalcon-panel"

readonly GREEN='\033[0;32m'
readonly RED='\033[0;31m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

has_tty() {
    ( exec 3<>/dev/tty ) 2>/dev/null
}

restore_tty() {
    tput cnorm 2>/dev/null || true
    { stty sane </dev/tty; } 2>/dev/null || true
}
trap restore_tty EXIT

if [[ "${EUID}" -ne 0 ]]; then
    echo -e "${RED}[✖] Uninstaller must be run as root.${NC}"
    exit 1
fi

if [[ "${BF_NON_INTERACTIVE:-0}" != "1" ]] && has_tty; then
    echo ""
    echo -e "${YELLOW}[!] WARNING: This will uninstall BlueFalcon Server Essentials (${INSTALL_DIR}).${NC}"
    echo -e "${GREEN}[i] Installed system packages, SSH settings, and other BlueFalcon modules will NOT be deleted.${NC}"
    ans=""
    read -rp "Uninstall BlueFalcon Server Essentials? [y/N]: " ans </dev/tty || true
    case "${ans}" in
        [Yy]|[Yy][Ee][Ss]) ;;
        *)
            echo -e "${CYAN}[i]${NC} Uninstall cancelled."
            exit 0
            ;;
    esac
fi

rm -f "${BIN_CMD}"
rm -rf "${INSTALL_DIR}"

if [[ "${BF_FROM_PANEL:-0}" != "1" ]] && command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "${PANEL_SERVICE}" 2>/dev/null; then
    systemctl restart "${PANEL_SERVICE}" 2>/dev/null || true
fi

echo -e "${GREEN}[✔] BlueFalcon Server Essentials uninstalled cleanly.${NC}"

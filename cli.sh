#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon Server Essentials — Standalone CLI (bf-essentials)
# Version: v1.1
# Install Path: /opt/bluefalcon/essentials
# Global Shortcut: bf-essentials
# ==============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
readonly SCRIPT_DIR
readonly INSTALL_DIR="/opt/bluefalcon/essentials"
readonly PANEL_INSTALLER_URL="https://raw.githubusercontent.com/bluefalcon2270/bluefalcon-server-panel/main/install.sh"

# shellcheck source=core/actions.sh
source "${SCRIPT_DIR}/core/actions.sh"

if [[ -f "${SCRIPT_DIR}/VERSION" ]]; then
    ESS_VERSION="$(tr -d '[:space:]' < "${SCRIPT_DIR}/VERSION")"
else
    ESS_VERSION="v1.1"
fi
readonly ESS_VERSION
readonly DIM='\033[2m'

# --- TTY Safety Trap (Rule 11) ---
has_tty() {
    ( exec 3<>/dev/tty ) 2>/dev/null
}

restore_tty() {
    tput cnorm 2>/dev/null || true
    { stty sane </dev/tty; } 2>/dev/null || true
}
trap restore_tty EXIT
trap 'restore_tty; echo -e "\n${YELLOW}[!] Interrupted.${NC}\n"; exit 130' INT TERM

require_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        echo -e "${RED}[✖] Error: bf-essentials requires root privileges. Run with sudo or as root.${NC}"
        exit 1
    fi
}

read_tty() {
    local prompt="$1"
    local __var="$2"
    local input=""
    if has_tty; then
        read -rp "${prompt}" input </dev/tty || true
    else
        read -rp "${prompt}" input || true
    fi
    printf -v "${__var}" '%s' "${input}"
}

pause_prompt() {
    restore_tty
    echo ""
    if has_tty; then
        read -n 1 -s -r -p "Press any key to continue..." </dev/tty || true
    else
        read -n 1 -s -r -p "Press any key to continue..." || true
    fi
    echo ""
}

fmt_yes_no() {
    case "${1,,}" in
        yes|enabled|active) echo -e "${GREEN}${1^^}${NC}" ;;
        no|disabled|inactive|none|not_installed) echo -e "${RED}${1^^}${NC}" ;;
        *) echo -e "${YELLOW}${1}${NC}" ;;
    esac
}

# --- Submenus ---
menu_packages() {
    while true; do
        clear
        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo -e "${BOLD_BLUE}                System Packages & Docker                      ${NC}"
        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo ""
        local pkg
        for pkg in "${ESSENTIAL_PACKAGES[@]}"; do
            if is_pkg_installed "${pkg}"; then
                echo -e "  [${GREEN}✔${NC}] ${pkg}"
            else
                echo -e "  [${RED}✖${NC}] ${pkg}"
            fi
        done
        if is_docker_installed; then
            echo -e "  [${GREEN}✔${NC}] Docker Engine & Compose"
        else
            echo -e "  [${RED}✖${NC}] Docker Engine & Compose"
        fi
        echo ""
        echo -e "  ${CYAN}1.${NC} Install All Missing Packages & Docker"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""
        local c=""
        read_tty "Select option: " c
        case "${c}" in
            1)
                echo ""
                action_install_packages
                pause_prompt
                ;;
            0|"") return ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

menu_ssh() {
    while true; do
        clear
        local port pw_raw key_raw
        port="$(get_ssh_value "port" "22")"
        pw_raw="$(get_ssh_value "passwordauthentication" "unknown")"
        key_raw="$(get_ssh_value "pubkeyauthentication" "unknown")"

        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo -e "${BOLD_BLUE}                     SSH Hardening                            ${NC}"
        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo -e "  SSH Port        : ${BOLD}${port}${NC}"
        echo -e "  Password Login  : $(fmt_yes_no "${pw_raw}")"
        echo -e "  SSH Key Login   : $(fmt_yes_no "${key_raw}")"
        echo -e "${BOLD_BLUE}--------------------------------------------------------------${NC}"
        echo ""
        echo -e "  ${CYAN}1.${NC} Change User Password"
        echo -e "  ${CYAN}2.${NC} Change SSH Port (with UFW anti-lockout)"
        echo -e "  ${CYAN}3.${NC} Toggle Password Login"
        echo -e "  ${CYAN}4.${NC} Toggle SSH Key Login"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""
        local c=""
        read_tty "Select option: " c
        case "${c}" in
            1)
                echo ""
                local target_user=""
                read_tty "Username to change password [root]: " target_user
                if has_tty; then
                    passwd "${target_user:-root}" </dev/tty
                else
                    passwd "${target_user:-root}"
                fi
                pause_prompt
                ;;
            2)
                echo ""
                local new_port=""
                read_tty "Enter new SSH port (1024-65535): " new_port
                if [[ "${new_port}" =~ ^[0-9]+$ ]] && (( new_port >= 1024 && new_port <= 65535 )); then
                    action_ssh_set_port "${new_port}"
                else
                    echo -e "${RED}[✖] Please choose a port between 1024 and 65535.${NC}"
                fi
                pause_prompt
                ;;
            3)
                echo ""
                local next_pw="yes"
                [[ "${pw_raw,,}" == "yes" ]] && next_pw="no"
                action_ssh_toggle "PasswordAuthentication" "${next_pw}"
                pause_prompt
                ;;
            4)
                echo ""
                local next_key="yes"
                [[ "${key_raw,,}" == "yes" ]] && next_key="no"
                action_ssh_toggle "PubkeyAuthentication" "${next_key}"
                pause_prompt
                ;;
            0|"") return ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

menu_hardening() {
    while true; do
        clear
        local bbr f2b ufw_st swap_st
        bbr="$(get_bbr_status)"
        f2b="$(get_fail2ban_status)"
        ufw_st="$(get_ufw_status)"
        swap_st="$(get_swap_status)"

        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo -e "${BOLD_BLUE}                 Hardening & Performance                      ${NC}"
        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo -e "  Kernel BBR      : $(fmt_yes_no "${bbr}")"
        echo -e "  Fail2Ban (SSH)  : $(fmt_yes_no "${f2b}")"
        echo -e "  UFW Firewall    : $(fmt_yes_no "${ufw_st}")"
        echo -e "  Swap Memory     : ${BOLD}${swap_st}${NC}"
        echo -e "${BOLD_BLUE}--------------------------------------------------------------${NC}"
        echo ""
        echo -e "  ${CYAN}1.${NC} Enable Kernel BBR Optimization"
        echo -e "  ${CYAN}2.${NC} Install & Enable Fail2Ban (SSH Jail)"
        echo -e "  ${CYAN}3.${NC} Enable UFW Firewall (Anti-Lockout)"
        echo -e "  ${CYAN}4.${NC} Create / Resize Swap File (1G / 2G / 4G / 8G)"
        echo -e "  ${CYAN}5.${NC} Remove Swap File"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""
        local c=""
        read_tty "Select option: " c
        case "${c}" in
            1) echo ""; action_enable_bbr; pause_prompt ;;
            2) echo ""; action_install_fail2ban; pause_prompt ;;
            3) echo ""; action_enable_ufw; pause_prompt ;;
            4)
                echo ""
                local sz=""
                read_tty "Swap size in GB [1 / 2 / 4 / 8] (default 2): " sz
                action_create_swap "${sz:-2}"
                pause_prompt
                ;;
            5) echo ""; action_remove_swap; pause_prompt ;;
            0|"") return ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

# Rule 9: Lightweight Web Panel delegation (zero duplication)
menu_web_panel() {
    if command -v bf-panel >/dev/null 2>&1; then
        if has_tty; then
            bf-panel </dev/tty
        else
            bf-panel
        fi
        restore_tty
        return
    fi

    echo ""
    echo -e "${YELLOW}[i] The unified BlueFalcon Web Panel (bf-panel) is not installed yet.${NC}"
    local ans=""
    read_tty "Install BlueFalcon Server Panel now? [Y/n]: " ans
    case "${ans:-Y}" in
        [Nn]*) return ;;
        *)
            local tmp
            tmp="$(mktemp /tmp/bf-panel-XXXXXX.sh)"
            if curl -fsSL --max-time 20 "${PANEL_INSTALLER_URL}" -o "${tmp}"; then
                chmod +x "${tmp}"
                if has_tty; then
                    bash "${tmp}" </dev/tty
                else
                    bash "${tmp}"
                fi
                rm -f "${tmp}"
                restore_tty
            else
                rm -f "${tmp}"
                echo -e "${RED}[✖] Failed to download Web Panel installer.${NC}"
                pause_prompt
            fi
            ;;
    esac
}

print_status_cli() {
    echo ""
    echo -e "${BOLD_BLUE}BlueFalcon Server Essentials (${ESS_VERSION}) — Host Status${NC}"
    echo ""
    echo -e "  SSH Port      : $(get_ssh_value "port" "22")"
    echo -e "  Kernel BBR    : $(get_bbr_status)"
    echo -e "  Fail2Ban      : $(get_fail2ban_status)"
    echo -e "  UFW Firewall  : $(get_ufw_status)"
    echo -e "  Swap          : $(get_swap_status)"
    echo -e "  Docker        : $(is_docker_installed && echo 'installed' || echo 'not_installed')"
    echo ""
}

show_help() {
    echo "BlueFalcon Server Essentials CLI (${ESS_VERSION})"
    echo ""
    echo "Usage: bf-essentials [command]"
    echo ""
    echo "Commands:"
    echo "  (no args)   Open interactive Server Essentials menu"
    echo "  status      Show host hardening & package summary"
    echo "  version     Show installed version"
    echo "  help        Show this help message"
}

show_main_menu() {
    clear
    echo -e "${BOLD_BLUE}==============================================================${NC}"
    echo -e "${BOLD_BLUE}       🦅 BlueFalcon Server Essentials (${ESS_VERSION})          ${NC}"
    echo -e "${BOLD_BLUE}==============================================================${NC}"
    echo ""
    echo -e "  ${CYAN}1.${NC} Update System (apt update & upgrade)"
    echo -e "  ${CYAN}2.${NC} System Packages & Docker"
    echo -e "  ${CYAN}3.${NC} SSH Hardening & Settings"
    echo -e "  ${CYAN}4.${NC} Performance & Security (BBR, Fail2Ban, UFW, Swap)"
    echo -e "  ${DIM}--------------------------------------------------------------${NC}"
    echo -e "  ${CYAN}5.${NC} Web Panel (${CYAN}bf-panel${NC})"
    echo -e "  ${CYAN}6.${NC} Update Server Essentials"
    echo -e "  ${CYAN}7.${NC} Uninstall Server Essentials"
    echo -e "  ${CYAN}0.${NC} Exit"
    echo ""
}

main() {
    case "${1:-}" in
        version|-v|--version)
            echo "BlueFalcon Server Essentials ${ESS_VERSION}"
            exit 0
            ;;
        help|-h|--help)
            show_help
            exit 0
            ;;
        status)
            print_status_cli
            exit 0
            ;;
        "") ;;
        *)
            echo -e "${RED}[✖] Unknown command: $1${NC}"
            show_help
            exit 1
            ;;
    esac

    require_root

    while true; do
        show_main_menu
        local choice=""
        read_tty "Select option [0-7]: " choice
        case "${choice}" in
            1)
                clear
                action_update_system
                pause_prompt
                ;;
            2) menu_packages ;;
            3) menu_ssh ;;
            4) menu_hardening ;;
            5) menu_web_panel ;;
            6)
                echo ""
                BF_NO_LAUNCH=1 BF_NON_INTERACTIVE=1 bash "${INSTALL_DIR}/install.sh"
                pause_prompt
                ;;
            7)
                if [[ -x "${INSTALL_DIR}/uninstall.sh" ]]; then
                    if has_tty; then
                        bash "${INSTALL_DIR}/uninstall.sh" </dev/tty
                    else
                        bash "${INSTALL_DIR}/uninstall.sh"
                    fi
                    [[ ! -d "${INSTALL_DIR}" ]] && exit 0
                else
                    echo -e "${RED}[✖] Uninstaller not found.${NC}"
                    pause_prompt
                fi
                ;;
            0)
                echo -e "\n${GREEN}[✔]${NC} Exiting bf-essentials.\n"
                exit 0
                ;;
            *)
                echo -e "\n${RED}[✖] Invalid option.${NC}"
                sleep 1
                ;;
        esac
    done
}

main "$@"

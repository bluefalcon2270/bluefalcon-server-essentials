#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon Server Essentials — Standalone CLI (bf-essentials)
# Version: v1.19
# Install Path: /opt/bluefalcon/essentials
# Global Shortcut: bf-essentials
# ==============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
readonly SCRIPT_DIR
readonly INSTALL_DIR="/opt/bluefalcon/essentials"
readonly ESS_VERSION_URL="https://raw.githubusercontent.com/bluefalcon2270/bluefalcon-server-essentials/main/VERSION"

# shellcheck source=core/actions.sh
source "${SCRIPT_DIR}/core/actions.sh"

if [[ -f "${SCRIPT_DIR}/VERSION" ]]; then
    ESS_VERSION="$(tr -d '[:space:]' < "${SCRIPT_DIR}/VERSION")"
else
    ESS_VERSION="v1.19"
fi
readonly ESS_VERSION

# --- TTY Safety Trap (Rule 11) ---
has_tty() {
    ( exec 3<>/dev/tty ) 2>/dev/null
}

restore_tty() {
    tput cnorm 2>/dev/null || true
    { stty sane </dev/tty; } 2>/dev/null || true
}
trap restore_tty EXIT
trap 'restore_tty; echo -e "\n${YELLOW}[!] Cancelled.${NC}\n"; exit 130' INT TERM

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

fmt_badge() {
    case "${1,,}" in
        yes|enabled|on) echo -e "${GREEN}[ON]${NC}" ;;
        active)         echo -e "${GREEN}[Active]${NC}" ;;
        no|disabled|off) echo -e "${RED}[OFF]${NC}" ;;
        inactive|none|not_installed) echo -e "${RED}[x]${NC}" ;;
        *) echo -e "${GREEN}[${1}]${NC}" ;;
    esac
}

# --- Sub-Menu: System Packages & Docker ---
menu_packages() {
    while true; do
        clear
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo -e "${BOLD_BLUE}             System Packages & Docker             ${NC}"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo ""

        local -a all_items=("${ESSENTIAL_PACKAGES[@]}" "docker")
        local col=0 item icon
        for item in "${all_items[@]}"; do
            if [[ "${item}" == "docker" ]]; then
                if is_docker_installed; then icon="${GREEN}[✔]${NC}"; else icon="${RED}[x]${NC}"; fi
            else
                if is_pkg_installed "${item}"; then icon="${GREEN}[✔]${NC}"; else icon="${RED}[x]${NC}"; fi
            fi
            printf "  %b %-13s" "${icon}" "${item}"
            ((col++))
            if (( col % 3 == 0 )); then
                echo ""
            fi
        done
        (( col % 3 != 0 )) && echo ""

        echo ""
        echo -e "  ${CYAN}1.${NC} Install Missing Packages & Docker"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""

        local c=""
        read_tty "Select option [0-1]: " c
        case "${c}" in
            1)
                echo ""
                action_install_packages
                pause_prompt
                ;;
            0|"") return 0 ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

# --- Sub-Menu: Authorized SSH Keys ---
menu_ssh_keys() {
    while true; do
        clear
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo -e "${BOLD_BLUE}               Authorized SSH Keys                ${NC}"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo ""
        local count=0
        if [[ -f "${AUTH_KEYS_FILE}" ]]; then
            local line ktype kblob kcomment preview
            while IFS= read -r line; do
                [[ -z "${line// }" || "${line}" == \#* ]] && continue
                ((count++))
                read -r ktype kblob kcomment <<< "${line}"
                if (( ${#kblob} > 24 )); then
                    preview="${kblob:0:12}...${kblob: -10}"
                else
                    preview="${kblob}"
                fi
                echo -e "  ${CYAN}${count}.${NC} ${BOLD}${ktype}${NC}  ${preview}  ${YELLOW}${kcomment:-no-label}${NC}"
            done < "${AUTH_KEYS_FILE}"
        fi
        if (( count == 0 )); then
            echo -e "  No SSH keys found in ${AUTH_KEYS_FILE}."
        fi
        echo ""
        echo -e "  ${CYAN}1.${NC} Add SSH Public Key"
        echo -e "  ${CYAN}2.${NC} Delete SSH Key"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""

        local kc=""
        read_tty "Select option [0-2]: " kc
        case "${kc}" in
            1)
                echo ""
                local pubkey=""
                read_tty "Paste SSH Public Key (0 to cancel): " pubkey
                if [[ -n "${pubkey}" && "${pubkey}" != "0" ]]; then
                    echo ""
                    action_add_ssh_key "${pubkey}"
                    pause_prompt
                fi
                ;;
            2)
                echo ""
                local del_idx=""
                read_tty "Enter Key # to delete (0 to cancel): " del_idx
                if [[ -n "${del_idx}" && "${del_idx}" != "0" ]]; then
                    echo ""
                    action_delete_ssh_key "${del_idx}"
                    pause_prompt
                fi
                ;;
            0|"") return 0 ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

# --- Sub-Menu: SSH Settings ---
menu_ssh() {
    while true; do
        clear
        local port pw_raw key_raw key_count=0
        port="$(get_ssh_value "port" "22")"
        pw_raw="$(get_ssh_value "passwordauthentication" "unknown")"
        key_raw="$(get_ssh_value "pubkeyauthentication" "unknown")"
        if [[ -f "${AUTH_KEYS_FILE}" ]]; then
            key_count="$(grep -cvE '^[[:space:]]*(#|$)' "${AUTH_KEYS_FILE}" 2>/dev/null || echo '0')"
        fi

        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo -e "${BOLD_BLUE}                   SSH Settings                   ${NC}"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo ""
        echo -e "  Port           : ${BOLD}${port}${NC}"
        echo -e "  Password Login : $(fmt_badge "${pw_raw}")"
        echo -e "  SSH Key Login  : $(fmt_badge "${key_raw}") (${key_count} keys)"
        echo ""
        echo -e "  ${CYAN}1.${NC} Change Password"
        echo -e "  ${CYAN}2.${NC} Change SSH Port"
        echo -e "  ${CYAN}3.${NC} Toggle Password Login"
        echo -e "  ${CYAN}4.${NC} Toggle SSH Key Login"
        echo -e "  ${CYAN}5.${NC} Manage SSH Keys"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""

        local c=""
        read_tty "Select option [0-5]: " c
        case "${c}" in
            1)
                clear
                echo -e "${BOLD_BLUE}==================================================${NC}"
                echo -e "${BOLD_BLUE}               Change SSH Password                ${NC}"
                echo -e "${BOLD_BLUE}==================================================${NC}"
                echo ""
                local target_user=""
                read_tty "Enter Username [default: root]: " target_user
                if has_tty; then
                    passwd "${target_user:-root}" </dev/tty
                else
                    passwd "${target_user:-root}"
                fi
                pause_prompt
                ;;
            2)
                clear
                echo -e "${BOLD_BLUE}==================================================${NC}"
                echo -e "${BOLD_BLUE}                 Change SSH Port                  ${NC}"
                echo -e "${BOLD_BLUE}==================================================${NC}"
                echo ""
                local new_port=""
                while true; do
                    read_tty "Enter New SSH Port (Current: ${port}, 0 to cancel): " new_port
                    if [[ "${new_port}" == "0" || -z "${new_port}" ]]; then
                        new_port=""
                        break
                    elif [[ "${new_port}" =~ ^[0-9]+$ ]] && (( new_port >= 1024 && new_port <= 65535 )); then
                        break
                    else
                        echo -e "${RED}[✖] Invalid port. Must be between 1024 and 65535.${NC}"
                    fi
                done
                if [[ -n "${new_port}" ]]; then
                    echo ""
                    action_ssh_set_port "${new_port}"
                    pause_prompt
                fi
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
            5) menu_ssh_keys ;;
            0|"") return 0 ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

# --- Sub-Menu: Swap Memory ---
menu_swap() {
    while true; do
        clear
        local swap_st
        swap_st="$(get_swap_status)"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo -e "${BOLD_BLUE}                   Swap Memory                    ${NC}"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo ""
        echo -e "  Current Swap : ${BOLD}${swap_st}${NC}"
        echo ""
        echo -e "  ${CYAN}1.${NC} Create / Resize Swap"
        echo -e "  ${CYAN}2.${NC} Remove Swap"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""

        local c=""
        read_tty "Select option [0-2]: " c
        case "${c}" in
            1)
                echo ""
                local sz=""
                while true; do
                    read_tty "Enter Swap Size in GB (1, 2, 4, 8) [default: 2]: " sz
                    sz="${sz:-2}"
                    if [[ "${sz}" =~ ^(1|2|4|8)$ ]]; then
                        break
                    fi
                    echo -e "${RED}[✖] Invalid size. Choose 1, 2, 4, or 8.${NC}"
                done
                action_create_swap "${sz}"
                pause_prompt
                ;;
            2)
                echo ""
                action_remove_swap
                pause_prompt
                ;;
            0|"") return 0 ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

# --- Sub-Menu: Performance & Security ---
menu_hardening() {
    while true; do
        clear
        local bbr f2b ufw_st swap_st
        bbr="$(get_bbr_status)"
        f2b="$(get_fail2ban_status)"
        ufw_st="$(get_ufw_status)"
        swap_st="$(get_swap_status)"

        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo -e "${BOLD_BLUE}              Performance & Security              ${NC}"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo ""
        printf "  ${CYAN}1.${NC} %-21s %b\n" "Kernel BBR" "$(fmt_badge "${bbr}")"
        printf "  ${CYAN}2.${NC} %-21s %b\n" "Fail2Ban (SSH)" "$(fmt_badge "${f2b}")"
        printf "  ${CYAN}3.${NC} %-21s %b\n" "UFW Firewall" "$(fmt_badge "${ufw_st}")"
        printf "  ${CYAN}4.${NC} %-21s %b\n" "Swap Memory" "$(fmt_badge "${swap_st}")"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""

        local c=""
        read_tty "Select option [0-4]: " c
        case "${c}" in
            1) echo ""; action_enable_bbr; pause_prompt ;;
            2) echo ""; action_install_fail2ban; pause_prompt ;;
            3) echo ""; action_enable_ufw; pause_prompt ;;
            4) menu_swap ;;
            0|"") return 0 ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

# --- Update Essentials ---
update_essentials() {
    clear
    local latest_ver=""
    latest_ver="$(curl -fsSL --max-time 6 "${ESS_VERSION_URL}" 2>/dev/null | tr -d '[:space:]' || true)"
    latest_ver="${latest_ver:-${ESS_VERSION}}"

    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo -e "${BOLD_BLUE}      🦅 BlueFalcon Server Essentials (${ESS_VERSION})      ${NC}"
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo ""

    if [[ "${ESS_VERSION}" == "${latest_ver}" ]]; then
        echo -e "  Status          : ${GREEN}Up to date${NC}"
        echo -e "  Current Version : ${BOLD}${ESS_VERSION}${NC}"
        echo -e "  Latest Version  : ${BOLD}${latest_ver}${NC}"
        pause_prompt
        return 0
    fi

    echo -e "  Status          : ${GREEN}Already installed${NC}"
    echo -e "  Current Version : ${BOLD}${ESS_VERSION}${NC}"
    echo -e "  Latest Version  : ${CYAN}${BOLD}${latest_ver}${NC}"
    echo ""

    local upd=""
    read_tty "Update BlueFalcon Server Essentials to ${latest_ver}? [Y/n]: " upd
    case "${upd:-Y}" in
        [Nn]*) return 0 ;;
        *)
            echo ""
            BF_NO_LAUNCH=1 BF_NON_INTERACTIVE=1 bash "${INSTALL_DIR}/install.sh"
            pause_prompt
            if has_tty; then
                exec "${INSTALL_DIR}/cli.sh" </dev/tty
            else
                exec "${INSTALL_DIR}/cli.sh"
            fi
            ;;
    esac
}

print_status_cli() {
    echo ""
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo -e "${BOLD_BLUE}      🦅 BlueFalcon Server Essentials (${ESS_VERSION})      ${NC}"
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo ""
    echo -e "  SSH Port      : $(get_ssh_value "port" "22")"
    echo -e "  Kernel BBR    : $(fmt_badge "$(get_bbr_status)")"
    echo -e "  Fail2Ban      : $(fmt_badge "$(get_fail2ban_status)")"
    echo -e "  UFW Firewall  : $(fmt_badge "$(get_ufw_status)")"
    echo -e "  Swap          : $(fmt_badge "$(get_swap_status)")"
    echo -e "  Docker        : $(is_docker_installed && echo -e "${GREEN}[Installed]${NC}" || echo -e "${RED}[x]${NC}")"
    echo ""
}

show_help() {
    echo "BlueFalcon Server Essentials (${ESS_VERSION})"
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
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo -e "${BOLD_BLUE}      🦅 BlueFalcon Server Essentials (${ESS_VERSION})      ${NC}"
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo ""
    echo -e "  ${CYAN}1.${NC} Update System"
    echo -e "  ${CYAN}2.${NC} System Packages & Docker"
    echo -e "  ${CYAN}3.${NC} SSH Settings"
    echo -e "  ${CYAN}4.${NC} Performance & Security"
    echo -e "  ${CYAN}5.${NC} Update Essentials"
    echo -e "  ${CYAN}6.${NC} Uninstall Essentials"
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
        read_tty "Select option [0-6]: " choice
        case "${choice}" in
            1)
                clear
                action_update_system
                pause_prompt
                ;;
            2) menu_packages ;;
            3) menu_ssh ;;
            4) menu_hardening ;;
            5) update_essentials ;;
            6)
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
                echo -e "\nBye! Run '${CYAN}bf-essentials${NC}' anytime.\n"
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

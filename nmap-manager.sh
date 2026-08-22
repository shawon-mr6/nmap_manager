#!/usr/bin/env bash
#
# ============================================================================
#  NMAP MANAGER — Advanced Menu-Driven Nmap Toolkit for Kali Linux
# ============================================================================
#
#  Developed by Shawon_Mr6 — https://github.com/shawon-mr6
#  License: MIT (see LICENSE)
#
#  A professional, interactive front-end for Nmap intended strictly for
#  legitimate network auditing and security assessment on systems/networks
#  you own or have explicit written permission to test.
#
#  ShellCheck: run `shellcheck nmap-manager.sh` to lint this file.
# ============================================================================
set -o pipefail

# ---------------------------------------------------------------------------
# Global configuration
#
# NOTE ON A FIXED BUG: an earlier draft of this script set
# `IFS=$'\n\t'` globally "for safety." That silently broke word-splitting
# everywhere a space-separated string needed to become multiple array
# elements (e.g. the "Custom Nmap Arguments" feature would send the whole
# flag string as ONE broken argument to nmap instead of several flags).
# We do NOT touch IFS globally anymore. Injection safety instead comes from
# never using eval and always building nmap commands as Bash arrays.
# ---------------------------------------------------------------------------
readonly NM_VERSION="2.0.0"
readonly NM_AUTHOR="Shawon_Mr6"
readonly NM_GITHUB="github.com/shawon-mr6"
readonly NM_HOME="${HOME}/nmap-manager"
readonly NM_REPORT_DIR="${NM_HOME}/reports"
readonly NM_CONFIG_DIR="${HOME}/.config/nmap-manager"
readonly NM_CONFIG_FILE="${NM_CONFIG_DIR}/config"
readonly NM_HISTORY_FILE="${NM_CONFIG_DIR}/history"
readonly NM_MIN_BASH_MAJOR=4

# Mutable runtime state (populated from config / during session)
NM_LAST_TARGET=""
NM_LAST_INTERFACE=""
NM_DEFAULT_TIMING="T3"
NM_DEFAULT_OUTPUT_DIR="${NM_REPORT_DIR}"
NM_COLOR_ON=1
NM_VERBOSE_ON=0
NM_SUDO_AVAILABLE=0

# ---------------------------------------------------------------------------
# Colors (disabled automatically if NM_COLOR_ON=0 or no TTY)
# ---------------------------------------------------------------------------
setup_colors() {
    if [[ -t 1 && "${NM_COLOR_ON}" -eq 1 ]]; then
        C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_DIM=$'\e[2m'
        C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
        C_BLUE=$'\e[34m'; C_MAGENTA=$'\e[35m'; C_CYAN=$'\e[36m'
        C_WHITE=$'\e[37m'
    else
        C_RESET=""; C_BOLD=""; C_DIM=""
        C_RED=""; C_GREEN=""; C_YELLOW=""
        C_BLUE=""; C_MAGENTA=""; C_CYAN=""; C_WHITE=""
    fi
}

# ---------------------------------------------------------------------------
# Basic message helpers
# ---------------------------------------------------------------------------
msg_info()    { printf '%s[*]%s %s\n' "${C_CYAN}${C_BOLD}"    "${C_RESET}" "$1"; }
msg_success() { printf '%s[+]%s %s\n' "${C_GREEN}${C_BOLD}"   "${C_RESET}" "$1"; }
msg_warn()    { printf '%s[!]%s %s\n' "${C_YELLOW}${C_BOLD}"  "${C_RESET}" "$1"; }
msg_error()   { printf '%s[x]%s %s\n' "${C_RED}${C_BOLD}"     "${C_RESET}" "$1" >&2; }
msg_step()    { printf '%s[>]%s %s\n' "${C_MAGENTA}${C_BOLD}" "${C_RESET}" "$1"; }

pause() {
    printf '\n%s' "${C_DIM}Press Enter to continue...${C_RESET}"
    read -r _
}

clear_screen() {
    command -v clear >/dev/null 2>&1 && clear
}

hr() { printf '%s\n' "${C_DIM}────────────────────────────────────────────────────────────────────────${C_RESET}"; }

# ---------------------------------------------------------------------------
# Shared page header used by every menu — keeps look consistent and removes
# the duplicated clear/print/hr boilerplate that used to be copy-pasted into
# every *_menu() function (also reduces the chance of inconsistent bugs).
# ---------------------------------------------------------------------------
print_header() {
    local title="$1"
    clear_screen
    printf '%s╔══════════════════════════════════════════════════════════════════════╗%s\n' "${C_CYAN}${C_BOLD}" "${C_RESET}"
    printf '%s║%s %-72s %s║%s\n' "${C_CYAN}${C_BOLD}" "${C_RESET}" "$title" "${C_CYAN}${C_BOLD}" "${C_RESET}"
    printf '%s╚══════════════════════════════════════════════════════════════════════╝%s\n' "${C_CYAN}${C_BOLD}" "${C_RESET}"
    printf '%s Developed by %s — %s%s\n' "${C_DIM}" "${NM_AUTHOR}" "${NM_GITHUB}" "${C_RESET}"
    hr
}

# ---------------------------------------------------------------------------
# Startup intro animation — a short "Matrix"-style digital-rain effect that
# resolves into the "SPM" logo before handing off to the main menu.
# Degrades gracefully (skips instantly) on non-interactive terminals so the
# tool never hangs or breaks when piped/scripted.
# ---------------------------------------------------------------------------
show_intro_animation() {
    [[ -t 1 ]] || return 0

    local chars='01ABCDEFGHIJKLMNOPQRSTUVWXYZ$%#@!*+=<>/'
    local width=70 rows=14 frames=10
    local i j k line idx

    printf '%s' "${C_GREEN}${C_BOLD}"
    for (( i=0; i<frames; i++ )); do
        clear_screen
        for (( j=0; j<rows; j++ )); do
            line=""
            for (( k=0; k<width; k++ )); do
                idx=$(( RANDOM % ${#chars} ))
                line+="${chars:idx:1}"
            done
            printf '%s\n' "$line"
        done
        sleep 0.045
    done
    printf '%s' "${C_RESET}"

    # SPM block logo (hand-drawn ASCII, 7 rows tall)
    local -a spm=(
        " ######   ######   ##     ## "
        "##    ##  ##   ##  ###   ### "
        "##        ##   ##  #### #### "
        " ######   ######   ## ### ## "
        "      ##  ##       ##  #  ## "
        "##    ##  ##       ##     ## "
        " ######   ##       ##     ## "
    )

    clear_screen
    printf '\n\n'
    for line in "${spm[@]}"; do
        printf '        %s%s%s\n' "${C_GREEN}${C_BOLD}" "$line" "${C_RESET}"
        sleep 0.05
    done
    printf '\n'
    printf '        %sNMAP MANAGER%s  %s— by Shawon_Mr6%s\n\n' "${C_WHITE}${C_BOLD}" "${C_RESET}" "${C_DIM}" "${C_RESET}"

    printf '        %sInitializing modules%s ' "${C_DIM}" "${C_RESET}"
    for (( i=0; i<26; i++ )); do
        printf '%s#%s' "${C_GREEN}" "${C_RESET}"
        sleep 0.015
    done
    printf '  %sdone%s\n' "${C_GREEN}" "${C_RESET}"
    sleep 0.3
}

# ---------------------------------------------------------------------------
# Main banner
# ---------------------------------------------------------------------------
show_banner() {
    clear_screen
    printf '%s' "${C_CYAN}${C_BOLD}"
    cat <<'EOF'
 _   _                          __  __                                 
| \ | |_ __ ___   __ _ _ __    |  \/  | __ _ _ __   __ _  __ _  ___ _ __ 
|  \| | '_ ` _ \ / _` | '_ \   | |\/| |/ _` | '_ \ / _` |/ _` |/ _ \ '__|
| |\  | | | | | | (_| | |_) |  | |  | | (_| | | | | (_| | (_| |  __/ |   
|_| \_|_| |_| |_|\__,_| .__/   |_|  |_|\__,_|_| |_|\__,_|\__, |\___|_|   
                      |_|                                |___/          
EOF
    printf '%s\n' "${C_RESET}"
    printf '%s        Advanced Network Scanner  |  v%s%s\n' "${C_WHITE}${C_BOLD}" "${NM_VERSION}" "${C_RESET}"
    printf '%s        Developed by %s  —  %s%s\n' "${C_BLUE}${C_DIM}" "${NM_AUTHOR}" "${NM_GITHUB}" "${C_RESET}"
    hr
    printf '%sOnly scan systems and networks you own or have explicit permission to test.%s\n' "${C_YELLOW}" "${C_RESET}"
    hr
}

# ---------------------------------------------------------------------------
# Ctrl+C handling
# ---------------------------------------------------------------------------
on_interrupt() {
    printf '\n'
    msg_warn "Interrupted (Ctrl+C)."
    confirm_exit
}

confirm_exit() {
    local ans
    read -r -p "$(printf '%sExit Nmap Manager? [y/N]: %s' "${C_YELLOW}" "${C_RESET}")" ans
    case "${ans,,}" in
        y|yes) msg_info "Goodbye."; exit 0 ;;
        *) return 0 ;;
    esac
}

trap on_interrupt INT

# ---------------------------------------------------------------------------
# Startup checks: bash version, dependencies, nmap presence
# ---------------------------------------------------------------------------
check_bash_version() {
    if (( BASH_VERSINFO[0] < NM_MIN_BASH_MAJOR )); then
        msg_error "Bash ${NM_MIN_BASH_MAJOR}+ is required. Detected: ${BASH_VERSION}"
        exit 1
    fi
}

check_dependencies() {
    local required=(nmap awk sed grep ip)
    local optional=(ss shellcheck python3)
    local missing_required=()
    local missing_optional=()

    for d in "${required[@]}"; do
        command -v "$d" >/dev/null 2>&1 || missing_required+=("$d")
    done
    for d in "${optional[@]}"; do
        command -v "$d" >/dev/null 2>&1 || missing_optional+=("$d")
    done

    if (( ${#missing_required[@]} > 0 )); then
        msg_error "Missing required dependencies: ${missing_required[*]}"
        printf '\n'
        for d in "${missing_required[@]}"; do
            if [[ "$d" == "nmap" ]]; then
                msg_info "Nmap is not installed. Install it on Kali Linux with:"
                printf '    %ssudo apt update && sudo apt install -y nmap%s\n\n' "${C_GREEN}" "${C_RESET}"
            fi
        done
        local others=()
        for d in "${missing_required[@]}"; do
            [[ "$d" != "nmap" ]] && others+=("$d")
        done
        if (( ${#others[@]} > 0 )); then
            msg_info "Install the remaining tools with:"
            printf '    %ssudo apt update && sudo apt install -y %s%s\n\n' "${C_GREEN}" "${others[*]}" "${C_RESET}"
        fi
        exit 1
    fi

    if (( ${#missing_optional[@]} > 0 )); then
        msg_warn "Optional tools not found (some features may be limited): ${missing_optional[*]}"
    fi
}

check_sudo_available() {
    if command -v sudo >/dev/null 2>&1; then
        NM_SUDO_AVAILABLE=1
    else
        NM_SUDO_AVAILABLE=0
        msg_warn "sudo not found. Privileged scans (SYN scan, OS detection, etc.) may fail or fall back."
    fi
}

ensure_directories() {
    mkdir -p "${NM_REPORT_DIR}" "${NM_CONFIG_DIR}"
}

# ---------------------------------------------------------------------------
# Configuration load/save
# ---------------------------------------------------------------------------
load_config() {
    if [[ -f "${NM_CONFIG_FILE}" ]]; then
        # shellcheck source=/dev/null
        source "${NM_CONFIG_FILE}"
    fi
    mkdir -p "${NM_DEFAULT_OUTPUT_DIR}" 2>/dev/null
}

save_config() {
    cat > "${NM_CONFIG_FILE}" <<EOF
# Nmap Manager configuration - generated $(date '+%Y-%m-%d %H:%M:%S')
NM_DEFAULT_TIMING="${NM_DEFAULT_TIMING}"
NM_DEFAULT_OUTPUT_DIR="${NM_DEFAULT_OUTPUT_DIR}"
NM_COLOR_ON=${NM_COLOR_ON}
NM_VERBOSE_ON=${NM_VERBOSE_ON}
NM_LAST_TARGET="${NM_LAST_TARGET}"
NM_LAST_INTERFACE="${NM_LAST_INTERFACE}"
EOF
    msg_success "Configuration saved to ${NM_CONFIG_FILE}"
}

# ---------------------------------------------------------------------------
# Validation helpers
# ---------------------------------------------------------------------------
validate_ipv4() {
    local ip="$1" o
    [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    IFS='.' read -r -a o <<<"$ip"
    for part in "${o[@]}"; do
        (( part >= 0 && part <= 255 )) || return 1
    done
    return 0
}

validate_cidr() {
    local cidr="$1" ip prefix
    [[ "$cidr" == */* ]] || return 1
    ip="${cidr%%/*}"
    prefix="${cidr##*/}"
    [[ "$prefix" =~ ^[0-9]+$ ]] || return 1
    (( prefix >= 0 && prefix <= 32 )) || return 1
    validate_ipv4 "$ip"
}

validate_ipv6() {
    local ip="$1"
    [[ "$ip" =~ ^([0-9a-fA-F]{0,4}:){2,7}[0-9a-fA-F]{0,4}$ ]] && return 0
    [[ "$ip" == "::1" || "$ip" == "::" ]] && return 0
    return 1
}

validate_domain() {
    local d="$1"
    [[ "$d" =~ ^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$ ]]
}

# Accepts IPv4, IPv6, CIDR, or domain name; also allows a simple octet
# range such as 192.168.1.1-50.
validate_target() {
    local t="$1"
    [[ -z "$t" ]] && return 1
    # Reject shell metacharacters outright to avoid any injection risk,
    # even though we never pass this through a shell (arrays only).
    [[ "$t" =~ [\;\&\|\$\`\(\)\<\>\\\"\'] ]] && return 1
    if validate_ipv4 "$t" || validate_cidr "$t" || validate_ipv6 "$t" || validate_domain "$t"; then
        return 0
    fi
    if [[ "$t" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}-[0-9]{1,3}$ ]]; then
        return 0
    fi
    return 1
}

validate_port() {
    local p="$1"
    [[ "$p" =~ ^[0-9]+$ ]] || return 1
    (( p >= 1 && p <= 65535 ))
}

validate_port_range() {
    local r="$1" start end
    [[ "$r" =~ ^[0-9]+-[0-9]+$ ]] || return 1
    start="${r%%-*}"; end="${r##*-}"
    validate_port "$start" && validate_port "$end" && (( start <= end ))
}

validate_interface() {
    local ifc="$1"
    [[ -z "$ifc" ]] && return 1
    ip link show "$ifc" >/dev/null 2>&1
}

# ---------------------------------------------------------------------------
# Smart input prompts (only ask for what's needed; support defaults)
# ---------------------------------------------------------------------------
prompt_target() {
    local default="${NM_LAST_TARGET}" input
    while true; do
        if [[ -n "$default" ]]; then
            read -r -p "Target IP / Domain / CIDR [${default}]: " input
            input="${input:-$default}"
        else
            read -r -p "Target IP / Domain / CIDR: " input
        fi
        if validate_target "$input"; then
            NM_LAST_TARGET="$input"
            printf '%s' "$input"
            return 0
        fi
        msg_error "Invalid target. Enter a valid IPv4/IPv6 address, CIDR, or domain."
    done
}

prompt_port() {
    local input
    while true; do
        read -r -p "Port number: " input
        if validate_port "$input"; then
            printf '%s' "$input"
            return 0
        fi
        msg_error "Invalid port. Enter a number between 1 and 65535."
    done
}

prompt_port_range() {
    local input
    while true; do
        read -r -p "Port range (e.g. 1-1000): " input
        if validate_port_range "$input"; then
            printf '%s' "$input"
            return 0
        fi
        msg_error "Invalid port range. Use format START-END (e.g. 20-1024)."
    done
}

prompt_interface() {
    local default="${NM_LAST_INTERFACE}" input
    if [[ -n "$default" ]]; then
        read -r -p "Network interface [${default}]: " input
        input="${input:-$default}"
    else
        read -r -p "Network interface (e.g. eth0): " input
    fi
    if validate_interface "$input"; then
        NM_LAST_INTERFACE="$input"
        printf '%s' "$input"
        return 0
    fi
    msg_warn "Interface '$input' not found on this system; continuing anyway."
    printf '%s' "$input"
}

prompt_timing() {
    local default="${NM_DEFAULT_TIMING}" input
    read -r -p "Timing template T0-T5 [${default}]: " input
    input="${input:-$default}"
    if [[ "$input" =~ ^[Tt][0-5]$ ]]; then
        printf '%s' "${input^^}"
    else
        msg_warn "Invalid timing '${input}', using default ${default}."
        printf '%s' "$default"
    fi
}

prompt_yes_no() {
    local prompt="$1" default="${2:-Y}" ans hint
    hint="y/N"; [[ "$default" == "Y" ]] && hint="Y/n"
    read -r -p "${prompt} [${hint}]: " ans
    ans="${ans:-$default}"
    [[ "${ans,,}" == y* ]]
}

# ---------------------------------------------------------------------------
# Privilege helpers
# ---------------------------------------------------------------------------
requires_root_notice() {
    if [[ "${EUID}" -ne 0 ]]; then
        if [[ "${NM_SUDO_AVAILABLE}" -eq 1 ]]; then
            msg_info "This scan type requires root privileges; you may be prompted for your sudo password."
        else
            msg_warn "This scan normally requires root privileges and sudo is unavailable. It may fail or fall back to a less accurate mode."
        fi
    fi
}

maybe_sudo() {
    if [[ "${EUID}" -ne 0 && "${NM_SUDO_AVAILABLE}" -eq 1 ]]; then
        printf 'sudo'
    fi
}

# ---------------------------------------------------------------------------
# Filename sanitizing — used so report filenames always clearly show the
# scan type and target, and never contain characters that upset filesystems.
# ---------------------------------------------------------------------------
sanitize_component() {
    local s="$1"
    s="${s// /_}"
    s=$(printf '%s' "$s" | tr -c 'A-Za-z0-9._-' '_')
    s=$(printf '%s' "$s" | sed -E 's/_+/_/g; s/^_+//; s/_+$//')
    [[ -z "$s" ]] && s="unknown"
    printf '%s' "$s"
}

# ---------------------------------------------------------------------------
# Network auto-detection
# ---------------------------------------------------------------------------
detect_network() {
    local iface local_ip gateway subnet cidr

    iface=$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')
    if [[ -z "$iface" ]]; then
        msg_error "Could not detect a default network interface."
        return 1
    fi

    local_ip=$(ip -4 addr show "$iface" 2>/dev/null | awk '/inet /{print $2}' | head -n1)
    gateway=$(ip route show default 2>/dev/null | awk '/default/ {print $3; exit}')
    cidr="$local_ip"

    if [[ -z "$local_ip" ]]; then
        msg_error "Could not determine local IP for interface ${iface}."
        return 1
    fi

    subnet=""
    if command -v python3 >/dev/null 2>&1; then
        subnet=$(python3 - "$cidr" <<'PYEOF' 2>/dev/null
import ipaddress, sys
try:
    net = ipaddress.ip_interface(sys.argv[1]).network
    print(net)
except Exception:
    pass
PYEOF
)
    fi

    if [[ -z "$subnet" ]]; then
        # Fallback: assume /24 if python3 is unavailable or parsing failed
        local base
        base=$(printf '%s' "${local_ip%/*}" | awk -F. '{print $1"."$2"."$3".0"}')
        subnet="${base}/24"
    fi

    printf '\n'
    msg_success "Detected network information:"
    printf '  %sInterface:%s %s\n' "${C_BOLD}" "${C_RESET}" "$iface"
    printf '  %sLocal IP :%s %s\n' "${C_BOLD}" "${C_RESET}" "${local_ip%/*}"
    printf '  %sGateway  :%s %s\n' "${C_BOLD}" "${C_RESET}" "${gateway:-unknown}"
    printf '  %sSubnet   :%s %s\n' "${C_BOLD}" "${C_RESET}" "$subnet"
    printf '\n'

    NM_LAST_INTERFACE="$iface"

    if prompt_yes_no "Scan this subnet now with Host Discovery?" "Y"; then
        NM_LAST_TARGET="$subnet"
        run_scan "Discover_Local_Network" "$subnet" -sn
    fi
}

# ---------------------------------------------------------------------------
# History
# ---------------------------------------------------------------------------
record_history() {
    local target="$1" label="$2"
    echo "$(date '+%Y-%m-%d %H:%M:%S')|${target}|${label}" >> "${NM_HISTORY_FILE}"
}

show_history() {
    print_header "Scan History"
    if [[ ! -s "${NM_HISTORY_FILE}" ]]; then
        msg_info "No scan history yet."
        pause
        return
    fi
    local i=1
    while IFS='|' read -r ts target label; do
        printf ' %s%2d.%s %s — %s %s(%s)%s\n' "${C_YELLOW}" "$i" "${C_RESET}" "$target" "$label" "${C_DIM}" "$ts" "${C_RESET}"
        ((i++))
    done < "${NM_HISTORY_FILE}"
    pause
}

# ---------------------------------------------------------------------------
# Bilingual conclusion generator
#   Reads the raw nmap output already written to $1 and appends a plain
#   English + simple Bangla/Banglish explanation of what the scan found, so
#   people who are not familiar with nmap's raw output can still understand
#   the result.
# ---------------------------------------------------------------------------
generate_conclusion() {
    local outfile="$1" target="$2" label="$3"
    local host_up_count open_count vuln_hits open_lines ports_list
    local host_en host_bn ports_en ports_bn vuln_en vuln_bn

    host_up_count=$(grep -c "Host is up" "$outfile" 2>/dev/null || true)
    open_lines=$(grep -E '^[0-9]+/(tcp|udp|sctp)' "$outfile" 2>/dev/null | grep -i 'open' || true)
    vuln_hits=$(grep -ic "VULNERABLE" "$outfile" 2>/dev/null || true)

    if [[ -z "$open_lines" ]]; then
        open_count=0
    else
        open_count=$(printf '%s\n' "$open_lines" | grep -c .)
    fi

    if (( host_up_count > 0 )); then
        host_en="The target responded and appears to be up/reachable (${host_up_count} host(s) detected)."
        host_bn="Target ($target) up ache mane seta chalu ache ebong response disse."
    else
        host_en="No 'host is up' response was recorded for this scan (host may be down, filtered, or this scan type doesn't report host status)."
        host_bn="Kono 'host up' response paoya jayni — mane target bondho thakte pare, firewall block korte pare, ba ei scan type e eta report hoy na."
    fi

    if (( open_count > 0 )); then
        # NOTE: `paste -sd', ' -` looks like it would join with ", " but
        # paste actually cycles through ',' and ' ' as two SEPARATE
        # single-character delimiters (one per line), producing a broken
        # "A,B C,D E" pattern instead of "A, B, C, D, E". Joining with a
        # single-char delimiter and then expanding it with sed avoids that.
        ports_list=$(printf '%s\n' "$open_lines" | awk '{print $1" ("$3")"}' | head -n 15 | paste -sd',' - | sed 's/,/, /g')
        if (( open_count > 15 )); then
            ports_list="${ports_list}, and $(( open_count - 15 )) more"
        fi
        ports_en="${open_count} open port(s) were found: ${ports_list}. An open port means a service is actively listening there and could potentially be reached over the network."
        ports_bn="${open_count} ta port 'open' pawa geche: ${ports_list}. Port open mane oi jaygay ekta service running ache ebong network theke connect kora jete pare."
    else
        ports_en="No open ports were reported by this scan (or this scan type does not check ports)."
        ports_bn="Ei scan e kono open port pawa jayni (othoba ei scan type port check kore na)."
    fi

    if (( vuln_hits > 0 )); then
        vuln_en="NSE scripts flagged ${vuln_hits} potential vulnerability indicator(s). Please review the full report above carefully — these are indicators, not confirmed exploits, and need manual verification."
        vuln_bn="NSE script ${vuln_hits} ta possible vulnerability indicate koreche. Eta confirm kora vulnerability na — full report ta manually check kore verify korte hobe."
    else
        vuln_en=""
        vuln_bn=""
    fi

    {
        printf '\n'
        printf '=======================================================\n'
        printf ' CONCLUSION / উপসংহার\n'
        printf '=======================================================\n\n'
        printf '[English]\n'
        printf 'Scan type : %s\n' "$label"
        printf 'Target    : %s\n\n' "$target"
        printf '%s\n' "$host_en"
        printf '%s\n' "$ports_en"
        [[ -n "$vuln_en" ]] && printf '%s\n' "$vuln_en"
        printf '\nThis report is for authorized security auditing only.\n\n'
        printf '[বাংলা ব্যাখ্যা / Simple Bangla-Banglish Explanation]\n'
        printf 'Scan type : %s\n' "$label"
        printf 'Target    : %s\n\n' "$target"
        printf '%s\n' "$host_bn"
        printf '%s\n' "$ports_bn"
        [[ -n "$vuln_bn" ]] && printf '%s\n' "$vuln_bn"
        printf '\nEi report shudhu-matro authorized (nijer ba onumoti-prapto) network audit-er jonno banano hoyeche.\n'
        printf '=======================================================\n'
    }
}

# ---------------------------------------------------------------------------
# Core scan runner
#   run_scan <label> <target> <nmap-arg1> [nmap-arg2 ...]
#   - "label" should be a short machine-friendly name (used in the filename
#     and the report header), e.g. "SYN_Scan" or "OS_Detection".
#   - target may be empty when the scan source is a target-list file (-iL);
#     in that case it is simply omitted from the nmap command line.
#   Builds the nmap invocation as an array (never via eval/string concat) to
#   avoid command injection, executes it, streams output, then saves a
#   clearly-named report file with metadata header + bilingual conclusion.
# ---------------------------------------------------------------------------
run_scan() {
    local label="$1" target="$2"
    shift 2
    local -a extra_args=("$@")
    local -a cmd=()
    local sudo_bin
    sudo_bin=$(maybe_sudo)

    if [[ -n "$sudo_bin" ]]; then
        cmd+=("$sudo_bin")
    fi
    cmd+=(nmap)
    cmd+=("${extra_args[@]}")
    (( NM_VERBOSE_ON == 1 )) && cmd+=(-v)
    if [[ -n "$target" ]]; then
        cmd+=("$target")
    fi

    local ts safe_label safe_target outfile_txt display_target
    ts=$(date '+%Y-%m-%d_%H-%M-%S')
    safe_label=$(sanitize_component "$label")
    display_target="${target:-<from target list file>}"
    safe_target=$(sanitize_component "${target:-target-list}")
    outfile_txt="${NM_DEFAULT_OUTPUT_DIR}/${safe_label}_${safe_target}_${ts}.txt"

    print_header "Scan Summary"
    printf '  %-8s: %s\n' "Target" "$display_target"
    printf '  %-8s: %s\n' "Scan" "$label"
    printf '  %-8s: %s\n' "Command" "${cmd[*]}"
    hr
    if ! prompt_yes_no "Start scan?" "Y"; then
        msg_warn "Scan cancelled."
        pause
        return 1
    fi

    mkdir -p "${NM_DEFAULT_OUTPUT_DIR}"

    # Write a metadata header into the report first, so the file itself
    # always documents what scan it is and which target it covers — even
    # if someone opens it without reading the filename.
    {
        printf '=======================================================\n'
        printf ' NMAP MANAGER — SCAN REPORT\n'
        printf ' Developed by %s — %s\n' "$NM_AUTHOR" "$NM_GITHUB"
        printf '=======================================================\n'
        printf 'Scan Type   : %s\n' "$label"
        printf 'Target      : %s\n' "$display_target"
        printf 'Date        : %s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
        printf 'Command     : %s\n' "${cmd[*]}"
        printf '=======================================================\n\n'
    } > "$outfile_txt"

    local start_ts end_ts duration
    start_ts=$(date +%s)

    printf '\n'
    msg_step "Running: ${cmd[*]}"
    hr
    if "${cmd[@]}" 2>&1 | tee -a "$outfile_txt"; then
        :
    else
        msg_warn "Nmap exited with a non-zero status; check output above."
    fi
    hr

    end_ts=$(date +%s)
    duration=$(( end_ts - start_ts ))

    local conclusion
    conclusion=$(generate_conclusion "$outfile_txt" "$display_target" "$label")
    printf '%s\n' "$conclusion" >> "$outfile_txt"

    local open_ports
    open_ports=$(grep -E '^[0-9]+/(tcp|udp|sctp)' "$outfile_txt" 2>/dev/null | grep -ci 'open' || true)

    printf '\n%sScan Completed%s\n' "${C_BOLD}${C_GREEN}" "${C_RESET}"
    hr
    printf '  %-11s: %s\n' "Target" "$display_target"
    printf '  %-11s: %ss\n' "Duration" "$duration"
    printf '  %-11s: %s\n' "Open Ports" "${open_ports:-0}"
    printf '  %-11s: %s\n' "Report" "$outfile_txt"
    hr
    printf '%s\n' "$conclusion"

    record_history "$display_target" "$label"
    pause
}

save_report_extra_formats() {
    # Helper used by the Reports menu to re-run a scan with -oX/-oG/-oA
    local target="$1" fmt="$2"
    local ts outfile safe_target fmt_label
    ts=$(date '+%Y-%m-%d_%H-%M-%S')
    safe_target=$(sanitize_component "$target")
    case "$fmt" in
        xml)      fmt_label="XML_Export" ;;
        grepable) fmt_label="Grepable_Export" ;;
        all)      fmt_label="Full_Export" ;;
        *)        fmt_label="Normal_Export" ;;
    esac
    outfile="${NM_DEFAULT_OUTPUT_DIR}/${fmt_label}_${safe_target}_${ts}"
    mkdir -p "${NM_DEFAULT_OUTPUT_DIR}"
    local sudo_bin
    sudo_bin=$(maybe_sudo)
    local -a cmd=()
    [[ -n "$sudo_bin" ]] && cmd+=("$sudo_bin")
    cmd+=(nmap)
    case "$fmt" in
        xml) cmd+=(-oX "${outfile}.xml") ;;
        grepable) cmd+=(-oG "${outfile}.gnmap") ;;
        all) cmd+=(-oA "${outfile}") ;;
        *) cmd+=(-oN "${outfile}.txt") ;;
    esac
    cmd+=("$target")
    msg_step "Running: ${cmd[*]}"
    "${cmd[@]}"
    msg_success "Saved to ${outfile}.*"
    pause
}

# ---------------------------------------------------------------------------
# Menu: Host Discovery
# ---------------------------------------------------------------------------
host_discovery_menu() {
    while true; do
        print_header "Host Discovery"
        cat <<EOF
 [1] Basic Host Discovery
 [2] Ping Sweep
 [3] ARP Discovery
 [4] ICMP Echo Discovery
 [5] TCP SYN Ping
 [6] TCP ACK Ping
 [7] UDP Ping
 [8] IPv6 Host Discovery
 [9] Discover Local Network
 [0] Back
EOF
        hr
        read -r -p "Select an option: " choice
        local t
        case "$choice" in
            1) t=$(prompt_target); run_scan "Basic_Host_Discovery" "$t" -sn ;;
            2) t=$(prompt_target); run_scan "Ping_Sweep" "$t" -sn ;;
            3) t=$(prompt_target); run_scan "ARP_Discovery" "$t" -PR -sn ;;
            4) t=$(prompt_target); run_scan "ICMP_Echo_Discovery" "$t" -PE -sn ;;
            5) t=$(prompt_target); requires_root_notice; run_scan "TCP_SYN_Ping" "$t" -PS -sn ;;
            6) t=$(prompt_target); run_scan "TCP_ACK_Ping" "$t" -PA -sn ;;
            7) t=$(prompt_target); requires_root_notice; run_scan "UDP_Ping" "$t" -PU -sn ;;
            8) t=$(prompt_target); run_scan "IPv6_Host_Discovery" "$t" -6 -sn ;;
            9) detect_network; pause ;;
            0) return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Menu: Port Scanning
# ---------------------------------------------------------------------------
port_scan_menu() {
    while true; do
        print_header "Port Scanning"
        cat <<EOF
 [1]  Basic TCP Scan
 [2]  SYN Scan
 [3]  TCP Connect Scan
 [4]  UDP Scan
 [5]  Fast Scan
 [6]  Top Ports Scan
 [7]  Specific Port Scan
 [8]  Port Range Scan
 [9]  All 65535 Ports
 [10] ACK Scan
 [11] FIN Scan
 [12] NULL Scan
 [13] Xmas Scan
 [14] SCTP Scan
 [0]  Back
EOF
        hr
        read -r -p "Select an option: " choice
        local t p r n timing
        case "$choice" in
            1) t=$(prompt_target); timing=$(prompt_timing); run_scan "Basic_TCP_Scan" "$t" -sT -"$timing" ;;
            2) t=$(prompt_target); requires_root_notice; timing=$(prompt_timing); run_scan "SYN_Scan" "$t" -sS -"$timing" ;;
            3) t=$(prompt_target); timing=$(prompt_timing); run_scan "TCP_Connect_Scan" "$t" -sT -"$timing" ;;
            4) t=$(prompt_target); requires_root_notice; timing=$(prompt_timing); run_scan "UDP_Scan" "$t" -sU -"$timing" ;;
            5) t=$(prompt_target); run_scan "Fast_Scan" "$t" -F ;;
            6) t=$(prompt_target); read -r -p "Number of top ports [100]: " n; n="${n:-100}"
               [[ "$n" =~ ^[0-9]+$ ]] || { msg_warn "Invalid number, using 100."; n=100; }
               run_scan "Top_Ports_Scan" "$t" --top-ports "$n" ;;
            7) t=$(prompt_target); p=$(prompt_port); run_scan "Specific_Port_Scan" "$t" -p "$p" ;;
            8) t=$(prompt_target); r=$(prompt_port_range); run_scan "Port_Range_Scan" "$t" -p "$r" ;;
            9) t=$(prompt_target); run_scan "All_65535_Ports" "$t" -p- ;;
            10) t=$(prompt_target); requires_root_notice; run_scan "ACK_Scan" "$t" -sA ;;
            11) t=$(prompt_target); requires_root_notice; run_scan "FIN_Scan" "$t" -sF ;;
            12) t=$(prompt_target); requires_root_notice; run_scan "NULL_Scan" "$t" -sN ;;
            13) t=$(prompt_target); requires_root_notice; run_scan "Xmas_Scan" "$t" -sX ;;
            14) t=$(prompt_target); requires_root_notice; run_scan "SCTP_Scan" "$t" -sY ;;
            0) return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Menu: Service & Version Detection
# ---------------------------------------------------------------------------
service_detection_menu() {
    while true; do
        print_header "Service & Version Detection"
        cat <<EOF
 [1]  Service Detection
 [2]  Detailed Version Detection
 [3]  Specific Port Service Detection
 [4]  HTTP Enumeration
 [5]  FTP Enumeration
 [6]  SSH Enumeration
 [7]  DNS Enumeration
 [8]  SMTP Enumeration
 [9]  SMB Enumeration
 [10] Database Service Detection
 [0]  Back
EOF
        hr
        read -r -p "Select an option: " choice
        local t p
        case "$choice" in
            1) t=$(prompt_target); run_scan "Service_Detection" "$t" -sV ;;
            2) t=$(prompt_target); run_scan "Detailed_Version_Detection" "$t" -sV --version-intensity 9 ;;
            3) t=$(prompt_target); p=$(prompt_port); run_scan "Specific_Port_Service_Detection" "$t" -sV -p "$p" ;;
            4) t=$(prompt_target); run_scan "HTTP_Enumeration" "$t" -p 80,443,8080,8443 --script "http-title,http-headers,http-methods" ;;
            5) t=$(prompt_target); run_scan "FTP_Enumeration" "$t" -p 21 --script "ftp-anon,ftp-syst" ;;
            6) t=$(prompt_target); run_scan "SSH_Enumeration" "$t" -p 22 --script "ssh2-enum-algos,ssh-hostkey" ;;
            7) t=$(prompt_target); run_scan "DNS_Enumeration" "$t" -p 53 --script "dns-nsid,dns-recursion" ;;
            8) t=$(prompt_target); run_scan "SMTP_Enumeration" "$t" -p 25 --script "smtp-commands" ;;
            9) t=$(prompt_target); run_scan "SMB_Enumeration" "$t" -p 139,445 --script "smb-os-discovery,smb-protocols" ;;
            10) t=$(prompt_target); run_scan "Database_Service_Detection" "$t" -p 1433,1521,3306,5432,27017 -sV ;;
            0) return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Menu: OS & Device Detection
# ---------------------------------------------------------------------------
os_detection_menu() {
    while true; do
        print_header "OS & Device Detection"
        cat <<EOF
 [1] OS Detection
 [2] Aggressive OS Detection
 [3] Device Type Detection
 [4] MAC Address / Vendor Detection
 [5] OS + Service Detection
 [6] Full Aggressive Scan
 [0] Back
EOF
        hr
        read -r -p "Select an option: " choice
        local t
        case "$choice" in
            1) t=$(prompt_target); requires_root_notice; run_scan "OS_Detection" "$t" -O ;;
            2) t=$(prompt_target); requires_root_notice; run_scan "Aggressive_OS_Detection" "$t" -O --osscan-guess ;;
            3) t=$(prompt_target); requires_root_notice; run_scan "Device_Type_Detection" "$t" -O ;;
            4) t=$(prompt_target); run_scan "MAC_Vendor_Detection" "$t" -sn -PR ;;
            5) t=$(prompt_target); requires_root_notice; run_scan "OS_Service_Detection" "$t" -O -sV ;;
            6) t=$(prompt_target); requires_root_notice
               if prompt_yes_no "Full Aggressive Scan (-A) can be intrusive and noisy. Continue?" "N"; then
                   run_scan "Full_Aggressive_Scan" "$t" -A
               fi ;;
            0) return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Menu: Network / Firewall Analysis
# ---------------------------------------------------------------------------
network_analysis_menu() {
    while true; do
        print_header "Network / Firewall Analysis"
        cat <<EOF
 [1] Traceroute
 [2] Firewall/Filter Detection
 [3] ACK Scan Analysis
 [4] TCP/IP Response Analysis
 [5] IPv4 Scan
 [6] IPv6 Scan
 [7] Network Inventory
 [0] Back
EOF
        hr
        read -r -p "Select an option: " choice
        local t
        case "$choice" in
            1) t=$(prompt_target); run_scan "Traceroute" "$t" --traceroute -sn ;;
            2) t=$(prompt_target); requires_root_notice; run_scan "Firewall_Filter_Detection" "$t" -sA ;;
            3) t=$(prompt_target); requires_root_notice; run_scan "ACK_Scan_Analysis" "$t" -sA -v ;;
            4) t=$(prompt_target); requires_root_notice; run_scan "TCPIP_Response_Analysis" "$t" -O --osscan-guess ;;
            5) t=$(prompt_target); run_scan "IPv4_Scan" "$t" -4 ;;
            6) t=$(prompt_target); run_scan "IPv6_Scan" "$t" -6 ;;
            7) t=$(prompt_target); run_scan "Network_Inventory" "$t" -sn --traceroute ;;
            0) return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Menu: NSE Security Scripts
# Only safe / auditing-oriented script categories are exposed here.
# ---------------------------------------------------------------------------
nse_menu() {
    while true; do
        print_header "NSE Security Scripts"
        cat <<EOF
 [1]  Safe NSE Scripts
 [2]  Discovery Scripts
 [3]  HTTP Scripts
 [4]  DNS Scripts
 [5]  SMB Scripts
 [6]  FTP Scripts
 [7]  SSH Scripts
 [8]  SSL/TLS Scripts
 [9]  Authentication Checks
 [10] Vulnerability Detection Scripts
 [11] Broadcast Discovery
 [12] List Available NSE Scripts
 [13] Custom NSE Script
 [0]  Back
EOF
        hr
        read -r -p "Select an option: " choice
        local t
        case "$choice" in
            1)  t=$(prompt_target); run_scan "Safe_NSE_Scripts" "$t" --script safe ;;
            2)  t=$(prompt_target); run_scan "Discovery_Scripts" "$t" --script discovery ;;
            3)  t=$(prompt_target); run_scan "HTTP_Scripts" "$t" --script "http-*" -p 80,443,8080 ;;
            4)  t=$(prompt_target); run_scan "DNS_Scripts" "$t" --script "dns-*" -p 53 ;;
            5)  t=$(prompt_target); run_scan "SMB_Scripts" "$t" --script "smb-*" -p 139,445 ;;
            6)  t=$(prompt_target); run_scan "FTP_Scripts" "$t" --script "ftp-*" -p 21 ;;
            7)  t=$(prompt_target); run_scan "SSH_Scripts" "$t" --script "ssh-*,ssh2-*" -p 22 ;;
            8)  t=$(prompt_target); run_scan "SSL_TLS_Scripts" "$t" --script "ssl-*" -p 443 ;;
            9)  t=$(prompt_target); run_scan "Authentication_Checks" "$t" --script "auth" ;;
            10) t=$(prompt_target)
                msg_warn "Vulnerability detection scripts are safe/informational only (category 'vuln'); no exploitation is performed."
                run_scan "Vulnerability_Detection" "$t" --script vuln ;;
            11) run_scan "Broadcast_Discovery" "255.255.255.255" --script broadcast -sn ;;
            12) list_nse_scripts ;;
            13) custom_nse_script ;;
            0) return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

list_nse_scripts() {
    print_header "Available NSE Script Categories"
    find /usr/share/nmap/scripts/ -maxdepth 1 -name '*.nse' -print0 2>/dev/null \
        | xargs -0 -n1 basename 2>/dev/null | sed 's/\.nse$//' | sort | head -n 60
    hr
    msg_info "Showing up to 60 scripts. Use 'nmap --script-help <name>' for details."
    pause
}

# Only allow a constrained, safe character set for script names/categories
# to prevent command injection or invocation of unintended arguments.
custom_nse_script() {
    local script t
    read -r -p "NSE script or category name (letters, numbers, - _ , * .): " script
    if [[ ! "$script" =~ ^[A-Za-z0-9_,*.-]+$ ]]; then
        msg_error "Invalid characters in script name. Only letters, numbers, - _ , * . are allowed."
        pause
        return 1
    fi
    t=$(prompt_target)
    msg_warn "Running a custom NSE selection is your responsibility — ensure scripts are appropriate for authorized testing."
    run_scan "Custom_NSE_${script}" "$t" --script "$script"
}

# ---------------------------------------------------------------------------
# Menu: Reports & Advanced Tools
# ---------------------------------------------------------------------------
reports_menu() {
    while true; do
        print_header "Reports & Advanced Tools"
        cat <<EOF
 [1]  Normal Output
 [2]  XML Output
 [3]  Grepable Output
 [4]  Save All Formats
 [5]  Scan From Target File
 [6]  Exclude Target
 [7]  Verbose Scan
 [8]  Debug Mode
 [9]  Timing Configuration
 [10] Custom Nmap Arguments
 [11] View Previous Reports
 [12] Open Report Directory
 [0]  Back
EOF
        hr
        read -r -p "Select an option: " choice
        local t ex
        case "$choice" in
            1) t=$(prompt_target); save_report_extra_formats "$t" normal ;;
            2) t=$(prompt_target); save_report_extra_formats "$t" xml ;;
            3) t=$(prompt_target); save_report_extra_formats "$t" grepable ;;
            4) t=$(prompt_target); save_report_extra_formats "$t" all ;;
            5) scan_from_file ;;
            6) t=$(prompt_target); ex=$(prompt_target); run_scan "Scan_With_Exclusion" "$t" --exclude "$ex" ;;
            7) NM_VERBOSE_ON=1; t=$(prompt_target); run_scan "Verbose_Scan" "$t" -v ;;
            8) t=$(prompt_target); run_scan "Debug_Mode" "$t" -d ;;
            9) NM_DEFAULT_TIMING=$(prompt_timing); save_config ;;
            10) custom_nmap_args ;;
            11) show_history ;;
            12) open_report_dir ;;
            0) return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

scan_from_file() {
    local file
    read -r -e -p "Path to target list file: " file
    if [[ ! -f "$file" ]]; then
        msg_error "File not found: $file"
        pause
        return 1
    fi
    run_scan "Scan_From_File" "" -iL "$file"
}

open_report_dir() {
    msg_info "Report directory: ${NM_DEFAULT_OUTPUT_DIR}"
    if command -v xdg-open >/dev/null 2>&1; then
        xdg-open "${NM_DEFAULT_OUTPUT_DIR}" >/dev/null 2>&1 &
        disown 2>/dev/null || true
    fi
    pause
}

# Only permits flags plus a validated target, rejecting shell
# metacharacters, to keep this "advanced" feature from becoming an
# arbitrary command execution vector. Word-splitting here relies on the
# DEFAULT value of IFS (space/tab/newline) — this is why the script no
# longer overrides IFS globally at the top (see header comment).
custom_nmap_args() {
    local args t
    read -r -p "Additional nmap flags (e.g. -sV -T4 --script vuln): " args
    if [[ "$args" =~ [\;\&\|\$\`\(\)\<\>\\] ]]; then
        msg_error "Disallowed characters detected in arguments."
        pause
        return 1
    fi
    t=$(prompt_target)
    # shellcheck disable=SC2206
    local -a extra=($args)
    run_scan "Custom_Nmap_Arguments" "$t" "${extra[@]}"
}

# ---------------------------------------------------------------------------
# Configuration / Settings menu
# ---------------------------------------------------------------------------
settings_menu() {
    while true; do
        print_header "Configuration"
        printf ' [1] Default timing        : %s\n' "${NM_DEFAULT_TIMING}"
        printf ' [2] Default output dir    : %s\n' "${NM_DEFAULT_OUTPUT_DIR}"
        printf ' [3] Colors                : %s\n' "$( (( NM_COLOR_ON == 1 )) && echo On || echo Off )"
        printf ' [4] Verbose               : %s\n' "$( (( NM_VERBOSE_ON == 1 )) && echo On || echo Off )"
        printf ' [5] Default interface     : %s\n' "${NM_LAST_INTERFACE:-none}"
        printf ' [0] Back\n'
        hr
        read -r -p "Select an option to change (or 0 to go back): " choice
        case "$choice" in
            1) NM_DEFAULT_TIMING=$(prompt_timing) ;;
            2) read -r -e -p "New output directory: " NM_DEFAULT_OUTPUT_DIR
               mkdir -p "${NM_DEFAULT_OUTPUT_DIR}" ;;
            3) NM_COLOR_ON=$(( 1 - NM_COLOR_ON )); setup_colors ;;
            4) NM_VERBOSE_ON=$(( 1 - NM_VERBOSE_ON )) ;;
            5) NM_LAST_INTERFACE=$(prompt_interface) ;;
            0) save_config; return ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Main menu
# ---------------------------------------------------------------------------
main_menu() {
    while true; do
        show_banner
        cat <<EOF
 ${C_BOLD}[1]${C_RESET} Host Discovery
 ${C_BOLD}[2]${C_RESET} Port Scanning
 ${C_BOLD}[3]${C_RESET} Service & Version Detection
 ${C_BOLD}[4]${C_RESET} OS & Device Detection
 ${C_BOLD}[5]${C_RESET} Network / Firewall Analysis
 ${C_BOLD}[6]${C_RESET} NSE Security Scripts
 ${C_BOLD}[7]${C_RESET} Reports & Advanced Tools
 ${C_BOLD}[8]${C_RESET} Settings
 ${C_BOLD}[0]${C_RESET} Exit
EOF
        hr
        read -r -p "Select an option: " choice
        case "$choice" in
            1) host_discovery_menu ;;
            2) port_scan_menu ;;
            3) service_detection_menu ;;
            4) os_detection_menu ;;
            5) network_analysis_menu ;;
            6) nse_menu ;;
            7) reports_menu ;;
            8) settings_menu ;;
            0) if prompt_yes_no "Exit Nmap Manager?" "Y"; then save_config; msg_info "Goodbye."; exit 0; fi ;;
            *) msg_error "Invalid option."; sleep 1 ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
main() {
    check_bash_version
    ensure_directories
    load_config
    setup_colors
    show_intro_animation
    check_dependencies
    check_sudo_available
    main_menu
}

main "$@"

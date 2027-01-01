#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# ==============================================================================
# Blood Desktop — Cross-Distro Installer (Arch / Fedora / Ubuntu / Linux Mint)
# ==============================================================================
# Installs the Pure-Blood Desktop App Suite into ~/.local/bin/ (100% reversible)
# and, in --full-desktop mode, links the curated macOS-clean Wayland compositor
# configuration (Hyprland or Niri) and syncs the active desktop theme.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="${SCRIPT_DIR}/target"
BIN_DIR="${HOME}/.local/bin"
CONFIG_ROOT="${XDG_CONFIG_HOME:-${HOME}/.config}"

MODE="suite-only"
COMPOSITOR="hyprland"
THEME="mint-dark"
DRY_RUN=0

VALID_THEMES=(
    "mint-dark"
    "crimson"
    "tokyo-night"
    "catppuccin-mocha"
    "gruvbox-dark"
    "nord"
)

usage() {
    cat <<'EOF'
Blood Desktop Installer

Usage:
  ./install.sh [OPTIONS]

Modes:
  --suite-only                  Install Blood Desktop binaries & theme only (default)
  --full-desktop                Install suite + link compositor config (Hyprland/Niri)

Options:
  --compositor hyprland|niri    Compositor config to link in --full-desktop mode (default: hyprland)
  --theme <name>                Default Blood Desktop theme (default: mint-dark)
                                Available: mint-dark, crimson, tokyo-night,
                                           catppuccin-mocha, gruvbox-dark, nord
  --dry-run                     Print all planned actions without making changes
  -h, --help                    Show this help message

Examples:
  ./install.sh --suite-only --theme crimson
  ./install.sh --full-desktop --compositor hyprland --theme mint-dark
  ./install.sh --full-desktop --compositor niri --dry-run
EOF
}

log_info() {
    printf '[blood-desktop] %s\n' "$*"
}

log_warn() {
    printf '[blood-desktop] WARNING: %s\n' "$*" >&2
}

log_err() {
    printf '[blood-desktop] ERROR: %s\n' "$*" >&2
}

run_cmd() {
    if [[ "${DRY_RUN}" -eq 1 ]]; then
        printf '[dry-run] %s\n' "$*"
        return 0
    fi
    "$@"
}

is_valid_theme() {
    local candidate="$1"
    local t
    for t in "${VALID_THEMES[@]}"; do
        if [[ "${t}" == "${candidate}" ]]; then
            return 0
        fi
    done
    return 1
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --suite-only)
                MODE="suite-only"
                shift
                ;;
            --full-desktop)
                MODE="full-desktop"
                shift
                ;;
            --compositor)
                if [[ $# -lt 2 ]]; then
                    log_err "--compositor requires an argument: hyprland or niri"
                    exit 1
                fi
                COMPOSITOR="$2"
                shift 2
                ;;
            --compositor=*)
                COMPOSITOR="${1#*=}"
                shift
                ;;
            --theme)
                if [[ $# -lt 2 ]]; then
                    log_err "--theme requires a theme name"
                    exit 1
                fi
                THEME="$2"
                shift 2
                ;;
            --theme=*)
                THEME="${1#*=}"
                shift
                ;;
            --dry-run)
                DRY_RUN=1
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                log_err "Unknown option: $1"
                usage >&2
                exit 1
                ;;
        esac
    done

    if [[ "${COMPOSITOR}" != "hyprland" && "${COMPOSITOR}" != "niri" ]]; then
        log_err "Unsupported compositor '${COMPOSITOR}'. Expected 'hyprland' or 'niri'."
        exit 1
    fi

    if ! is_valid_theme "${THEME}"; then
        log_err "Unknown theme '${THEME}'. Valid themes: ${VALID_THEMES[*]}"
        exit 1
    fi
}

DISTRO_FAMILY="unknown"
DISTRO_PRETTY="Unknown Linux"

detect_distro() {
    local id=""
    local id_like=""
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        source /etc/os-release
        id="${ID:-}"
        id_like="${ID_LIKE:-}"
        DISTRO_PRETTY="${PRETTY_NAME:-${NAME:-Linux}}"
    fi

    case "${id}" in
        linuxmint)
            DISTRO_FAMILY="mint"
            ;;
        ubuntu)
            DISTRO_FAMILY="ubuntu"
            ;;
        fedora)
            DISTRO_FAMILY="fedora"
            ;;
        arch|endeavouros|cachyos|manjaro)
            DISTRO_FAMILY="arch"
            ;;
        *)
            if [[ "${id_like}" == *arch* ]]; then
                DISTRO_FAMILY="arch"
            elif [[ "${id_like}" == *fedora* ]]; then
                DISTRO_FAMILY="fedora"
            elif [[ "${id_like}" == *ubuntu* || "${id_like}" == *debian* ]]; then
                DISTRO_FAMILY="ubuntu"
            else
                DISTRO_FAMILY="unknown"
            fi
            ;;
    esac
}

print_distro_hints() {
    log_info "Detected OS: ${DISTRO_PRETTY} (family: ${DISTRO_FAMILY})"

    if [[ "${MODE}" == "full-desktop" ]]; then
        case "${DISTRO_FAMILY}" in
            arch)
                if [[ "${COMPOSITOR}" == "hyprland" ]]; then
                    log_info "Arch deps hint: sudo pacman -S --needed hyprland wayland libxkbcommon fontconfig freetype2 harfbuzz wireplumber brightnessctl"
                else
                    log_info "Arch deps hint: sudo pacman -S --needed niri wayland libxkbcommon fontconfig freetype2 harfbuzz wireplumber brightnessctl"
                fi
                ;;
            fedora)
                if [[ "${COMPOSITOR}" == "hyprland" ]]; then
                    log_info "Fedora deps hint: sudo dnf install hyprland wayland-devel libxkbcommon-devel fontconfig-devel freetype-devel harfbuzz-devel wireplumber brightnessctl"
                else
                    log_info "Fedora deps hint: sudo dnf install niri wayland-devel libxkbcommon-devel fontconfig-devel freetype-devel harfbuzz-devel wireplumber brightnessctl"
                fi
                ;;
            mint|ubuntu)
                if [[ "${COMPOSITOR}" == "hyprland" ]]; then
                    log_info "Ubuntu/Mint deps hint: sudo apt install hyprland libwayland-dev libxkbcommon-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev wireplumber brightnessctl"
                else
                    log_info "Ubuntu/Mint deps hint: sudo apt install libwayland-dev libxkbcommon-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev wireplumber brightnessctl (and install niri from upstream/COPR/cargo)"
                fi
                ;;
            *)
                log_info "Ensure Wayland, xkbcommon, fontconfig, freetype, harfbuzz, and ${COMPOSITOR} are installed."
                ;;
        esac
    fi
}

install_binaries() {
    if [[ ! -d "${TARGET_DIR}" ]]; then
        log_warn "No target/ directory found at ${TARGET_DIR}. Build release binaries first with 'blood build ... --release -o target/<name>'."
        return 0
    fi

    run_cmd mkdir -p "${BIN_DIR}"

    local count=0
    local bin
    for bin in "${TARGET_DIR}"/*; do
        if [[ -f "${bin}" && -x "${bin}" ]]; then
            local name
            name="$(basename "${bin}")"
            run_cmd install -m 755 "${bin}" "${BIN_DIR}/${name}"
            count=$((count + 1))
        fi
    done

    if [[ "${count}" -eq 0 ]]; then
        log_warn "No executable binaries found in ${TARGET_DIR}."
    else
        log_info "Installed ${count} Pure-Blood binaries into ${BIN_DIR}."
    fi

    case ":${PATH}:" in
        *":${BIN_DIR}:"*)
            ;;
        *)
            log_warn "${BIN_DIR} is not currently on your PATH. Add: export PATH=\"\$HOME/.local/bin:\$PATH\""
            ;;
    esac
}

configure_theme() {
    local palette_bin=""
    if [[ -x "${BIN_DIR}/palette" ]]; then
        palette_bin="${BIN_DIR}/palette"
    elif [[ -x "${TARGET_DIR}/palette" ]]; then
        palette_bin="${TARGET_DIR}/palette"
    elif command -v palette >/dev/null 2>&1; then
        palette_bin="$(command -v palette)"
    fi

    if [[ -n "${palette_bin}" ]]; then
        log_info "Applying default Blood Desktop theme: ${THEME}"
        run_cmd "${palette_bin}" theme set "${THEME}"
        if [[ "${DRY_RUN}" -eq 1 ]]; then
            printf '[dry-run] %s theme sync (if supported)\n' "${palette_bin}"
        else
            "${palette_bin}" theme sync >/dev/null 2>&1 || true
        fi
    else
        log_warn "palette binary not found; skipping 'palette theme set ${THEME}'."
    fi
}

backup_if_regular_file() {
    local dest="$1"
    if [[ -e "${dest}" && ! -L "${dest}" ]]; then
        local backup="${dest}.bak.$(date +%Y%m%d%H%M%S)"
        log_info "Backing up existing ${dest} -> ${backup}"
        run_cmd mv "${dest}" "${backup}"
    fi
}

link_compositor_config() {
    if [[ "${COMPOSITOR}" == "hyprland" ]]; then
        local src="${SCRIPT_DIR}/configs/hyprland/blood-desktop.conf"
        local hypr_dir="${CONFIG_ROOT}/hypr"
        local dest="${hypr_dir}/blood-desktop.conf"
        local main_conf="${hypr_dir}/hyprland.conf"
        local source_line="source = ~/.config/hypr/blood-desktop.conf"

        if [[ ! -f "${src}" ]]; then
            log_err "Missing Hyprland config: ${src}"
            exit 1
        fi

        log_info "Linking Hyprland config -> ${dest}"
        run_cmd mkdir -p "${hypr_dir}"
        backup_if_regular_file "${dest}"
        run_cmd ln -sfn "${src}" "${dest}"

        if [[ -f "${main_conf}" ]]; then
            if grep -Fq "blood-desktop.conf" "${main_conf}"; then
                log_info "${main_conf} already sources blood-desktop.conf."
            else
                log_info "Appending '${source_line}' to ${main_conf}"
                if [[ "${DRY_RUN}" -eq 1 ]]; then
                    printf '[dry-run] append "%s" to %s\n' "${source_line}" "${main_conf}"
                else
                    printf '\n# Blood Desktop opinionated layer\n%s\n' "${source_line}" >> "${main_conf}"
                fi
            fi
        else
            log_info "Creating ${main_conf} sourcing blood-desktop.conf"
            if [[ "${DRY_RUN}" -eq 1 ]]; then
                printf '[dry-run] write "%s" to %s\n' "${source_line}" "${main_conf}"
            else
                printf '# Blood Desktop — Hyprland Entrypoint\n%s\n' "${source_line}" > "${main_conf}"
            fi
        fi
    elif [[ "${COMPOSITOR}" == "niri" ]]; then
        local src="${SCRIPT_DIR}/configs/niri/config.kdl"
        local niri_dir="${CONFIG_ROOT}/niri"
        local dest="${niri_dir}/config.kdl"

        if [[ ! -f "${src}" ]]; then
            log_err "Missing Niri config: ${src}"
            exit 1
        fi

        log_info "Linking Niri config -> ${dest}"
        run_cmd mkdir -p "${niri_dir}"
        backup_if_regular_file "${dest}"
        run_cmd ln -sfn "${src}" "${dest}"
    fi
}

main() {
    parse_args "$@"
    detect_distro

    log_info "Mode: ${MODE} | Compositor: ${COMPOSITOR} | Theme: ${THEME} | Dry-run: ${DRY_RUN}"
    print_distro_hints
    install_binaries
    configure_theme

    if [[ "${MODE}" == "full-desktop" ]]; then
        link_compositor_config
    fi

    log_info "Done."
}

main "$@"

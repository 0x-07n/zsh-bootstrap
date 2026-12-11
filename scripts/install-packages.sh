#!/usr/bin/env bash

package_installed() {
    case "$PACKAGE_MANAGER" in
        apt) [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]] ;;
        dnf) rpm -q "$1" >/dev/null 2>&1 ;;
        zypper) rpm -q --whatprovides "$1" >/dev/null 2>&1 ;;
        pacman) pacman -Q "$1" >/dev/null 2>&1 ;;
    esac
}

package_available() {
    case "$PACKAGE_MANAGER" in
        apt) apt-cache show "$1" >/dev/null 2>&1 ;;
        dnf) dnf -q list --available "$1" >/dev/null 2>&1 ;;
        pacman) pacman -Si "$1" >/dev/null 2>&1 ;;
        zypper) zypper --non-interactive --xmlout search --match-exact --type package "$1" |
            grep -F "name=\"$1\"" >/dev/null ;;
    esac
}

install_system_packages() {
    case "$PACKAGE_MANAGER" in
        apt) as_root apt-get install -y --no-install-recommends "$@" ;;
        dnf) as_root dnf install -y "$@" ;;
        pacman) as_root pacman -Syu --needed --noconfirm "$@" ;;
        zypper) as_root zypper --non-interactive install "$@" ;;
    esac
}

install_packages() {
    local package man=man-db vim=vim term=ncurses bin_helper fd=fd
    local -a missing=() navigation=() releases=()
    local python=python3

    case "$PACKAGE_MANAGER" in
        apt) term=ncurses-bin; bin_helper=command-not-found; fd=fd-find ;;
        dnf) vim=vim-enhanced; term=ncurses; bin_helper=PackageKit-command-not-found ;;
        pacman) bin_helper=pkgfile; python=python ;;
        zypper) man=man; term=ncurses-utils; bin_helper=/usr/bin/command-not-found ;;
        *)
            printf 'Gestionnaire de paquets non supporté.\n' >&2
            return 1
            ;;
    esac

    for package in zsh git curl wget unzip "$python" neovim less "$man" "$vim" "$term" "$bin_helper"; do
        if ! package_installed "$package"; then
            missing+=("$package")
        fi
    done

    command -v fzf >/dev/null 2>&1 || missing+=(fzf)
    if ! command -v bat >/dev/null 2>&1 && ! command -v batcat >/dev/null 2>&1; then
        missing+=(bat)
    fi
    if ! command -v fd >/dev/null 2>&1 && ! command -v fdfind >/dev/null 2>&1; then
        missing+=("$fd")
    fi
    command -v rg >/dev/null 2>&1 || missing+=(ripgrep)
    for package in eza zoxide; do
        command -v "$package" >/dev/null 2>&1 || navigation+=("$package")
    done

    if [[ "$PACKAGE_MANAGER" == apt ]] && (( ${#missing[@]} + ${#navigation[@]} )); then
        as_root apt-get update
    fi

    for package in "${navigation[@]}"; do
        if package_installed "$package" || package_available "$package"; then
            missing+=("$package")
        else
            releases+=("$package")
        fi
    done

    if (( ${#missing[@]} )); then
        install_system_packages "${missing[@]}"
        if [[ "$PACKAGE_MANAGER" == apt && " ${missing[*]} " == *" command-not-found "* ]]; then
            as_root apt-get update
        fi
    fi

    if (( ${#releases[@]} )); then
        mkdir -p "$HOME/.local/bin"
    fi
    for package in "${releases[@]}"; do
        if ! python3 "$SCRIPT_DIR/scripts/install-release.py" "$package" "$HOME/.local/bin/$package"; then
            if [[ "$package" == eza ]]; then
                warning "eza est indisponible. Les aperçus utilisent ls."
            else
                return 1
            fi
        fi
    done

    if [[ "$PACKAGE_MANAGER" == pacman && -z $(pkgfile --list zsh 2>/dev/null) ]]; then
        as_root pkgfile --update
    fi
}

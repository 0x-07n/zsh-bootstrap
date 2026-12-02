#!/usr/bin/env bash

package_installed() {
    case "$PACKAGE_MANAGER" in
        apt) [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]] ;;
        dnf) rpm -q "$1" >/dev/null 2>&1 ;;
        zypper) rpm -q --whatprovides "$1" >/dev/null 2>&1 ;;
        pacman) pacman -Q "$1" >/dev/null 2>&1 ;;
    esac
}

install_packages() {
    local package man=man-db vim=vim term=ncurses bin_helper
    local -a missing=()
    local optional_eza=no

    case "$PACKAGE_MANAGER" in
        apt) term=ncurses-bin; bin_helper=command-not-found ;;
        dnf) vim=vim-enhanced; term=ncurses; bin_helper=PackageKit-command-not-found ;;
        pacman) bin_helper=pkgfile ;;
        zypper) man=man; term=ncurses-utils; bin_helper=/usr/bin/command-not-found ;;
        *)
            printf 'Gestionnaire de paquets non supporté.\n' >&2
            return 1
            ;;
    esac

    for package in zsh git curl wget unzip fzf bat neovim less "$man" "$vim" "$term" "$bin_helper"; do
        if ! package_installed "$package"; then
            missing+=("$package")
        fi
    done

    if ! package_installed eza; then
        # eza n’est pas publié pour toutes les versions des distributions.
        if [[ "$PACKAGE_MANAGER" == pacman ]]; then
            missing+=(eza)
        else
            optional_eza=yes
        fi
    fi

    if (( ${#missing[@]} )); then
        case "$PACKAGE_MANAGER" in
            apt)
                as_root apt-get update
                as_root apt-get install -y --no-install-recommends "${missing[@]}"
                if [[ " ${missing[*]} " == *" command-not-found "* ]]; then
                    as_root apt-get update
                fi
                ;;
            dnf) as_root dnf install -y "${missing[@]}" ;;
            pacman) as_root pacman -Syu --needed --noconfirm "${missing[@]}" ;;
            zypper) as_root zypper --non-interactive install "${missing[@]}" ;;
        esac
    fi

    if [[ "$optional_eza" == yes ]]; then
        case "$PACKAGE_MANAGER" in
            apt)
                if apt-cache show eza >/dev/null 2>&1; then
                    as_root apt-get install -y --no-install-recommends eza
                fi
                ;;
            dnf)
                if dnf -q list --available eza >/dev/null 2>&1; then
                    as_root dnf install -y eza
                fi
                ;;
            zypper)
                if zypper --non-interactive search --match-exact eza >/dev/null 2>&1; then
                    as_root zypper --non-interactive install eza
                fi
                ;;
        esac
    fi

    if [[ "$PACKAGE_MANAGER" == pacman && -z $(pkgfile --list zsh 2>/dev/null) ]]; then
        as_root pkgfile --update
    fi
}

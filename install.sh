#!/usr/bin/env bash
set -Eeuo pipefail

REPO_URL="https://github.com/0x-07n/zsh-bootstrap.git"
INSTALL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/zsh-bootstrap"

info() { printf '%s\n' "[INFO] $*"; }
success() { printf '%s\n' "[OK] $*"; }
warning() { printf '%s\n' "[WARN] $*" >&2; }
error() { printf '%s\n' "[ERROR] $*" >&2; }

# Cette fonction est aussi nécessaire avant le clonage (installation via curl).
as_root() {
    if (( EUID == 0 )); then
        "$@"
    else
        sudo "$@"
    fi
}

if [[ "${1:-}" != --local && "${1:-}" != --update ]]; then

    if ! command -v git >/dev/null 2>&1; then
        if command -v apt-get >/dev/null 2>&1; then
            as_root apt-get update
            as_root apt-get install -y --no-install-recommends git
        elif command -v dnf >/dev/null 2>&1; then
            as_root dnf install -y git
        elif command -v pacman >/dev/null 2>&1; then
            as_root pacman -Syu --needed --noconfirm git
        elif command -v zypper >/dev/null 2>&1; then
            as_root zypper --non-interactive install git
        else
            error "Impossible d'installer Git automatiquement."
            exit 1
        fi
    fi

    mkdir -p "$(dirname "$INSTALL_DIR")"

    if [[ -d "$INSTALL_DIR/.git" ]]; then

        info "Installation existante détectée."
        info "Mise à jour du repository..."

        git -C "$INSTALL_DIR" pull --ff-only

    else

        if [[ -e "$INSTALL_DIR" ]]; then
            error "$INSTALL_DIR existe mais n'est pas un repository Git."
            exit 1
        fi

        info "Téléchargement de zsh-bootstrap..."

        git clone \
            --depth=1 \
            "$REPO_URL" \
            "$INSTALL_DIR"

    fi

    success "Repository disponible dans : $INSTALL_DIR"

    echo

    exec bash "$INSTALL_DIR/install.sh" --local
fi


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="$HOME/.local/bin:$PATH"

source "$SCRIPT_DIR/scripts/detect-os.sh"
source "$SCRIPT_DIR/scripts/install-packages.sh"
source "$SCRIPT_DIR/scripts/manage-environment.sh"

detect_os
info "$DISTRO_NAME ($PACKAGE_MANAGER)"
init_state
install_packages
install_shell_components "${1:-}"
deploy_environment

if [[ "${1:-}" != --update ]]; then
    ZSH_PATH="$(command -v zsh)"
    CURRENT_SHELL="$(getent passwd "$(id -un)" | cut -d: -f7)"
    if [[ "$CURRENT_SHELL" != "$ZSH_PATH" ]]; then
        chsh -s "$ZSH_PATH" || warning "Modification du shell impossible. Utilisez chsh -s $ZSH_PATH."
    fi
fi

success "Environnement prêt. Rechargez le shell avec exec zsh."

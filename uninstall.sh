#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/scripts/manage-environment.sh"

if [[ -d "$BOOTSTRAP_STATE" ]]; then
    init_state
    remove_environment
    rm -f -- "$BOOTSTRAP_STATE/background"
fi

printf '%s\n' '[OK] Désinstallation de la configuration gérée terminée.'

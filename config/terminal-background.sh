#!/usr/bin/env bash
set -Eeuo pipefail

fail() {
    printf 'zsh-bootstrap : %s\n' "$*" >&2
    exit 1
}

if [[ ${1:-} == --help ]]; then
    printf '%s\n' 'Usage : zsh-bootstrap background [none|ascii|couleur|peau]'
    exit 0
fi

windows_terminal=false
heading='Illustration de démarrage Zsh (Linux)'
if [[ -n "${WSL_DISTRO_NAME:-}" && ${WT_PROFILE_ID:-} =~ ^\{[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}\}$ ]]; then
    windows_terminal=true
    heading="Fond Windows Terminal ($WSL_DISTRO_NAME)"
fi

choice=${1:-}
if [[ -z "$choice" ]]; then
    printf '%s\n' "$heading" \
        '  0. Aucun fond zsh-bootstrap' \
        '  1. Mains ASCII' \
        '  2. Mains ASCII en couleur' \
        '  3. Mains ASCII, tons peau'
    read -r -p 'Choix [0–3] : ' choice || exit 1
fi

case "$choice" in
    0|none) choice=none; image= ;;
    1|ascii) choice=ascii; image=mains-ascii.gif ;;
    2|couleur) choice=couleur; image=mains-ascii-couleur.gif ;;
    3|peau) choice=peau; image=mains-ascii-peau.gif ;;
    *) fail "Choix inconnu. Utilisez 0, 1, 2 ou 3." ;;
esac

if ! "$windows_terminal"; then
    state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/zsh-bootstrap"
    if [[ "$choice" == none ]]; then
        rm -f -- "$state_dir/background"
    else
        mkdir -p -- "$state_dir"
        temp_file=$(mktemp -- "$state_dir/.background.XXXXXX")
        trap 'rm -f -- "$temp_file"' EXIT
        printf '%s\n' "$choice" > "$temp_file"
        mv -Tf -- "$temp_file" "$state_dir/background"
    fi
    printf '%s\n' 'Choix enregistré. Ouvrez un nouveau Zsh pour voir le résultat.'
    exit 0
fi

windows_local_appdata=$(powershell.exe -NoProfile -NonInteractive -Command \
    '[Console]::Write([Environment]::GetFolderPath("LocalApplicationData"))') ||
    fail "Impossible de trouver le dossier LocalAppData."
[[ -n "$windows_local_appdata" ]] || fail "Dossier LocalAppData introuvable."
local_appdata=$(wslpath -u "$windows_local_appdata") || fail "Chemin LocalAppData inaccessible."

profile_id=${WT_PROFILE_ID,,}
profile_folder=${profile_id:1:36}
folder="$local_appdata/Microsoft/Windows Terminal/Fragments/zsh-bootstrap-$profile_folder"
fragment="$folder/background.json"
assets_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ascii"

if [[ -n "$image" ]]; then
    [[ -s "$assets_dir/$image" ]] || fail "GIF introuvable : $image"
    mkdir -p -- "$folder"
    temp_dir=$(mktemp -d -- "$folder/.background.XXXXXX")
    trap 'rm -f -- "$temp_dir/$image" "$temp_dir/background.json"; rmdir -- "$temp_dir"' EXIT
    if ! cmp -s -- "$assets_dir/$image" "$folder/$image"; then
        cp -- "$assets_dir/$image" "$temp_dir/$image"
        mv -Tf -- "$temp_dir/$image" "$folder/$image"
    fi
    printf '{\n  "profiles": [{\n    "updates": "%s",\n    "backgroundImage": "%s",\n    "backgroundImageOpacity": 0.8,\n    "backgroundImageStretchMode": "uniformToFill"\n  }]\n}\n' \
        "$profile_id" "$image" > "$temp_dir/background.json"
    if ! cmp -s -- "$temp_dir/background.json" "$fragment"; then
        mv -Tf -- "$temp_dir/background.json" "$fragment"
    fi
else
    rm -f -- "$fragment"
fi

for previous_image in mains-ascii.gif mains-ascii-couleur.gif mains-ascii-peau.gif; do
    if [[ "$previous_image" != "$image" ]]; then
        rm -f -- "$folder/$previous_image"
    fi
done
if [[ -z "$image" && -d "$folder" ]]; then
    rmdir -- "$folder" 2>/dev/null || true
fi

printf '%s\n' 'Choix enregistré. Redémarrez Windows Terminal pour recharger le profil.'

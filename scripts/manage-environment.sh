#!/usr/bin/env bash

BOOTSTRAP_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh-bootstrap"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DEFAULT_PLUGIN_HOME="$HOME/.oh-my-zsh/custom/plugins"
PLUGIN_HOME="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"

init_state() {
    mkdir -p "$BOOTSTRAP_STATE"
    exec {bootstrap_lock}>"$BOOTSTRAP_STATE/lock"
    flock "$bootstrap_lock"
}

path_exists() {
    [[ -e "$1" || -L "$1" ]]
}

same_file() {
    if [[ -L "$1" && -L "$2" ]]; then
        [[ $(readlink -- "$1") == "$(readlink -- "$2")" ]]
    elif [[ -f "$1" && -f "$2" && ! -L "$1" && ! -L "$2" ]]; then
        cmp -s -- "$1" "$2"
    else
        return 1
    fi
}

legacy_config() {
    [[ -f "$2" && ! -L "$2" ]] || return 1
    # Versions publiées avant le suivi des configurations installées.
    case "$1:$(git hash-object -- "$2")" in
        zshrc:6a632aebb9813d1ab23161a510cec0b60bd82dda|\
        zshrc:25c4749afdc4e16a6e0838e97e311c036981e1bb|\
        zshrc:4671cf6b2cea79a4a02d070656372746da1f339b|\
        zshrc:4e37ebdcad959b9959664a0dc4211198bd8467ef|\
        starship:3e6b1c6c1551321c023cbce043f006e16af26a5d) return 0 ;;
        *) return 1 ;;
    esac
}

deploy_file() {
    local name="$1" source="$2" destination="$3" kind="${4:-file}"
    local record="$BOOTSTRAP_STATE/$name"
    local temporary backup

    mkdir -p "$record" "$(dirname "$destination")"
    if [[ -f "$record/path" && $(<"$record/path") != "$destination" ]]; then
        printf 'Chemin géré déjà enregistré pour %s.\n' "$name" >&2
        return 1
    fi
    if path_exists "$destination" && [[ ! -f "$destination" && ! -L "$destination" ]]; then
        printf 'Impossible de déployer une configuration sur %s.\n' "$destination" >&2
        return 1
    fi

    printf '%s\n' "$destination" > "$record/path"
    temporary=$(mktemp -d -- "$(dirname "$destination")/.zsh-bootstrap.XXXXXX")
    if [[ "$kind" == link ]]; then
        ln -s -- "$source" "$temporary/file"
    else
        cp -- "$source" "$temporary/file"
    fi

    if same_file "$destination" "$record/installed" && same_file "$destination" "$temporary/file"; then
        rm -- "$temporary/file"
        rmdir -- "$temporary"
        return
    fi

    if path_exists "$destination" && ! same_file "$destination" "$record/installed"; then
        if ! path_exists "$record/installed" && legacy_config "$name" "$destination"; then
            :
        elif ! path_exists "$record/installed" && same_file "$destination" "$temporary/file"; then
            # Configuration identique déjà présente, sauf l’ancien lien CLI.
            if [[ "$name" != cli || "$source" != "${XDG_DATA_HOME:-$HOME/.local/share}/zsh-bootstrap/bin/zsh-bootstrap" ]]; then
                rm -- "$temporary/file" "$record/path"
                rmdir -- "$temporary"
                return
            fi
        else
            backup=$(mktemp -d -- "$record/backup.XXXXXX")
            cp -Pp -- "$destination" "$backup/file"
            if ! path_exists "$record/installed" && ! path_exists "$record/original"; then
                cp -Pp -- "$destination" "$record/original"
            fi
            printf '[INFO] Sauvegarde de %s dans %s\n' "$destination" "$backup/file"
        fi
    fi

    if ! same_file "$destination" "$temporary/file"; then
        cp -Pp -- "$temporary/file" "$temporary/deploy"
        mv -Tf -- "$temporary/deploy" "$destination"
    fi
    mv -Tf -- "$temporary/file" "$record/installed"
    rmdir -- "$temporary"
}

deploy_environment() {
    deploy_file navigation-helper "$SCRIPT_DIR/config/navigation.py" \
        "$CONFIG_HOME/zsh-bootstrap/navigation.py"
    deploy_file navigation "$SCRIPT_DIR/config/navigation.zsh" \
        "$CONFIG_HOME/zsh-bootstrap/navigation.zsh"
    deploy_file zshrc "$SCRIPT_DIR/config/zshrc" "$HOME/.zshrc"
    deploy_file starship "$SCRIPT_DIR/config/starship.toml" "$CONFIG_HOME/starship.toml"
    deploy_file vim "$SCRIPT_DIR/config/bash-script.vim" "$HOME/.vim/after/plugin/zsh-bootstrap-bash.vim" link
    deploy_file nvim "$SCRIPT_DIR/config/bash-script.vim" "$CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-bash.vim" link
    deploy_file nvim-autopairs "$SCRIPT_DIR/config/nvim/after/plugin/zsh-bootstrap-autopairs.lua" \
        "$CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-autopairs.lua"
    deploy_file nvim-feedback "$SCRIPT_DIR/config/nvim/after/plugin/zsh-bootstrap-feedback.lua" \
        "$CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-feedback.lua"
    deploy_file nvim-shell-completion "$SCRIPT_DIR/config/nvim/after/plugin/zsh-bootstrap-shell-completion.lua" \
        "$CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-shell-completion.lua"
    deploy_file nvim-java-completion "$SCRIPT_DIR/config/nvim/after/plugin/zsh-bootstrap-java-completion.lua" \
        "$CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-java-completion.lua"
    deploy_file nvim-shell-snippets "$SCRIPT_DIR/config/nvim/after/plugin/zsh-bootstrap-shell-snippets.lua" \
        "$CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-shell-snippets.lua"
    deploy_file nvim-markdown-indent "$SCRIPT_DIR/config/nvim/after/indent/markdown.vim" \
        "$CONFIG_HOME/nvim/after/indent/markdown.vim"
    deploy_file nvim-cheatsheet "$SCRIPT_DIR/config/nvim/lua/zsh_bootstrap/cheatsheet.lua" \
        "$CONFIG_HOME/nvim/lua/zsh_bootstrap/cheatsheet.lua"
    deploy_file nvim-cheatsheet-entries "$SCRIPT_DIR/config/nvim/lua/zsh_bootstrap/cheatsheet_entries.lua" \
        "$CONFIG_HOME/nvim/lua/zsh_bootstrap/cheatsheet_entries.lua"
    deploy_file nvim-cheatsheet-plugin "$SCRIPT_DIR/config/nvim/after/plugin/zsh-bootstrap-cheatsheet.lua" \
        "$CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-cheatsheet.lua"
    deploy_file cli "$SCRIPT_DIR/bin/zsh-bootstrap" "$HOME/.local/bin/zsh-bootstrap" link
}

plugin_refs() {
    git -C "$1" config --get remote.origin.url
    git -C "$1" symbolic-ref -q HEAD || git -C "$1" rev-parse HEAD
    git -C "$1" for-each-ref --format='%(refname) %(objectname)' refs/heads refs/tags refs/stash
}

install_plugin() {
    local name="$1" url="$2"
    local directory="$PLUGIN_HOME/$name" record="$BOOTSTRAP_STATE/plugins/$name"
    local old_refs

    if ! path_exists "$directory" ||
        [[ -d "$directory" && ! -L "$directory" && -z $(ls -A -- "$directory") ]]; then
        git clone --depth=1 "$url" "$directory"
        plugin_refs "$directory" > "$record"
        printf '%s\n' "$directory" > "$record.path"
    elif [[ ! -L "$directory" && -d "$directory/.git" &&
        $(git -C "$directory" config --get remote.origin.url 2>/dev/null) == "$url" ]]; then
        old_refs=$(plugin_refs "$directory")
        if git -C "$directory" pull --ff-only && [[ -f "$record" && $(<"$record") == "$old_refs" ]] &&
            { [[ -f "$record.path" && $(<"$record.path") == "$directory" ]] ||
              [[ ! -f "$record.path" && "$PLUGIN_HOME" == "$DEFAULT_PLUGIN_HOME" ]]; }; then
            plugin_refs "$directory" > "$record"
        fi
    fi
}

install_shell_components() {
    if ! path_exists "$HOME/.oh-my-zsh"; then
        git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
    elif [[ -d "$HOME/.oh-my-zsh/.git" && "${1:-}" == --update ]]; then
        git -C "$HOME/.oh-my-zsh" pull --ff-only || printf 'Mise à jour de Oh My Zsh ignorée.\n' >&2
    fi

    mkdir -p "$PLUGIN_HOME" "$BOOTSTRAP_STATE/plugins" "$HOME/.local/bin"
    install_plugin zsh-autosuggestions https://github.com/zsh-users/zsh-autosuggestions.git
    install_plugin zsh-syntax-highlighting https://github.com/zsh-users/zsh-syntax-highlighting.git
    install_plugin zsh-completions https://github.com/zsh-users/zsh-completions.git
    install_plugin you-should-use https://github.com/MichaelAquilina/zsh-you-should-use.git
    if [[ ! -f "$PLUGIN_HOME/you-should-use/you-should-use.plugin.zsh" ]]; then
        printf '[ERROR] you-should-use incomplet dans %s. Déplacez ce dossier, puis relancez la mise à jour.\n' \
            "$PLUGIN_HOME/you-should-use" >&2
        return 1
    fi

    if ! command -v starship >/dev/null 2>&1; then
        python3 "$SCRIPT_DIR/scripts/install-release.py" starship "$HOME/.local/bin/starship"
    fi
}

remove_environment() {
    local record destination refs changes
    for record in "$BOOTSTRAP_STATE"/*; do
        [[ -f "$record/path" ]] || continue
        destination=$(<"$record/path")
        if same_file "$destination" "$record/installed"; then
            if path_exists "$record/original"; then
                mv -Tf -- "$record/original" "$destination"
            else
                rm -- "$destination"
            fi
        elif path_exists "$destination"; then
            printf '[INFO] Configuration personnelle conservée : %s\n' "$destination"
        fi
        if path_exists "$record/original"; then
            rm -- "$record/original"
        fi
        rm -f -- "$record/path" "$record/installed"
    done

    for record in "$BOOTSTRAP_STATE"/plugins/*; do
        [[ -f "$record" && "$record" != *.path ]] || continue
        destination="$DEFAULT_PLUGIN_HOME/${record##*/}"
        if [[ -f "$record.path" ]]; then
            destination=$(<"$record.path")
        fi
        if [[ ! -L "$destination" && -d "$destination/.git" ]] &&
            refs=$(plugin_refs "$destination") &&
            changes=$(git -C "$destination" status --porcelain --untracked-files=all --ignored) &&
            [[ "$refs" == "$(<"$record")" && -z "$changes" ]]; then
            rm -rf -- "$destination"
        fi
        rm -f -- "$record" "$record.path"
    done
}

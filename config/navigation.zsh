# Loaded after Oh My Zsh and compinit.
[[ -o interactive && -z ${_zsh_bootstrap_navigation_loaded:-} ]] || return 0
typeset -g _zsh_bootstrap_navigation_loaded=1

if (( $+commands[zoxide] )); then
    eval "$(command zoxide init zsh)"
fi
(( $+commands[fzf] )) || return 0

export _ZSH_BOOTSTRAP_NAV_HELPER="${${(%):-%x}:A:h}/navigation.py"
typeset -g _zsh_bootstrap_nav_command='python3 "$_ZSH_BOOTSTRAP_NAV_HELPER"'
typeset -g _zsh_bootstrap_preview="$_zsh_bootstrap_nav_command preview -- {}"
typeset -g _zsh_bootstrap_history_preview='printf %s {}'
typeset -g _zsh_bootstrap_preview_window='right,55%,border-left,<40(down,50%,border-top)'
typeset -g _zsh_bootstrap_preview_opts="--preview-window ${(qq)_zsh_bootstrap_preview_window}"
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS---height=60% --layout=reverse --border=rounded --info=inline --color=hl:cyan,hl+:cyan,pointer:magenta,marker:green --bind=ctrl-u:preview-page-up,ctrl-d:preview-page-down}"
export FZF_DEFAULT_COMMAND="${FZF_DEFAULT_COMMAND-$_zsh_bootstrap_nav_command paths file}"
export FZF_CTRL_T_COMMAND="${FZF_CTRL_T_COMMAND-$_zsh_bootstrap_nav_command paths path}"
export FZF_ALT_C_COMMAND="${FZF_ALT_C_COMMAND-$_zsh_bootstrap_nav_command paths dir}"
export FZF_CTRL_T_OPTS="${FZF_CTRL_T_OPTS-$_zsh_bootstrap_preview_opts --preview ${(qq)_zsh_bootstrap_preview}}"
export FZF_ALT_C_OPTS="${FZF_ALT_C_OPTS-$_zsh_bootstrap_preview_opts --preview ${(qq)_zsh_bootstrap_preview}}"
export FZF_CTRL_R_OPTS="${FZF_CTRL_R_OPTS-$_zsh_bootstrap_preview_opts --preview ${(qq)_zsh_bootstrap_history_preview}}"
export FZF_COMPLETION_OPTS="${FZF_COMPLETION_OPTS---cycle}"

_zsh_bootstrap_legacy_history() {
    emulate -L zsh
    local selected
    zmodload -F zsh/parameter p:history || return
    (( ${#history} )) || return 1
    selected=$(
        local event
        for event in ${(Onk)history}; do
            printf '%s\t%s\0' "$event" "${history[$event]}"
        done |
            FZF_DEFAULT_OPTS="$FZF_DEFAULT_OPTS $FZF_CTRL_R_OPTS" \
                command fzf --read0 --print0 --no-multi --nth=2.. --query "$LBUFFER"
    ) || return
    zle vi-fetch-history -n "${selected%%$'\t'*}"
    zle reset-prompt
}

_zsh_bootstrap_fzf_init() {
    emulate -L zsh
    local integration script root
    # A previous plugin can supply either half independently.
    if (( ! $+functions[fzf-history-widget] && ! $+functions[fzf-completion] )); then
        if integration=$(command fzf --zsh 2>/dev/null) && [[ -n $integration ]]; then
            source <(printf '%s\n' "$integration")
            return
        fi
    fi

    local -a roots=("${FZF_BASE:-$HOME/.fzf}" "${FZF_BASE:-$HOME/.fzf}/shell"
        /usr/share/fzf /usr/share/fzf/shell /usr/share/doc/fzf/examples
        /usr/share/fzf/examples /usr/share/doc/packages/fzf /usr/share/doc/packages/fzf/examples)
    if [[ ${DISABLE_FZF_AUTO_COMPLETION:-} != true ]] && (( ! $+functions[fzf-completion] )); then
        for root in "${roots[@]}"; do
            [[ -r "$root/completion.zsh" ]] || continue
            source "$root/completion.zsh"
            break
        done
    fi
    if [[ ${DISABLE_FZF_KEY_BINDINGS:-} != true ]] && (( ! $+functions[fzf-history-widget] )); then
        for root in "${roots[@]}" /etc/zsh_completion.d; do
            script="$root/key-bindings.zsh"
            [[ $root != /etc/zsh_completion.d ]] || script="$root/fzf-key-bindings"
            [[ -r "$script" ]] || continue
            source "$script"
            # Old upstream widgets split multiline commands into separate rows.
            if (( $+functions[fzf-history-widget] )); then
                zle -N fzf-history-widget _zsh_bootstrap_legacy_history
            fi
            break
        done
    fi
}
_zsh_bootstrap_fzf_init
unfunction _zsh_bootstrap_fzf_init

_zsh_bootstrap_compgen() {
    local kind=$1 root=$2
    python3 "$_ZSH_BOOTSTRAP_NAV_HELPER" paths "$kind" --root="$root"
}
_fzf_compgen_path() { _zsh_bootstrap_compgen path "$1"; }
_fzf_compgen_dir() { _zsh_bootstrap_compgen dir "$1"; }
_fzf_comprun() {
    local cmd=$1
    shift
    case $cmd in
        ssh|telnet|kill|unset|export|unalias) ;;
        *) set -- --preview-window "$_zsh_bootstrap_preview_window" --preview "$_zsh_bootstrap_preview" "$@" ;;
    esac
    if [[ -n ${TMUX_PANE:-} && ( ${FZF_TMUX:-0} != 0 || -n ${FZF_TMUX_OPTS:-} ) ]] &&
            (( $+commands[fzf-tmux] )); then
        local opts=${FZF_TMUX_OPTS:--d${FZF_TMUX_HEIGHT:-40%}}
        command fzf-tmux ${(Q)${(z)opts}} -- "$@"
    else
        command fzf "$@"
    fi
}

_zsh_bootstrap_pick() {
    emulate -L zsh
    setopt pipefail
    local kind=$1 selection=$2
    shift 2
    if (( $# )) && [[ $# != 1 || $1 != --all ]]; then
        print -u2 'Option acceptée : --all'
        return 2
    fi
    python3 "$_ZSH_BOOTSTRAP_NAV_HELPER" paths "$kind" --null "$@" |
        command fzf --read0 --print0 "$selection" --preview-window "$_zsh_bootstrap_preview_window" --preview "$_zsh_bootstrap_preview"
}

# WSL's Windows PATH can expose locale directories such as system32/fr
# through Zsh's command hash. Only actual executables take precedence.
_zsh_bootstrap_name_available() {
    local existing=${commands[$1]:-}
    (( ! $+aliases[$1] && ! $+functions[$1] )) &&
        [[ ! -f "$existing" || ! -x "$existing" ]]
}
if _zsh_bootstrap_name_available ff; then
    function ff {
        _zsh_bootstrap_pick file --multi "$@" | command tr '\0' '\n'
        return ${pipestatus[1]}
    }
fi
if _zsh_bootstrap_name_available fe; then
    function fe {
        local file
        local -a files
        while IFS= read -rd '' file; do files+=("$file"); done < <(_zsh_bootstrap_pick file --multi "$@")
        (( ${#files} )) && command nvim -- "${files[@]}"
    }
fi
if _zsh_bootstrap_name_available fcd; then
    function fcd {
        local directory
        IFS= read -rd '' directory < <(_zsh_bootstrap_pick dir --no-multi "$@") &&
            builtin cd -- "$directory"
    }
fi
if _zsh_bootstrap_name_available fr; then
    function fr {
        python3 "$_ZSH_BOOTSTRAP_NAV_HELPER" search "$@"
    }
fi
if _zsh_bootstrap_name_available fh; then
    function fh {
        local selected
        zmodload -F zsh/parameter p:history || return
        (( ${#history} )) || return 1
        selected=$(printf '%s\0' "${(@v)history}" |
            command fzf --read0 --print0 --no-sort --no-multi --preview-window "$_zsh_bootstrap_preview_window" --preview "$_zsh_bootstrap_history_preview") || return
        print -r -- "${selected%$'\0'}"
    }
fi
unfunction _zsh_bootstrap_name_available

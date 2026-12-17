#!/usr/bin/env bash
set -Eeuo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT
nvim=${NVIM:-$(command -v nvim)}
vim=${VIM_BIN:-$(command -v vim.basic || command -v vim)}
export HOME="$sandbox/home" XDG_CONFIG_HOME="$sandbox/config space"
export XDG_DATA_HOME="$sandbox/data" XDG_STATE_HOME="$sandbox/state" XDG_CACHE_HOME="$sandbox/cache"
export ZSH_CUSTOM="$sandbox/custom" NVIM_APPNAME=nvim
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_COUNT=0
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.org
export GIT_ALLOW_PROTOCOL=file
export PATH="$sandbox/bin:$PATH"

mkdir -p "$sandbox/bin" "$HOME/.local/bin" "$HOME/.oh-my-zsh" "$XDG_CONFIG_HOME/nvim/after/plugin" "$ZSH_CUSTOM/plugins"
# Simulate an already provisioned machine. Git is redirected to a local repository below.
for command in dpkg-query rpm pacman starship fzf fdfind batcat eza rg zoxide; do
    printf '#!/bin/sh\nprintf "installed"\n' > "$sandbox/bin/$command"
done
printf '#!/bin/sh\nprintf "test:x:0:0::/:%%s\\n" "$(command -v zsh)"\n' > "$sandbox/bin/getent"
for command in sudo chsh apt-get dnf zypper curl wget; do
    printf '#!/bin/sh\necho "Unexpected external command: $0" >&2\nexit 99\n' > "$sandbox/bin/$command"
done
chmod +x "$sandbox/bin/"*
for plugin in zsh-autosuggestions zsh-syntax-highlighting zsh-completions you-should-use; do
    mkdir -p "$ZSH_CUSTOM/plugins/$plugin"
    touch "$ZSH_CUSTOM/plugins/$plugin/.fixture"
done
touch "$ZSH_CUSTOM/plugins/you-should-use/you-should-use.plugin.zsh"

original="$XDG_CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-cheatsheet.lua"
printf 'vim.g.previous_after_plugin = true\n' > "$sandbox/previous.lua"
ln -s "$sandbox/previous.lua" "$original"
printf 'original zshrc\n' > "$HOME/.zshrc"
printf 'original starship\n' > "$XDG_CONFIG_HOME/starship.toml"
cat > "$XDG_CONFIG_HOME/nvim/init.lua" <<'LUA'
vim.api.nvim_set_keymap("n", "<F2>", ":let g:personal_f2 = 1<CR>", { noremap = true })
vim.api.nvim_set_keymap("n", "<F3>x", ":let g:personal_f3 = 1<CR>", { noremap = true })
vim.api.nvim_set_var("personal_init", true)
LUA
cp "$XDG_CONFIG_HOME/nvim/init.lua" "$sandbox/init.lua"

mkdir "$sandbox/upstream"
cp -R "$repo"/{install.sh,update.sh,uninstall.sh,bin,config,scripts} "$sandbox/upstream/"
git -C "$sandbox/upstream" init -q
git -C "$sandbox/upstream" add .
git -C "$sandbox/upstream" commit -qm initial
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.file://$sandbox/upstream.insteadOf"
export GIT_CONFIG_VALUE_0="https://github.com/0x-07n/zsh-bootstrap.git"
checkout="$XDG_DATA_HOME/zsh-bootstrap"

bash "$repo/install.sh"
target="$XDG_CONFIG_HOME/nvim/lua/zsh_bootstrap/cheatsheet_entries.lua"
cmp "$target" "$checkout/config/nvim/lua/zsh_bootstrap/cheatsheet_entries.lua"
navigation="$XDG_CONFIG_HOME/zsh-bootstrap"
cmp "$navigation/navigation.zsh" "$checkout/config/navigation.zsh"
cmp "$navigation/navigation.py" "$checkout/config/navigation.py"
cmp "$sandbox/init.lua" "$XDG_CONFIG_HOME/nvim/init.lua"
bash "$repo/install.sh"
[[ $(find "$XDG_STATE_HOME/zsh-bootstrap/nvim-cheatsheet-plugin" -name 'backup.*' | wc -l) == 1 ]]

export TEST_SANDBOX="$sandbox" TEST_LUA="$repo/tests/cheatsheet.lua"
timeout 20s "$nvim" --headless -i NONE -c 'autocmd VimEnter * ++once lua dofile(os.getenv("TEST_LUA"))'
cat >> "$XDG_CONFIG_HOME/nvim/init.lua" <<'LUA'
vim.g.zsh_bootstrap_cheatsheet = {
    startup = true, mode = "float", float_width = 31, float_height = 12,
    float_blend = 37, float_background = "Visual",
    keys = { toggle = "<F6>", switch = false, page = false },
    categories = { NORMAL = { "lua" } },
    custom = { NORMAL = {
        { id = "lua", title = "Lua", filetypes = { "zsh_bootstrap_test" }, entries = { { "<F8>", "Appliquer" } } },
    } },
}
LUA
mv -- "$sandbox/nvim-new.sh" "$sandbox/nvim-first.sh"
TEST_VARIANT=custom timeout 20s "$nvim" --headless -i NONE -c 'autocmd VimEnter * ++once lua dofile(os.getenv("TEST_LUA"))'
cp "$sandbox/init.lua" "$XDG_CONFIG_HOME/nvim/init.lua"

"$vim" -Nu DEFAULTS -i NONE -n -es --cmd 'set loadplugins' -c 'filetype plugin on' -c "edit $sandbox/vim-new.sh" \
    -c 'if getline(1) !=# "#!/bin/bash" || line(".") != 3 || exists(":CheatsheetToggle") | cquit | endif' \
    -c write -c 'qa!'
[[ -x "$sandbox/vim-new.sh" ]]
printf 'echo original\n' > "$sandbox/vim-existing.sh"
"$vim" -Nu DEFAULTS -i NONE -n -es --cmd 'set loadplugins' -c "edit $sandbox/vim-existing.sh" -c write -c 'qa!'
[[ ! -x "$sandbox/vim-existing.sh" && $(<"$sandbox/vim-existing.sh") == 'echo original' ]]

printf '\n-- local update fixture\n' >> "$sandbox/upstream/config/nvim/lua/zsh_bootstrap/cheatsheet_entries.lua"
printf '\n# local navigation update fixture\n' >> "$sandbox/upstream/config/navigation.zsh"
git -C "$sandbox/upstream" commit -qam update
bash "$checkout/update.sh"
cmp "$target" "$sandbox/upstream/config/nvim/lua/zsh_bootstrap/cheatsheet_entries.lua"
cmp "$navigation/navigation.zsh" "$sandbox/upstream/config/navigation.zsh"
bash "$checkout/update.sh"
[[ -z $(find "$XDG_STATE_HOME/zsh-bootstrap/nvim-cheatsheet-entries" -name 'backup.*' -print) ]]

mkdir -p "$XDG_DATA_HOME/zoxide"
printf 'personal history\n' > "$XDG_DATA_HOME/zoxide/db.zo"
# Uninstall restores the original symlink and preserves files modified after deployment.
printf '\n-- user changed this file\n' >> "$target"
bash "$checkout/uninstall.sh"
bash "$checkout/uninstall.sh"
[[ -L "$original" && $(readlink "$original") == "$sandbox/previous.lua" ]]
[[ $(<"$HOME/.zshrc") == 'original zshrc' && $(<"$XDG_CONFIG_HOME/starship.toml") == 'original starship' ]]
[[ ! -e "$navigation/navigation.zsh" && ! -e "$navigation/navigation.py" ]]
[[ $(<"$XDG_DATA_HOME/zoxide/db.zo") == 'personal history' ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/lua/zsh_bootstrap/cheatsheet.lua" ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-autopairs.lua" ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-feedback.lua" ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-shell-completion.lua" ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-java-completion.lua" ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-shell-snippets.lua" ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/after/indent/markdown.vim" ]]
[[ $(tail -n1 "$target") == '-- user changed this file' ]]
[[ ! -e "$XDG_CONFIG_HOME/nvim/after/plugin/zsh-bootstrap-bash.vim" && ! -e "$HOME/.local/bin/zsh-bootstrap" ]]
cmp "$sandbox/init.lua" "$XDG_CONFIG_HOME/nvim/init.lua"
printf 'OK — installation répétée, mise à jour, désinstallation, restauration et Vim classique\n'

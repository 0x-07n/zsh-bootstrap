if vim.fn.has("nvim-0.7") == 1 and not vim.g.loaded_zsh_bootstrap_cheatsheet then
    vim.g.loaded_zsh_bootstrap_cheatsheet = true
    require("zsh_bootstrap.cheatsheet").setup()
end

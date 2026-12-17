if vim.fn.has("nvim-0.7") == 0 then
    return
end

local api, fn = vim.api, vim.fn
local identifier = "[A-Za-z_$][A-Za-z0-9_$]*"
local keywords = [[
    abstract assert boolean break byte case catch char class const continue default
    do double else enum extends final finally float for goto if implements import
    instanceof int interface long native new package private protected public return
    short static strictfp super switch synchronized this throw throws transient try
    void volatile while true false null record sealed permits var yield
]]

local function literal_at(row, col)
    for _, id in ipairs(fn.synstack(row, col)) do
        local syntax = fn.synIDattr(id, "name"):lower()
        if syntax:find("comment") or syntax:find("string") or syntax:find("character")
            or syntax:find("textblock") or syntax:find("javadoc") then
            return true
        end
    end
    return false
end

local function candidates(buf, prefix, excluded)
    local matches, seen = {}, {}
    local function add(name)
        if #name > #prefix and name:sub(1, #prefix) == prefix and not seen[name] and not excluded[name] then
            seen[name] = true
            matches[#matches + 1] = name
        end
    end

    for _, line in ipairs(api.nvim_buf_get_lines(buf, 0, -1, false)) do
        for name in line:gmatch(identifier) do
            add(name)
        end
    end
    for name in keywords:gmatch(identifier) do
        add(name)
    end
    table.sort(matches)
    return matches
end

local function begin_completion()
    if vim.bo.filetype ~= "java" or vim.g.zsh_bootstrap_java_completion == false
        or vim.o.paste or fn.pumvisible() == 1 or not vim.v.char:match("^[A-Za-z0-9_$]$") then
        return
    end

    local win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
    local cursor = api.nvim_win_get_cursor(win)
    local before = api.nvim_get_current_line():sub(1, cursor[2]) .. vim.v.char
    local start, _, prefix = before:find("%f[A-Za-z0-9_$](" .. identifier .. ")$")
    if not start or #prefix < 2 or before:sub(1, start - 1):match("%.%s*$")
        or literal_at(cursor[1], math.max(1, cursor[2])) then
        return
    end

    local excluded = {}
    if vim.g.zsh_bootstrap_java_snippets ~= false and before:sub(1, start - 1):match("^%s*$") then
        excluded = vim.g.zsh_bootstrap_java_block_triggers or {}
        if excluded[prefix] then
            return
        end
    end

    -- Several InsertCharPre events can run before scheduled callbacks execute.
    vim.schedule(function()
        if api.nvim_get_current_win() ~= win or api.nvim_get_current_buf() ~= buf
            or api.nvim_get_mode().mode:sub(1, 1) ~= "i" or fn.pumvisible() == 1 then
            return
        end
        local current = api.nvim_win_get_cursor(win)
        if current[1] ~= cursor[1] or current[2] ~= #before
            or api.nvim_get_current_line():sub(1, current[2]) ~= before then
            return
        end
        local matches = candidates(buf, prefix, excluded)
        if #matches == 0 then
            return
        end

        local previous = vim.o.completeopt
        vim.o.completeopt = "menuone,noinsert,noselect"
        local ok, err = pcall(fn.complete, start, matches)
        vim.o.completeopt = previous
        if not ok then
            error(err)
        end
    end)
end

local group = api.nvim_create_augroup("ZshBootstrapJavaCompletion", { clear = true })
api.nvim_create_autocmd("InsertCharPre", { group = group, callback = begin_completion })

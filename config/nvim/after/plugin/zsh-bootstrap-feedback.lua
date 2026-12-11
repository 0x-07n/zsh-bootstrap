if vim.fn.has("nvim-0.7") == 0 then
    return
end

local api, fn = vim.api, vim.fn
local group = api.nvim_create_augroup("ZshBootstrapFeedback", { clear = true })
local error_group = "ZshBootstrapErrorLine"
local block_group = "ZshBootstrapBlockMatch"
local shell_blocks = api.nvim_create_namespace("zsh-bootstrap/shell-blocks")
local block_colors = {
    { fg = "#6be3d3", ctermfg = 86 },
    { fg = "#5fafdf", ctermfg = 74 },
}

local shell_palette = {
    { name = "Command", fg = "#5fd7ff", ctermfg = 81,
        groups = { "shStatement", "bashStatement", "shFunctionKey", "shFunction" } },
    { name = "String", fg = "#e7d48b", ctermfg = 222,
        groups = { "shSingleQuote", "shDoubleQuote", "shQuote", "shEscape" } },
    { name = "Variable", fg = "#d7afff", ctermfg = 183,
        groups = { "shVariable", "shDeref", "shDerefSimple", "shDerefVar", "shPosnParm", "shSpecialVar" } },
    { name = "Option", fg = "#ffaf5f", ctermfg = 215,
        groups = { "shOption", "shTestOpr", "shTestOpr2", "shCaseBar" } },
    { name = "Operator", fg = "#ff8787", ctermfg = 210,
        groups = { "shOperator", "shRedir", "shVarAssign" } },
    { name = "Delimiter", fg = "#87dfff", ctermfg = 117,
        groups = { "shRange", "shCmdSubRegion", "shDerefDelim" } },
    { name = "Number", fg = "#afd7ff", ctermfg = 153, groups = { "shNumber" } },
    { name = "Comment", fg = "#a0a0a0", ctermfg = 247, groups = { "shComment" } },
}

local function apply_shell_palette()
    if vim.g.zsh_bootstrap_shell_palette == false then
        return
    end
    for _, style in ipairs(shell_palette) do
        local group_name = "ZshBootstrapShell" .. style.name
        api.nvim_set_hl(0, group_name, { default = true, fg = style.fg, ctermfg = style.ctermfg })
        for _, name in ipairs(style.groups) do
            api.nvim_set_hl(0, name, { link = group_name })
        end
    end
end

local function highlights()
    apply_shell_palette()
    api.nvim_set_hl(0, error_group, { default = true, bg = "#5b2028", ctermbg = 52 })
    api.nvim_set_hl(0, block_group, { default = true, fg = "#5fd7c6", ctermfg = 79, bold = true })
    for index, color in ipairs(block_colors) do
        api.nvim_set_hl(0, "ZshBootstrapShellBlock" .. index, {
            default = true, fg = color.fg, ctermfg = color.ctermfg, bold = true,
        })
    end
    if vim.g.zsh_bootstrap_block_match ~= false then
        api.nvim_set_hl(0, "MatchParen", { link = block_group })
    end
end
highlights()
api.nvim_create_autocmd("ColorScheme", { group = group, callback = highlights })

local function clear_match()
    if vim.w.zsh_bootstrap_block_match then
        pcall(fn.matchdelete, vim.w.zsh_bootstrap_block_match)
        vim.w.zsh_bootstrap_block_match = nil
    end
end

local function in_shell_literal(row, col)
    for _, id in ipairs(fn.synstack(row or fn.line("."), col or fn.col("."))) do
        local name = fn.synIDattr(id, "name"):lower()
        if name:find("comment") or name:find("quote") or name:find("string") or name:find("heredoc") then
            return true
        end
    end
    return false
end

local statement = [[\%(^\s*\|;\s*\)\zs]]
local opener, closer = statement .. [[if\>]], statement .. [[fi\>]]
local keyword = statement .. [[\%(if\|then\|elif\|else\|fi\)\>]]

local function color_shell_blocks()
    local buf = api.nvim_get_current_buf()
    local tick = api.nvim_buf_get_changedtick(buf)
    if vim.bo.filetype ~= "sh" or vim.g.zsh_bootstrap_block_match == false then
        if vim.b.zsh_bootstrap_shell_block_tick then
            api.nvim_buf_clear_namespace(buf, shell_blocks, 0, -1)
            vim.b.zsh_bootstrap_shell_block_tick = nil
        end
        return
    end
    local syntax = vim.b.current_syntax or ""
    if vim.b.zsh_bootstrap_shell_block_tick == tick and vim.b.zsh_bootstrap_shell_block_syntax == syntax then
        return
    end

    api.nvim_buf_clear_namespace(buf, shell_blocks, 0, -1)
    local stack = {}
    local root_color = 0
    local find_keyword = vim.regex(keyword)
    for row, line in ipairs(api.nvim_buf_get_lines(buf, 0, -1, false)) do
        if find_keyword:match_str(line) then
            local match = fn.matchstrpos(line, keyword)
            while match[2] >= 0 do
                local word, col, finish = match[1], match[2], match[3]
                if not in_shell_literal(row, col + 1) then
                    if word == "if" then
                        local parent = stack[#stack]
                        if not parent then
                            root_color = root_color % #block_colors + 1
                        end
                        stack[#stack + 1] = parent and parent % #block_colors + 1 or root_color
                    end
                    local color = stack[#stack]
                    if color then
                        api.nvim_buf_set_extmark(buf, shell_blocks, row - 1, col, {
                            end_col = finish, hl_group = "ZshBootstrapShellBlock" .. color, priority = 110,
                        })
                    end
                    if word == "fi" then
                        stack[#stack] = nil
                    end
                end
                match = fn.matchstrpos(line, keyword, finish)
            end
        end
    end
    vim.b.zsh_bootstrap_shell_block_tick = tick
    vim.b.zsh_bootstrap_shell_block_syntax = syntax
end

api.nvim_create_autocmd({ "BufWinEnter", "TextChanged", "InsertLeave", "FileType" }, {
    group = group, callback = color_shell_blocks,
})

local function highlight_shell_block()
    clear_match()
    if vim.bo.filetype ~= "sh" or vim.g.zsh_bootstrap_block_match == false then
        return
    end
    local cursor = api.nvim_win_get_cursor(0)
    local line = api.nvim_get_current_line()
    local match = fn.matchstrpos(line, keyword)
    while match[2] >= 0 and match[3] <= cursor[2] do
        match = fn.matchstrpos(line, keyword, match[3])
    end
    if match[2] < 0 or match[2] > cursor[2] or in_shell_literal() then
        return
    end

    local word, col = match[1], match[2]
    local view = fn.winsaveview()
    fn.cursor(cursor[1], col + 1)
    local here = { cursor[1], col + 1 }
    local first = word == "if" and here or fn.searchpairpos(opener, "", closer, "bnW", in_shell_literal, 0, 25)
    local last = word == "fi" and here or fn.searchpairpos(opener, "", closer, "nW", in_shell_literal, 0, 25)
    fn.winrestview(view)
    if first[1] > 0 and last[1] > 0 then
        local positions = { { first[1], first[2], 2 }, { last[1], last[2], 2 } }
        if word ~= "if" and word ~= "fi" then
            positions[#positions + 1] = { cursor[1], col + 1, #word }
        end
        vim.w.zsh_bootstrap_block_match = fn.matchaddpos(block_group, positions, 120)
    end
end

api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufWinEnter", "TextChanged", "TextChangedI" }, {
    group = group, callback = highlight_shell_block,
})
api.nvim_create_autocmd("BufLeave", { group = group, callback = clear_match })

local handler_name = "zsh-bootstrap/error-line"
local line_namespaces = {}
vim.diagnostic.handlers[handler_name] = {
    hide = function(namespace, buf)
        local marks = line_namespaces[namespace]
        if marks and api.nvim_buf_is_valid(buf) then
            api.nvim_buf_clear_namespace(buf, marks, 0, -1)
        end
    end,
    show = function(namespace, buf, diagnostics)
        local seen = {}
        for _, diagnostic in ipairs(diagnostics) do
            local row = diagnostic.lnum
            if diagnostic.severity == vim.diagnostic.severity.ERROR and not seen[row]
                and row >= 0 and row < api.nvim_buf_line_count(buf) then
                local marks = line_namespaces[namespace] or api.nvim_create_namespace(handler_name .. "/" .. namespace)
                line_namespaces[namespace], seen[row] = marks, true
                api.nvim_buf_set_extmark(buf, marks, row, 0, { line_hl_group = error_group, priority = 5 })
            end
        end
    end,
}
vim.diagnostic.config({ [handler_name] = vim.g.zsh_bootstrap_error_lines ~= false })

local bash_diagnostics = api.nvim_create_namespace("zsh-bootstrap/bash-syntax")

local function check_bash(buf)
    if vim.g.zsh_bootstrap_bash_diagnostics == false or vim.bo[buf].filetype ~= "sh" or fn.executable("bash") == 0 then
        return
    end
    local first = api.nvim_buf_get_lines(buf, 0, 1, false)[1]
    if vim.b[buf].is_bash ~= 1 and not (first and first:match("^#!.*%f[%w]bash%f[%W]")) then
        vim.diagnostic.reset(bash_diagnostics, buf)
        return
    end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    local tick = api.nvim_buf_get_changedtick(buf)
    if vim.b[buf].zsh_bootstrap_bash_checked_tick == tick then
        return
    end
    local job = fn.jobstart({ "bash", "--noprofile", "--norc", "-n" }, {
        env = { LC_ALL = "C", BASH_ENV = "" },
        stderr_buffered = true,
        on_stderr = function(_, output)
            if not api.nvim_buf_is_loaded(buf) or api.nvim_buf_get_changedtick(buf) ~= tick then
                return
            end
            local diagnostics = {}
            for _, line in ipairs(output) do
                local number, message = line:match("^.-bash: line (%d+): (.+)$")
                if number and not message:match("^`") and not message:match("^warning:") then
                    diagnostics[#diagnostics + 1] = {
                        lnum = math.min(tonumber(number), #lines) - 1,
                        col = 0, severity = vim.diagnostic.severity.ERROR, message = message, source = "bash -n",
                    }
                end
            end
            vim.diagnostic.set(bash_diagnostics, buf, diagnostics)
        end,
    })
    if job > 0 then
        vim.b[buf].zsh_bootstrap_bash_checked_tick = tick
        fn.chansend(job, table.concat(lines, "\n") .. "\n")
        fn.chanclose(job, "stdin")
    end
end

api.nvim_create_autocmd({ "BufReadPost", "BufWritePost", "InsertLeave" }, {
    group = group, callback = function(event) check_bash(event.buf) end,
})

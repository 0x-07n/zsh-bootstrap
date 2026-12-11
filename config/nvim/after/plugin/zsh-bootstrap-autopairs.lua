if vim.fn.has("nvim-0.7") == 0 then
    return
end

local pairs_by_open = { ["("] = ")", ["["] = "]", ["{"] = "}", ["<"] = ">", ['"'] = '"', ["'"] = "'", ["`"] = "`" }
local function context()
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_get_current_line()
    return line:sub(1, col), line:sub(col + 1)
end

local function enabled(allow_popup)
    local setting = vim.b.zsh_bootstrap_autopairs
    return setting ~= false and setting ~= 0 and vim.bo.buftype == "" and vim.bo.modifiable
        and not vim.o.paste and (allow_popup or vim.fn.pumvisible() == 0) and vim.fn.mode():sub(1, 1) == "i"
end

local function map(key, callback)
    if vim.fn.mapcheck(key, "i") == "" then
        vim.keymap.set("i", key, function()
            -- Inspect the buffer after earlier queued keystrokes have been inserted.
            local keys = callback()
            if keys then
                vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "in", false)
            end
        end, { unique = true, desc = "zsh-bootstrap autopairs" })
    end
end

local python_string_prefix = { b = true, br = true, f = true, fr = true, r = true, rb = true, rf = true, u = true }

local function can_open_quote(quote, before)
    if quote ~= "'" or vim.fn.match(before, [[\k$]]) == -1 then
        return true
    end
    if vim.bo.filetype == "python" then
        local prefix = vim.fn.matchstr(before, [[\k\+$]]):lower()
        return python_string_prefix[prefix] == true
    end
    return false
end

local function quote_context(before)
    local active
    local escaped = false
    for index = 1, #before do
        local char = before:sub(index, index)
        if escaped then
            escaped = false
        elseif char == "\\" then
            escaped = true
        elseif active then
            if char == active then
                active = nil
            end
        elseif pairs_by_open[char] == char and can_open_quote(char, before:sub(1, index - 1)) then
            active = char
        end
    end
    return active, escaped
end

local function uses_default_indentation()
    for _, option in ipairs({ "shiftwidth", "tabstop", "softtabstop" }) do
        local info = vim.api.nvim_get_option_info2
            and vim.api.nvim_get_option_info2(option, { buf = 0 }) or vim.api.nvim_get_option_info(option)
        local set = info.was_set
        if vim.api.nvim_get_option_info2 then
            local global = vim.api.nvim_get_option_info2(option, { scope = "global" })
            set = info.last_set_sid ~= 0 or info.last_set_chan ~= 0
                or global.last_set_sid ~= 0 or global.last_set_chan ~= 0
        end
        if set then
            return false
        end
    end
    return true
end

local function smart_enter()
    if not enabled() then
        return "<CR>"
    end

    local before, after = context()
    local open = before:sub(-1)
    local close = pairs_by_open[open]
    if not close or open == close or open == "<" or close ~= after:sub(1, 1) then
        return "<CR>"
    end

    local row = vim.api.nvim_win_get_cursor(0)[1]
    local base = vim.fn.indent(row)
    local indent = vim.bo.expandtab and string.rep(" ", base) or before:match("^%s*")
    local default = uses_default_indentation()
    local target = base + (default and 4 or vim.fn.shiftwidth())
    local inner = indent
    local width = vim.fn.strdisplaywidth(inner)
    if not default and not vim.bo.expandtab then
        while vim.fn.strdisplaywidth(inner .. "\t") <= target do
            inner = inner .. "\t"
            width = vim.fn.strdisplaywidth(inner)
        end
    end
    inner = inner .. string.rep(" ", math.max(0, target - width))

    -- Keep suffixes such as ");" intact and place the cursor before subsequent input.
    vim.api.nvim_buf_set_text(0, row - 1, #before, row - 1, #before, { "", inner, indent })
    vim.api.nvim_win_set_cursor(0, { row + 1, #inner })
end

local function setup()
    local setting = vim.g.zsh_bootstrap_autopairs
    if setting == false or setting == 0 then
        return
    end

    for open, close in pairs(pairs_by_open) do
        map(open == "<" and "<lt>" or open, function()
            local before, after = context()
            local braced_variable = open == "{" and vim.b.zsh_bootstrap_shell_menu and before:sub(-1) == "$"
            if not enabled(braced_variable) then
                return open
            end
            if open == close then
                local active, escaped = quote_context(before)
                if escaped then
                    return open
                end
                if active == open and after:sub(1, 1) == close then
                    return "<Right>"
                end
                if active or after:sub(1, 1) == close or not can_open_quote(open, before) then
                    return open
                end
                -- A third backtick at the start of a Markdown line opens a fence.
                if open == "`" and vim.bo.filetype == "markdown" and before:match("^%s*``$") then
                    return open
                end
            end
            if vim.fn.match(after, [[^\k]]) ~= -1 then
                return open
            end
            return open .. close .. "<Left>"
        end)
        if open ~= close then
            map(close, function()
                if enabled() then
                    local _, after = context()
                    if after:sub(1, 1) == close then
                        return "<Right>"
                    end
                end
                return close
            end)
        end
    end

    map("<CR>", smart_enter)

    map("<BS>", function()
        if enabled() then
            local before, after = context()
            if pairs_by_open[before:sub(-1)] == after:sub(1, 1) then
                return "<BS><Del>"
            end
        end
        return "<BS>"
    end)
end

if vim.v.vim_did_enter == 1 then
    setup()
else
    vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = setup })
end

if vim.fn.has("nvim-0.7") == 0 then
    return
end

local api, fn = vim.api, vim.fn
local declaration = { ["local"] = true, declare = true, typeset = true, export = true, readonly = true }
local name_pattern = "[A-Za-z_][A-Za-z0-9_]*"
local shell_word = [[^\s*\zs\%([^[:space:]'";\\]\|\\.\|'[^']*'\|"\%([^"\\]\|\\.\)*"\)\+]]

local function assignment(line)
    return line:match("^(" .. name_pattern .. ")%+?=")
        or line:match("^(" .. name_pattern .. ")%[[^%]]+%]%+?=")
end

local function variable_names(buf, row, prefix)
    local matches, seen = {}, {}
    local function add(name)
        if name and not seen[name] and name:sub(1, #prefix) == prefix then
            seen[name] = true
            matches[#matches + 1] = { word = name, abbr = "$" .. name }
        end
    end

    local lines = api.nvim_buf_get_lines(buf, 0, row - 1, false)
    for index = #lines, 1, -1 do
        local line = lines[index]:match("^%s*(.*)")
        local command, rest = line:match("^(" .. name_pattern .. ")%s+(.+)$")
        add(assignment(line))
        if command == "for" then
            add(rest:match("^(" .. name_pattern .. ")%f[^A-Za-z0-9_]"))
        elseif declaration[command] then
            while rest ~= "" do
                local word = fn.matchstrpos(rest, shell_word)
                if word[2] == -1 or word[1]:sub(1, 1) == "#" then
                    break
                end
                add(assignment(word[1]) or word[1]:match("^" .. name_pattern .. "$"))
                if word[1]:find("=(", 1, true) then
                    break
                end
                rest = rest:sub(word[3] + 1)
            end
        end
    end
    return matches
end

local function literal_at(row, col)
    for _, id in ipairs(fn.synstack(row, col)) do
        local syntax = fn.synIDattr(id, "name"):lower()
        if syntax:find("comment") or syntax:find("singlequote") then
            return true
        end
    end
    return false
end

local function begin_completion()
    local char = vim.v.char
    if (char ~= "$" and char ~= "{") or vim.bo.filetype ~= "sh"
        or vim.g.zsh_bootstrap_shell_completion == false then
        return
    end
    local win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
    local cursor = api.nvim_win_get_cursor(win)
    local dollar = char == "$" and cursor[2] + 1 or cursor[2]
    local line = api.nvim_get_current_line()
    if (char == "{" and line:sub(dollar, dollar) ~= "$") or literal_at(cursor[1], math.max(dollar, 1))
        or #line:sub(1, dollar - 1):match("(\\*)$") % 2 == 1 then
        return
    end

    vim.schedule(function()
        if api.nvim_get_current_win() ~= win or api.nvim_get_current_buf() ~= buf
            or api.nvim_get_mode().mode:sub(1, 1) ~= "i" or fn.pumvisible() == 1 then
            return
        end
        local current = api.nvim_win_get_cursor(win)
        if current[1] ~= cursor[1] then
            return
        end
        local text = api.nvim_get_current_line():sub(dollar, current[2])
        local braced, prefix = text:match("^%$(%{?)([A-Za-z0-9_]*)$")
        if not braced then
            return
        end
        local matches = variable_names(buf, current[1], prefix)
        if #matches == 0 then
            return
        end
        local previous = vim.o.completeopt
        vim.o.completeopt = "menuone,noinsert,noselect"
        local ok, err = pcall(fn.complete, dollar + 1 + #braced, matches)
        vim.o.completeopt = previous
        if not ok then
            error(err)
        end
        vim.b[buf].zsh_bootstrap_shell_menu = fn.pumvisible() == 1
    end)
end

local group = api.nvim_create_augroup("ZshBootstrapShellCompletion", { clear = true })
api.nvim_create_autocmd("InsertCharPre", { group = group, callback = begin_completion })
api.nvim_create_autocmd({ "CompleteDone", "InsertLeave" }, {
    group = group,
    callback = function(event) vim.b[event.buf].zsh_bootstrap_shell_menu = nil end,
})

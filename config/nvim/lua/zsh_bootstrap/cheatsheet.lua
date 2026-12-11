local M = {}
local api = vim.api
local entries = require("zsh_bootstrap.cheatsheet_entries")
local namespace = api.nvim_create_namespace("zsh-bootstrap-cheatsheet")
local native_split = vim.fn.has("nvim-0.10") == 1
local float_mouse = vim.fn.has("nvim-0.11") == 1

local defaults = {
    startup = false,
    mode = "sidebar",
    sidebar_width = 44,
    min_editor_width = 40,
    float_width = 48,
    float_height = 18,
    float_blend = 10,
    float_background = "NormalFloat",
    keys = { toggle = "<F2>", switch = "<F3>", page = "<F4>" },
    icons = false,
    categories = {},
    custom = {},
}

local descriptions = {
    toggle = "Cheatsheet : afficher / masquer",
    switch = "Cheatsheet : changer de vue",
    page = "Cheatsheet : page suivante",
}

local groups = {
    ZshBootstrapCheatsheetTitle = "Title",
    ZshBootstrapCheatsheetMode = "Type",
    ZshBootstrapCheatsheetCategory = "Identifier",
    ZshBootstrapCheatsheetKey = "Special",
    ZshBootstrapCheatsheetHint = "Comment",
}

local function positive(value, fallback, minimum)
    return type(value) == "number" and value < math.huge and value >= minimum
        and math.floor(value) or fallback
end

local function get_options()
    local supplied = vim.g.zsh_bootstrap_cheatsheet
    local config = vim.tbl_deep_extend("force", defaults, type(supplied) == "table" and supplied or {})
    config.sidebar_width = positive(config.sidebar_width, defaults.sidebar_width, 22)
    config.min_editor_width = positive(config.min_editor_width, defaults.min_editor_width, 1)
    config.float_width = positive(config.float_width, defaults.float_width, 22)
    config.float_height = positive(config.float_height, defaults.float_height, 5)
    config.float_blend = math.min(100, positive(config.float_blend, defaults.float_blend, 0))
    if type(config.float_background) ~= "string" or not config.float_background:match("^[%w_@.]+$") then
        config.float_background = defaults.float_background
    end
    for _, key in ipairs({ "categories", "custom" }) do
        if type(config[key]) ~= "table" then
            config[key] = {}
        end
    end
    return config
end

local function mode_group(mode)
    local first = mode:sub(1, 1)
    if first == "i" or first == "R" then
        return "INSERT", "i"
    elseif first == "v" or first == "V" or first == "\22" then
        return "VISUAL", "x"
    elseif first == "s" or first == "S" or first == "\19" then
        return "VISUAL", "s"
    elseif first == "c" then
        return "COMMAND", "c"
    end
    return "NORMAL", "n"
end

local function clip(line, width)
    if vim.fn.strdisplaywidth(line) <= width then
        return line
    end
    local ellipsis = "…"
    local limit = width - vim.fn.strdisplaywidth(ellipsis)
    local last = vim.fn.strchars(line)
    while last > 0 and vim.fn.strdisplaywidth(vim.fn.strcharpart(line, 0, last)) > limit do
        last = last - 1
    end
    return vim.fn.strcharpart(line, 0, last) .. ellipsis
end

local function entry_rows(mode, filetype, config, width)
    local rows = {}
    local function add_categories(categories)
        for _, category in ipairs(categories or {}) do
            local filetypes = category.filetypes
            if (not config.categories[mode] or vim.tbl_contains(config.categories[mode], category.id))
                and (not filetypes or vim.tbl_contains(filetypes, filetype)) then
                rows[#rows + 1] = { (config.icons and "󰌌 " or "> ") .. category.title, "Category" }
                for _, entry in ipairs(category.entries) do
                    local key, description = entry[1], entry[2]
                    local line = " " .. key .. "  " .. description
                    if vim.fn.strdisplaywidth(line) <= width then
                        rows[#rows + 1] = { line, "Key", #key + 1 }
                    else
                        rows[#rows + 1] = { clip(" " .. key, width), "Key" }
                        local part = "   "
                        for word in description:gmatch("%S+") do
                            if part ~= "   " and vim.fn.strdisplaywidth(part .. word) > width then
                                rows[#rows + 1] = { part:sub(1, -2) }
                                part = "   "
                            end
                            part = part .. clip(word, width - 3) .. " "
                        end
                        rows[#rows + 1] = { part:sub(1, -2) }
                    end
                end
            end
        end
    end
    add_categories(entries[mode])
    add_categories(config.custom[mode])
    if #rows == 0 then
        rows[1] = { "Aucun raccourci affiché", "Hint" }
    end
    return rows
end

local function other_editor(tab, sidebar, exclude)
    for _, win in ipairs(api.nvim_tabpage_list_wins(tab)) do
        if win ~= sidebar and win ~= exclude and api.nvim_win_get_config(win).relative == "" then
            return win
        end
    end
end

local function restore_options(win, options)
    for name, value in pairs(options) do
        vim.wo[win][name] = value
    end
end

local function close_view(state)
    local win, buf, kind = state.win, state.buf, state.kind
    state.win, state.buf, state.kind, state.signature = nil, nil, nil, nil
    if not win or not api.nvim_win_is_valid(win) then
        return
    end
    if api.nvim_win_get_buf(win) ~= buf then
        -- A plugin repurposed the split. Leave the new buffer in place.
        restore_options(win, state.previous)
    elseif kind == "sidebar" and not other_editor(api.nvim_win_get_tabpage(win), win) then
        -- :close or a buffer-management plugin may leave the sidebar as the sole split.
        local restored = state.editor_buf
        if not restored or not api.nvim_buf_is_valid(restored) then
            restored = api.nvim_create_buf(true, false)
        end
        api.nvim_win_set_buf(win, restored)
        restore_options(win, state.previous)
    else
        api.nvim_win_close(win, true)
    end
end

local function geometry(state, config)
    local columns = vim.o.columns
    local tabline = vim.o.showtabline == 2 or (vim.o.showtabline == 1 and #api.nvim_list_tabpages() > 1)
    local bottom = vim.o.lines - math.max(1, vim.o.cmdheight) - (vim.o.laststatus > 0 and 1 or 0)
    if state.preferred == "sidebar" and columns >= config.sidebar_width + config.min_editor_width + 1
        and bottom - (tabline and 1 or 0) >= 6 then
        return "sidebar"
    end
    local width = math.min(config.float_width, columns - 2)
    local height = math.min(config.float_height, bottom - (tabline and 1 or 0) - 2)
    if width < 22 or height < 5 then
        return
    end
    local opts = {
        relative = "editor", anchor = "SE", row = bottom, col = columns,
        width = width, height = height, border = "rounded", style = "minimal",
        focusable = false, noautocmd = true, zindex = 45,
    }
    if float_mouse then
        opts.mouse = false
    end
    return "float", opts
end

local window_options = {
    number = false, relativenumber = false, signcolumn = "no", foldcolumn = "0",
    foldenable = false, cursorline = false, cursorcolumn = false,
    list = false, spell = false, wrap = false, colorcolumn = "", conceallevel = 0,
}

local function open_view(kind, opts, editor)
    local buf = api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].undolevels = -1
    vim.bo[buf].modifiable = false
    vim.bo[buf].readonly = true
    local ok, win
    if kind == "float" or native_split then
        ok, win = pcall(api.nvim_open_win, buf, false, opts or {
            split = "right", win = -1, noautocmd = true,
        })
    else
        -- Neovim 0.7–0.9 require an Ex split. Suppress enter/leave events during the temporary focus change.
        ok, win = pcall(function()
            vim.cmd("noautocmd keepalt botright vertical sbuffer " .. buf)
            local sidebar = api.nvim_get_current_win()
            vim.cmd("noautocmd call win_gotoid(" .. editor .. ")")
            return sidebar
        end)
    end
    if not ok or win == 0 then
        api.nvim_buf_delete(buf, { force = true })
        return
    end
    local previous = {}
    local window = vim.wo[win]
    for name, value in pairs(window_options) do
        previous[name] = window[name]
        window[name] = value
    end
    for _, name in ipairs({ "statuscolumn", "winbar" }) do
        if vim.fn.exists("+" .. name) == 1 then
            previous[name] = window[name]
            window[name] = ""
        end
    end
    if kind == "sidebar" then
        previous.winfixwidth = window.winfixwidth
        window.winfixwidth = true
    end
    return win, buf, previous
end

function M.setup()
    local config = get_options()
    local states = {}
    local mappings = {}
    local queued = false
    local group = api.nvim_create_augroup("ZshBootstrapCheatsheet", { clear = true })

    local function apply_highlights()
        for name, target in pairs(groups) do
            api.nvim_set_hl(0, name, { default = true, link = target })
        end
    end

    local function hint(key, mode)
        local mapping = mappings[key] and mappings[key][mode]
        if mapping and vim.fn.maparg(mapping, mode, false, true).desc == descriptions[key] then
            return mapping:gsub("^<(.*)>$", "%1")
        end
        return nil
    end

    local function render(state, editor)
        local width = api.nvim_win_get_width(state.win)
        local height = api.nvim_win_get_height(state.win)
        local buf = state.buf
        local mode, map_mode = mode_group(api.nvim_get_mode().mode)
        local filetype = vim.bo[api.nvim_win_get_buf(editor)].filetype
        local toggle, switch, next_page = hint("toggle", map_mode), hint("switch", map_mode), hint("page", map_mode)
        local signature = { width, height, mode, filetype, toggle or "", switch or "", next_page or "" }
        local step = state.page_step
        if not step and vim.deep_equal(state.signature, signature) then
            return
        end
        if filetype ~= state.filetype then
            state.pages = {}
        end
        local body = entry_rows(mode, filetype, config, width)
        local capacity = math.max(1, height - 4)
        local pages = math.ceil(#body / capacity)
        local page = ((state.pages[mode] or 1) - 1 + (step or 0)) % pages + 1
        state.pages[mode], state.page_step = page, nil
        local rows = {
            { "NVIM CHEATSHEET", "Title" },
            { "Mode " .. mode, "Mode" },
        }
        local start = (page - 1) * capacity + 1
        for index = start, math.min(start + capacity - 1, #body) do
            rows[#rows + 1] = body[index]
        end
        if pages > 1 then
            local page_hint = next_page and next_page .. " Page" or ":CheatsheetPage"
            rows[#rows + 1] = { page .. "/" .. pages .. " " .. page_hint, "Hint" }
        end
        local help = {}
        if toggle then
            help[#help + 1] = toggle .. " Masquer"
        end
        if switch then
            help[#help + 1] = switch .. " Vue"
        end
        rows[#rows + 1] = { #help > 0 and table.concat(help, " | ") or ":CheatsheetToggle", "Hint" }

        local lines = {}
        for index, row in ipairs(rows) do
            lines[index] = clip(row[1], width)
        end
        vim.bo[buf].readonly = false
        vim.bo[buf].modifiable = true
        api.nvim_buf_set_lines(buf, 0, -1, false, lines)
        api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
        for index, row in ipairs(rows) do
            if row[2] then
                api.nvim_buf_set_extmark(buf, namespace, index - 1, 0, {
                    end_col = row[3] or #lines[index],
                    hl_group = "ZshBootstrapCheatsheet" .. row[2],
                })
            end
        end
        vim.bo[buf].modified = false
        vim.bo[buf].modifiable = false
        vim.bo[buf].readonly = true
        api.nvim_win_set_cursor(state.win, { 1, 0 })
        state.filetype, state.signature = filetype, signature
    end

    local function sync()
        local tab = api.nvim_get_current_tabpage()
        local state = states[tab]
        if not state or not state.enabled then
            return
        end
        local editor = api.nvim_get_current_win()
        if state.win and (not api.nvim_win_is_valid(state.win) or api.nvim_win_get_buf(state.win) ~= state.buf) then
            close_view(state)
            state.enabled = false
            return
        end
        if editor == state.win then
            editor = state.editor
            if not editor or not api.nvim_win_is_valid(editor) then
                editor = other_editor(tab, state.win)
            end
            if not editor then
                state.enabled = false
                close_view(state)
                return
            end
            api.nvim_set_current_win(editor)
        end
        state.editor, state.editor_buf = editor, api.nvim_win_get_buf(editor)
        local kind, opts = geometry(state, config)
        if state.kind ~= kind then
            close_view(state)
        end
        if not kind then
            return
        end
        if not state.win then
            state.win, state.buf, state.previous = open_view(kind, opts, editor)
            if not state.win and kind == "sidebar" then
                kind, opts = geometry({ preferred = "float" }, config)
                if kind then
                    state.win, state.buf, state.previous = open_view(kind, opts, editor)
                end
            end
            if not state.win then
                return
            end
            state.kind = kind
            state.float = opts
            if kind == "float" then
                vim.wo[state.win].winblend = config.float_blend
                vim.wo[state.win].winhighlight = "Normal:" .. config.float_background
            end
        elseif kind == "float" and not vim.deep_equal(opts, state.float) then
            opts.noautocmd = nil -- Only accepted when opening the window.
            api.nvim_win_set_config(state.win, opts)
            opts.noautocmd = true
            state.float = opts
        end
        if kind == "sidebar" and api.nvim_win_get_width(state.win) ~= config.sidebar_width then
            api.nvim_win_set_width(state.win, config.sidebar_width)
        end
        render(state, editor)
    end

    local function schedule_sync()
        local state = states[api.nvim_get_current_tabpage()]
        if queued or not state or not state.enabled then
            return
        end
        queued = true
        vim.schedule(function()
            queued = false
            sync()
        end)
    end

    local function state_for_tab()
        local tab = api.nvim_get_current_tabpage()
        if not states[tab] then
            states[tab] = { preferred = config.mode == "float" and "float" or "sidebar", pages = {} }
        end
        return states[tab]
    end

    local function action(which, page_step)
        local state = state_for_tab()
        if which == "toggle" then
            state.enabled = not state.enabled
        elseif which == "page" then
            if not state.enabled then
                return
            end
            state.page_step = (state.page_step or 0) + page_step
        else
            local preferred = which
            if which == "switch" then
                preferred = state.preferred == "sidebar" and "float" or "sidebar"
            end
            state.preferred, state.enabled = preferred, true
        end
        if state.enabled then
            schedule_sync()
        else
            close_view(state)
        end
    end

    local function add_command(name, callback, options)
        if vim.fn.exists(":" .. name) == 0 then
            api.nvim_create_user_command(name, callback, options or {})
        else
            vim.notify("zsh-bootstrap : commande conservée : " .. name, vim.log.levels.WARN)
        end
    end
    for _, name in ipairs({ "Toggle", "Sidebar", "Float" }) do
        add_command("Cheatsheet" .. name, function() action(name:lower()) end)
    end
    add_command("CheatsheetPage", function(args)
        vim.schedule(function() action("page", args.bang and -1 or 1) end)
    end, { bang = true })

    local function add_mapping(action_name)
        local lhs = type(config.keys) == "table" and config.keys[action_name]
        if type(lhs) ~= "string" or lhs == "" then
            return
        end
        mappings[action_name] = {}
        for _, mode in ipairs({ "n", "i", "x", "s", "c" }) do
            -- Check exact matches and prefixes in both directions. <unique> also guards
            -- exact conflicts with maps defined using a different key notation.
            if vim.fn.mapcheck(lhs, mode) == "" then
                local ok = pcall(vim.keymap.set, mode, lhs, function()
                    -- Window operations must run outside the mapping callback.
                    vim.schedule(function() action(action_name, 1) end)
                end, { desc = descriptions[action_name], silent = true, unique = true })
                if ok then
                    mappings[action_name][mode] = lhs
                end
            end
        end
    end

    local function start()
        apply_highlights()
        for _, name in ipairs({ "toggle", "switch", "page" }) do
            add_mapping(name)
        end
        if config.startup then
            state_for_tab().enabled = true
        end
        schedule_sync()
    end

    api.nvim_create_autocmd(
        { "ModeChanged", "VimResized", "TabEnter", "WinEnter", "BufEnter", "BufWinEnter", "FileType" },
        { group = group, callback = schedule_sync }
    )
    if vim.fn.exists("##WinResized") == 1 then
        api.nvim_create_autocmd("WinResized", { group = group, callback = schedule_sync })
    end
    api.nvim_create_autocmd("OptionSet", {
        group = group, pattern = { "cmdheight", "laststatus", "showtabline" }, callback = schedule_sync,
    })
    api.nvim_create_autocmd("WinClosed", {
        group = group,
        callback = function(event)
            local win = tonumber(event.match)
            for _, state in pairs(states) do
                if state.win == win then
                    state.win, state.buf, state.kind, state.signature, state.enabled = nil, nil, nil, nil, false
                end
            end
            schedule_sync()
        end,
    })
    api.nvim_create_autocmd("TabClosed", {
        group = group,
        callback = function()
            for tab in pairs(states) do
                if not api.nvim_tabpage_is_valid(tab) then
                    states[tab] = nil
                end
            end
            schedule_sync()
        end,
    })
    api.nvim_create_autocmd("QuitPre", {
        group = group,
        callback = function()
            local tab = api.nvim_get_current_tabpage()
            local state = states[tab]
            if not state or state.kind ~= "sidebar" then
                return
            end
            if other_editor(tab, state.win, api.nvim_get_current_win()) then
                return
            end
            close_view(state)
            schedule_sync()
        end,
    })
    api.nvim_create_autocmd("ColorScheme", { group = group, callback = apply_highlights })
    if vim.v.vim_did_enter == 1 then
        start()
    else
        api.nvim_create_autocmd("VimEnter", { group = group, once = true, callback = start })
    end
end

return M

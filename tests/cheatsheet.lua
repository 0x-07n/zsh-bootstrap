local api = vim.api
local cmd = vim.cmd or api.nvim_command
local fn = vim.fn or setmetatable({}, {
    __index = function(_, name)
        return function(...) return api.nvim_call_function(name, { ... }) end
    end,
})
local sandbox = os.getenv("TEST_SANDBOX")

local function check(expected, actual, label)
    assert(vim.inspect(expected) == vim.inspect(actual), label .. ": attendu " .. vim.inspect(expected)
        .. ", obtenu " .. vim.inspect(actual))
end

local function pause()
    coroutine.yield()
end

local function until_true(label, predicate)
    for _ = 1, 100 do
        if predicate() then
            return
        end
        pause()
    end
    error(label)
end

local function view()
    for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
        local buf = api.nvim_win_get_buf(win)
        if api.nvim_buf_get_lines(buf, 0, 1, false)[1] == "NVIM CHEATSHEET" then
            return win, buf
        end
    end
end

local function require_view(kind, focus)
    local win, buf
    until_true("Vue manquante : " .. kind, function()
        win, buf = view()
        return win and api.nvim_win_get_config(win).relative == (kind == "float" and "editor" or "")
    end)
    check(focus, api.nvim_get_current_win(), "focus")
    check(false, vim.bo[buf].modifiable, "modifiable")
    check(true, vim.bo[buf].readonly, "lecture seule")
    check(false, vim.bo[buf].buflisted, "scratch non listé")
    if kind == "float" then
        local config = api.nvim_win_get_config(win)
        check(false, config.focusable, "focus flottant")
        check("SE", config.anchor, "ancrage")
        if fn.has("nvim-0.11") == 1 then
            check(false, config.mouse, "souris flottante")
        end
    end
    return win, buf
end

local function resize(cols, lines)
    vim.o.columns = cols
    vim.o.lines = lines
    cmd("doautocmd VimResized")
end

local function mode_is(mode)
    until_true("mode affiché : " .. mode, function()
        local _, buf = view()
        return buf and api.nvim_buf_get_lines(buf, 1, 2, false)[1] == "Mode " .. mode
    end)
end

local function send(keys)
    api.nvim_input(keys)
    pause()
end

local function smoke_bash()
    cmd("edit " .. fn.fnameescape(sandbox .. "/nvim-new.sh"))
    check({ "#!/bin/bash", "", "" }, api.nvim_buf_get_lines(0, 0, -1, false), "nouveau script")
    check({ 3, 0 }, api.nvim_win_get_cursor(0), "curseur du script")
    cmd("write")
    assert(fn.getfperm(sandbox .. "/nvim-new.sh"):sub(3, 3) == "x")
    fn.writefile({ "echo original" }, sandbox .. "/nvim-existing.sh")
    cmd("edit " .. fn.fnameescape(sandbox .. "/nvim-existing.sh"))
    cmd("write")
    check({ "echo original" }, api.nvim_buf_get_lines(0, 0, -1, false), "script existant")
    check("-", fn.getfperm(sandbox .. "/nvim-existing.sh"):sub(3, 3), "droits du script existant")
end

local function test()
    if fn.has("nvim-0.5") == 1 then
        check(true, api.nvim_get_var("personal_init"), "init.lua personnel")
    end
    smoke_bash()
    if fn.has("nvim-0.7") == 0 then
        check(0, fn.exists(":CheatsheetToggle"), "version antérieure à 0.7")
        print("OK — chargement et fonctionnalité Bash sur Neovim ancien")
        return
    end

    vim.v.errmsg = ""
    resize(120, 45)
    local editor = api.nvim_get_current_win()
    if os.getenv("TEST_VARIANT") == "custom" then
        local float, buf = require_view("float", editor)
        check(31, api.nvim_win_get_width(float), "largeur personnalisée")
        check(12, api.nvim_win_get_height(float), "hauteur personnalisée")
        check(37, vim.wo[float].winblend, "transparence personnalisée")
        check("Normal:Visual", vim.wo[float].winhighlight, "fond personnalisé")
        vim.bo.filetype = "zsh_bootstrap_test"
        until_true("raccourci Lua personnalisé", function()
            return table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n"):find("Appliquer", 1, true)
        end)
        local text = table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
        assert(text:find("> Lua", 1, true) and text:find("F6 Masquer", 1, true))
        assert(not text:find("Curseur", 1, true))
        send("<F6>")
        until_true("fermeture par mapping personnalisé", function() return not view() end)
        assert(not api.nvim_buf_is_valid(buf))
        print("OK — activation au démarrage et configuration personnalisée")
        return
    end

    check(2, fn.exists(":CheatsheetToggle"), "commande installée")
    local autocommands = { group = "ZshBootstrapCheatsheet" }
    local event_count = #api.nvim_get_autocmds(autocommands)
    check(nil, view(), "démarrage masqué")
    send("<F2>")
    check(1, vim.g.personal_f2, "mapping personnel exact")
    send("<F3>x")
    check(1, vim.g.personal_f3, "mapping personnel avec préfixe")
    check(nil, view(), "mappings personnels exécutés seuls")

    cmd("CheatsheetToggle")
    local sidebar, sidebar_buf = require_view("sidebar", editor)
    check(44, api.nvim_win_get_width(sidebar), "largeur sidebar")
    assert(api.nvim_win_get_position(sidebar)[2] > api.nvim_win_get_position(editor)[2])
    mode_is("NORMAL")

    send("i")
    mode_is("INSERT")
    send("<F3>")
    local float, float_buf = require_view("float", editor)
    mode_is("INSERT")
    assert(not api.nvim_buf_is_valid(sidebar_buf))
    send("ABC")
    assert(api.nvim_get_current_line():find("ABC", 1, true))
    send("<F2>")
    until_true("fermeture flottant en insertion", function() return not view() end)
    assert(not api.nvim_buf_is_valid(float_buf))
    send("<F2>")
    require_view("float", editor)
    send("<Esc>")
    mode_is("NORMAL")

    for _, keys in ipairs({ "v", "V", "<C-v>" }) do
        send(keys)
        mode_is("VISUAL")
        send("<Esc>")
        mode_is("NORMAL")
    end
    send(":echo 42")
    mode_is("COMMAND")
    send("<F3>")
    require_view("sidebar", editor)
    mode_is("COMMAND")
    check("echo 42", fn.getcmdline(), "commande en cours")
    send("<Esc>")
    mode_is("NORMAL")

    cmd("CheatsheetFloat")
    float, float_buf = require_view("float", editor)
    send("<F4>")
    until_true("page suivante", function()
        return table.concat(api.nvim_buf_get_lines(float_buf, 0, -1, false), "\n"):match("2/%d+ F4 Page")
    end)
    cmd("CheatsheetPage!")
    until_true("page précédente", function()
        return table.concat(api.nvim_buf_get_lines(float_buf, 0, -1, false), "\n"):match("1/%d+ F4 Page")
    end)
    cmd("CheatsheetSidebar")
    sidebar, sidebar_buf = require_view("sidebar", editor)
    assert(not api.nvim_buf_is_valid(float_buf))
    resize(65, 17)
    float, float_buf = require_view("float", editor)
    assert(not api.nvim_buf_is_valid(sidebar_buf))
    check(48, api.nvim_win_get_width(float), "largeur flottante")
    assert(api.nvim_win_get_height(float) < 18)
    resize(40, 15)
    until_true("redimensionnement flottant", function() return api.nvim_win_get_width(float) == 38 end)
    resize(20, 10)
    until_true("masqué dans terminal trop petit", function() return not view() end)
    assert(not api.nvim_buf_is_valid(float_buf))
    resize(120, 35)
    sidebar, sidebar_buf = require_view("sidebar", editor)

    local replacement = api.nvim_create_buf(true, false)
    api.nvim_buf_set_lines(replacement, 0, -1, false, { "Buffer personnel" })
    api.nvim_win_set_buf(sidebar, replacement)
    until_true("scratch remplacé", function() return not api.nvim_buf_is_valid(sidebar_buf) end)
    pause()
    check({ "Buffer personnel" }, api.nvim_buf_get_lines(replacement, 0, -1, false), "buffer personnel restauré")
    check(editor, api.nvim_get_current_win(), "focus après remplacement du scratch")
    api.nvim_win_close(sidebar, true)
    cmd("CheatsheetSidebar")
    sidebar, sidebar_buf = require_view("sidebar", editor)

    local tab = api.nvim_get_current_tabpage()
    cmd("tabnew")
    local other_editor = api.nvim_get_current_win()
    pause()
    check(nil, view(), "nouvel onglet indépendant")
    cmd("CheatsheetFloat")
    local _, other_buf = require_view("float", other_editor)
    api.nvim_set_current_tabpage(tab)
    check(sidebar, require_view("sidebar", editor), "sidebar d’origine")
    cmd("tabclose 2")
    until_true("scratch de l’onglet fermé", function() return not api.nvim_buf_is_valid(other_buf) end)
    cmd("CheatsheetToggle")
    until_true("fermeture du panneau", function() return not view() end)
    assert(not api.nvim_buf_is_valid(sidebar_buf))
    check(editor, api.nvim_get_current_win(), "focus après fermeture")
    for _, buf in ipairs(api.nvim_list_bufs()) do
        assert(vim.bo[buf].buftype ~= "nofile", "buffer scratch orphelin : " .. buf)
    end
    cmd("tabnew")
    local last_editor = api.nvim_get_current_win()
    cmd("CheatsheetSidebar")
    local _, last_buf = require_view("sidebar", last_editor)
    cmd("quit")
    assert(not api.nvim_buf_is_valid(last_buf), "scratch restant après :quit")
    check(tab, api.nvim_get_current_tabpage(), ":quit ferme le dernier éditeur de l’onglet")

    cmd("tabnew")
    last_editor = api.nvim_get_current_win()
    cmd("CheatsheetSidebar")
    _, last_buf = require_view("sidebar", last_editor)
    cmd("close")
    until_true("scratch restant après :close", function() return not api.nvim_buf_is_valid(last_buf) end)
    assert(vim.bo.buftype == "", "buffer éditable après :close")
    check(event_count, #api.nvim_get_autocmds(autocommands), "autocommandes stables")
    assert(not vim.v.errmsg:match("E%d+"), vim.v.errmsg)
    print("OK — vues, modes, redimensionnement, focus, onglets, buffers et mappings")
end

local worker = coroutine.create(test)
local function advance()
    local ok, err = coroutine.resume(worker)
    if not ok then
        io.stderr:write(debug.traceback(worker, tostring(err)) .. "\n")
        cmd("cquit")
    elseif coroutine.status(worker) == "dead" then
        cmd("qa!")
    else
        vim.defer_fn(advance, 15)
    end
end
vim.schedule(advance)

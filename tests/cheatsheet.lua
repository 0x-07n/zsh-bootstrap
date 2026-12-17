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

local function smoke_autopairs()
    local previous = api.nvim_get_current_buf()
    cmd("enew")
    local scratch = api.nvim_get_current_buf()

    local function insert(keys, expected, label)
        api.nvim_buf_set_lines(scratch, 0, -1, false, { "" })
        send("i" .. keys .. "<Esc>")
        check(expected, api.nvim_get_current_line(), label)
    end

    for _, quote in ipairs({ '"', "'", "`" }) do
        api.nvim_buf_set_lines(scratch, 0, -1, false, { "" })
        send("i" .. quote)
        check(quote .. quote, api.nvim_get_current_line(), "paire créée par " .. quote)
        check({ 1, 1 }, api.nvim_win_get_cursor(0), "curseur entre les délimiteurs " .. quote)
        send(quote)
        check(quote .. quote, api.nvim_get_current_line(), "fermeture sans doublon " .. quote)
        check({ 1, 2 }, api.nvim_win_get_cursor(0), "curseur après la fermeture " .. quote)
        send("<Esc>")
    end
    insert("(abc)", "(abc)", "parenthèses et franchissement")
    insert("[{x}]", "[{x}]", "crochets et accolades")
    insert("<lt>", "<>", "chevrons appariés")
    insert("<lt>abc>", "<abc>", "franchissement du chevron fermant")
    insert("<lt><BS>", "", "suppression d’une paire de chevrons")
    insert('"abc"', '"abc"', "guillemets")
    insert("'abc'", "'abc'", "apostrophes appariées")
    insert("`abc`", "`abc`", "accents graves")
    insert("html`", "html``", "accent grave après un identifiant")
    insert('prefix"', 'prefix""', "guillemet après un préfixe")
    insert("`<BS>", "", "suppression d’une paire d’accents graves")
    insert([["don't"]], [["don't"]], "apostrophe dans des guillemets")
    insert([['say "hi"']], [['say "hi"']], "guillemets dans des apostrophes")
    insert([["a\"b"]], [["a\"b"]], "guillemet échappé dans une chaîne")
    insert([["manual<Del>"]], [["manual"]], "fermeture manuelle sans doublon")
    insert("l'amour", "l'amour", "apostrophe dans un mot")
    insert([[\"]], [[\"]], "guillemet échappé")
    insert("(<BS>", "", "suppression d’une paire vide")
    vim.b.zsh_bootstrap_autopairs = false
    insert("(", "(", "désactivation locale")
    vim.b.zsh_bootstrap_autopairs = nil
    vim.keymap.set("i", "(", "PERSONNEL", { buffer = scratch })
    insert("(", "PERSONNEL", "mapping personnel local")

    cmd("buffer! " .. previous)
    api.nvim_buf_delete(scratch, { force = true })
end

local function smoke_smart_enter()
    local previous = api.nvim_get_current_buf()

    local function split(initial, expected_indent, label, prefix, suffix)
        local before, after = initial:match("^(.-)|(.+)$")
        local base = before:match("^%s*")
        prefix, suffix = prefix or {}, suffix or {}
        local row = #prefix + 1
        local lines = vim.list_extend(vim.deepcopy(prefix), { before .. after })
        api.nvim_buf_set_lines(0, 0, -1, false, vim.list_extend(lines, suffix))
        api.nvim_win_set_cursor(0, { row, #before })
        send("i<CR>")
        local expected = vim.list_extend(vim.deepcopy(prefix), { before, expected_indent, base .. after })
        check(vim.list_extend(expected, suffix), api.nvim_buf_get_lines(0, 0, -1, false), label)
        check({ row + 1, #expected_indent }, api.nvim_win_get_cursor(0), "curseur " .. label)
        check("i", api.nvim_get_mode().mode, "mode " .. label)
        send("<Esc>")
    end

    cmd("enew")
    split("(|)", "    ", "quatre espaces par défaut")
    local files = {
        { "bash", "sh", "    values=(|)", 4, { "main() {" }, { "}" } },
        { "java", "java", "    void run() {|}", 4, { "class Demo {" }, { "}" } },
        { "py", "python", "    values = [|]", 4, { "def run():" } },
        { "js", "javascript", "    const values = [|];", 2, { "function run() {", "  if (true) {" }, { "  }", "}" } },
        { "ts", "typescript", "  const values: number[] = [|];", 2, { "function run() {" }, { "}" } },
        { "lua", "lua", "    local values = {|}", 4, { "local function run()" }, { "end" } },
        { "json", "json", '  "values": [|],', 2, { "{" }, { '  "other": true', "}" } },
        { "yaml", "yaml", "  values: [|]", 2, { "root:" } },
        { "tf", "tf", "  values = [|]", 2, { "locals {" }, { "}" } },
    }
    for _, file in ipairs(files) do
        cmd("enew!")
        cmd("file " .. fn.fnameescape(sandbox .. "/smart-enter." .. file[1]))
        fn.execute("doautocmd filetypedetect BufRead " .. fn.fnameescape(sandbox .. "/smart-enter." .. file[1]))
        local detected = vim.bo.filetype
        assert(detected == file[2] or (file[1] == "tf" and detected == "terraform"), "type de fichier " .. file[1])
        vim.bo.shiftwidth = file[4]
        vim.bo.expandtab = true
        local options = { vim.bo.autoindent, vim.bo.smartindent, vim.bo.indentexpr }
        local width = #file[3]:match("^%s*") + file[4]
        split(file[3], string.rep(" ", width), file[2], file[5], file[6])
        check(options, { vim.bo.autoindent, vim.bo.smartindent, vim.bo.indentexpr }, "options " .. file[2])
        if detected == "python" then
            api.nvim_buf_set_lines(0, 0, -1, false, { "" })
            api.nvim_win_set_cursor(0, { 1, 0 })
            send("if'")
            check("f''", api.nvim_get_current_line(), "apostrophes après le préfixe Python")
            send("x'<Esc>")
            check("f'x'", api.nvim_get_current_line(), "fermeture de la chaîne Python")
        end
    end

    cmd("enew!")
    vim.bo.shiftwidth, vim.bo.tabstop, vim.bo.softtabstop, vim.bo.expandtab = 0, 4, -1, false
    split("\tf(|);", "\t\t", "tabulations et shiftwidth=0")

    local function ordinary_enter(initial, col, keys, expected, label)
        api.nvim_buf_set_lines(0, 0, -1, false, { initial })
        api.nvim_win_set_cursor(0, { 1, col })
        send("i" .. keys .. "<Esc>")
        check(expected, api.nvim_buf_get_lines(0, 0, -1, false), label)
    end
    ordinary_enter('""', 1, "<CR>", { '"', '"' }, "guillemets laissés à Entrée")
    ordinary_enter("``", 1, "<CR>", { "`", "`" }, "accents graves laissés à Entrée")
    ordinary_enter("<>", 1, "<CR>", { "<", ">" }, "chevrons laissés à Entrée")
    ordinary_enter("(x)", 1, "<CR>", { "(", "x)" }, "paire non vide")
    ordinary_enter("ab", 1, "<CR>", { "a", "b" }, "Entrée standard")

    local function enter_with_completion()
        api.nvim_buf_set_lines(0, 0, -1, false, { "()" })
        api.nvim_win_set_cursor(0, { 1, 1 })
        send("i")
        fn.complete(2, { "item", "other" })
        until_true("menu natif de complétion", function() return fn.pumvisible() == 1 end)
        send("<CR><Esc>")
        return api.nvim_buf_get_lines(0, 0, -1, false)
    end
    local completeopt = vim.o.completeopt
    vim.o.completeopt = "menuone,noinsert,noselect"
    vim.keymap.set("i", "<CR>", "<CR>", { buffer = true })
    local native_completion = enter_with_completion()
    vim.keymap.del("i", "<CR>", { buffer = true })
    check(native_completion, enter_with_completion(), "Entrée pendant la complétion")
    vim.o.completeopt = completeopt

    vim.keymap.set("i", "<CR>", "PERSONNEL", { buffer = true })
    ordinary_enter("()", 1, "<CR>", { "(PERSONNEL)" }, "mapping Entrée personnel")
    cmd("buffer! " .. previous)
    print("OK — Smart Enter, neuf langages, curseur, tabulations et compatibilité Entrée")
end

local function smoke_reindent()
    local previous = api.nvim_get_current_buf()
    local markdown = { "- Liste", "  - Sous-liste", "    Texte" }
    local path = sandbox .. "/reindent.md"
    fn.writefile(markdown, path)
    cmd("edit " .. fn.fnameescape(path))
    check("markdown", vim.bo.filetype, "type de fichier Markdown")
    cmd("silent normal gg=G")
    check(markdown, api.nvim_buf_get_lines(0, 0, -1, false), "gg=G conserve la liste Markdown")
    api.nvim_buf_set_lines(0, 0, -1, false, { "" })
    api.nvim_win_set_cursor(0, { 1, 0 })
    send("i```<Esc>")
    check("```", api.nvim_get_current_line(), "clôture Markdown à trois accents graves")
    cmd("buffer! " .. previous)

    local lua = sandbox .. "/reindent.lua"
    fn.writefile({ "local function f()", "print(1)", "end" }, lua)
    cmd("edit " .. fn.fnameescape(lua))
    -- Exercise the native Lua engine with the desired style rather than changing editor-wide defaults.
    vim.bo.shiftwidth, vim.bo.expandtab = 4, true
    cmd("silent normal gg=G")
    check({ "local function f()", "    print(1)", "end" },
        api.nvim_buf_get_lines(0, 0, -1, false), "gg=G réindente le code Lua")
    cmd("buffer! " .. previous)
    print("OK — gg=G conserve Markdown et réindente Lua")
end

local function smoke_feedback()
    local previous = api.nvim_get_current_buf()
    local path = sandbox .. "/feedback.sh"
    fn.writefile({
        "#!/bin/bash", "if true; then", "  if false; then", "    :", "  fi", "else", "  :", "fi",
        "if true; then", "  :", "fi", "cat <<'EOF'", "if false; then", "fi", "EOF",
    }, path)
    cmd("edit! " .. fn.fnameescape(path))
    local bash = api.nvim_get_current_buf()

    local match_color = api.nvim_get_hl_by_name("ZshBootstrapBlockMatch", true)
    assert(match_color.foreground and not match_color.background, "seul le texte des délimiteurs est coloré")
    check(match_color, api.nvim_get_hl_by_name("MatchParen", true), "couleur des délimiteurs natifs")

    local roles = {
        shStatement = "Command", shDoubleQuote = "String", shDerefSimple = "Variable",
        shTestOpr = "Option", shRedir = "Operator", shRange = "Delimiter",
        shNumber = "Number", shComment = "Comment",
    }
    local used_colors = {}
    for syntax_group, role in pairs(roles) do
        local color = api.nvim_get_hl_by_name("ZshBootstrapShell" .. role, true).foreground
        assert(color and not used_colors[color], "couleur distincte pour " .. role)
        check(color, api.nvim_get_hl_by_name(syntax_group, true).foreground, "palette " .. syntax_group)
        used_colors[color] = true
    end

    local function matching_rows(row, column)
        api.nvim_win_set_cursor(0, { row, column })
        cmd("doautocmd CursorMoved")
        local rows = {}
        for _, match in ipairs(fn.getmatches()) do
            if match.group == "ZshBootstrapBlockMatch" then
                for _, key in ipairs({ "pos1", "pos2", "pos3" }) do
                    if match[key] then
                        rows[#rows + 1] = match[key][1]
                    end
                end
            end
        end
        check({ row, column }, api.nvim_win_get_cursor(0), "curseur après surbrillance")
        return rows
    end
    check({ 3, 5 }, matching_rows(3, 3), "condition imbriquée")
    check({ 2, 8, 6 }, matching_rows(6, 1), "branche else et bornes")
    check({ 2, 8 }, matching_rows(8, 1), "condition depuis fi")
    check({}, matching_rows(7, 2), "hors mot-clé")

    local shell_ns = api.nvim_get_namespaces()["zsh-bootstrap/shell-blocks"]
    local permanent = api.nvim_buf_get_extmarks(bash, shell_ns, 0, -1, { details = true })
    local colors = {}
    for _, mark in ipairs(permanent) do
        local row = mark[2] + 1
        colors[row] = colors[row] or {}
        colors[row][#colors[row] + 1] = mark[4].hl_group
    end
    check({ "ZshBootstrapShellBlock1", "ZshBootstrapShellBlock1" }, colors[2], "if et then toujours colorés")
    check({ "ZshBootstrapShellBlock1" }, colors[8], "fi de la même couleur")
    check({ "ZshBootstrapShellBlock2" }, colors[5], "condition imbriquée distincte")
    check({ "ZshBootstrapShellBlock2" }, colors[11], "condition suivante distincte")
    check(nil, colors[13], "heredoc ignoré")
    check(nil, colors[14], "fin fictive du heredoc ignorée")

    api.nvim_buf_set_lines(bash, 0, -1, false, { "#!/bin/bash", "if true; then" })
    cmd("write")
    local bash_ns = api.nvim_get_namespaces()["zsh-bootstrap/bash-syntax"]
    until_true("diagnostic bash -n", function() return #vim.diagnostic.get(bash, { namespace = bash_ns }) > 0 end)
    local diag = vim.diagnostic.get(bash, { namespace = bash_ns })[1]
    check(1, diag.lnum, "position de l’erreur Bash")
    check(vim.diagnostic.severity.ERROR, diag.severity, "sévérité de l’erreur Bash")

    local mark_ns = api.nvim_get_namespaces()["zsh-bootstrap/error-line/" .. bash_ns]
    local marks = api.nvim_buf_get_extmarks(bash, mark_ns, 0, -1, { details = true })
    check(1, #marks, "un fond rouge")
    check(0x5b2028, api.nvim_get_hl_by_name("ZshBootstrapErrorLine", true).background, "fond rouge")
    if fn.has("nvim-0.10") == 1 then
        check("ZshBootstrapErrorLine", marks[1][4].line_hl_group, "groupe de fond sur le diagnostic")
    end
    api.nvim_buf_set_lines(bash, 2, -1, false, { "  :", "fi" })
    cmd("write")
    until_true("effacement de l’erreur Bash", function() return #vim.diagnostic.get(bash, { namespace = bash_ns }) == 0 end)
    check({}, api.nvim_buf_get_extmarks(bash, mark_ns, 0, -1, {}), "fond rouge effacé")

    local other = api.nvim_create_namespace("test-feedback-other-source")
    vim.diagnostic.set(other, bash, {
        { lnum = 1, col = 0, message = "warning", severity = vim.diagnostic.severity.WARN },
        { lnum = 2, col = 0, message = "error", severity = vim.diagnostic.severity.ERROR },
    })
    local other_marks = api.nvim_get_namespaces()["zsh-bootstrap/error-line/" .. other]
    marks = api.nvim_buf_get_extmarks(bash, other_marks, 0, -1, {})
    check(1, #marks, "seules les erreurs ont un fond rouge")
    check(2, marks[1][2], "ligne de l’erreur externe")
    vim.diagnostic.reset(other, bash)
    cmd("buffer! " .. previous)
    print("OK — conditions imbriquées, diagnostics Bash et ligne d’erreur")
end

local function smoke_shell_completion()
    local previous = api.nvim_get_current_buf()
    local path = sandbox .. "/shell-completion.sh"
    fn.writefile({
        "#!/bin/bash", "fichier=notes.txt", "export repertoire=/tmp",
        'local message="deux mots" chemin=/home', "for element in a b; do",
        '  echo ', "done", "future=plus_tard",
    }, path)
    cmd("edit! " .. fn.fnameescape(path))
    local opts = vim.o.completeopt
    api.nvim_win_set_cursor(0, { 6, 0 })
    send("A$")
    until_true("menu des variables sur $", function() return fn.pumvisible() == 1 end)
    check("  echo $", api.nvim_get_current_line(), "aucune insertion automatique")
    check(-1, fn.complete_info({ "selected" }).selected, "aucune variable présélectionnée")
    check(opts, vim.o.completeopt, "options de complétion personnelles conservées")
    local offered = {}
    for _, item in ipairs(fn.complete_info({ "items" }).items) do
        offered[#offered + 1] = item.word
    end
    check({ "element", "message", "chemin", "repertoire", "fichier" }, offered, "variables trouvées avant le curseur")
    send("fi")
    check("  echo $fi", api.nvim_get_current_line(), "filtre saisi sans insertion")
    send("<C-n><C-y><Esc>")
    check("  echo $fichier", api.nvim_get_current_line(), "validation de la variable filtrée")

    api.nvim_buf_set_lines(0, 5, 6, false, { "  echo " })
    api.nvim_win_set_cursor(0, { 6, 0 })
    send("A$")
    until_true("menu avant l’accolade", function() return fn.pumvisible() == 1 end)
    send("{")
    until_true("menu des variables dans ${}", function() return fn.pumvisible() == 1 end)
    check("  echo ${}", api.nvim_get_current_line(), "paire de l’expansion entre accolades")
    send("<C-n><C-y><Esc>")
    check("  echo ${element}", api.nvim_get_current_line(), "validation entre accolades")

    api.nvim_buf_set_lines(0, 5, 6, false, { [[  echo \]] })
    api.nvim_win_set_cursor(0, { 6, 0 })
    send("A$")
    check(0, fn.pumvisible(), "dollar échappé sans complétion")
    send("<Esc>")
    cmd("buffer! " .. previous)
    print("OK — complétion des variables shell, filtre, validation et accolades")
end

local function smoke_java_completion()
    local previous = api.nvim_get_current_buf()
    local path = sandbox .. "/Completion.java"
    fn.writefile({ "class Completion {", "    int compteur;", "    void test() {",
        "        ", "        // ", "        compteur.", "    }", "}" }, path)
    cmd("edit! " .. fn.fnameescape(path))
    check("java", vim.bo.filetype, "détection Java")
    api.nvim_win_set_cursor(0, { 4, 0 })
    local opts = vim.o.completeopt
    send("Aco")
    until_true("menu Java", function() return fn.pumvisible() == 1 end)
    check("        co", api.nvim_get_current_line(), "aucune insertion automatique en Java")
    check(-1, fn.complete_info({ "selected" }).selected, "aucune présélection Java")
    check(opts, vim.o.completeopt, "options Java conservées")
    send("mp<C-n><C-y><Esc>")
    check("        compteur", api.nvim_get_current_line(), "validation de l’identifiant Java")

    api.nvim_win_set_cursor(0, { 4, 0 })
    send("A; ret")
    until_true("mot-clé Java", function() return fn.pumvisible() == 1 end)
    send("<C-n><C-y><Esc>")
    check("        compteur; return", api.nvim_get_current_line(), "validation du mot-clé Java")

    for _, row in ipairs({ 5, 6 }) do
        api.nvim_win_set_cursor(0, { row, 0 })
        send("Aco")
        check(0, fn.pumvisible(), "aucun menu Java dans un commentaire ou après un point")
        send("<Esc>")
    end
    vim.g.zsh_bootstrap_java_completion = false
    api.nvim_win_set_cursor(0, { 4, 0 })
    send("A co")
    check(0, fn.pumvisible(), "désactivation du menu Java")
    send("<Esc>")
    vim.g.zsh_bootstrap_java_completion = nil
    cmd("buffer! " .. previous)
    print("OK — complétion Java, mots-clés, filtre, validation et contexte")
end

local function smoke_shell_snippets()
    local previous = api.nvim_get_current_buf()
    local path = sandbox .. "/shell-snippets.sh"
    fn.writefile({ "#!/bin/bash", "  ", "echo fin" }, path)
    cmd("edit! " .. fn.fnameescape(path))
    vim.bo.shiftwidth, vim.bo.expandtab, vim.bo.softtabstop = 2, true, 2
    local ns = api.nvim_get_namespaces()["zsh-bootstrap/shell-snippets"]
    local function marks()
        return api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })
    end

    api.nvim_win_set_cursor(0, { 2, 0 })
    send("Afor")
    until_true("aperçu du bloc for", function() return #marks() == 1 end)
    check("  for", api.nvim_get_current_line(), "aperçu sans modification")
    if fn.has("nvim-0.10") == 1 then
        local details = marks()[1][4]
        check(" element in liste; do", details.virt_text[1][1], "fin de ligne affichée en gris")
        check("  done", details.virt_lines[2][1][1], "fin du bloc affichée en gris")
    end
    send("<Tab>")
    local first = "  for element in "
    check({ 2, #first }, api.nvim_win_get_cursor(0), "curseur à l’emplacement de la liste")
    check({ "#!/bin/bash", first .. "; do", "    :", "  done", "echo fin" },
        api.nvim_buf_get_lines(0, 0, -1, false), "bloc inséré sans écraser la suite")
    check({}, marks(), "aperçu retiré après insertion")
    send("a b<Esc>")

    api.nvim_buf_set_lines(0, 1, -1, false, { "" })
    api.nvim_win_set_cursor(0, { 2, 0 })
    send("icase")
    until_true("aperçu du bloc case", function() return #marks() == 1 end)
    send("s")
    until_true("aperçu retiré en continuant la saisie", function() return #marks() == 0 end)
    send("<Esc>")
    check("cases", api.nvim_get_current_line(), "saisie libre")

    api.nvim_buf_set_lines(0, 1, -1, false, { "" })
    api.nvim_win_set_cursor(0, { 2, 0 })
    send("i<Tab>x<Esc>")
    check("  x", api.nvim_get_current_line(), "Tab conserve l’indentation habituelle")
    cmd("buffer! " .. previous)
    print("OK — blocs shell en texte grisé, insertion et comportement de Tab")
end

local function smoke_java_snippets()
    local previous = api.nvim_get_current_buf()
    local path = sandbox .. "/Blocks.java"
    fn.writefile({ "class Blocks {", "  ", "  int ifCount;", "}" }, path)
    cmd("edit! " .. fn.fnameescape(path))
    vim.bo.shiftwidth, vim.bo.expandtab = 2, true
    local ns = api.nvim_get_namespaces()["zsh-bootstrap/shell-snippets"]
    local function expand(trigger)
        api.nvim_buf_set_lines(0, 1, -1, false, { "  ", "  int ifCount;", "}" })
        api.nvim_win_set_cursor(0, { 2, 0 })
        send("A" .. trigger)
        until_true("aperçu Java " .. trigger, function()
            return #api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) == 1
        end)
        check("  " .. trigger, api.nvim_get_current_line(), "aperçu Java sans insertion")
        send("<Tab>")
    end

    expand("if")
    check({ 2, #"  if (" }, api.nvim_win_get_cursor(0), "curseur dans la condition Java")
    check({ "class Blocks {", "  if () {", "    ", "  }", "  int ifCount;", "}" },
        api.nvim_buf_get_lines(0, 0, -1, false), "bloc if Java et indentation")
    send("ready<Esc>")

    expand("while")
    check("  while () {", api.nvim_get_current_line(), "bloc while prioritaire sur le menu Java")
    send("<Esc>")

    expand("foreach")
    check("  for ( : collection) {", api.nvim_get_current_line(), "boucle améliorée")
    send("<Esc>")

    expand("main")
    check("  public static void main(String[] args) {", api.nvim_buf_get_lines(0, 1, 2, false)[1],
        "signature main")
    check({ 3, 4 }, api.nvim_win_get_cursor(0), "curseur dans le corps de main")
    send("<Esc>")
    cmd("buffer! " .. previous)
    print("OK — blocs Java, aperçu, priorité de Tab et position du curseur")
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

    smoke_autopairs()
    smoke_smart_enter()
    smoke_reindent()
    smoke_feedback()
    smoke_shell_completion()
    smoke_java_completion()
    smoke_shell_snippets()
    smoke_java_snippets()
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

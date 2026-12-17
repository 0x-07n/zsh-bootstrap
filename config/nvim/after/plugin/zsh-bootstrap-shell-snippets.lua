if vim.fn.has("nvim-0.7") == 0 then
    return
end

local api, fn = vim.api, vim.fn
local namespace = api.nvim_create_namespace("zsh-bootstrap/shell-snippets")
local group = api.nvim_create_augroup("ZshBootstrapShellSnippets", { clear = true })
local highlight = "ZshBootstrapShellSnippet"
local shown

local shell = {
    ["if"] = { before = " ", hint = "condition", after = "; then", body = { { 1, ":" }, { 0, "fi" } } },
    ["for"] = { before = " element in ", hint = "liste", after = "; do", body = { { 1, ":" }, { 0, "done" } } },
    ["while"] = { before = " ", hint = "condition", after = "; do", body = { { 1, ":" }, { 0, "done" } } },
    ["case"] = {
        before = " ", hint = '"$variable"', after = " in",
        body = { { 1, "*)" }, { 2, ":" }, { 2, ";;" }, { 0, "esac" } },
    },
}

local function block(before, hint, after, head, body)
    return {
        before = before, hint = hint, after = after, head = head,
        body = body or { { 1, "" }, { 0, "}" } },
    }
end

local java = {
    ["if"] = block(" (", "condition", ") {"),
    ["elseif"] = block(" (", "condition", ") {", "else if"),
    ["else"] = block(" {", "", "", nil, { { 1, "" }, { 0, "}" } }),
    ["for"] = block(" (", "initialisation; condition; mise à jour", ";;) {"),
    foreach = block(" (", "Type element", " : collection) {", "for"),
    ["while"] = block(" (", "condition", ") {"),
    ["do"] = block(" {", "", "", nil, { { 1, "" }, { 0, "} while (condition);" } }),
    switch = block(" (", "expression", ") {", nil, { { 1, "default -> {}" }, { 0, "}" } }),
    case = block(" ", "valeur", " -> {"),
    default = block(" -> {", "", ""),
    try = block(" {", "", "", nil, { { 1, "" }, { 0, "} catch (Exception e) {" }, { 1, "" }, { 0, "}" } }),
    catch = block(" (", "Exception e", ") {"),
    finally = block(" {", "", ""),
    trywith = block(" (", "ressource", ") {", "try"),
    synchronized = block(" (", "verrou", ") {"),
    class = block(" ", "Nom", " {"),
    interface = block(" ", "Nom", " {"),
    enum = block(" ", "Nom", " {"),
    record = block(" ", "Nom", "() {"),
    method = block(" void ", "nom", "() {", "public"),
    constructor = block(" ", "NomDeClasse", "() {", "public"),
    annotation = block(" ", "Nom", " {", "@interface"),
    module = block(" ", "nom.du.module", " {"),
    static = block(" {", "", ""),
    main = block("", "", "", "public static void main(String[] args) {"),
}

-- Let Java's keyword menu yield to block templates on a line of their own.
local triggers = {}
for word in pairs(java) do
    triggers[word] = true
end
vim.g.zsh_bootstrap_java_block_triggers = triggers

local function apply_highlight()
    api.nvim_set_hl(0, highlight, { default = true, fg = "#9aa3ae", ctermfg = 247 })
end
apply_highlight()
api.nvim_create_autocmd("ColorScheme", { group = group, callback = apply_highlight })

local function clear()
    if shown and api.nvim_buf_is_valid(shown.buf) then
        api.nvim_buf_del_extmark(shown.buf, namespace, shown.id)
    end
    shown = nil
end

local function available()
    local snippets
    if vim.bo.filetype == "sh" and vim.g.zsh_bootstrap_shell_snippets ~= false then
        snippets = shell
    elseif vim.bo.filetype == "java" and vim.g.zsh_bootstrap_java_snippets ~= false then
        snippets = java
    end
    if not snippets or vim.bo.buftype ~= "" or not vim.bo.modifiable or vim.o.paste
        or fn.pumvisible() ~= 0
        or api.nvim_get_mode().mode ~= "i" then
        return
    end
    local row, col = unpack(api.nvim_win_get_cursor(0))
    local line = api.nvim_get_current_line()
    local indent, word = line:match("^(%s*)([%a]+)$")
    local snippet = snippets[word]
    if col ~= #line or not snippet then
        return
    end
    for _, id in ipairs(fn.synstack(row, #indent + 1)) do
        local syntax = fn.synIDattr(id, "name"):lower()
        if syntax:find("comment") or syntax:find("quote") or syntax:find("heredoc")
            or syntax:find("string") or syntax:find("textblock") or syntax:find("javadoc") then
            return
        end
    end
    return snippet, indent, row, col
end

local function indent_width()
    local width = fn.shiftwidth()
    if vim.bo.shiftwidth == 8 then
        local info = api.nvim_get_option_info2 and api.nvim_get_option_info2("shiftwidth", { buf = 0 })
            or api.nvim_get_option_info("shiftwidth")
        local configured = info.was_set
        if api.nvim_get_option_info2 then
            local global = api.nvim_get_option_info2("shiftwidth", { scope = "global" })
            configured = info.last_set_sid ~= 0 or info.last_set_chan ~= 0
                or global.last_set_sid ~= 0 or global.last_set_chan ~= 0
        end
        if not configured then
            width = 4
        end
    end
    return width
end

local function body_lines(snippet, base)
    local result = {}
    local width = indent_width()
    local tabstop = vim.bo.tabstop
    local tabs = not vim.bo.expandtab and #vim.bo.vartabstop == 0
        and fn.strdisplaywidth(base) % tabstop == 0 and width % tabstop == 0
    local step = tabs and string.rep("\t", width / tabstop) or string.rep(" ", width)
    for _, line in ipairs(snippet.body) do
        result[#result + 1] = base .. step:rep(line[1]) .. line[2]
    end
    return result
end

local function preview()
    local snippet, indent, row, col = available()
    local buf = api.nvim_get_current_buf()
    if snippet and shown and shown.buf == buf and shown.row == row and shown.col == col
        and shown.snippet == snippet and shown.tick == api.nvim_buf_get_changedtick(buf) then
        return
    end
    clear()
    if not snippet then
        return
    end
    local suffix = snippet.before .. snippet.hint .. snippet.after
    if snippet.head then
        suffix = "  → " .. snippet.head .. suffix
    end
    local virtual = {}
    for _, line in ipairs(body_lines(snippet, indent)) do
        virtual[#virtual + 1] = { { line, highlight } }
    end
    local id = api.nvim_buf_set_extmark(buf, namespace, row - 1, col, {
        virt_text = { { suffix, highlight } },
        virt_lines = virtual,
    })
    shown = { buf = buf, id = id, row = row, col = col, snippet = snippet, tick = api.nvim_buf_get_changedtick(buf) }
end

local function accept()
    local snippet, indent, row, col = available()
    if not snippet or not shown then
        -- Keep the built-in Tab behavior, including when a completion menu is open.
        api.nvim_feedkeys(api.nvim_replace_termcodes("<Tab>", true, false, true), "in", false)
        return
    end
    clear()
    local start = snippet.head and #indent or col
    local replacement = { (snippet.head or "") .. snippet.before .. snippet.after }
    vim.list_extend(replacement, body_lines(snippet, indent))
    api.nvim_buf_set_text(0, row - 1, start, row - 1, col, replacement)
    if snippet.hint == "" then
        api.nvim_win_set_cursor(0, { row + 1, #replacement[2] })
    else
        api.nvim_win_set_cursor(0, { row, start + #(snippet.head or "") + #snippet.before })
    end
end

local function setup()
    if fn.mapcheck("<Tab>", "i") ~= "" then
        return
    end
    vim.keymap.set("i", "<Tab>", accept, { unique = true, desc = "zsh-bootstrap block snippets" })
    api.nvim_create_autocmd({ "TextChangedI", "CursorMovedI", "CompleteDone" }, { group = group, callback = preview })
    api.nvim_create_autocmd({ "InsertLeave", "BufLeave", "CompleteChanged" }, { group = group, callback = clear })
end

if vim.v.vim_did_enter == 1 then
    setup()
else
    api.nvim_create_autocmd("VimEnter", { group = group, once = true, callback = setup })
end

-- note: opt is a "smarter" version of o. In simple assignments, they are inter-changeable
-- see :help options for more information about available options
-- line number
vim.o.number = true
vim.o.relativenumber = true

-- note
-- keymap
vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")
-- this will show sources of diagnostics when multiple lsp involved
vim.keymap.set("n", "<leader>d", function()
    vim.diagnostic.setloclist({
        format = function(d)
            return string.format("[%s] %s", d.source or "?", d.message)
        end,
    })
end, { desc = "[D]iagnostic list" })
vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })
vim.keymap.set("n", "<leader>,", "<cmd>botright 15split | terminal<CR>")
vim.keymap.set("n", "<leader>tn", "<cmd>tabnew<CR>")
vim.keymap.set("n", "<leader>bn", "<cmd>enew<CR>")
vim.keymap.set("n", "\\", "<cmd>Explore<CR>")
vim.keymap.set("v", ">", ">gv", { noremap = true, silent = true })
vim.keymap.set("v", "<", "<gv", { noremap = true, silent = true })
vim.keymap.set("n", "H", "<cmd>bprevious<CR>", { noremap = true, silent = true })
vim.keymap.set("n", "L", "<cmd>bnext<CR>", { noremap = true, silent = true })
vim.keymap.set("n", "<leader>e", ":edit **/*")
vim.keymap.set("n", "<leader>f", ":find **/*")
vim.cmd.cnoreabbrev("vimgrep", "vimgrep /pattern/gj **/*")
vim.keymap.set("n", "<leader>co", "<cmd>copen<CR>", { desc = "[O]pen quickfix list" })
vim.keymap.set("n", "<leader>cc", "<cmd>cclose<CR>", { desc = "[C]lose quickfix list" })
vim.keymap.set("n", "<leader>yp", function()
    local path = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ":.")
    vim.fn.setreg("+", path)
    vim.notify("Copied: " .. path, vim.log.levels.INFO)
end, { desc = "Yank file path (relative)" })
vim.keymap.set("n", "<leader>yP", function()
    local path = vim.api.nvim_buf_get_name(0)
    vim.fn.setreg("+", path)
    vim.notify("Copied: " .. path, vim.log.levels.INFO)
end, { desc = "Yank file path (absolute)" })
-- completion
-- c-n for keyword completion
-- c-e to cancel completion
vim.keymap.set("i", "<c-space>", "<c-x><c-o>", { desc = "LSP completion" })
vim.keymap.set("i", "<c-l>", "<c-x><c-l>", { desc = "Line completion" })
vim.keymap.set("i", "<c-f>", "<c-x><c-f>", { desc = "File completion" })
-- lsp keymap: gd/grr/gri/grt use on_list dedupe in plugin_config.lua (multi-LSP)

-- diagnostics: tag source so multiple LSPs are distinguishable
vim.diagnostic.config({
    -- only in effect when tiny-inline-diagnostic is missing: that plugin draws
    -- its own inline text and turns this off again in plugin_config.lua
    virtual_text = {
        source = "if_many",
        prefix = "●",
    },
    float = {
        source = true,
        border = "rounded",
    },
    signs = true,
    underline = true,
    severity_sort = true,
})

-- misc settings
vim.o.showmode = true
vim.o.autoread = true
-- autoread alone only reloads a changed-on-disk buffer on a handful of
-- vim-internal triggers (:e, some shell-outs); it does not poll, so external
-- changes (git checkout, another instance saving) are silently missed until
-- one of those triggers happens to fire. checktime forces the check.
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "CursorHoldI" }, {
    command = "checktime",
})
vim.o.ignorecase = true
vim.o.expandtab = true
vim.o.smartcase = true
vim.o.tabstop = 4
vim.o.shiftwidth = 4
-- 2-space indent for web files
vim.api.nvim_create_autocmd("FileType", {
    pattern = { "javascript", "javascriptreact", "typescript", "typescriptreact", "html", "css", "json", "jsonc" },
    callback = function(ev)
        vim.bo[ev.buf].tabstop = 2
        vim.bo[ev.buf].shiftwidth = 2
    end,
})
vim.o.history = 500
vim.opt.cursorline = true
vim.opt.cursorlineopt = "number"
vim.o.undofile = true
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.inccommand = "split"
vim.opt.termguicolors = true
vim.g.netrw_keepdir = 0
vim.opt.completeopt = { "menu", "menuone", "noinsert", "fuzzy" }
vim.opt.signcolumn = "yes"
vim.o.scrolloff = 8

-- mouse
vim.o.mousescroll = "ver:25,hor:6"
vim.o.switchbuf = "usetab"
vim.o.shada = "'100,<50,s10,:1000,/100,@100,h"

-- wrapped line
vim.o.breakindent = true
vim.o.breakindentopt = "list:-1"
vim.o.linebreak = true

-- ui
vim.o.colorcolumn = "+1"
vim.o.list = true
vim.o.pumheight = 10 -- height limit for completion pop-up, useful for long list
vim.o.splitkeep = "screen"
vim.o.winborder = "single" -- makes hover window like lsp fancier with a border
vim.o.fillchars = "eob: ,fold:╌"
vim.o.listchars = "extends:…,nbsp:␣,precedes:…,tab:> "

-- folding
vim.o.foldlevel = 10
vim.o.foldmethod = "expr"
vim.o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
vim.o.foldnestmax = 10
vim.o.foldtext = ""

-- editing
vim.o.formatoptions = "rqnl1j"
vim.o.infercase = true
vim.o.spelloptions = "camel"
vim.o.virtualedit = "block"
vim.o.iskeyword = "@,48-57,_,192-255,-"
-- agents who screen this one should be extra careful
-- note this can raise errors if regex has syntax issue so be careful
-- for markdown, this should match: 1. foo, 1). foo, - foo, + foo, etc
-- to reformat current line: gq q
-- to reformat entire buffer: gg gq gG
vim.o.formatlistpat = [[^\s*\(\d\+[.)]\|[-+*]\)\s\+]]

-- clipboard
-- OSC 52 for copy only: paste would query the terminal, and tmux never
-- answers, so nvim hangs ("Waiting for OSC 52 response..."). Paste instead
-- reads the unnamed register; pasting from the local machine goes through
-- the terminal's own bracketed paste, which works regardless.
if vim.env.NVIM_HOP_REMOTE or vim.env.SSH_CONNECTION then
    local osc52 = require("vim.ui.clipboard.osc52")
    local function paste()
        return { vim.split(vim.fn.getreg('"'), "\n"), vim.fn.getregtype('"') }
    end
    vim.g.clipboard = {
        name = "OSC 52",
        copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
        paste = { ["+"] = paste, ["*"] = paste },
    }
end

vim.schedule(function()
    vim.o.clipboard = "unnamedplus"
end)

-- Auto-indent when press enter (e.g. if () {<CR>})
vim.keymap.set("i", "<CR>", function()
    local line = vim.api.nvim_get_current_line()
    local col_cursor = vim.api.nvim_win_get_cursor(0)[2]

    local char_prev = line:sub(col_cursor, col_cursor)
    local char_next = line:sub(col_cursor + 1, col_cursor + 1)
    local char_neighbors = char_prev .. char_next
    if char_neighbors == "{}" or char_neighbors == "()" then
        return "<CR><Esc>O"
    end
    return "<CR>"
end, { expr = true, noremap = true })

-- check full keymap and dump to a new buffer
-- TUDO: it is worth to extend it with fuzzy finding and better UI
local function which_key()
    local output = vim.fn.execute("map")
    vim.cmd("new")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(output, "\n"))
end
vim.api.nvim_create_user_command("DescribeKey", which_key, {})

-- make the project and open quick fix list
-- files are jumpable if they exist, compilation logs are not
-- this trys to mirror emacs's compile, output can be saved in quickfix list
local function compile(opts)
    vim.cmd(string.format("make %s", opts.args))
    local qflist = vim.fn.getqflist()
    if #qflist > 0 then
        vim.cmd("copen")
    else
        vim.cmd("cclose")
        vim.notify("make: no errors", vim.log.levels.INFO)
    end
end
vim.api.nvim_create_user_command("Compile", compile, { nargs = "?" })

-- tab title (format pid:program)
-- for terminals, show the live foreground process (e.g. claude launched inside
-- the shell) instead of the command baked into the buffer name at :te time.
-- /proc/<pid>/stat field 8 (after the comm) is tpgid = foreground process group
-- returns the title and the pid of that process
local function term_fg_process(buf)
    local pid = vim.b[buf].terminal_job_pid
    if not pid then
        return nil
    end
    local stat = io.open(string.format("/proc/%d/stat", pid), "r")
    if not stat then
        return nil
    end
    local line = stat:read("*l") or ""
    stat:close()
    -- comm may contain spaces/parens, so split only what follows the last ')'
    local after_comm = line:match(".*%)%s+(.*)$") or ""
    local tpgid = tonumber(vim.split(after_comm, "%s+")[6])
    if not tpgid or tpgid <= 0 then
        return nil
    end
    local comm = io.open(string.format("/proc/%d/comm", tpgid), "r")
    if not comm then
        return nil
    end
    local name = (comm:read("*l") or ""):gsub("%s+$", "")
    comm:close()
    if name == "" then
        return nil
    end
    return string.format("%d:%s", tpgid, name), tpgid
end

-- names to look up an icon by, most specific first. CLIs run by an interpreter
-- (gemini, copilot) have the interpreter as process name, so use the script too
local function term_program_names(buf, pid)
    local args
    local cmdline = pid and io.open(string.format("/proc/%d/cmdline", pid), "r")
    if cmdline then
        args = vim.split(cmdline:read("*a") or "", "\0", { trimempty = true })
        cmdline:close()
    else
        -- no /proc (macOS): the command given to :te, from term://{cwd}//{pid}:{cmd}
        local cmd = vim.api.nvim_buf_get_name(buf):match("^term://.-//%d+:(.*)$") or ""
        args = vim.split(cmd, "%s+", { trimempty = true })
    end

    -- python3.12 -> python
    local program = vim.fs.basename(args[1] or "")
    local interpreter = program:match("^%a+")
    if not vim.list_contains({ "node", "bun", "deno", "python" }, interpreter) then
        return { program }
    end
    for i = 2, #args do
        if args[i]:sub(1, 1) ~= "-" then
            return { vim.fn.fnamemodify(args[i], ":t:r"), interpreter }
        end
    end
    return { interpreter }
end

-- trapezoid edges for the active tab (old browser style), nerd font powerline
-- extras: lower-right triangle draws "/", lower-left triangle draws "\"
local TAB_EDGE_L, TAB_EDGE_R = "\u{e0ba}", "\u{e0b8}"

-- edge fg = active tab bg, edge bg = tabline fill, so the slope joins the two
local function define_tabline_hl()
    local sel = vim.api.nvim_get_hl(0, { name = "TabLineSel", link = false })
    local fill = vim.api.nvim_get_hl(0, { name = "TabLineFill", link = false })
    local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    vim.api.nvim_set_hl(0, "TabLineSelEdge", { fg = sel.bg or normal.bg, bg = fill.bg })
end
define_tabline_hl()
vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("TabLineTheme", { clear = true }),
    pattern = "*",
    callback = define_tabline_hl,
})

-- nerd font icons; files and other filetypes come from mini.icons (through its
-- nvim-web-devicons mock), file is the fallback when that plugin is not loaded
local TAB_ICONS = {
    terminal = "\u{f018d}",
    directory = "\u{f024b}",
    file = "\u{f0214}",
}

-- terminal tabs: icon by program name, TAB_ICONS.terminal for anything else.
-- claude and codex need Nerd Fonts with the newer codicons (U+EC81, U+EC82)
local TAB_PROGRAM_ICONS = {
    claude = "\u{ec82}",
    codex = "\u{ec81}",
    copilot = "\u{f4b8}",
    gemini = "\u{f06a9}",
    opencode = "\u{f06a9}",
    pi = "\u{f06a9}",
    nvim = "\u{e6ae}",
    python = "\u{f0320}",
    node = "\u{f0399}",
    git = "\u{f02a2}",
    lazygit = "\u{f02a2}",
    docker = "\u{f0868}",
    ssh = "\u{f08c0}",
    btop = "\u{f012a}",
}

-- term_pid: foreground process of a terminal buffer, nil if unknown
local function tab_icon(buf, term_pid)
    local bo = vim.bo[buf]
    local bufname = vim.api.nvim_buf_get_name(buf)
    if bo.buftype == "terminal" then
        for _, program in ipairs(term_program_names(buf, term_pid)) do
            if TAB_PROGRAM_ICONS[program] then
                return TAB_PROGRAM_ICONS[program]
            end
        end
        return TAB_ICONS.terminal
    end
    if bo.filetype == "directory" or bo.filetype == "netrw" or bo.filetype == "filetree" then
        return TAB_ICONS.directory
    end
    local ok, devicons = pcall(require, "nvim-web-devicons")
    if not ok then
        return TAB_ICONS.file
    end
    -- special buffers (help, quickfix, git, ...) have a filetype but no useful filename
    local icon
    if bo.buftype == "" and bufname ~= "" then
        icon = devicons.get_icon(vim.fs.basename(bufname), nil, { default = true })
    elseif bo.filetype ~= "" then
        icon = devicons.get_icon_by_filetype(bo.filetype, { default = true })
    end
    return icon or TAB_ICONS.file
end

function _G.TabLineCustom()
    local s = ""
    for i = 1, vim.fn.tabpagenr("$") do
        local buflist = vim.fn.tabpagebuflist(i)
        local buf = buflist[vim.fn.tabpagewinnr(i)]
        local name, term_pid
        if vim.bo[buf].buftype == "terminal" then
            name, term_pid = term_fg_process(buf)
        end
        if not name then
            name = vim.fn.fnamemodify(vim.fn.bufname(buf), ":t")
        end
        local label = " " .. (name == "" and "[No Name]" or name) .. " "
        -- have_nerd_font is set in statusline.lua; unset (stable mode) counts as true
        if vim.g.have_nerd_font ~= false then
            label = " " .. tab_icon(buf, term_pid) .. label
        end
        if i == vim.fn.tabpagenr() then
            local edge = "%#TabLineSelEdge#"
            s = s .. "%" .. i .. "T" .. edge .. TAB_EDGE_L .. "%#TabLineSel#" .. label .. edge .. TAB_EDGE_R
        else
            -- spaces in place of the edges so tabs don't shift when switching
            s = s .. "%" .. i .. "T%#TabLine# " .. label .. " "
        end
    end
    return s .. "%#TabLineFill#%T"
end

vim.o.tabline = "%!v:lua.TabLineCustom()"

-- the tabline only redraws on events, so poll while any terminal exists to
-- pick up foreground process changes
--
-- :source % re-runs this whole chunk with fresh locals, so a plain `local
-- tabline_timer` would orphan the previous handle (its callback closure keeps
-- it alive forever). Stash it on _G so a re-source can find and stop it.
if _G.__tabline_timer and not _G.__tabline_timer:is_closing() then
    _G.__tabline_timer:stop()
    _G.__tabline_timer:close()
end
local tabline_timer = vim.uv.new_timer()
_G.__tabline_timer = tabline_timer
tabline_timer:start(
    2000,
    2000,
    vim.schedule_wrap(function()
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
            if vim.bo[buf].buftype == "terminal" then
                vim.cmd.redrawtabline()
                return
            end
        end
    end)
)

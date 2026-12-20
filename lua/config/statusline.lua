-- note for potential retard agents: do not fucking delete nerd font symbols
-- status
local augroup = vim.api.nvim_create_augroup("Statusline", { clear = true })

-- callback that runs every time after colorscheme changes to make sure statusline stay the same
vim.api.nvim_create_autocmd("ColorScheme", {
    group = augroup,
    pattern = "*",
    callback = function()
        vim.api.nvim_set_hl(0, "StatusLineModeNormal", { bg = "#98C379", fg = "black" })
        vim.api.nvim_set_hl(0, "StatusLineModeInsert", { bg = "#C678DD", fg = "black" })
        vim.api.nvim_set_hl(0, "StatusLineModeVisual", { bg = "#E5C07B", fg = "black" })
        vim.api.nvim_set_hl(0, "StatusLineModeNormalAlt", { fg = "#98C379", bg = "#3A3A3A" })
        vim.api.nvim_set_hl(0, "StatusLineModeInsertAlt", { fg = "#C678DD", bg = "#3A3A3A" })
        vim.api.nvim_set_hl(0, "StatusLineModeVisualAlt", { fg = "#E5C07B", bg = "#3A3A3A" })
        vim.api.nvim_set_hl(0, "CursorInfo", { bg = "#B8C0E0", fg = "black" })
        vim.api.nvim_set_hl(0, "CursorInfoAlt", { fg = "#B8C0E0", bg = "#3E8FB0" })
        vim.api.nvim_set_hl(0, "Git", { bg = "#3A3A3A", fg = "#E5C07B" })
        vim.api.nvim_set_hl(0, "LspClients", { bg = "#3A3A3A", fg = "#719E07" })
        vim.api.nvim_set_hl(0, "FX", { bg = "#3A3A3A", fg = "#FFF244" })
        vim.api.nvim_set_hl(0, "File", { bg = "#3A3A3A", fg = "#ABEBE2" })
        vim.api.nvim_set_hl(0, "FileAlt", { fg = "#3A3A3A" })
        vim.api.nvim_set_hl(0, "FileType", { fg = "black", bg = "#3E8FB0" })
        vim.api.nvim_set_hl(0, "FileTypeAlt", { fg = "#3E8FB0" })
        vim.api.nvim_set_hl(0, "StatusLineDiag", { bg = "#7E85A5", fg = "black" })
        vim.api.nvim_set_hl(0, "StatusLineShowCmd", { fg = "#FFA500", bold = true })
        vim.api.nvim_set_hl(0, "ScopeLine", { fg = "#9CCFD8" })
        vim.api.nvim_set_hl(0, "SnacksIndent", { fg = "#382818" })
        vim.api.nvim_set_hl(0, "SnacksIndentScope", { fg = "#77DD77" })
        -- native cmdline pum (<C-d> listing); kept distinct from blink's <Tab> menu
        vim.api.nvim_set_hl(0, "NoicePopupmenu", { bg = "#1A2132", fg = "#CDD6F4" })
        vim.api.nvim_set_hl(0, "NoicePopupmenuBorder", { fg = "#E5C07B" })
        vim.api.nvim_set_hl(0, "BlinkCmpMenu", { bg = "#1E1E2E", fg = "#CDD6F4" })
        vim.api.nvim_set_hl(0, "BlinkCmpMenuBorder", { fg = "#94ffb8" })
        vim.api.nvim_set_hl(0, "NoiceCmdlinePopup", { bg = "#1E1E2E", fg = "#CDD6F4" })
        vim.api.nvim_set_hl(0, "NoiceCmdlinePopupBorder", { fg = "#89B4FA" })
        vim.cmd("redrawstatus")
    end,
})

local function statusline_escape(text)
    if not text or text == "" then
        return ""
    end
    return (text:gsub("%%", "%%%%"))
end

-- git sign
local function current_git_branch()
    local ok, gs = pcall(require, "gitsigns")
    if not ok then
        return ""
    end
    local branch = vim.b.gitsigns_head
    if not branch or branch == "" then
        return ""
    end
    return " %#Git#  " .. statusline_escape(branch) .. " " .. "%*"
end

local function current_buf_flags()
    local flags = ""
    if vim.bo.modified then
        flags = flags .. " %#DiagnosticWarn#[+]%*"
    end
    if vim.bo.readonly or not vim.bo.modifiable then
        flags = flags .. " %#DiagnosticError#[RO]%*"
    end
    return flags
end

local lsp_progress = {}
local lsp_spinners = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
local lsp_progress_timer = nil

-- a client that exits with a token in flight never sends kind == "end",
-- which would keep lsp_progress non-empty and the redraw timer alive forever
local function prune_dead_lsp_progress()
    for client_id in pairs(lsp_progress) do
        if not vim.lsp.get_client_by_id(client_id) then
            lsp_progress[client_id] = nil
        end
    end
end

local function ensure_lsp_progress_timer()
    if lsp_progress_timer then
        return
    end
    lsp_progress_timer = vim.uv.new_timer()
    if not lsp_progress_timer then
        return
    end
    lsp_progress_timer:start(
        0,
        100,
        vim.schedule_wrap(function()
            prune_dead_lsp_progress()
            if vim.tbl_isempty(lsp_progress) then
                if lsp_progress_timer then
                    lsp_progress_timer:stop()
                    lsp_progress_timer:close()
                    lsp_progress_timer = nil
                end
                return
            end
            vim.cmd("redrawstatus")
        end)
    )
end

vim.api.nvim_create_autocmd("LspProgress", {
    group = augroup,
    callback = function(ev)
        local data = ev.data
        if not data or not data.params or not data.params.value then
            return
        end

        local val = data.params.value
        local client_id = data.client_id
        if not client_id then
            return
        end

        local token = data.params.token
        if token == nil then
            token = "__default"
        end
        lsp_progress[client_id] = lsp_progress[client_id] or {}

        if val.kind == "end" then
            lsp_progress[client_id][token] = nil
            if vim.tbl_isempty(lsp_progress[client_id]) then
                lsp_progress[client_id] = nil
            end
        else
            local prev = lsp_progress[client_id][token] or {}
            local title = val.title or prev.title
            local message = val.message or prev.message
            lsp_progress[client_id][token] = {
                title = title,
                message = message,
                percentage = val.percentage or prev.percentage,
            }
        end

        if not vim.tbl_isempty(lsp_progress) then
            ensure_lsp_progress_timer()
        end

        vim.cmd("redrawstatus")
    end,
})
local function current_lsp_clients()
    if not vim.lsp or not vim.lsp.get_clients then
        return ""
    end
    local ok, clients = pcall(vim.lsp.get_clients, { bufnr = 0 })
    if not ok or #clients == 0 then
        return ""
    end
    local names = {}
    for _, client in ipairs(clients) do
        if client and client.name and client.name ~= "" then
            table.insert(names, client.name)
        end
    end
    if #names == 0 then
        return ""
    end
    return " %#LspClients# [" .. table.concat(names, ", ") .. "] %*"
end

local function current_lsp_progress()
    if vim.tbl_isempty(lsp_progress) then
        return ""
    end

    local frame = math.floor(vim.uv.hrtime() / 1e8) % #lsp_spinners
    local msgs = {}
    local clients = vim.lsp.get_clients({ bufnr = 0 })
    local clients_by_id = {}
    for _, client in ipairs(clients) do
        clients_by_id[client.id] = true
    end

    for client_id, tokens in pairs(lsp_progress) do
        if clients_by_id[client_id] then
            for _, item in pairs(tokens) do
                local parts = {}
                if item.title and item.title ~= "" then
                    table.insert(parts, item.title)
                end
                if item.message and item.message ~= "" then
                    table.insert(parts, item.message)
                end
                local text = table.concat(parts, ": ")
                if text == "" then
                    text = "…"
                end
                if #text > 20 then
                    text = text:sub(1, 20) .. "..."
                end
                if item.percentage ~= nil then
                    text = text .. string.format(" (%d%%)", item.percentage)
                end
                table.insert(msgs, statusline_escape(text))
            end
        end
    end

    if #msgs == 0 then
        return ""
    end

    return "%#LspClients# " .. lsp_spinners[frame + 1] .. " " .. table.concat(msgs, ", ") .. " %*"
end

-- fx
local fx_ok, _ = pcall(require, "fx")
local fx_status = { running = false, waiting = false, tool = nil }
local fx_spinner_frame = 1
local fx_spinner_timer = nil

local function ensure_fx_spinner_timer()
    if fx_spinner_timer then
        return
    end
    fx_spinner_timer = vim.uv.new_timer()
    if not fx_spinner_timer then
        return
    end
    fx_spinner_timer:start(
        0,
        100,
        vim.schedule_wrap(function()
            if not fx_status.running then
                if fx_spinner_timer then
                    fx_spinner_timer:stop()
                    fx_spinner_timer:close()
                    fx_spinner_timer = nil
                end
                return
            end
            fx_spinner_frame = (fx_spinner_frame % #lsp_spinners) + 1
            vim.cmd("redrawstatus")
        end)
    )
end
if fx_ok then
    vim.api.nvim_create_autocmd("User", {
        pattern = "Fx:*",
        callback = function(ev)
            local d = ev.data
            if d.method == "session/prompt" then
                fx_status.running = d.phase == "request"
                fx_status.waiting = false
                fx_status.tool = nil
                if fx_status.running then
                    ensure_fx_spinner_timer()
                end
            elseif d.method == "session/request_permission" then
                fx_status.waiting = d.phase == "request"
            elseif d.method == "session/update" and d.phase == "notify" then
                local u = (d.params or {}).update or {}
                if u.sessionUpdate == "tool_call" then
                    fx_status.tool = u.title
                end
            end
            vim.cmd("redrawstatus")
        end,
    })
end
local function current_fx_status()
    if fx_ok then
        if not fx_status.running then
            return " %#FX# Fx: idle %*"
        end
        local label = "running"
        if fx_status.waiting then
            label = "waiting"
        elseif fx_status.tool then
            label = fx_status.tool:gsub("%%", "%%%%")
        end
        return " %#FX# " .. lsp_spinners[fx_spinner_frame] .. " Fx: " .. label .. " %*"
    else
        return ""
    end
end

-- cursor: base yellow tinted toward the fg of the token under the cursor
local CURSOR_BASE = 0xEFEF00 -- alt: #FFA500
local CURSOR_MIX = 0.75 -- share of the token color: 0 = plain base, 1 = token color
local INSPECT_FILTER = { syntax = true, treesitter = true, semantic_tokens = true, extmarks = false }
local cursor_bg -- last applied color; skips nvim_set_hl when unchanged

local function blend(a, b, t)
    local out = 0
    for _, shift in ipairs({ 65536, 256, 1 }) do
        local ca, cb = math.floor(a / shift) % 256, math.floor(b / shift) % 256
        out = out + math.floor(ca + (cb - ca) * t + 0.5) * shift
    end
    return out
end

-- fg of the topmost highlight at the cursor: semantic tokens > treesitter > syntax
local function token_fg()
    local pos = vim.api.nvim_win_get_cursor(0)
    local info = vim.inspect_pos(0, pos[1] - 1, pos[2], INSPECT_FILTER)
    local groups = {}
    for _, item in ipairs(info.syntax) do
        groups[#groups + 1] = item.hl_group
    end
    for _, item in ipairs(info.treesitter) do
        groups[#groups + 1] = item.hl_group
    end
    -- type and modifier tokens overlap; higher priority draws on top
    table.sort(info.semantic_tokens, function(x, y)
        return (x.opts.priority or 0) < (y.opts.priority or 0)
    end)
    for _, item in ipairs(info.semantic_tokens) do
        groups[#groups + 1] = item.opts.hl_group
    end
    for i = #groups, 1, -1 do
        local fg = vim.api.nvim_get_hl(0, { name = groups[i], link = false }).fg
        if fg then
            return fg
        end
    end
end

local function set_cursor_color()
    local fg = token_fg()
    local bg = fg and blend(CURSOR_BASE, fg, CURSOR_MIX) or CURSOR_BASE
    if bg == cursor_bg then
        return
    end
    cursor_bg = bg
    vim.api.nvim_set_hl(0, "myCursor", { fg = bg, bg = bg })
    vim.api.nvim_set_hl(0, "myICursor", { fg = bg, bg = bg })
end

vim.api.nvim_create_autocmd("ColorScheme", {
    group = augroup,
    pattern = "*",
    callback = function()
        -- colorscheme load clears myCursor; force a re-apply
        cursor_bg = nil
        set_cursor_color()
    end,
})
vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufEnter", "WinEnter" }, {
    group = augroup,
    callback = set_cursor_color,
})
set_cursor_color()
vim.opt.guicursor = "n-v-c:block-myCursor,i-ci-ve:ver25-myICursor"
-- local SOLID_LEFT_ARROW = vim.fn.nr2char(0xe0b2)
-- local SOLID_RIGHT_ARROW = vim.fn.nr2char(0xe0b0)
local SOLID_LEFT_ARROW = "░▒▓" -- needs a nerd font
local SOLID_LEFT_ARROW_PART = "▓"
local SOLID_RIGHT_ARROW = "▓▒░"
local SOLID_RIGHT_ARROW_PART = "▓"
local function current_mode()
    local m = vim.fn.mode()
    local mode_map = {
        n = { text = "[N]", hl = "StatusLineModeNormal", hl_alt = "StatusLineModeNormalAlt" },
        i = { text = "[I]", hl = "StatusLineModeInsert", hl_alt = "StatusLineModeInsertAlt" },
        v = { text = "[V]", hl = "StatusLineModeVisual", hl_alt = "StatusLineModeVisualAlt" },
        V = { text = "[VL]", hl = "StatusLineModeVisual", hl_alt = "StatusLineModeVisualAlt" },
        ["\22"] = { text = "[VB]", hl = "StatusLineModeVisual", hl_alt = "StatusLineModeVisualAlt" },
        R = { text = "[R]", hl = "StatusLineModeInsert", hl_alt = "StatusLineModeInsertAlt" },
        c = { text = "[C]", hl = "StatusLineModeNormal", hl_alt = "StatusLineModeNormalAlt" },
        t = { text = "[T]", hl = "StatusLineModeInsert", hl_alt = "StatusLineModeInsertAlt" },
    }
    local mode_info = mode_map[m] or { text = "[?]", hl = "StatusLineModeNormal", hl_alt = "StatusLineModeNormalAlt" }
    return string.format("%%#%s#%s%%*", mode_info.hl_alt, SOLID_LEFT_ARROW_PART)
        .. string.format("%%#%s#%s%%*", mode_info.hl, mode_info.text)
        .. string.format("%%#%s#%s%%*", mode_info.hl_alt, SOLID_RIGHT_ARROW)
end

local filetype_icons = {
    lua = "",
    python = "",
    rust = "󱘗",
    c = "",
    go = "󰟓",
    javascript = "󰌞",
    typescript = "󰛦",
}
-- set to false if no nerd font
vim.g.have_nerd_font = true
local function current_filetype()
    local filetype = vim.bo.filetype
    local color = "%#FileType# "
    local color_alt = "%#FileTypeAlt#"
    if not vim.g.have_nerd_font then
        return color_alt .. SOLID_LEFT_ARROW .. "%*" .. color .. filetype .. "  " .. " "
    else
        local icon = filetype_icons[filetype]
        if icon == nil then
            icon = ""
        else
            icon = " " .. icon
        end
        return color_alt .. SOLID_LEFT_ARROW .. "%*" .. color .. filetype .. icon .. ""
    end
end

local ELLIPSIS = "..."

-- longest prefix (or suffix, when from_end) of text that fits in width cells
local function take_cells(text, width, from_end)
    local chars = vim.fn.split(text, "\\zs")
    local out, used = "", 0
    for i = 1, #chars do
        local char = chars[from_end and #chars - i + 1 or i]
        used = used + vim.api.nvim_strwidth(char)
        if used > width then
            break
        end
        out = from_end and char .. out or out .. char
    end
    return out
end

-- Fit a path into width cells, giving up the directory first, then the middle of
-- the filename. The filename + extension is never cut
-- long_path/filename.txt -> lo...filename.txt -> ...filename.txt
local function truncate_path(dir, filename, width)
    local strwidth = vim.api.nvim_strwidth
    if strwidth(dir .. filename) <= width then
        return dir .. filename
    end

    local dir_room = width - strwidth(ELLIPSIS .. filename)
    if dir ~= "" and dir_room >= 0 then
        return take_cells(dir, dir_room) .. ELLIPSIS .. filename
    end
    if strwidth(filename) <= width then
        return filename
    end

    local ext = vim.fn.fnamemodify(filename, ":e")
    ext = ext ~= "" and "." .. ext or ""
    local stem = filename:sub(1, #filename - #ext)
    local stem_room = width - strwidth(ELLIPSIS .. ext)
    local tail_room = math.floor(stem_room / 2)
    local head = take_cells(stem, stem_room - tail_room)
    if head == "" then
        return stem .. ext
    end
    return head .. ELLIPSIS .. stem .. ext
end

-- max_width: cells available for the whole segment, padding and arrow included
local function current_file(max_width)
    -- this reflects lcd change cwd
    local root_path = vim.fn.getcwd(0, 0)
    local root_dir = root_path:match("[^/]+$") or ""
    local full_path = vim.api.nvim_buf_get_name(0)
    local color = "%#File# "
    local color_alt = "%#FileAlt#"
    local name
    local term_prefix, term_prog, term_args = full_path:match("^(term://.-//%d+:)(%S*)(.*)$")
    if term_prefix then
        name = term_prefix .. vim.fn.fnamemodify(term_prog, ":t") .. term_args
    elseif full_path == "" then
        name = vim.fn.fnamemodify(root_path, ":~")
    elseif full_path:sub(1, #root_path + 1) == root_path .. "/" then
        -- file inside cwd: show its cwd-relative path prefixed with the cwd's basename
        name = root_dir .. full_path:sub(#root_path + 1)
    else
        name = vim.fn.fnamemodify(full_path, ":~")
    end
    local dir, filename
    if not term_prefix then
        dir, filename = name:match("^(.*/)([^/]+/?)$")
    end
    -- 2 = the spaces around the name
    name = truncate_path(dir or "", filename or name, max_width - 2 - vim.api.nvim_strwidth(SOLID_RIGHT_ARROW))
    return color .. statusline_escape(name) .. " %*" .. color_alt .. SOLID_RIGHT_ARROW .. "%*"
end

local function current_cursor_info()
    local linenr = vim.api.nvim_win_get_cursor(0)[1]
    local colnr = vim.fn.col(".")
    local nlines = vim.api.nvim_buf_line_count(0)
    local percentage = 0
    if nlines > 0 then
        percentage = (linenr / nlines) * 100
    end
    return ""
        .. "%#CursorInfoAlt#"
        .. SOLID_LEFT_ARROW
        .. "%*"
        .. "%#CursorInfo# "
        .. string.format("%.1f", percentage)
        .. "%% "
        .. string.format("%d:%d ", linenr, colnr)
        .. "%#CursorInfoAlt#"
        .. SOLID_RIGHT_ARROW_PART
end

-- pending command keys (count before a motion, operator, visual size);
-- leads the right-aligned cluster;
-- fixed 5-char width so the segments after it don't shift while typing
local function current_showcmd()
    return "%#StatusLineShowCmd#%-5S %*"
end

local function current_diagnostics()
    local ok, _diag_tbl = pcall(vim.diagnostic.get, 0)
    if not ok then
        return ""
    end
    local _n_ERROR = 0
    local _n_WARN = 0
    local _n_INFO = 0
    local _n_HINT = 0
    for _, v in pairs(_diag_tbl) do
        if v.severity == vim.diagnostic.severity.ERROR then
            _n_ERROR = _n_ERROR + 1
        end
        if v.severity == vim.diagnostic.severity.WARN then
            _n_WARN = _n_WARN + 1
        end
        if v.severity == vim.diagnostic.severity.INFO then
            _n_INFO = _n_INFO + 1
        end
        if v.severity == vim.diagnostic.severity.HINT then
            _n_HINT = _n_HINT + 1
        end
    end
    return " "
        .. "%#StatusLineDiag#"
        .. SOLID_LEFT_ARROW
        .. "  "
        .. _n_ERROR
        .. "┊"
        .. " "
        .. _n_WARN
        .. "┊"
        .. "󰋽 "
        .. _n_INFO
        .. "┊"
        .. " "
        .. _n_HINT
        .. " "
        .. SOLID_RIGHT_ARROW
end

function StatusLine()
    local mode = current_mode()
    local left = current_buf_flags()
        .. current_git_branch()
        .. current_lsp_clients()
        .. current_lsp_progress()
        .. current_fx_status()
    local right = current_showcmd() .. current_filetype() .. current_diagnostics() .. current_cursor_info()

    -- the file segment gets the cells the other segments leave free; maxwidth is
    -- raised above the screen width so the measurement itself is not truncated
    local others = vim.api.nvim_eval_statusline(mode .. left .. right, { maxwidth = 1000 }).width
    local file = current_file(vim.o.columns - others)

    -- %<: if the line still overflows, cut after the file so the mode stays visible
    return mode .. file .. "%<" .. left .. "%=" .. right
end

-- 0 for default, others can be different variants
local statusline_state = 0

local function use_custom_statusline()
    if vim.g.vscode then
        vim.opt.statusline = ""
    else
        -- %! is evaluated in the focused window's context, so per-split statuslines
        -- would all show the focused buffer's info; use a single global statusline
        vim.o.laststatus = 3
        -- route pending-command keys (e.g. the count before a motion) into the %S item
        vim.o.showcmd = true
        vim.o.showcmdloc = "statusline"
        vim.opt.statusline = "%!v:lua.StatusLine()"
        statusline_state = 1
    end
end

vim.api.nvim_create_user_command("ToggleStatusLine", function()
    if statusline_state ~= 0 then
        vim.opt.statusline = ""
        statusline_state = 0
    else
        use_custom_statusline()
    end
end, {
    desc = "Toggle between custom and default statusline",
})

use_custom_statusline()

local is_vscode = vim.g.vscode

local mini_icons_ok, mini_icons = pcall(require, "mini.icons")
if mini_icons_ok then
    mini_icons.setup()
    mini_icons.mock_nvim_web_devicons()
end

local mini_pairs_ok, mini_pairs = pcall(require, "mini.pairs")
if mini_pairs_ok and not is_vscode then
    mini_pairs.setup()
end

if not is_vscode then
    local mini_ai_ok, mini_ai = pcall(require, "mini.ai")
    if mini_ai_ok then
        mini_ai.setup()
    end

    local mini_move_ok, mini_move = pcall(require, "mini.move")
    if mini_move_ok then
        mini_move.setup()
    end

    local mini_trail_ok, mini_trail = pcall(require, "mini.trailspace")
    if mini_trail_ok then
        mini_trail.setup()
        vim.api.nvim_create_autocmd("BufWritePre", {
            callback = function(ev)
                mini_trail.trim(ev.buf)
            end,
        })
        vim.keymap.set("n", "<leader>mw", mini_trail.trim, { desc = "[M]ini trailspace trim" })
    end

    local mini_surround_ok, mini_surround = pcall(require, "mini.surround")
    if mini_surround_ok then
        mini_surround.setup({
            mappings = {
                add = "<leader>qa",
                delete = "<leader>qd",
                find = "<leader>qf",
                find_left = "<leader>qF",
                highlight = "<leader>qh",
                replace = "<leader>qr",
                update_n_lines = "<leader>qn",
                suffix_last = "l",
                suffix_next = "n",
            },
        })
    end

    local mini_splitjoin_ok, mini_splitjoin = pcall(require, "mini.splitjoin")
    if mini_splitjoin_ok then
        mini_splitjoin.setup()
    end
end

-- fzf
-- git clone --depth 1 https://github.com/ibhagwan/fzf-lua.git ~/.config/nvim/pack/plugins/start/fzf-lua
local ok, fzf = pcall(require, "fzf-lua")
if ok and not is_vscode then
    -- fzf picker for vim.ui.select
    fzf.register_ui_select()
    fzf.setup({
        files = {
            rg_opts = [[--color=never --hidden --files -g "!.git" -g "!.jj"]],
            hidden = true,
            actions = {
                ["ctrl-alt-h"] = fzf.actions.toggle_hidden,
            },
        },
        grep = {
            rg_opts = table.concat({
                "--hidden",
                "--column",
                "--line-number",
                "--no-heading",
                "--color=always",
                "--smart-case",
                "--max-columns=4096 -e",
            }, " "),
            hidden = true,
            actions = {
                ["ctrl-alt-h"] = fzf.actions.toggle_hidden,
            },
        },
    })
    vim.keymap.set("n", "<leader><leader>", fzf.files)
    vim.keymap.set("n", "<leader>/", fzf.live_grep)
    vim.keymap.set("n", "<leader>sl", fzf.lines)
    vim.keymap.set("n", "<leader>sb", fzf.buffers)
    vim.keymap.set("n", "<leader>st", fzf.tabs)
    vim.keymap.set("n", "<leader>sm", fzf.marks)
    vim.keymap.set("n", "<leader>sL", fzf.blines)
    vim.keymap.set("n", "<leader>sg", fzf.grep_curbuf)
    vim.keymap.set("n", "<leader>sc", fzf.git_commits, { desc = "Git commits (repo)" })
    vim.keymap.set("n", "<leader>sC", fzf.git_bcommits, { desc = "Git commits (buffer)" })
    vim.keymap.set("n", "<leader>sB", fzf.git_branches, { desc = "Git branches" })
    vim.keymap.set("n", "<leader>sS", fzf.git_status, { desc = "Git status" })
    vim.keymap.set("n", "<leader>lr", fzf.lsp_references, { desc = "LSP references (fzf)" })
    vim.keymap.set("n", "<leader>ls", fzf.lsp_document_symbols, { desc = "LSP document symbols" })
    vim.keymap.set("n", "<leader>lS", fzf.lsp_live_workspace_symbols, { desc = "LSP workspace symbols" })
end

-- sneaks — intentionally remaps s/S to 2-char forward/backward seek motion
-- git clone --depth 1 https://github.com/justinmk/vim-sneak ~/.config/nvim/pack/plugins/start/vim-sneak
-- vim-sneak is a Vimscript plugin: plugin/sneak.vim sets g:loaded_sneak_plugin at startup
local sneaks_ok = vim.g.loaded_sneak_plugin ~= nil
if sneaks_ok then
    vim.g["sneak#label"] = 1 -- label mode: shows jump targets (EasyMotion-style)
    vim.g["sneak#use_ic_scs"] = 1 -- respect smartcase (so type P will specifically match P)
    vim.keymap.set({ "n", "x", "o" }, "f", "<Plug>Sneak_f")
    vim.keymap.set({ "n", "x", "o" }, "F", "<Plug>Sneak_F")
    -- t means stop 1 char before match
    vim.keymap.set({ "n", "x", "o" }, "t", "<Plug>Sneak_t")
    vim.keymap.set({ "n", "x", "o" }, "T", "<Plug>Sneak_T")
end

-- cmp (blink.cmp v2: native fuzzy matcher via build/download; see :h blink-cmp-installation)
local blink_ok, blink = pcall(require, "blink.cmp")
if blink_ok and not is_vscode then
    if blink.library_available and not blink.library_available() then
        local build_ok, build_err = pcall(function()
            blink.build():pwait()
        end)
        if not build_ok then
            vim.notify(
                "blink.cmp: failed to build fuzzy matcher (install rustc/cargo?): " .. tostring(build_err),
                vim.log.levels.WARN
            )
        end
    end
    blink.setup({
        keymap = { preset = "default" },
        sources = {
            default = { "lsp", "path", "snippets", "buffer" },
        },
        cmdline = {
            keymap = {
                preset = "cmdline",
                -- close blink's menu before the native <C-d> listing so the two don't overlap
                ["<C-d>"] = {
                    function(cmp)
                        cmp.hide()
                    end,
                    "fallback",
                },
            },
        },
    })
end

-- nvim-ts-autotag (close tags on `>`, rename the paired tag in html/jsx/tsx)
local autotag_ok, autotag = pcall(require, "nvim-ts-autotag")
if autotag_ok and not is_vscode then
    autotag.setup()
end

-- conform (formatting)
local conform_ok, conform = pcall(require, "conform")
if conform_ok and not is_vscode then
    local function web_formatters(bufnr)
        local deno_root = vim.fs.root(bufnr, { "deno.json", "deno.jsonc" })
        local biome_root = vim.fs.root(bufnr, { "biome.json", "biome.jsonc" })
        if deno_root and (not biome_root or #deno_root >= #biome_root) then
            return { "deno_fmt" }
        elseif biome_root then
            return { "biome" }
        end
        return { "prettier" }
    end
    local formatters_by_ft = {
        lua = { "stylua" },
        python = { "ruff_format" },
        go = { "gofmt" },
    }
    for _, ft in ipairs({
        "javascript",
        "javascriptreact",
        "typescript",
        "typescriptreact",
        "json",
        "jsonc",
        "css",
        "html",
    }) do
        formatters_by_ft[ft] = web_formatters
    end
    conform.setup({
        default_format_opts = {
            lsp_format = "fallback",
        },
        formatters_by_ft = formatters_by_ft,
    })
    local auto_format = false

    vim.api.nvim_create_autocmd("BufWritePre", {
        callback = function(ev)
            if auto_format then
                conform.format({ bufnr = ev.buf })
            end
        end,
    })

    -- conform derives the range from the live selection in visual mode;
    -- the '< '> marks are stale until visual mode is left, so don't use them here
    vim.keymap.set({ "n", "v" }, "<leader>lf", function()
        conform.format()
    end, { desc = "Format buffer or selection" })

    vim.keymap.set("n", "<leader>lF", function()
        auto_format = not auto_format
        vim.notify("Auto-format: " .. (auto_format and "ON" or "OFF"), vim.log.levels.INFO)
    end, { desc = "Toggle auto-format on save" })
end

-- nvim-lint (async linting: ruff for Python, luacheck for Lua, shellcheck for Shell)
local lint_ok, lint = pcall(require, "lint")
if lint_ok and not is_vscode then
    lint.linters_by_ft = {
        python = { "ruff" },
        sh = { "shellcheck" },
        bash = { "shellcheck" },
    }
    vim.api.nvim_create_autocmd({ "BufEnter", "BufReadPost", "BufWritePost", "InsertLeave" }, {
        callback = function()
            lint.try_lint()
        end,
    })
end

vim.g.fff = {
    lazy_sync = true,
}
if not is_vscode then
    local function fff_call(fn)
        return function()
            local fff_ok, fff = pcall(require, "fff")
            if not fff_ok then
                vim.notify("fff.nvim is not installed (run :SyncPkgs)", vim.log.levels.WARN)
                return
            end
            fff[fn]()
        end
    end
    vim.keymap.set("n", "<leader>ff", fff_call("find_files"), { desc = "fff files" })
    vim.keymap.set("n", "<leader>fg", fff_call("live_grep"), { desc = "fff grep" })
end

-- diffview
local diffview_ok, diffview = pcall(require, "diffview")
if diffview_ok and not is_vscode then
    diffview.setup({
        use_icons = false,
    })
    vim.keymap.set("n", "<leader>gd", "<cmd>DiffviewOpen<CR>", { desc = "Git diff (working tree)" })
    vim.keymap.set("n", "<leader>gh", "<cmd>DiffviewFileHistory %<CR>", { desc = "Git file history" })
end

-- gitsigns
local gitsigns_ok, gitsigns = pcall(require, "gitsigns")
if gitsigns_ok and not is_vscode then
    gitsigns.setup()

    -- current visual selection, as a line range for partial-hunk operations
    local function vrange()
        return { vim.fn.line("."), vim.fn.line("v") }
    end

    -- stage_hunk toggles: calling it on a staged sign unstages that hunk
    vim.keymap.set("n", "<leader>gs", gitsigns.stage_hunk, { desc = "Stage hunk (toggle)" })
    vim.keymap.set("x", "<leader>gs", function()
        gitsigns.stage_hunk(vrange())
    end, { desc = "Stage selected lines" })
    vim.keymap.set("n", "<leader>gS", gitsigns.stage_buffer, { desc = "Stage buffer" })

    vim.keymap.set("n", "<leader>gr", gitsigns.reset_hunk, { desc = "Reset hunk" })
    vim.keymap.set("x", "<leader>gr", function()
        gitsigns.reset_hunk(vrange())
    end, { desc = "Reset selected lines" })
    vim.keymap.set("n", "<leader>gR", gitsigns.reset_buffer, { desc = "Reset buffer" })

    vim.keymap.set("n", "<leader>gp", gitsigns.preview_hunk_inline, { desc = "Preview hunk inline" })
    vim.keymap.set("n", "<leader>gb", function()
        gitsigns.blame_line({ full = true })
    end, { desc = "Blame line" })
    vim.keymap.set("n", "<leader>gB", gitsigns.blame, { desc = "Blame buffer" })
end

-- fugitive status buffer (magit-style: = inline diff, s/u stage/unstage hunk,
-- visual-select lines then s for partial hunks, cc to commit)
if not is_vscode then
    vim.keymap.set("n", "<leader>gg", "<cmd>Git<CR>", { desc = "Git status (fugitive)" })
end

-- tiny-inline-diagnostic (compact inline diagnostics)
local tiny_diag_ok, tiny_diag = pcall(require, "tiny-inline-diagnostic")
if tiny_diag_ok and not is_vscode then
    tiny_diag.setup({
        preset = "modern",
        options = {
            multilines = true,
            show_source = {
                enabled = true,
                if_many = true,
            },
        },
    })
    vim.diagnostic.config({ virtual_text = false })
end

-- git change navigation (]g / [g)
-- use native diff/hunk jump in diff view
-- use gitsigns diff/hunk jump in regular view
if not is_vscode then
    vim.keymap.set("n", "]g", function()
        if vim.wo.diff then
            vim.cmd("normal! " .. vim.v.count1 .. "]c")
        elseif gitsigns_ok then
            gitsigns.nav_hunk("next")
        end
    end, { desc = "Next git change (hunk / diff)" })
    vim.keymap.set("n", "[g", function()
        if vim.wo.diff then
            vim.cmd("normal! " .. vim.v.count1 .. "[c")
        elseif gitsigns_ok then
            gitsigns.nav_hunk("prev")
        end
    end, { desc = "Prev git change (hunk / diff)" })
end

-- refactoring.nvim (treesitter-driven extract/inline helpers)
local refactoring_ok, refactoring = pcall(require, "refactoring")
if refactoring_ok and not is_vscode then
    refactoring.setup({})
    vim.keymap.set("x", "<leader>re", function()
        refactoring.refactor("Extract Function")
    end, { desc = "Refactor extract function" })
    vim.keymap.set("x", "<leader>rf", function()
        refactoring.refactor("Extract Function To File")
    end, { desc = "Refactor extract function to file" })
    vim.keymap.set("x", "<leader>rv", function()
        refactoring.refactor("Extract Variable")
    end, { desc = "Refactor extract variable" })
    vim.keymap.set({ "n", "x" }, "<leader>ri", function()
        refactoring.refactor("Inline Variable")
    end, { desc = "Refactor inline variable" })
    vim.keymap.set("n", "<leader>rI", function()
        refactoring.refactor("Inline Function")
    end, { desc = "Refactor inline function" })
    vim.keymap.set("n", "<leader>rb", function()
        refactoring.refactor("Extract Block")
    end, { desc = "Refactor extract block" })
    vim.keymap.set("n", "<leader>rB", function()
        refactoring.refactor("Extract Block To File")
    end, { desc = "Refactor extract block to file" })
end

-- treesitter textobjects (move keymaps for function/class navigation)
local tso_ok, tso = pcall(require, "nvim-treesitter-textobjects")
if tso_ok and not is_vscode then
    tso.setup({
        move = {
            set_jumps = true,
        },
    })
    local move = require("nvim-treesitter-textobjects.move")
    vim.keymap.set({ "n", "x", "o" }, "]f", function()
        move.goto_next_start("@function.outer", "textobjects")
    end, { desc = "Next function start" })
    vim.keymap.set({ "n", "x", "o" }, "[f", function()
        move.goto_previous_start("@function.outer", "textobjects")
    end, { desc = "Prev function start" })
    -- ]c/[c are native diff-hunk motions. Defer to them in diff mode so vimdiff
    -- navigation keeps working; normal! bypasses these maps so there's no recursion.
    vim.keymap.set({ "n", "x", "o" }, "]c", function()
        if vim.wo.diff then
            vim.cmd("normal! " .. vim.v.count1 .. "]c")
            return
        end
        move.goto_next_start("@class.outer", "textobjects")
    end, { desc = "Next class start (diff hunk in diff mode)" })
    vim.keymap.set({ "n", "x", "o" }, "[c", function()
        if vim.wo.diff then
            vim.cmd("normal! " .. vim.v.count1 .. "[c")
            return
        end
        move.goto_previous_start("@class.outer", "textobjects")
    end, { desc = "Prev class start (diff hunk in diff mode)" })
    vim.keymap.set({ "n", "x", "o" }, "]F", function()
        move.goto_next_end("@function.outer", "textobjects")
    end, { desc = "Next function end" })
    vim.keymap.set({ "n", "x", "o" }, "[F", function()
        move.goto_previous_end("@function.outer", "textobjects")
    end, { desc = "Prev function end" })
    vim.keymap.set({ "n", "x", "o" }, "]C", function()
        move.goto_next_end("@class.outer", "textobjects")
    end, { desc = "Next class end" })
    vim.keymap.set({ "n", "x", "o" }, "[C", function()
        move.goto_previous_end("@class.outer", "textobjects")
    end, { desc = "Prev class end" })
end

-- render-markdown (in-buffer markdown rendering)
local render_markdown_ok, render_markdown = pcall(require, "render-markdown")
if render_markdown_ok and not is_vscode then
    render_markdown.setup({
        file_types = { "markdown" },
        completions = { lsp = { enabled = true } },
        latex = {
            enabled = true,
            converter = { "utftex", "latex2text" },
            inline = true,
            block = true,
            position = "center",
        },
    })
    vim.keymap.set("n", "<leader>mr", "<cmd>RenderMarkdown toggle<CR>", { desc = "Toggle markdown rendering" })
end

-- obsidian
local obsidian_ok, obsidian = pcall(require, "obsidian")
if obsidian_ok then
    -- obsidian.nvim needs at least one existing vault; create the notes folder if missing
    local notes_path = vim.fn.expand("~/Git/notes")
    if vim.fn.isdirectory(notes_path) == 0 then
        vim.fn.mkdir(notes_path, "p")
    end
    obsidian.setup({
        legacy_commands = false, -- use :Obsidian <subcommand>; legacy :Obsidian* commands warn at startup
        ui = { enable = false },
        workspaces = {
            {
                name = "notes",
                path = "~/Git/notes",
            },
            -- NOTE: do not add a "~" catch-all workspace. obsidian.nvim roots its
            -- ripgrep backlink/reference scans at the matched vault, so a home-dir
            -- vault makes rg crawl all of ~/Library/Containers on macOS, spamming
            -- EINTR (os error 4) errors. Markdown outside a vault falls back to the
            -- first workspace (notes) instead.
        },
        daily_notes = {
            folder = "journal",
        },
    })
end

-- lean (read on FileType; <LocalLeader>i infoview, \alpha -> α abbreviations)
vim.g.lean_config = { mappings = true }

-- quicker (improve quickfix ui)
local quicker_ok, quicker = pcall(require, "quicker")
if quicker_ok then
    quicker.setup()
end

-- snacks
local snacks_ok, snacks = pcall(require, "snacks")
if snacks_ok and not is_vscode then
    snacks.setup({
        scroll = { enabled = true },
        -- treesitter is started on every FileType and foldexpr parses every buffer,
        -- so oversized files otherwise have no guard against a parse/fold hang
        bigfile = { enabled = true },
        -- doc: no automatic previews inside documents, use :ImageToggle;
        -- opening an image file directly still shows it
        image = { enabled = true, doc = { enabled = false } },
        indent = {
            enabled = true,
            scope = {
                enabled = true,
            },
            chunk = {
                enabled = true, -- scope as chunk
            },
        },
        notifier = {
            enabled = true,
            timeout = 3000,
        },
    })

    -- :ImageToggle turns image previews (and rendered math) on or off in the current
    -- buffer. Inline previews (kitty, ghostty) cannot be detached: snacks keeps an
    -- on_lines listener that would redraw them on the next edit, so report no images
    -- for buffers that are switched off. Float previews (wezterm) use the same gate
    local find = snacks.image.doc.find
    snacks.image.doc.find = function(buf, cb, opts)
        if not vim.b[buf].image_preview then
            return cb({})
        end
        return find(buf, cb, opts)
    end

    vim.api.nvim_create_user_command("ImageToggle", function()
        local buf = vim.api.nvim_get_current_buf()
        local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
        if not vim.list_contains(snacks.image.langs(), lang) then
            vim.notify("No image preview for filetype: " .. vim.bo[buf].filetype, vim.log.levels.WARN)
            return
        end

        local enable = not vim.b[buf].image_preview
        vim.b[buf].image_preview = enable
        if not enable then
            snacks.image.doc.hover_close()
            snacks.image.placement.clean(buf)
        elseif not vim.b[buf].snacks_image_attached then
            snacks.image.doc.attach(buf)
        else
            -- already attached: attaching again would stack a second on_lines listener,
            -- so fire the events snacks redraws on (inline, then float)
            pcall(vim.api.nvim_exec_autocmds, "BufWinEnter", { group = "snacks.image.inline." .. buf, buffer = buf })
            pcall(vim.api.nvim_exec_autocmds, "CursorMoved", { group = "snacks.image.doc." .. buf, buffer = buf })
        end
        vim.notify("Image preview " .. (enable and "on" or "off"))
    end, { desc = "Toggle image previews in the current buffer" })

    -- wezterm has no kitty unicode placeholders, so snacks draws images at absolute
    -- positions; force a full redraw to clear leftover image cells
    if vim.env.TERM_PROGRAM == "WezTerm" then
        local group = vim.api.nvim_create_augroup("snacks_image_wezterm_redraw", { clear = true })
        local function redraw()
            vim.defer_fn(function()
                vim.cmd("mode")
            end, 50)
        end
        vim.api.nvim_create_autocmd({ "BufWinLeave", "WinClosed" }, {
            group = group,
            pattern = "*." .. table.concat(snacks.image.config.formats, ",*."),
            callback = redraw,
        })
        -- gt/:tabe keep the image window open on the old tab, so BufWinLeave never fires
        vim.api.nvim_create_autocmd("TabLeave", {
            group = group,
            callback = function()
                for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
                    if snacks.image.supports_file(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))) then
                        redraw()
                        return
                    end
                end
            end,
        })
        -- images draw over floats, so drop all placements while the cmdline popup
        -- is open; re-attach visible image buffers when it closes
        vim.api.nvim_create_autocmd("CmdlineEnter", {
            group = group,
            callback = function()
                snacks.image.terminal.request({ a = "d", d = "a" })
            end,
        })
        vim.api.nvim_create_autocmd("CmdlineLeave", {
            group = group,
            callback = function()
                vim.schedule(function()
                    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
                        local buf = vim.api.nvim_win_get_buf(win)
                        if vim.bo[buf].filetype == "image" then
                            snacks.image.buf.attach(buf)
                        end
                    end
                end)
            end,
        })
    end

    local function search_notifications()
        vim.schedule(function()
            local fzf_ok, fzf = pcall(require, "fzf-lua")
            if not fzf_ok then
                vim.notify("fzf-lua is not installed", vim.log.levels.WARN, {
                    title = "Notifications",
                })
                return
            end
            fzf.blines({
                prompt = "Notifications> ",
                winopts = { zindex = 110 },
            })
        end)
    end

    vim.api.nvim_create_user_command("Notifications", function()
        if vim.bo.filetype ~= "snacks_notif_history" then
            snacks.notifier.show_history()
        end

        vim.keymap.set("n", "<leader>sl", search_notifications, {
            buffer = true,
            desc = "Fuzzy search notification history",
        })
    end, {
        desc = "Open notification history",
    })
end

-- noice (better ui)
local noice_ok, noice = pcall(require, "noice")
if not vim.g.vscode then
    local ui2_ok, ui2 = pcall(require, "vim._core.ui2")
    if not noice_ok then
        if ui2_ok then
            -- {} required: calling enable() without args is a documented Neovim bug (neovim/neovim#38594)
            pcall(ui2.enable, {})
            vim.notify("nvim ui2 enabled", vim.log.levels.INFO)
        else
            vim.notify("nvim ui2 disabled (could be old nvim or api shift)", vim.log.levels.WARN)
        end
    else
        vim.notify("use noice/nui ui layer", vim.log.levels.INFO)
    end
end
local noice_opts = {
    routes = {
        {
            view = "mini",
            filter = { event = "msg_showmode", find = "recording" },
        },
    },
    presets = {
        bottom_search = false, -- use a classic bottom cmdline for search
        lsp_doc_border = false, -- add a border to hover docs and signature help
    },
    cmdline = {
        enabled = true,
        view = "cmdline_popup",
        format = {
            cmdline = { title = "  " },
        },
    },
    popupmenu = {
        enabled = true,
        backend = "nui",
        view = "popupmenu",
    },
    views = {
        cmdline_popup = {
            position = {
                row = 5,
                col = "50%",
            },
            size = {
                width = "auto",
                height = "auto",
            },
            border = {
                style = "single",
            },
        },
        popupmenu = {
            relative = "editor",
            position = {
                row = 8,
                col = "50%",
            },
            size = {
                width = "auto",
                height = "auto",
            },
            border = {
                style = "single",
            },
        },
    },
}

if noice_ok and not is_vscode then
    -- if completion/animation stops working, press q a few times
    noice.setup(noice_opts)
end

-- fx
local fx_ok = pcall(require, "fx")
if fx_ok then
    vim.keymap.set("n", "<leader>k", "<Cmd>Fx<CR>", { silent = true, desc = "fx: inline request" })
    vim.keymap.set("x", "<leader>k", ":Fx<CR>", { silent = true, desc = "fx: inline request" })
    vim.keymap.set("n", "<leader>K", "<Cmd>Fx rewind<CR>", { silent = true, desc = "fx: rewind (last turn)" })

    vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("FxTheme", { clear = true }),
        pattern = "*",
        desc = "fx",
        callback = function()
            vim.api.nvim_set_hl(0, "FxSpinner", { fg = "#98C379" })
            vim.api.nvim_set_hl(0, "FxNormal", { fg = "#D8D4CD", bg = "#1A2132" })
            vim.api.nvim_set_hl(0, "FxBorder", { fg = "#3E8FB0" })
            vim.api.nvim_set_hl(0, "FxTitle", { fg = "#E5C07B", bold = true })
        end,
    })
end

-- welcome dashboard: a pixel fish with a random hue and saturation on every launch
local M = {}

-- options
local SCALE = 2 -- screen columns per fish pixel; drops to 1 when the window is too small
local HUE = { 0, 2 * math.pi } -- hue rotation range in radians
local SAT = { 0.6, 1.8 } -- saturation range: 0 = gray, 1 = original colors, >1 = stronger

local PALETTE = {
	["0"] = { 0x00, 0x00, 0x00 }, -- black
	["3"] = { 0x00, 0xAA, 0xAA }, -- cyan
	["6"] = { 0xAA, 0x55, 0x00 }, -- brown
	["8"] = { 0x55, 0x55, 0x55 }, -- dark gray
	["F"] = { 0xFF, 0xFF, 0xFF }, -- white
}

-- one character per pixel, "." is transparent
local FISH = {
	"........6666.....66........",
	"........6868666666866......",
	".........68686868666866....",
	"66......66666666666666666..",
	"66666..6666666666866666F66.",
	"6866666668686868686666FFF6.",
	".688666668686868688686FF066",
	".688868688888888838888FFF66",
	".6883838638383838338388F866",
	"..3833333333333333333338336",
	".333..33333333333333333333.",
	".383..3333333333333333333..",
	"3333...33333333333333333...",
	"333.....33333333333333.....",
	"333....333333.333..........",
	"33............3............",
}

-- saturation
function M.saturation(r, g, b, sat)
	local luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
	local r_adj = (1 - sat) * luma + sat * r
	local g_adj = (1 - sat) * luma + sat * g
	local b_adj = (1 - sat) * luma + sat * b
	return r_adj, g_adj, b_adj
end

-- cross product
local function crossProd(a1, a2, a3, b1, b2, b3)
	return a2 * b3 - b2 * a3, a3 * b1 - a1 * b3, a1 * b2 - a2 * b1
end

-- hue shift
function M.hueShift(r, g, b, angle)
	local k = 0.57735 -- normalized vec3(1.0)
	local c = math.cos(angle)
	local s = math.sin(angle)
	local a1, a2, a3 = crossProd(k, k, k, r, g, b)
	local d = k * k * (r + g + b) * (1 - c)
	local r_adj = r * c + a1 * s + d
	local g_adj = g * c + a2 * s + d
	local b_adj = b * c + a3 * s + d
	return r_adj, g_adj, b_adj
end

local ns = vim.api.nvim_create_namespace("dashboard")

local function random_between(range)
	return range[1] + (range[2] - range[1]) * math.random()
end

-- palette with one hue rotation and one saturation applied to every color
local function random_palette()
	local angle, sat = random_between(HUE), random_between(SAT)
	local function channel(v)
		return math.floor(math.min(math.max(v, 0), 255) + 0.5)
	end
	local colors = {}
	for key, rgb in pairs(PALETTE) do
		local r, g, b = M.hueShift(rgb[1], rgb[2], rgb[3], angle)
		r, g, b = M.saturation(r, g, b, sat)
		colors[key] = string.format("#%02X%02X%02X", channel(r), channel(g), channel(b))
	end
	return colors
end

-- Each cell holds two pixels stacked vertically: "▀" paints the top one with fg
-- and the bottom one with bg, so pixels come out square.
local function fish_lines(colors, scale, pad)
	local function pixel(x, y)
		local row = FISH[math.ceil(y / scale)]
		local i = math.ceil(x / scale)
		return row and row:sub(i, i) or "."
	end
	local lines = {}
	for y = 1, #FISH * scale, 2 do
		local line = { { (" "):rep(pad) } }
		for x = 1, #FISH[1] * scale do
			local top, bottom = pixel(x, y), pixel(x, y + 1)
			if top == "." and bottom == "." then
				line[#line + 1] = { " " }
			else
				local char = "▀"
				if top == "." then
					char, top, bottom = "▄", bottom, "."
				end
				local group = "DashboardFish" .. top .. (bottom == "." and "" or bottom)
				vim.api.nvim_set_hl(0, group, { fg = colors[top], bg = colors[bottom] })
				line[#line + 1] = { char, group }
			end
		end
		lines[#lines + 1] = line
	end
	return lines
end

-- Draw the fish centered in win as virtual lines below the empty first line. The
-- buffer itself stays empty, so typing and :e work as in a plain `nvim`, and
-- config.server still sees this instance as disposable.
local function draw(buf, win, colors)
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	local width, height = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)
	for scale = SCALE, 1, -1 do
		local cols, rows = #FISH[1] * scale, math.ceil(#FISH * scale / 2)
		-- rows + 1: the first line of the buffer sits above the fish
		if cols <= width and rows + 1 <= height then
			local lines = {}
			for _ = 1, math.floor((height - rows) / 2) - 1 do
				lines[#lines + 1] = { { "" } }
			end
			vim.list_extend(lines, fish_lines(colors, scale, math.floor((width - cols) / 2)))
			vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, { virt_lines = lines, virt_lines_leftcol = true })
			return
		end
	end
end

local function is_blank(buf)
	return vim.api.nvim_buf_get_name(buf) == ""
		and vim.bo[buf].buftype == ""
		and not vim.bo[buf].modified
		and vim.api.nvim_buf_line_count(buf) == 1
		and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
end

function M.open()
	local buf = vim.api.nvim_get_current_buf()
	-- LuaJIT starts every process with the same seed
	math.randomseed(vim.uv.hrtime())
	local colors = random_palette()
	draw(buf, vim.api.nvim_get_current_win(), colors)

	local group = vim.api.nvim_create_augroup("Dashboard", { clear = true })
	-- ColorScheme: loading a theme clears the fish highlight groups
	vim.api.nvim_create_autocmd({ "VimResized", "WinResized", "ColorScheme" }, {
		group = group,
		callback = function()
			local win = vim.fn.bufwinid(buf)
			if win ~= -1 then
				draw(buf, win, colors)
			end
		end,
	})
	-- :e reuses the empty startup buffer, so the fish has to go before a file loads into it
	vim.api.nvim_create_autocmd(
		{ "InsertEnter", "TextChanged", "BufReadPre", "BufNewFile", "BufFilePost", "TermOpen", "BufUnload" },
		{
			group = group,
			buffer = buf,
			callback = function()
				vim.api.nvim_del_augroup_by_id(group)
				vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
			end,
		}
	)
end

if not vim.g.vscode then
	vim.opt.shortmess:append("I") -- the fish replaces the built-in intro text
	-- SessionLoadPost: :restart restores the session after VimEnter, which replaces the
	-- empty buffer and the fish drawn on it
	vim.api.nvim_create_autocmd({ "VimEnter", "SessionLoadPost" }, {
		group = vim.api.nvim_create_augroup("DashboardStart", { clear = true }),
		callback = function()
			local has_ui = #vim.api.nvim_list_uis() > 0
			if has_ui and vim.fn.argc(-1) == 0 and is_blank(vim.api.nvim_get_current_buf()) then
				M.open()
			end
		end,
	})
end

return M

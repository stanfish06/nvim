-- welcome dashboard: a pixel fish with a random hue and saturation on every launch, and a few
-- generated fish at random places around it
local fishdraw = require("lib.fishdraw")

local M = {}

-- options
local SCALE = 2 -- screen columns per fish pixel; drops to 1 when the window is too small
local HUE = { 0, 2 * math.pi } -- hue rotation range in radians
local SAT = { 0.6, 1.8 } -- saturation range: 0 = gray, 1 = original colors, >1 = stronger
local FRIENDS = { 4, 6 } -- how many generated fish; fewer are drawn when the window has no room
local FRIEND_WIDTH = { 18, 30 } -- widest size of a generated fish in columns
local FRIEND_MIN = 12 -- a generated fish that does not fit shrinks down to this width
local FRIEND_RATIO = 0.65 -- tallest size in pixels, as a share of the width
local GAP = { 2, 1 } -- empty columns and rows kept around every fish
local SPREAD = 4 -- places tried per fish, the one farthest from the others wins; 1 = fully random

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

-- Paint a sprite into cells[row][col] with its top left corner at (row, col). Each cell holds
-- two pixels stacked vertically: "▀" paints the top one with fg and the bottom one with bg,
-- so pixels come out square.
local function paint(cells, sprite, scale, row, col, colors, prefix)
	local function pixel(x, y)
		local line = sprite[math.ceil(y / scale)]
		local i = math.ceil(x / scale)
		return line and line:sub(i, i) or "."
	end
	local defined = {}
	for y = 1, #sprite * scale, 2 do
		local line = cells[row + (y - 1) / 2]
		for x = 1, #sprite[1] * scale do
			local top, bottom = pixel(x, y), pixel(x, y + 1)
			if top ~= "." or bottom ~= "." then
				local char = "▀"
				if top == "." then
					char, top, bottom = "▄", bottom, "."
				end
				local group = prefix .. top .. (bottom == "." and "" or bottom)
				if not defined[group] then
					vim.api.nvim_set_hl(0, group, { fg = colors[top], bg = colors[bottom] })
					defined[group] = true
				end
				line[col + x - 1] = { char, group }
			end
		end
	end
end

-- a generated fish with its own shape, size, direction and colors
local function random_friend()
	return {
		shape = fishdraw.shape(tostring(math.random(0, 999999))),
		width = math.random(FRIEND_WIDTH[1], FRIEND_WIDTH[2]),
		flip = math.random() < 0.5,
		colors = random_palette(),
		sprites = {}, -- by width, so resizing the window does not render them again
	}
end

local function friend_sprite(friend, width)
	if not friend.sprites[width] then
		local sprite = fishdraw.render(friend.shape, width, math.floor(width * FRIEND_RATIO))
		friend.sprites[width] = friend.flip and vim.tbl_map(string.reverse, sprite) or sprite
	end
	return friend.sprites[width]
end

-- Random free place for a box of rows x cols cells, or nil. boxes[1] is the main fish.
local function find_place(boxes, rows, cols, height, width)
	local places = {}
	for row = 1, height - rows + 1 do
		local col = 1
		while col <= width - cols + 1 do
			local blocked
			for _, box in ipairs(boxes) do
				if
					row < box.row + box.rows + GAP[2]
					and box.row < row + rows + GAP[2]
					and col < box.col + box.cols + GAP[1]
					and box.col < col + cols + GAP[1]
				then
					blocked = box
					break
				end
			end
			if blocked then
				col = blocked.col + blocked.cols + GAP[1]
			else
				places[#places + 1] = { row = row, col = col, rows = rows, cols = cols }
				col = col + 1
			end
		end
	end

	local best, best_distance
	for _ = 1, math.min(SPREAD, #places) do
		local place = places[math.random(#places)]
		local distance = math.huge
		for i = 2, #boxes do
			-- a row is about twice as tall as a column is wide
			local dy = 2 * (place.row + rows / 2 - boxes[i].row - boxes[i].rows / 2)
			local dx = place.col + cols / 2 - boxes[i].col - boxes[i].cols / 2
			distance = math.min(distance, dx * dx + dy * dy)
		end
		if not best or distance > best_distance then
			best, best_distance = place, distance
		end
	end
	return best
end

-- Sprites and their places for a window of this size: the main fish in the center, then the
-- generated ones that fit. nil when even the main fish has no room.
local function arrange(school, width, height)
	for scale = SCALE, 1, -1 do
		local cols, rows = #FISH[1] * scale, math.ceil(#FISH * scale / 2)
		-- rows + 1: the first line of the buffer sits above the fish
		if cols <= width and rows + 1 <= height then
			local boxes = {
				{
					row = math.max(math.floor((height - rows) / 2), 1),
					col = math.floor((width - cols) / 2) + 1,
					rows = rows,
					cols = cols,
					sprite = FISH,
					scale = scale,
					colors = school.colors,
					prefix = "DashboardFish",
				},
			}
			for i, friend in ipairs(school.friends) do
				local size = friend.width
				while size >= FRIEND_MIN do
					local sprite = friend_sprite(friend, size)
					local box = find_place(boxes, math.ceil(#sprite / 2), #sprite[1], height - 1, width)
					if box then
						box.sprite, box.scale, box.colors = sprite, 1, friend.colors
						box.prefix = "DashboardFriend" .. i .. "_"
						boxes[#boxes + 1] = box
						break
					end
					size = size > FRIEND_MIN and math.max(math.floor(size * 0.75), FRIEND_MIN) or 0
				end
			end
			return boxes
		end
	end
end

-- Draw the fish in win as virtual lines below the empty first line. The buffer itself stays
-- empty, so typing and :e work as in a plain `nvim`, and config.server still sees this
-- instance as disposable.
local function draw(buf, win, school)
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	local width, height = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)
	-- places are kept until the window size changes, so a new colorscheme does not move the fish
	if school.width ~= width or school.height ~= height then
		school.width, school.height = width, height
		school.boxes = arrange(school, width, height)
	end
	if not school.boxes then
		return
	end

	local cells, last = {}, 0
	for row = 1, height - 1 do
		cells[row] = {}
	end
	for _, box in ipairs(school.boxes) do
		paint(cells, box.sprite, box.scale, box.row, box.col, box.colors, box.prefix)
		last = math.max(last, box.row + box.rows - 1)
	end
	local lines = {}
	for row = 1, last do
		local line, blank = {}, 0
		for col = 1, width do
			local cell = cells[row][col]
			if cell then
				if blank > 0 then
					line[#line + 1] = { (" "):rep(blank) }
				end
				line[#line + 1], blank = cell, 0
			else
				blank = blank + 1
			end
		end
		lines[row] = #line > 0 and line or { { "" } }
	end
	vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, { virt_lines = lines, virt_lines_leftcol = true })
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
	local school = { colors = random_palette(), friends = {} }
	for i = 1, math.random(FRIENDS[1], FRIENDS[2]) do
		school.friends[i] = random_friend()
	end
	draw(buf, vim.api.nvim_get_current_win(), school)

	local group = vim.api.nvim_create_augroup("Dashboard", { clear = true })
	-- ColorScheme: loading a theme clears the fish highlight groups
	vim.api.nvim_create_autocmd({ "VimResized", "WinResized", "ColorScheme" }, {
		group = group,
		callback = function()
			local win = vim.fn.bufwinid(buf)
			if win ~= -1 then
				draw(buf, win, school)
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

-- Procedural pixel fish: a port of fishdraw by Lingdong Huang, https://github.com/LingDong-/fishdraw
-- The seed, random numbers, parameter ranges and outlines follow fishdraw.js. The rasterizer
-- at the bottom replaces its pen strokes with filled pixels.
--
-- MIT License
--
-- Copyright (c) 2021 Lingdong Huang
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.
local M = {}

-- options
M.SAMPLES = 4 -- samples per pixel side
M.COVERAGE = 0.45 -- share of a pixel the fish has to cover for the pixel to be drawn
M.BACK = 0.22 -- dark back, as a share of body height
M.BELLY = 0.74 -- pale belly starts here, as a share of body height
M.SPECKLE = 2.2 -- spacing of pattern 4 speckles in pixels

local bit = require("bit")
local PI, floor, sin, cos, atan2 = math.pi, math.floor, math.sin, math.cos, math.atan2

-- random numbers and noise -------------------------------------------------------------

local jsr, perlin

local function rand()
	jsr = bit.bxor(jsr, bit.lshift(jsr, 17))
	jsr = bit.bxor(jsr, bit.arshift(jsr, 13))
	jsr = bit.bxor(jsr, bit.lshift(jsr, 5))
	return (jsr % 4294967296) / 4294967295
end

local function seed_from(str)
	local n = 1
	for i = 0, #str - 1 do
		n = bit.bxor(n, bit.lshift(str:byte(i + 1) + 1, 7 + i % 5))
		n = bit.bxor(n, bit.lshift(n, 17))
		n = bit.bxor(n, bit.arshift(n, 13))
		n = bit.bxor(n, bit.lshift(n, 5))
		n = (n % 4294967296) % 4294967295
	end
	return bit.tobit(n)
end

local function scaled_cosine(i)
	return 0.5 * (1 - cos(i * PI))
end

-- four octaves of value noise, result in 0..1
local function noise(x, y, z)
	x, y, z = math.abs(x), math.abs(y or 0), math.abs(z or 0)
	if not perlin then
		perlin = {}
		for i = 0, 4095 do
			perlin[i] = rand()
		end
	end
	local xi, yi, zi = floor(x), floor(y), floor(z)
	local xf, yf, zf = x - xi, y - yi, z - zi
	local r, ampl = 0, 0.5
	for _ = 1, 4 do
		local o = xi + yi * 16 + zi * 256
		local rx, ry = scaled_cosine(xf), scaled_cosine(yf)
		local function plane(p)
			local a = perlin[p % 4096]
			a = a + rx * (perlin[(p + 1) % 4096] - a)
			local b = perlin[(p + 16) % 4096]
			b = b + rx * (perlin[(p + 17) % 4096] - b)
			return a + ry * (b - a)
		end
		local n1, n2 = plane(o), plane(o + 256)
		r = r + (n1 + scaled_cosine(zf) * (n2 - n1)) * ampl
		ampl = ampl * 0.5
		xi, yi, zi, xf, yf, zf = xi * 2, yi * 2, zi * 2, xf * 2, yf * 2, zf * 2
		if xf >= 1 then
			xi, xf = xi + 1, xf - 1
		end
		if yf >= 1 then
			yi, yf = yi + 1, yf - 1
		end
		if zf >= 1 then
			zi, zf = zi + 1, zf - 1
		end
	end
	return r
end

-- geometry -----------------------------------------------------------------------------

local function trunc(v)
	return v < 0 and math.ceil(v) or floor(v)
end

local function lerp(a, b, t)
	return a * (1 - t) + b * t
end

local function dist(a, b)
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

-- signed power: keeps the sign of a
local function pow(a, b)
	return (a < 0 and -1 or 1) * math.abs(a) ^ b
end

-- items from..to of a list, zero-based with exclusive end and negative ends, as in JS slice
local function slice(list, from, to)
	if to < 0 then
		to = #list + to
	end
	local out = {}
	for i = from + 1, math.min(to, #list) do
		out[#out + 1] = list[i]
	end
	return out
end

local function reversed(list)
	local out = {}
	for i = #list, 1, -1 do
		out[#out + 1] = list[i]
	end
	return out
end

local function concat(...)
	local out = {}
	for _, list in ipairs({ ... }) do
		vim.list_extend(out, list)
	end
	return out
end

-- where segment b-c leaves a circle around (cx, cy), as 0..1 along the segment
local function circle_hit(cx, cy, r, b, c)
	local dx, dy, fx, fy = c[1] - b[1], c[2] - b[2], b[1] - cx, b[2] - cy
	local a, k = dx * dx + dy * dy, 2 * (fx * dx + fy * dy)
	local disc = k * k - 4 * a * (fx * fx + fy * fy - r * r)
	if disc < 0 then
		return
	end
	disc = math.sqrt(disc)
	local t0 = (-k - disc) / (2 * a)
	if t0 >= 0 and t0 <= 1 then
		return t0
	end
	local t1 = (-k + disc) / (2 * a)
	if t1 >= 0 and t1 <= 1 then
		return t1
	end
end

-- points along a polyline at even spacing
local function resample(line, step)
	if #line < 2 then
		return slice(line, 0, #line)
	end
	line = slice(line, 0, #line)
	local out = { { line[1][1], line[1][2] } }
	local i = 1
	while i < #line do
		local a, b = line[i], line[i + 1]
		local d = dist(a, b)
		if d == 0 then
			i = i + 1
		else
			local n = trunc(d / step)
			local rest = n * step / d
			local rx, ry = lerp(a[1], b[1], rest), lerp(a[2], b[2], rest)
			for j = 1, n do
				out[#out + 1] = { lerp(a[1], rx, j / n), lerp(a[2], ry, j / n) }
			end
			local nxt
			for j = i + 2, #line do
				local p, q = line[j - 1], line[j]
				local t = (p[1] ~= q[1] or p[2] ~= q[2]) and circle_hit(rx, ry, step, p, q)
				if t then
					local hit = { lerp(p[1], q[1], t), lerp(p[2], q[2], t) }
					out[#out + 1] = hit
					line[j - 1] = hit
					nxt = j - 1
					break
				end
			end
			if not nxt then
				break
			end
			i = nxt
		end
	end
	local last = line[#line]
	if #out > 1 and dist(out[#out], last) < step * 0.5 then
		out[#out] = nil
	end
	out[#out + 1] = { last[1], last[2] }
	return out
end

-- random points in w x h that keep at least r apart (Bridson's Poisson disk sampling)
local function poisson_disk(w, h, r)
	local cell = r / 1.4142135624
	local cols, rows = trunc(w / cell), trunc(h / cell)
	local grid, samples, active = {}, { { w / 2, h / 2 } }, {}
	grid[trunc(w / 2 / cell) + trunc(h / 2 / cell) * cols] = samples[1]
	active[1] = samples[1]
	while #active > 0 do
		local index = trunc(rand() * #active) + 1
		local pos, found = active[index], false
		for _ = 1, 30 do
			local sr = r + rand() * r
			local sa = 6.2831853072 * rand()
			local p = { pos[1] + sr * cos(sa), pos[2] + sr * sin(sa) }
			local col, row = trunc(p[1] / cell), trunc(p[2] / cell)
			if col > 0 and row > 0 and col < cols - 1 and row < rows - 1 and not grid[col + row * cols] then
				local ok = true
				for i = -1, 1 do
					for j = -1, 1 do
						local near = grid[(row + i) * cols + col + j]
						if near and (p[1] - near[1]) ^ 2 + (p[2] - near[2]) ^ 2 < r * r then
							ok = false
						end
					end
				end
				if ok then
					found = true
					grid[row * cols + col] = p
					active[#active + 1] = p
					samples[#samples + 1] = p
				end
			end
		end
		if not found then
			table.remove(active, index)
		end
	end
	return samples
end

-- parameters ---------------------------------------------------------------------------

local function choice(opts)
	local r = rand() * #opts
	for i = 1, #opts do
		if r <= i then
			return opts[i]
		end
	end
	return opts[#opts]
end

-- random number from a..c that lands most often near b
local function tri(a, b, c)
	local s0, s1 = (b - a) / 2, (c - b) / 2
	local r = rand() * (s0 + s1)
	if r < s0 then
		return a + math.sqrt(2 * r * (b - a))
	end
	return c - math.sqrt(2 * (s0 + s1 - r) * (c - b))
end

local function itri(a, b, c)
	return trunc(tri(a, b, c))
end

-- The order of these calls decides which fish a seed gives.
local function generate_params()
	local a = {}
	a.body_curve_type = choice({ 0, 1 })
	a.body_curve_amount = tri(0.5, 0.85, 0.98)
	a.body_length = tri(200, 350, 420)
	a.body_height = tri(45, 90, 150)
	a.scale_type = choice({ 0, 1, 2, 3 })
	a.scale_scale = tri(0.8, 1, 1.5)
	a.pattern_type = choice({ 0, 1, 2, 3, 4 })
	a.pattern_scale = tri(0.5, 1, 2)

	a.dorsal_texture_type = choice({ 0, 1 })
	a.dorsal_type = choice({ 0, 1 })
	a.dorsal_length = tri(30, 90, 180)
	if a.dorsal_type == 0 then
		a.dorsal_start, a.dorsal_end = itri(7, 8, 15), itri(20, 27, 28)
	else
		a.dorsal_start, a.dorsal_end = itri(11, 12, 16), itri(19, 21, 24)
	end

	a.wing_texture_type = choice({ 0, 1 })
	a.wing_type = choice({ 0, 1 })
	a.wing_length = a.wing_type == 0 and tri(40, 130, 200) or tri(40, 150, 350)
	if a.wing_texture_type == 0 then
		a.wing_width, a.wing_y = tri(7, 10, 20), tri(0.45, 0.7, 0.85)
	else
		a.wing_width, a.wing_y = tri(20, 30, 50), tri(0.45, 0.65, 0.75)
	end
	a.wing_start, a.wing_end = itri(5, 6, 8), itri(5, 6, 8)

	a.pelvic_texture_type = a.dorsal_texture_type == 1 and choice({ 0, 1 }) or 0
	a.pelvic_type = choice({ 0, 1 })
	a.pelvic_length = tri(30, 85, 140)
	if a.pelvic_type == 0 then
		a.pelvic_start, a.pelvic_end = itri(7, 9, 11), itri(13, 14, 15)
	else
		a.pelvic_start = itri(7, 9, 12)
		a.pelvic_end = a.pelvic_start + 2
	end

	a.anal_texture_type = a.dorsal_texture_type == 1 and choice({ 0, 1 }) or 0
	a.anal_type = choice({ 0, 1 })
	a.anal_length = tri(20, 50, 80)
	a.anal_start, a.anal_end = itri(16, 19, 23), itri(25, 29, 31)

	a.tail_type = choice({ 0, 1, 2, 3, 4, 5 })
	a.tail_length = tri(50, 75, 180)
	a.finlet_type = choice({ 0, 1, 2, 3 })

	a.neck_type = choice({ 0, 1 })
	a.nose_height = tri(-50, 0, 35)
	a.head_length = tri(20, 30, 35)
	a.mouth_size = itri(6, 8, 11)
	a.head_texture_amount = itri(30, 60, 160)
	a.has_moustache = choice({ 0, 0, 0, 1 })
	a.has_beard = choice({ 0, 0, 0, 0, 0, 1 })
	a.moustache_length = itri(10, 20, 40)
	a.beard_length = itri(20, 30, 50)
	a.eye_type = choice({ 0, 1 })
	a.eye_size = tri(8, 10, 28)
	a.jaw_size = tri(0.7, 1, 1.4)
	a.has_teeth = choice({ 0, 1, 1 })
	a.teeth_length = tri(5, 8, 15)
	a.teeth_space = tri(3, 3.5, 6)
	a.jaw_open = 1
	return a
end

-- body ---------------------------------------------------------------------------------

-- 0..1..0 profile with its peak near the head
local function bean(x)
	return math.max(0, 0.25 - (x - 0.5) ^ 2) ^ 0.5 * (2.6 + 2.4 * x ^ 1.5) * 0.542
end

-- 32 points along the back (side -1) or belly (side 1), head on the left
local function body_curve(a, side)
	local curve, lane = {}, side == -1 and 1 or 2
	for i = 0, 31 do
		local t = i / 31
		local h
		if a.body_curve_type == 0 then
			local s = a.body_curve_amount
			h = sin(t * PI) * lerp(0.5, 1, noise(t * 2, lane)) * s + (1 - s)
		else
			h = lerp(1 - a.body_curve_amount, 1, noise(t * 1.2, lane) * bean(1 - t))
		end
		curve[i + 1] = { 225 + (t - 0.5) * a.body_length, 150 + side * h * a.body_height }
	end
	return curve
end

-- function(x, y) that is true where the pattern is dark, or nil
local function pattern_for(a)
	if a.pattern_type == 1 then -- blotches
		local scale = a.pattern_scale
		local samples, radius = poisson_disk(500, 300, 20 * scale), {}
		for i = 1, #samples do
			radius[i] = (rand() * 5 + 10) * scale
		end
		return function(x, y)
			for i, p in ipairs(samples) do
				local r, dx, dy = radius[i], x - p[1], y - p[2]
				if dx * dx + dy * dy < r * r then
					local gauss = math.exp(-0.5 * (dx / r * 2) ^ 2) * math.exp(-0.5 * (dy / r * 2) ^ 2)
					if gauss * noise(x, y, 999) > 0.2 then
						return true
					end
				end
			end
			return false
		end
	elseif a.pattern_type == 2 then -- marbling, denser on the back
		return function(x, y)
			return noise(x * 0.1, y * 0.1) * math.max(0.35, (y - 10) / 280) < 0.2
		end
	elseif a.pattern_type == 3 then -- wavy vertical bars
		return function(x, y)
			local dx = noise(x * 0.01, y * 0.01) * 30
			return trunc((x + dx) / (30 * a.pattern_scale)) % 2 == 1
		end
	end
end

-- fins ---------------------------------------------------------------------------------

-- outward direction at every point of a curve
local function normals(curve)
	local angs = {}
	for i = 1, #curve do
		local p, prev, nxt = curve[i], curve[i - 1], curve[i + 1]
		if not prev then
			angs[i] = atan2(nxt[2] - p[2], nxt[1] - p[1]) - PI / 2
		elseif not nxt then
			angs[i] = atan2(p[2] - prev[2], p[1] - prev[1]) - PI / 2
		else
			local a0 = atan2(prev[2] - p[2], prev[1] - p[1])
			local a1 = atan2(nxt[2] - p[2], nxt[1] - p[1])
			while a1 > a0 do
				a1 = a1 - PI * 2
			end
			angs[i] = (a0 + a1 + PI * 2) / 2
		end
	end
	return angs
end

-- Soft fin: one ray per curve point, length(t) long, leaning from ang0 to ang1. The ray
-- tips joined together are the fin edge.
local function fin_a(curve, ang0, ang1, length, clip_root, curvature0, curvature1, softness)
	curvature0, curvature1, softness = curvature0 or 0, curvature1 or 0, softness or 10
	local angs, tips, first, last = normals(curve), {}, {}, {}
	for i = 1, #curve do
		local t = (i - 1) / (#curve - 1)
		local a, w = angs[i] + lerp(ang0, ang1, t), length(t)
		local x0, y0 = curve[i][1], curve[i][2]
		local ray = resample({ { x0, y0 }, { x0 + cos(a) * w, y0 + sin(a) * w } }, 3)
		for j, p in ipairs(ray) do
			local s = (j - 1) / (#ray - 1)
			local x, y = p[1], p[2]
			local soft, cv = math.sqrt(s) * softness, lerp(curvature0, curvature1, t) * sin(s * PI)
			p[1] = x + noise(x * 0.1, y * 0.1, 3) * soft + cos(a - PI / 2) * cv
			p[2] = y + noise(x * 0.1, y * 0.1, 4) * soft + sin(a - PI / 2) * cv
		end
		if i == 1 then
			first = ray
		elseif i == #curve then
			last = reversed(ray)
		else
			tips[#tips + 1] = ray[#ray]
			-- fishdraw draws two random numbers here for its ray strokes; skipping them
			-- would change every later part
			if clip_root then
				rand()
			end
			rand()
		end
	end
	tips = resample(tips, 3)
	for _, p in ipairs(tips) do
		local d = (noise(p[1] * 0.1, p[2] * 0.1) * 6 - 3) * (softness / 10)
		p[1], p[2] = p[1] + d, p[2] + d
	end
	return concat(first, tips, last, reversed(curve))
end

-- Spiny fin: the edge sags between neighbouring spines.
local function fin_b(curve, ang0, ang1, length)
	local angs, spines, edge = normals(curve), {}, {}
	for i = 1, #curve do
		local t = (i - 1) / (#curve - 1)
		local a, w = angs[i] + lerp(ang0, ang1, t), length(t)
		local x0, y0 = curve[i][1], curve[i][2]
		local x1, y1 = x0 + cos(a) * w, y0 + sin(a) * w
		local l, r = a - PI / 2, a + PI / 2
		spines[i] = {
			{ x0 + 1.8 * cos(l), y0 + 1.8 * sin(l) },
			{ x1 + 0.5 * cos(l), y1 + 0.5 * sin(l) },
			{ x1 + 0.5 * cos(r), y1 + 0.5 * sin(r) },
			{ x0 + 1.8 * cos(r), y0 + 1.8 * sin(r) },
		}
	end
	for i = 1, #curve - 1 do
		local a0, q0, p1, a1 = spines[i][3], spines[i][4], spines[i + 1][1], spines[i + 1][2]
		local b = { lerp(a0[1], q0[1], 0.1), lerp(a0[2], q0[2], 0.1) }
		local c = { lerp(a1[1], p1[1], 0.1), lerp(a1[2], p1[2], 0.1) }
		local ang = atan2(c[2] - b[2], c[1] - b[1]) + PI / 2
		for j = 0, 9 do
			local t = j / 9
			local d = sin(t * PI) * 2
			edge[#edge + 1] = { lerp(b[1], c[1], t) + cos(ang) * d, lerp(b[2], c[2], t) + sin(ang) * d }
		end
	end
	return concat(edge, reversed(curve))
end

-- row of small triangles, as on a tuna
local function finlet(curve, h)
	local angs, out = normals(curve), {}
	for i = 1, #curve do
		local w = i % 3 == 0 and h * (1 - (i - 1) / (#curve - 1) * 0.5) or 0
		out[i] = { curve[i][1] + cos(angs[i]) * w, curve[i][2] + sin(angs[i]) * w }
	end
	out = resample(out, 2)
	for _, p in ipairs(out) do
		local d = noise(p[1] * 0.1, p[2] * 0.1) * 2 - 3
		p[1], p[2] = p[1] + d, p[2] + d
	end
	out[#out + 1] = curve[#curve]
	return concat(out, reversed(curve))
end

-- small round fin before the tail, as on a salmon
local function fin_adipose(curve, dx, dy, r)
	local mid = curve[floor(#curve / 2) + 1]
	local c, p1, p2 = { mid[1] + dx, mid[2] + dy }, curve[1], curve[#curve]
	local a1 = atan2(p1[2] - c[2], p1[1] - c[1]) + math.acos(r / dist(c, p1))
	local a2 = atan2(p2[2] - c[2], p2[1] - c[1]) - math.acos(r / dist(c, p2)) - PI * 2
	while a2 < a1 do
		a2 = a2 + PI * 2
	end
	local out = { p1 }
	for i = 0, 19 do
		local a = lerp(a1, a2, i / 19)
		out[#out + 1] = { c[1] + cos(a) * r, c[2] + sin(a) * r }
	end
	out[#out + 1] = p2
	out = resample(out, 3)
	for i, p in ipairs(out) do
		local d = (noise(p[1] * 0.01, p[2] * 0.01) - 0.5) * sin((i - 1) / (#out - 1) * PI) * 50
		p[1], p[2] = p[1] + d, p[2] + d
	end
	return concat(out, reversed(curve))
end

local function deviate(n)
	return rand() * 2 * n - n
end

-- sin(t * PI) ^ 0.5, with rounding below zero at t = 1 clamped
local function dome(t)
	return math.max(0, sin(t * PI)) ^ 0.5
end

local TAILS = {
	[0] = function(t)
		return (75 - (10 + noise(t * 3) * 10) * sin(3 * t * PI - PI)) / 75
	end,
	function(t)
		return sin(t * PI) * 0.5 + 0.5
	end,
	function(t)
		return math.abs(cos(PI * t)) * 0.8 + 0.2
	end,
	function(t)
		return 1 - sin(t * PI) * 0.3
	end,
	function(t)
		return (1 - sin(t * PI) * 0.6) * (1 - t * 0.45)
	end,
	function(t)
		return 1 - math.max(0, sin(t * PI)) ^ 0.4 * 0.55
	end,
}

-- head ---------------------------------------------------------------------------------

local function segment_dist(p, a, b)
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local len = dx * dx + dy * dy
	local t = len ~= 0 and ((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / len or 0
	t = math.min(math.max(t, 0), 1)
	return dist(p, { a[1] + t * dx, a[2] + t * dy })
end

-- nose (x0, y0), top of the gill p1, bottom of the gill p2
local function fish_head(x0, y0, p1, p2, a)
	local x1, y1, x2, y2 = p1[1], p1[2], p2[1], p2[2]
	local top, bottom, gill = {}, {}, {}
	local function wobble(x, y, t)
		local s = 1.01 - t
		return { x + (noise(x * 0.01, y * 0.01, 9) * 40 - 20) * s, y + (noise(x * 0.01, y * 0.01, 8) * 40 - 20) * s }
	end
	for i = 0, 19 do
		local t = i / 19
		local c, s = cos(PI / 2 * t), sin(PI / 2 * t)
		top[i + 1] = wobble(x1 - pow(c, 1.5) * (x1 - x0), y0 - pow(s, 1.5) * (y0 - y1), t)
		bottom[20 - i] = wobble(x2 - pow(c, 0.8) * (x2 - x0), y0 + pow(s, 1.5) * (y2 - y0), t)
	end
	local ang = atan2(y2 - y1, x2 - x1) - PI / 2
	for i = 1, 18 do
		local t = i / 19
		local r = noise(t * 2, 1.2) * dome(t) * 20
		gill[i] = { lerp(x1, x2, t) + cos(ang) * r, lerp(y1, y2, t) + sin(ang) * r }
	end

	local eye = { x0 * 0.475 + x1 * 0.375 + x2 * 0.15, y0 * 0.475 + y1 * 0.375 + y2 * 0.15 }
	local d0 = segment_dist(eye, { x0, y0 }, p1)
	local d1 = segment_dist(eye, { x0, y0 }, p2)
	local size = a.eye_size
	if d0 < size and d1 < size then
		size = math.min(d0, d1)
	elseif d0 < size then
		local slope = atan2(y1 - y0, x1 - x0) + PI / 2
		eye = { (x0 + x1) / 2 + cos(slope) * size, (y0 + y1) / 2 + sin(slope) * size }
	end

	local corner, lip = bottom[19 - a.mouth_size], bottom[19]
	local jaw_len = dist(corner, lip) * a.jaw_size
	local jaw_ang = atan2(lip[2] - corner[2], lip[1] - corner[1]) - (a.has_teeth * 0.5 + 0.5) * a.jaw_open * PI / 4
	local chin = { corner[1] + cos(jaw_ang) * jaw_len, corner[2] + sin(jaw_ang) * jaw_len }

	local back = top[20]
	return {
		outline = concat(top, gill, bottom),
		-- everything in front of the gill; the body and side fin are hidden there
		front = concat({ { 0, 0 }, { back[1], 0 }, back }, gill, { bottom[1], { bottom[1][1], 300 }, { 0, 300 } }),
		gill = gill,
		eye = { eye[1], eye[2], size },
		mouth = { corner, lip },
		jaw = { chin, corner, bottom[16 - a.mouth_size] },
	}
end

-- assembly -----------------------------------------------------------------------------

-- outlines of every part in fishdraw's 500 x 300 space, head on the left
function M.shape(seed)
	jsr, perlin = seed_from(seed), nil
	local a = generate_params()
	local f = { params = a }
	local back, belly = body_curve(a, -1), body_curve(a, 1)
	f.back, f.belly, f.body = back, belly, concat(back, reversed(belly))
	f.pattern = pattern_for(a)

	-- dorsal fin
	local ang0, ang1, length, curvature
	if a.dorsal_type == 0 then
		ang0, ang1, curvature = 0.2 + deviate(0.05), 0.3 + deviate(0.05), 0
		length = function(t)
			return (0.3 + noise(t * 3) * 0.7) * a.dorsal_length * dome(t)
		end
	else
		ang0, ang1, curvature = 0.6 + deviate(0.05), 0.3 + deviate(0.05), a.dorsal_length / 8
		length = function(t)
			return a.dorsal_length * ((t - 1) ^ 2 * 0.5 + (1 - t) * 0.5)
		end
	end
	local root = slice(back, a.dorsal_start, a.dorsal_end)
	if a.dorsal_texture_type == 0 then
		f.dorsal = fin_a(resample(root, 5), ang0, ang1, length, false, curvature, 0)
	else
		f.dorsal = fin_b(resample(root, 15), ang0, ang1, length)
	end

	-- side fin
	local from, to = back[a.wing_start + 1], belly[a.wing_end + 1]
	local wx, wy = lerp(from[1], to[1], a.wing_y), lerp(from[2], to[2], a.wing_y)
	root = {}
	for i = 0, 9 do
		root[i + 1] = { wx, lerp(wy - a.wing_width / 2, wy + a.wing_width / 2, i / 9) }
	end
	local softness
	if a.wing_type == 0 then
		ang0, ang1, softness, curvature = -0.4 + deviate(0.05), 0.4 + deviate(0.05), 10, 0
		length = function(t)
			return (40 + (20 + noise(t * 3) * 70) * dome(t)) / 130 * a.wing_length
		end
	else
		ang0, ang1, softness, curvature = deviate(0.05), 0.4 + deviate(0.05), 5, a.wing_length / 25
		length = function(t)
			return a.wing_length * (1 - t * 0.95)
		end
	end
	if a.wing_texture_type == 0 then
		f.wing = fin_a(resample(root, 1.5), ang0, ang1, length, true, curvature, 0, softness)
	else
		f.wing = fin_b(resample(root, 4), ang0, ang1, length)
	end

	-- pelvic fin
	if a.pelvic_type == 0 then
		ang0, ang1 = -0.8 + deviate(0.05), -0.5 + deviate(0.05)
		length = function(t)
			return (10 + (15 + noise(t * 3) * 60) * dome(t)) / 85 * a.pelvic_length
		end
	else
		ang0, ang1 = -0.9 + deviate(0.05), -0.3 + deviate(0.05)
		length = function(t)
			return (t * 0.5 + 0.5) * a.pelvic_length
		end
	end
	root = reversed(slice(belly, a.pelvic_start, a.pelvic_end))
	if a.pelvic_texture_type == 0 then
		f.pelvic = fin_a(resample(root, a.pelvic_type == 1 and 2 or 5), ang0, ang1, length)
	else
		f.pelvic = fin_b(resample(root, a.pelvic_type == 1 and 2 or 15), ang0, ang1, length)
	end

	-- anal fin
	ang0, ang1 = -0.4 + deviate(0.05), -0.4 + deviate(0.05)
	if a.anal_type == 0 then
		length = function(t)
			return (10 + (10 + noise(t * 3) * 30) * dome(t)) / 50 * a.anal_length
		end
	else
		length = function(t)
			return a.anal_length * (t * t * 0.8 + 0.2)
		end
	end
	root = reversed(slice(belly, a.anal_start, a.anal_end))
	if a.anal_texture_type == 0 then
		f.anal = fin_a(resample(root, 5), ang0, ang1, length)
	else
		f.anal = fin_b(resample(root, 15), ang0, ang1, length)
	end

	-- tail
	local width = dist(back[31], belly[31])
	local step = width / math.max(math.min(trunc(width / 1.5), 20), 8)
	local at = (a.tail_type == 0 or a.tail_type == 2) and 32 or 31
	if a.tail_type == 2 then
		step = step * 0.7
	end
	curvature = a.tail_type == 2 and a.tail_length / 8 or 0
	f.tail = fin_a(resample({ back[at], belly[at] }, step), -0.6, 0.6, function(t)
		return TAILS[a.tail_type](t) * a.tail_length
	end, true, curvature, -curvature)

	-- finlets
	f.finlets = {}
	if a.finlet_type == 1 then
		f.finlets[1] = finlet(resample(slice(back, a.dorsal_end, -2), 5), 5)
		root = resample(reversed(slice(belly, a.anal_end, -2)), 5)
		if #root > 1 then
			f.finlets[2] = finlet(root, 5)
		end
	elseif a.finlet_type == 2 then
		f.finlets[1] = fin_adipose(resample(slice(back, 27, 30), 5), 20, -5, 6)
	elseif a.finlet_type == 3 then
		root = resample(slice(back, a.dorsal_end + 2, -3), 5)
		if #root > 2 then
			f.finlets[1] = fin_a(root, 0.2, 0.3, function(t)
				return (0.3 + noise(t * 3) * 0.7) * a.dorsal_length * 0.6 * dome(t)
			end)
		end
	end

	local neck = a.neck_type == 0 and { 7, 6 } or { 6, 7 }
	f.head = fish_head(50 - a.head_length, 150 + a.nose_height, back[neck[1]], belly[neck[2]], a)
	f.jsr, f.perlin = jsr, perlin
	return f
end

-- pixels -------------------------------------------------------------------------------

-- inside test for a polygon, with a bounding box check first
local function region(poly)
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, p in ipairs(poly) do
		x0, y0, x1, y1 = math.min(x0, p[1]), math.min(y0, p[2]), math.max(x1, p[1]), math.max(y1, p[2])
	end
	return function(x, y)
		if x < x0 or x > x1 or y < y0 or y > y1 then
			return false
		end
		local inside, q = false, poly[#poly]
		for i = 1, #poly do
			local p = poly[i]
			if (p[2] > y) ~= (q[2] > y) and x < (q[1] - p[1]) * (y - p[2]) / (q[2] - p[2]) + p[1] then
				inside = not inside
			end
			q = p
		end
		return inside
	end
end

-- Rows of one character per pixel for a fish from M.shape, scaled to fit width x height and
-- facing right. Keys match the dashboard palette: 3 body, 6 fins, 8 dark, F pale, 0 black,
-- "." transparent.
function M.render(f, width, height)
	-- patterns and speckles draw from this fish's own noise and random numbers
	jsr, perlin = f.jsr, f.perlin
	local front = region(f.head.front)

	-- bounds of what stays visible, then one scale for both axes
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	local function grow(poly, hidden)
		for _, p in ipairs(poly) do
			if not (hidden and hidden(p[1], p[2])) then
				x0, y0, x1, y1 = math.min(x0, p[1]), math.min(y0, p[2]), math.max(x1, p[1]), math.max(y1, p[2])
			end
		end
	end
	grow(f.head.outline)
	grow(f.head.jaw)
	grow(f.tail)
	grow(f.dorsal)
	grow(f.pelvic)
	grow(f.anal)
	for _, p in ipairs(f.finlets) do
		grow(p)
	end
	grow(f.body, front)
	grow(f.wing, front)
	local unit = math.max((x1 - x0) / width, (y1 - y0) / height)
	local cols = math.min(width, math.ceil((x1 - x0) / unit - 1e-9))
	local rows = math.min(height, math.ceil((y1 - y0) / unit - 1e-9))

	local body, head, jaw, wing = region(f.body), region(f.head.outline), region(f.head.jaw), region(f.wing)
	local tail, dorsal, pelvic, anal = region(f.tail), region(f.dorsal), region(f.pelvic), region(f.anal)
	local finlets = vim.tbl_map(region, f.finlets)

	-- share of body height at (x, y): 0 on the back, 1 on the belly
	local function depth(x, y)
		local t = (x - f.back[1][1]) / f.params.body_length * 31
		local i = math.min(math.max(floor(t), 0), 30) + 1
		local k = math.min(math.max(t - (i - 1), 0), 1)
		local top = lerp(f.back[i][2], f.back[i + 1][2], k)
		return (y - top) / (lerp(f.belly[i][2], f.belly[i + 1][2], k) - top)
	end
	local function skin(x, y, patterned)
		local d = depth(x, y)
		if d > M.BELLY then
			return "F"
		end
		if d < M.BACK or (patterned and f.pattern and f.pattern(x, y)) then
			return "8"
		end
		return "3"
	end
	-- parts from front to back
	local function color_at(x, y)
		if head(x, y) then
			return skin(x, y, false)
		end
		if jaw(x, y) then
			return "F"
		end
		local hidden = front(x, y)
		if not hidden and wing(x, y) then
			return "6"
		end
		if tail(x, y) then
			return "6"
		end
		if not hidden and body(x, y) then
			return skin(x, y, true)
		end
		if dorsal(x, y) then
			return f.pattern and f.pattern(x, y) and "8" or "6"
		end
		if pelvic(x, y) or anal(x, y) then
			return "6"
		end
		for _, fin in ipairs(finlets) do
			if fin(x, y) then
				return "6"
			end
		end
	end

	local grid, n = {}, M.SAMPLES
	for row = 1, rows do
		grid[row] = {}
		for col = 1, cols do
			local votes, total, best = {}, 0, "."
			for sy = 1, n do
				for sx = 1, n do
					-- mirrored, so the head is on the right
					local c = color_at(x1 - (col - 1 + (sx - 0.5) / n) * unit, y0 + (row - 1 + (sy - 0.5) / n) * unit)
					if c then
						votes[c], total = (votes[c] or 0) + 1, total + 1
						if not votes[best] or votes[c] > votes[best] then
							best = c
						end
					end
				end
			end
			grid[row][col] = total >= n * n * M.COVERAGE and best or "."
		end
	end

	local function cell(x, y)
		return floor((x1 - x) / unit) + 1, floor((y - y0) / unit) + 1
	end
	local function paint(col, row, c, over)
		if
			grid[row]
			and grid[row][col]
			and grid[row][col] ~= "."
			and (not over or over:find(grid[row][col], 1, true))
		then
			grid[row][col] = c
		end
	end
	-- speckles are smaller than a pixel in fishdraw, so they are spaced in pixels here
	if f.params.pattern_type == 4 then
		for _, p in ipairs(poisson_disk(cols, rows, M.SPECKLE * math.max(f.params.pattern_scale, 0.7))) do
			local x, y = x1 - p[1] * unit, y0 + p[2] * unit
			if not front(x, y) and body(x, y) and y / 300 <= math.max(0.4, rand()) + 0.1 then
				paint(floor(p[1]) + 1, floor(p[2]) + 1, "8", "3")
			end
		end
	end
	-- gill and mouth lines
	for _, p in ipairs(f.head.gill) do
		local col, row = cell(p[1], p[2])
		paint(col, row, "8", "3")
	end
	local corner, lip = f.head.mouth[1], f.head.mouth[2]
	for i = 0, 8 do
		local col, row = cell(lerp(corner[1], lip[1], i / 8), lerp(corner[2], lip[2], i / 8))
		paint(col, row, "0")
	end
	-- eye: white disk of at least 2 pixels with a black pupil on the front side
	local ecol, erow = cell(f.head.eye[1], f.head.eye[2])
	local size = math.min(math.max(floor(f.head.eye[3] * 2 / unit + 0.5), 2), 4)
	local left, top = ecol - floor(size / 2), erow - floor(size / 2)
	for row = top, top + size - 1 do
		for col = left, left + size - 1 do
			local edge = (row == top or row == top + size - 1) and (col == left or col == left + size - 1)
			if size < 4 or not edge then
				paint(col, row, "F")
			end
		end
	end
	for row = erow - (size > 2 and 1 or 0), erow do
		paint(left + size - (size > 3 and 2 or 1), row, "0")
	end

	local out = {}
	for row = 1, rows do
		out[row] = table.concat(grid[row])
	end
	return out
end

return M

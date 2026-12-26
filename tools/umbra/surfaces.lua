--!native
-- Paints Umbra's own floorboards, painted walls, panelling, stone, concrete and tiles as pixels, so nothing has to be uploaded.
-- Every picture tiles without a seam. paint(kind, rest) returns colour, normal and roughness as RGBA buffers.
local N = 1024 -- pixels along the picture being painted
local M = {
	-- plain surfaces need far fewer pixels, which saves loading time and memory
	RES = { boards = 1024, plaster = 512, softwall = 512, panel = 512, timber = 512, weave = 256, metal = 256, stone = 1024, concrete = 512, tiles = 1024 },
	KINDS = { "plaster", "panel", "boards", "tiles", "softwall", "stone", "concrete" },
}
local floor, abs, max, min, sin, cos = math.floor, math.abs, math.max, math.min, math.sin, math.cos
local rf, wf, wu = buffer.readf32, buffer.writef32, buffer.writeu8

-- smooth random blobs, fx by fy of them across the tile, added to a layer
local function add(into, fx, fy, seed, amount, rest)
	local r = Random.new(seed)
	local grid = table.create(fx * fy)
	for i = 1, fx * fy do grid[i] = r:NextNumber() - 0.5 end
	local at = 0
	for y = 0, N - 1 do
		local v = y * fy / N
		local j = floor(v)
		local t = v - j
		t = t * t * (3 - 2 * t)
		local row, below = j * fx, ((j + 1) % fy) * fx
		for x = 0, N - 1 do
			local u = x * fx / N
			local i = floor(u)
			local s = u - i
			s = s * s * (3 - 2 * s)
			local k = i + 1
			if k == fx then k = 0 end
			local a, b, c, d = grid[row + i + 1], grid[row + k + 1], grid[below + i + 1], grid[below + k + 1]
			local top = a + (b - a) * s
			wf(into, at, rf(into, at) + (top + (c + (d - c) * s - top) * t) * amount)
			at += 4
		end
		if y % 64 == 0 then rest() end
	end
end

local function layer(seed, amount, rest, ...)
	local out = buffer.create(N * N * 4)
	local sizes = { ... }
	for i = 1, #sizes, 2 do
		add(out, sizes[i], sizes[i + 1], seed + i, amount, rest)
		amount *= 0.58
	end
	return out
end

local function clamp(v) return max(0, min(1, v)) end
local function step(a, b, v)
	v = clamp((v - a) / (b - a))
	return v * v * (3 - 2 * v)
end

-- each painter gives, for one pixel: red, green, blue (0-1), height (studs-ish) and roughness (0-1)
-- Mark, Dec 24: dark and gritty, but the walls stay clean. Age shows in tone, grain and relief, never as stains, drips or cracks.
local painters = {}

-- dark old floorboards
function painters.boards(rest)
	local ROWS = 10
	local r = Random.new(4)
	local tone, joint, warm = {}, {}, {}
	for i = 0, ROWS - 1 do
		joint[i] = r:NextNumber()
		for k = 0, 1 do
			tone[i * 2 + k] = r:NextNumber(0.82, 1.1)
			warm[i * 2 + k] = r:NextNumber(-0.008, 0.022)
		end
	end
	local grain = layer(11, 1, rest, 9, 130, 14, 300, 30, 512, 60, 340)
	local wave = layer(31, 1, rest, 4, 24, 9, 60)
	local wear = layer(51, 1, rest, 3, 3, 7, 7, 19, 19, 60, 60)
	return function(x, y, at)
		local v = y * ROWS / N
		local i = floor(v)
		local across = v - i
		local u = x / N + joint[i]
		local k = floor(u * 2) % 2
		local along = u * 2 % 1
		local id = i * 2 + k
		local seam = min(min(across, 1 - across) * 102, min(along, 1 - along) * 512)
		local gap = 1 - step(0.8, 3.2, seam)
		local g, w, d = rf(grain, at), rf(wave, at), rf(wear, at)
		local worn = step(0.02, 0.5, d)
		local light = tone[id] * (0.98 + g * 0.42 + w * 0.12) * (0.99 + worn * 0.05)
		-- nail heads near each end
		local nx, ny = (min(along, 1 - along) * 512 - 14), min(abs(across - 0.22), abs(across - 0.78)) * 102
		local nail = if nx * nx + ny * ny < 7 then 1 else 0
		light *= (1 - gap * 0.9) * (1 - nail * 0.6)
		return 0.215 * light + warm[id] * light * 0.6, 0.172 * light, 0.138 * light, -gap * 0.9 + g * 0.16 - nail * 0.2 + (tone[id] - 0.9) * 0.2, 0.7 - worn * 0.05 + g * 0.2 + gap * 0.3
	end
end

function painters.plaster(rest)
	local big = layer(101, 1, rest, 3, 3, 7, 7, 15, 15, 33, 33)
	local fine = layer(131, 1, rest, 60, 60, 128, 128, 256, 256)
	return function(x, y, at)
		local b, f = rf(big, at), rf(fine, at)
		-- old trowelled plaster: soft shifts of tone and a rough skin, but one colour all over, never a stain
		local light = 0.88 + b * 0.05 + f * 0.09
		return 0.45 * light, 0.436 * light, 0.405 * light, f * 0.13 + b * 0.12, 0.88 - f * 0.1
	end
end

-- breakable walls: plain upright boards in dark olive paint, so they always stand out from the plaster. Mark hates wallpaper.
function painters.softwall(rest)
	local grain = layer(231, 1, rest, 200, 6, 128, 14)
	local fine = layer(251, 1, rest, 90, 90, 256, 256)
	return function(x, y, at)
		local u = x * 14 / N
		local i = floor(u)
		local px = u - i
		local groove = 1 - step(0.8, 3.2, min(px, 1 - px) * N / 14)
		local g, f = rf(grain, at), rf(fine, at)
		local light = (0.96 + (i * 5 % 7) * 0.012 + g * 0.12 + f * 0.05) * (1 - groove * 0.6)
		return 0.25 * light, 0.255 * light, 0.205 * light, -groove * 1.1 + g * 0.1, 0.66 + f * 0.1
	end
end

-- framed wall panelling for the lower part of a wall, left pale so each room can tint it. Five studs a picture, floor at the bottom.
function painters.panel(rest)
	local grain = layer(261, 1, rest, 90, 5, 180, 9)
	return function(x, y, at)
		local g = rf(grain, at)
		local up = (1 - y / N) * 5
		local u = x * 2 / N
		local across = (u - floor(u)) * 2.5
		-- distance inside the sunken field, in studs
		local e = min(min(across, 2.5 - across) - 0.26, min(up - 0.62, 2.36 - up))
		local slope = step(0, 0.07, e)
		local raised = step(0.16, 0.26, e)
		local line = (1 - step(0, 0.03, abs(e))) * 0.35 + (1 - step(0, 0.03, abs(e - 0.16))) * 0.16
		local base = 1 - step(0, 0.03, abs(up - 0.42))
		local light = 0.88 * (1 + g * 0.06) * (1 - line - base * 0.3)
		return light, light, light, -slope * 1.6 + raised * 1.1 - base * 0.7 + g * 0.05, 0.52
	end
end

-- fine straight grain and plain woven cloth for the furniture, left pale so each piece keeps its own colour
function painters.timber(rest)
	local grain = layer(601, 1, rest, 3, 90, 6, 200, 12, 330)
	return function(x, y, at)
		local g = rf(grain, at)
		local light = 0.86 * (1 + g * 0.2)
		return light, light, light, g * 0.05, 0.46 + g * 0.08
	end
end

-- polished brass: nearly plain, with faint turning marks and a gloss that wanders a little
function painters.metal(rest)
	local marks = layer(641, 1, rest, 3, 90)
	local soft = layer(661, 1, rest, 4, 4, 11, 11)
	return function(x, y, at)
		local m, s = rf(marks, at), rf(soft, at)
		local light = 0.92 + m * 0.06 + s * 0.08
		return light, light, light, m * 0.03, 0.22 + s * 0.12 + m * 0.04
	end
end

function painters.weave(rest)
	local soft = layer(621, 1, rest, 40, 40)
	return function(x, y, at)
		local a, b = sin(x * 0.3927), sin(y * 0.3927) -- sixteen pixels a thread, so the picture still tiles
		local over = if ((x // 8) + (y // 8)) % 2 == 0 then abs(a) else abs(b)
		local light = 0.8 + over * 0.1 + rf(soft, at) * 0.04
		return light, light, light, over * 0.25, 0.95
	end
end

-- courses of old cut stone
function painters.stone(rest)
	local r = Random.new(7)
	-- courses of uneven height, each cut into uneven blocks
	local rows, edges, y = {}, {}, 0
	local heights = { 0.15, 0.11, 0.17, 0.12, 0.16, 0.13, 0.16 }
	for i, h in heights do
		local cuts, x = {}, r:NextNumber(0, 0.1)
		local first = x
		while x < first + 0.86 do
			table.insert(cuts, { x, r:NextNumber(0.86, 1.1), r:NextNumber(-0.008, 0.018), r:NextNumber(-0.5, 0.5) })
			x += r:NextNumber(0.15, 0.3)
		end
		rows[i], edges[i] = cuts, y
		y += h
	end
	local bend = layer(301, 1, rest, 9, 9, 21, 21)
	local face = layer(331, 1, rest, 12, 12, 30, 30, 80, 80, 200, 200)
	local fine = layer(361, 1, rest, 150, 150, 380, 380)
	local damp = layer(391, 1, rest, 2, 2, 5, 5, 13, 13)
	return function(x, py, at)
		local b, f, g, d = rf(bend, at), rf(face, at), rf(fine, at), rf(damp, at)
		local v, u = (py / N + b * 0.018) % 1, (x / N + f * 0.014) % 1
		local i = 1
		while i < 7 and v >= edges[i + 1] do i += 1 end
		local top = edges[i]
		local dy = min(v - top, (edges[i + 1] or 1) - v)
		local cuts = rows[i]
		local n = #cuts
		local first = cuts[1][1]
		if u < first then u += 1 end
		local k = n
		while k > 1 and u < cuts[k][1] do k -= 1 end
		local block = cuts[k]
		local right = if k < n then cuts[k + 1][1] else first + 1
		local dx = min(u - block[1], right - u)
		local e = min(dx, dy) + f * 0.006
		local mortar = 1 - step(0.004, 0.011, e)
		local round = step(0.004, 0.03, e)
		local light = block[2] * (0.92 + f * 0.24 + g * 0.2) * (0.78 + 0.22 * round) * (0.97 + d * 0.06)
		local red, green, blue = 0.345 + block[3], 0.335, 0.315 - block[3]
		if mortar > 0 then
			local m = 0.75 + g * 0.5 + d * 0.05
			red, green, blue, light = red + (0.29 - red) * mortar, green + (0.28 - green) * mortar, blue + (0.26 - blue) * mortar, light + (m - light) * mortar
		end
		return red * light, green * light, blue * light, round * 1.5 + f * 0.75 + g * 0.2 + block[4] * 0.2 * round, 0.86 - f * 0.1
	end
end

-- worn concrete with a straight joint every six studs
function painters.concrete(rest)
	local big = layer(401, 1, rest, 3, 3, 7, 7, 15, 15, 33, 33)
	local fine = layer(431, 1, rest, 100, 100, 250, 250)
	return function(x, y, at)
		local b, f = rf(big, at), rf(fine, at)
		local px, py = x * 2 / N % 1, y * 2 / N % 1
		local joint = 1 - step(0.5, 1.6, min(min(px, 1 - px), min(py, 1 - py)) * N / 2)
		local light = (0.92 + b * 0.12 + f * 0.13) * (1 - joint * 0.5)
		return 0.315 * light, 0.31 * light, 0.295 * light, f * 0.2 + b * 0.15 - joint * 0.8, 0.72 + f * 0.1
	end
end

-- black and cream marble tiles
function painters.tiles(rest)
	local r = Random.new(9)
	local tone, hx, hy = {}, {}, {}
	for i = 0, 15 do tone[i], hx[i], hy[i] = r:NextNumber(0.82, 1.1), r:NextNumber(-0.25, 0.25), r:NextNumber(-0.25, 0.25) end
	local vein = layer(501, 1, rest, 5, 7, 12, 15, 29, 33, 70, 70)
	local dirt = layer(531, 1, rest, 3, 3, 8, 8, 22, 22, 64, 64)
	local fine = layer(561, 1, rest, 200, 200, 450, 450)
	return function(x, y, at)
		local u, v = x * 4 / N, y * 4 / N
		local i, j = floor(u), floor(v)
		local px, py = u - i, v - j
		local id = j * 4 + i
		local n, d, f = rf(vein, at), rf(dirt, at), rf(fine, at)
		local e = min(min(px, 1 - px), min(py, 1 - py)) * 256 + d * 3
		local grout = 1 - step(1.6, 3.6, e)
		local bevel = step(2, 9, e)
		local dark = (i + j) % 2 == 1
		local streak = 1 - step(0.004, 0.05, abs((n + hx[id]) % 0.5 - 0.25))
		local grime = step(0, 0.55, d)
		local light = tone[id] * (0.94 + n * 0.2 + f * 0.06) * (1 - grime * 0.05)
		local red, green, blue = 0.36, 0.35, 0.325
		if dark then
			red, green, blue = 0.13 + streak * 0.035, 0.13 + streak * 0.033, 0.135 + streak * 0.03
		else
			red, green, blue = red - streak * 0.035, green - streak * 0.035, blue - streak * 0.03
		end
		red, green, blue = red + (0.13 - red) * grout, green + (0.12 - green) * grout, blue + (0.105 - blue) * grout
		return red * light, green * light, blue * light, bevel * 0.7 + (px - 0.5) * hx[id] * 4 + (py - 0.5) * hy[id] * 4 + f * 0.05, 0.26 + grime * 0.05 + grout * 0.5 + f * 0.08
	end
end

function M.paint(kind, rest)
	N = M.RES[kind]
	local pixel = painters[kind](rest)
	local bytes = N * N * 4
	local colour, normal, rough, height = buffer.create(bytes), buffer.create(bytes), buffer.create(bytes), buffer.create(bytes)
	local at = 0
	for y = 0, N - 1 do
		for x = 0, N - 1 do
			local r, g, b, h, s = pixel(x, y, at)
			wu(colour, at, clamp(r) * 255)
			wu(colour, at + 1, clamp(g) * 255)
			wu(colour, at + 2, clamp(b) * 255)
			wu(colour, at + 3, 255)
			local q = clamp(s) * 255
			wu(rough, at, q)
			wu(rough, at + 1, q)
			wu(rough, at + 2, q)
			wu(rough, at + 3, 255)
			wf(height, at, h)
			at += 4
		end
		if y % 16 == 0 then rest() end
	end
	for y = 0, N - 1 do
		local row, up, down = y * N, ((y - 1) % N) * N, ((y + 1) % N) * N
		for x = 0, N - 1 do
			local left, right = if x == 0 then N - 1 else x - 1, if x == N - 1 then 0 else x + 1
			local nx = (rf(height, (row + left) * 4) - rf(height, (row + right) * 4)) * 1.6
			local ny = (rf(height, (down + x) * 4) - rf(height, (up + x) * 4)) * 1.6
			local k = 127.5 / math.sqrt(nx * nx + ny * ny + 1)
			local i = (row + x) * 4
			wu(normal, i, nx * k + 127.5)
			wu(normal, i + 1, ny * k + 127.5)
			wu(normal, i + 2, k + 127.5)
			wu(normal, i + 3, 255)
		end
		if y % 32 == 0 then rest() end
	end
	return colour, normal, rough
end

return M

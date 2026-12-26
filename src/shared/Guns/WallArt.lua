-- The pictures walls are made of, painted at run time (no uploads): paint, wood grain, end grain, broken fibres, torn plaster.
-- A picture with ROWS holds several versions stacked on top of each other; a Texture tiled ROWS times as tall as its
-- face, shifted by whole rows, shows one of them (see WallClient). Nothing Roblox-only in here apart from buffer and Random.
-- Pictures have no smaller copies for far away, so everything fine in them is low contrast.
local W = {}
W.INFO = { -- width, height in pixels, versions
	Paint = {128, 128, 1},    -- rolled wall paint: a see-through veil of tiny bumps, tiles
	Wood = {256, 256, 4},     -- sawn boards, grain running left to right; grey-brown, tinted by the wearer
	WoodV = {256, 256, 4},    -- the same, grain running up and down
	EndGrain = {32, 32, 1},   -- a board seen on its cut end
	Splinter = {128, 256, 8}, -- the broken end of a board: fibres of different lengths. Even rows point right, odd rows left
	Lip = {128, 256, 8},      -- along a hole: crumbs hanging into it (bottom), raw plaster, torn paper, then nothing (top)
	Gypsum = {128, 32, 1},    -- the cut thickness of a plaster sheet, paper on both sides
	Chunk = {64, 512, 8},     -- a broken-off slab of plaster, some paint still on it. Odd rows: the one before, seen from behind
}

local floor, abs, sin, sqrt, min, max = math.floor, math.abs, math.sin, math.sqrt, math.min, math.max
local function smooth(a, b, x) x = min(1, max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x) end

-- smooth random field, repeating every nx, ny cells
local function field(rng, nx, ny)
	local v = {}
	for i = 0, nx * ny - 1 do v[i] = rng:NextNumber() end
	return function(x, y)
		local xi, yi = floor(x), floor(y)
		local fx, fy = x - xi, y - yi
		fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
		local x0, x1, y0, y1 = xi % nx, (xi + 1) % nx, yi % ny * nx, (yi + 1) % ny * nx
		local a, b = v[y0 + x0], v[y1 + x0]
		a += (v[y0 + x1] - a) * fx
		b += (v[y1 + x1] - b) * fx
		return a + (b - a) * fy
	end
end

local function canvas(w, h)
	local buf = buffer.create(w * h * 4)
	return buf, function(x, y, r, g, b, a)
		local o = (y * w + x) * 4
		buffer.writeu8(buf, o, min(255, max(0, floor(r + 0.5)))); buffer.writeu8(buf, o + 1, min(255, max(0, floor(g + 0.5))))
		buffer.writeu8(buf, o + 2, min(255, max(0, floor(b + 0.5)))); buffer.writeu8(buf, o + 3, min(255, max(0, floor((a or 1) * 255 + 0.5))))
	end
end

local paint = {}

function paint.Paint(w, h, rest)
	local rng = Random.new(11)
	local a, b, c = field(rng, 26, 26), field(rng, 51, 51), field(rng, 9, 9)
	local buf, put = canvas(w, h)
	local function bump(x, y) return a(x / w * 26, y / h * 26) * 0.35 + b(x / w * 51, y / h * 51) * 0.65 end
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			-- lit from above: the slope of the bumps, light on their tops and dark underneath
			local s = (bump(x, y + 1) - bump(x, y - 1)) * 0.9 + (c(x / w * 9, y / h * 9) - 0.5) * 0.06
			if s > 0 then put(x, y, 255, 250, 238, min(0.10, s * 0.13)) else put(x, y, 38, 31, 22, min(0.16, -s * 0.2)) end
		end
		rest()
	end
	return buf
end

-- one board's look at (u, v): u along the grain 0..1 (repeats), v across it 0..1. Returns brightness 0..1.2 and warmth
local function board(rng, knot)
	local bend, wide, fine, pore, tone = field(rng, 3, 3), field(rng, 5, 7), field(rng, 6, 34), field(rng, 40, 48), field(rng, 4, 2)
	local rings, at = rng:NextNumber(6, 11), rng:NextNumber(0, 1)
	local ku, kv, kr = rng:NextNumber(0.15, 0.85), rng:NextNumber(0.25, 0.75), rng:NextNumber(0.05, 0.09)
	if not knot then kr = 0 end
	return function(u, v)
		-- the rings bend round a knot
		local du, dv = (u - ku) * 4.2, v - kv -- a board shows about 4 times as long as it's wide... per tile
		local d = sqrt(du * du + dv * dv * 0.6)
		local push = kr > 0 and kr * 1.6 / (d + kr) * math.sign(dv) or 0
		local x = (v - push * 0.5) * rings + (bend(u * 3, v * 1.5) - 0.5) * 1.9 + (wide(u * 5, v * 3) - 0.5) * 0.35 + at
		x += (bend(u * 3 + 1.3, v * 2.3) - 0.5) * 1.2 -- some rings wide, some narrow
		local r = x % 1
		local weight = 0.45 + 0.55 * tone(u * 4 + 0.5, math.floor(x) * 0.37)
		local late = smooth(0.35, 0.92, r) * (1 - smooth(0.93, 1, r)) -- summer wood: each ring darkens, then stops sharply
		local k = 0.9 - 0.24 * late * weight + (fine(u * 6, v * 34) - 0.5) * 0.3 + (tone(u * 4, v * 2) - 0.5) * 0.14
		if pore(u * 40, v * 48) > 0.86 then k -= 0.09 end
		if kr > 0 and d < kr * 2 then
			local e = smooth(kr * 0.9, kr * 1.7, d)
			k = k * e + (0.42 + 0.1 * sin(d * 160)) * (1 - e)
		end
		return k, late
	end
end

local function wood(w, h, rest, turned)
	local buf, put = canvas(w, h)
	local rows, rh = 4, h / 4
	for row = 0, rows - 1 do
		local b = board(Random.new(40 + row), row == 1)
		for y = 0, rh - 1 do
			local v = (y + 0.5) / rh
			local edge = 0.72 + 0.28 * smooth(0, 0.07, min(v, 1 - v)) -- worn, shaded corners
			for x = 0, w - 1 do
				local k, late = b(x / w, v)
				k *= edge
				local r, g, bl = 236 * k, (228 - 16 * late) * k, (214 - 34 * late) * k
				if turned then put(row * rh + y, x, r, g, bl) else put(x, row * rh + y, r, g, bl) end
			end
			rest()
		end
	end
	return buf
end
function paint.Wood(w, h, rest) return wood(w, h, rest, false) end
function paint.WoodV(w, h, rest) return wood(w, h, rest, true) end

function paint.EndGrain(w, h, rest)
	local rng = Random.new(5)
	local n, p = field(rng, 6, 6), field(rng, 32, 32)
	local buf, put = canvas(w, h)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local dx, dy = x / w - 0.3, y / h + 0.45 -- rings round a heart outside the board
			local r = (sqrt(dx * dx + dy * dy) * 9 + n(x / w * 6, y / h * 6) * 0.7) % 1
			local k = 0.82 - 0.26 * smooth(0.3, 0.9, r) * (1 - smooth(0.92, 1, r)) + (p(x, y) - 0.5) * 0.24
			put(x, y, 236 * k, 222 * k, 198 * k)
		end
	end
	rest()
	return buf
end

-- fibres: a bundle of thin points side by side, some long, some broken off short, the gaps between them dark at the root
function paint.Splinter(w, h, rest)
	local buf, put = canvas(w, h)
	local rh = h / 8
	for row = 0, 3 do
		local rng = Random.new(300 + row * 7)
		local fib, y0 = {}, -0.02
		while y0 < 1 do -- strands from one edge of the board to the other
			local wd = rng:NextNumber(0.05, 0.17)
			local len = rng:NextNumber() < 0.28 and rng:NextNumber(0.6, 0.99) or rng:NextNumber(0.18, 0.55)
			table.insert(fib, {c = y0 + wd / 2, w = wd, len = len, lean = rng:NextNumber(-0.1, 0.1), tip = rng:NextNumber(-0.5, 0.5), k = rng:NextNumber(0.8, 1.08)})
			y0 += wd * rng:NextNumber(0.75, 0.95)
		end
		local grain, fray = field(rng, 8, 40), field(rng, 26, 30)
		for y = 0, rh - 1 do
			for x = 0, w - 1 do
				local r, g, b, al = 0, 0, 0, 0
				for s = 0, 3 do -- soft edges
					local u, v = (x + 0.25 + 0.5 * (s % 2)) / w, (y + 0.25 + 0.5 * floor(s / 2)) / rh
					local best, bk
					for _, f in ipairs(fib) do
						if u < f.len then
							local t = u / f.len
							local half = f.w / 2 * (1 - t ^ 1.7) * (0.9 + 0.3 * fray(u * 26, f.c * 30))
							local mid = f.c + f.lean * t * t + f.tip * f.w * t
							local d = abs(v - mid)
							if d < half and (not best or f.len > best.len) then best, bk = f, 1 - 0.35 * smooth(0.45, 1, d / half) end
						end
					end
					if best then
						local k = best.k * bk * (0.84 + 0.3 * grain(u * 8, v * 40)) * (0.8 + 0.2 * smooth(0, 0.25, u))
						r += 242 * k; g += 226 * k; b += 196 * k; al += 1
					end
				end
				if al > 0 and x > 0 and x < w - 1 and y > 0 and y < rh - 1 then -- a clear edge, or the next version would show along it
					put(x, row * 2 * rh + y, r / al, g / al, b / al, al / 4)
					put(w - 1 - x, (row * 2 + 1) * rh + y, r / al, g / al, b / al, al / 4)
				end
			end
			rest()
		end
	end
	return buf
end

-- The torn lip. Each version starts and ends at the same heights, so any two fit side by side along a hole.
-- Heights as shares of the picture from the bottom: the cut line sits at W.LIP_CUT, everything under it hangs into the hole.
W.LIP_CUT = 0.36
function paint.Lip(w, h, rest)
	local buf, put = canvas(w, h)
	local rh = h / 8
	for row = 0, 7 do
		local rng = Random.new(700 + row * 13)
		local function line(n, amp) -- a jagged line, straight from point to point: 0 at both ends
			local v = {}
			for i = 0, n do v[i] = (i == 0 or i == n) and 0 or rng:NextNumber(-amp, amp) end
			return function(u) local x = u * n; local i = min(n - 1, floor(x)); return v[i] + (v[i + 1] - v[i]) * (x - i) end
		end
		local a1, a2, a3 = line(3, 0.15), line(8, 0.09), line(29, 0.03)
		local p1, p2, p3 = line(3, 0.2), line(7, 0.13), line(26, 0.03)
		local g1, g2 = line(6, 0.13), line(17, 0.07)
		local crumb, grit, spot = field(rng, 12, 5), field(rng, 40, 12), field(rng, 9, 4)
		for y = 0, rh - 1 do
			for x = 0, w - 1 do
				local r, g, b, al = 0, 0, 0, 0
				for s = 0, 3 do
					local u, v = (x + 0.25 + 0.5 * (s % 2)) / w, 1 - (y + 0.25 + 0.5 * floor(s / 2)) / rh
					local low = 0.2 + a1(u) + a2(u) + a3(u)         -- where the crumbs stop, over the hole
					local top = 0.7 + p1(u) + p2(u) + p3(u)        -- where the paint tore
					local paper = 0.56 + g1(u) + g2(u)              -- bare plaster under it, brown paper over it
					if v > low and v < top then
						local c, n = crumb(u * 12, v * 5), grit(u * 40, v * 12)
						local cr, cg, cb
						if v < paper or spot(u * 9, v * 4) > 0.68 then
							local k = 0.76 + 0.2 * c + 0.16 * (n - 0.5)
							k *= 0.62 + 0.38 * smooth(low, low + 0.13, v) -- it turns away into the dark
							if c < 0.27 then k *= 0.8 end
							cr, cg, cb = 206 * k, 197 * k, 180 * k
						else
							local k = 0.74 + 0.3 * n + 0.24 * (c - 0.5)
							cr, cg, cb = 162 * k, 134 * k, 102 * k
							if v < paper + 0.03 then cr *= 0.75; cg *= 0.72; cb *= 0.7 end
						end
						if top - v < 0.04 then cr, cg, cb = cr * 0.62, cg * 0.6, cb * 0.57 end -- shade under the torn paint
						r += cr; g += cg; b += cb; al += 1
					end
				end
				if al > 0 and y > 0 and y < rh - 1 then put(x, row * rh + y, r / al, g / al, b / al, al / 4) end
			end
			rest()
		end
	end
	return buf
end

function paint.Gypsum(w, h, rest)
	local rng = Random.new(21)
	local a, b, c = field(rng, 16, 5), field(rng, 60, 16), field(rng, 128, 32)
	local buf, put = canvas(w, h)
	for y = 0, h - 1 do
		local v = (y + 0.5) / h
		for x = 0, w - 1 do
			local n = a(x / w * 16, v * 5)
			local k = 0.72 + 0.24 * n + 0.2 * (b(x / w * 60, v * 16) - 0.5) + 0.12 * (c(x, y) - 0.5)
			if n < 0.24 then k *= 0.78 end
			local e = min(v, 1 - v) + (n - 0.5) * 0.08
			if e < 0.11 then put(x, y, 158 * k, 128 * k, 96 * k) else put(x, y, 210 * k, 202 * k, 186 * k) end
		end
	end
	rest()
	return buf
end

function paint.Chunk(w, h, rest)
	local buf, set = canvas(w, h)
	local function put(x, y, r, g, b)
		set(x, y, r, g, b)
		set(w - 1 - x, y + h / 8, r, g, b)
	end
	local rh = h / 8
	for row = 0, 3 do
		local rng = Random.new(900 + row * 5)
		-- corners at random distances, straight breaks between them
		local n, pts = rng:NextInteger(6, 9), {}
		for i = 1, n do
			local a = (i + rng:NextNumber(-0.3, 0.3)) / n * 6.2832
			pts[i] = {a = a, r = rng:NextNumber(0.55, 0.98)}
		end
		local nib, crumb, grit = field(rng, 30, 3), field(rng, 8, 8), field(rng, 30, 30)
		local cx, cy, pr = rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3), rng:NextNumber(0.35, 0.65)
		for y = 0, rh - 1 do
			for x = 0, w - 1 do
				local px, py = ((x + 0.5) / w * 2 - 1) * 1.06, ((y + 0.5) / rh * 2 - 1) * 1.06
				local d, a = sqrt(px * px + py * py), math.atan2(py, px) % 6.2832
				local p, q = pts[n], pts[1]
				for i = 1, n do if pts[i].a % 6.2832 > a then break end; p, q = pts[i], pts[i % n + 1] end
				local span = (q.a - p.a) % 6.2832; local t = span > 0 and ((a - p.a) % 6.2832) / span or 0
				local edge = min(0.99, p.r + (q.r - p.r) * min(1, t) + (nib(a / 6.2832 * 30, 1) - 0.5) * 0.12)
				if d < edge then
					local c, g = crumb(px * 4 + 4, py * 4 + 4), grit(px * 15 + 15, py * 15 + 15)
					local k = 0.72 + 0.2 * c + 0.2 * (g - 0.5)
					if edge - d < 0.07 then k *= 0.75 end
					local onPaint = sqrt((px - cx) ^ 2 + (py - cy) ^ 2) + (c - 0.5) * 0.5
					if onPaint < pr then put(x, row * 2 * rh + y, 192 * (0.9 + 0.1 * g), 183 * (0.9 + 0.1 * g), 160 * (0.9 + 0.1 * g))
					elseif onPaint < pr + 0.1 then put(x, row * 2 * rh + y, 142 * k, 110 * k, 80 * k)
					else put(x, row * 2 * rh + y, 208 * k, 199 * k, 182 * k) end
				end
			end
			rest()
		end
	end
	return buf
end

-- rest: called now and then, so the painting can be spread over frames. Returns the RGBA pixels, width, height.
function W.Paint(name, rest)
	local i = W.INFO[name]
	return paint[name](i[1], i[2], rest or function() end), i[1], i[2]
end

return W

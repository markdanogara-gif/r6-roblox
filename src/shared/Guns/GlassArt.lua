-- Window glass: where the cracks run, the picture of them, and the pieces a pane breaks into.
-- Everything is worked out from the hit's seed, so the shooter's own instant crack and the server's one match.
-- Pane coordinates: x, y in studs from the middle of the pane (its X and Y axes). No Roblox objects in here.
local G = {}
G.W, G.H = 272, 340 -- crack picture, stretched over the whole pane

local TAU = math.pi * 2

local function crosses(ax, ay, bx, by, s) -- how far along a-b it meets segment s (0-1), or nil
	local rx, ry, sx, sy = bx - ax, by - ay, s[3] - s[1], s[4] - s[2]
	local den = rx * sy - ry * sx
	if math.abs(den) < 1e-9 then return nil end
	local t = ((s[1] - ax) * sy - (s[2] - ay) * sx) / den
	local k = ((s[1] - ax) * ry - (s[2] - ay) * rx) / den
	if t > 0 and t <= 1 and k >= 0 and k <= 1 then return t end
	return nil
end

-- Adds one hit's cracks to the list `all`: segments {x1, y1, x2, y2, strength 0-1}. hit = {x, y, seed}, k = which hit it is.
-- Long cracks wander out from the hit, some reach the frame, and a new crack stops where it meets an older one.
local function crack(w, h, all, hit, k)
	do
		local rng = Random.new(hit[3])
		local old = #all -- cracks up to here were there before this hit
		local function grow(x, y, a, len, strength, branch)
			local pts, gone = {{x, y}}, 0
			while gone < len do
				local step = math.min(rng:NextNumber(0.08, 0.26), len - gone + 0.01)
				a += rng:NextNumber(-0.16, 0.16)
				local nx, ny = x + math.cos(a) * step, y + math.sin(a) * step
				local t, stop = 1, false
				if gone > 0.1 then -- (right at the hit the spot is crushed anyway)
					for i = 1, old do
						local c = crosses(x, y, nx, ny, all[i])
						if c and c < t then t, stop = c, true end
					end
				end
				for _, e in ipairs({{nx, x, w / 2}, {ny, y, h / 2}}) do
					if math.abs(e[1]) > e[3] and e[1] ~= e[2] then
						t = math.min(t, ((e[1] > 0 and e[3] or -e[3]) - e[2]) / (e[1] - e[2])); stop = true
					end
				end
				nx, ny = x + (nx - x) * t, y + (ny - y) * t
				table.insert(all, {x, y, nx, ny, strength * (1 - 0.55 * gone / len)})
				x, y = nx, ny
				gone += step
				table.insert(pts, {x, y})
				if stop then break end
				if branch and gone > 0.2 and rng:NextNumber() < 0.2 then
					grow(x, y, a + (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(0.35, 0.8), (len - gone) * rng:NextNumber(0.3, 0.7), strength * 0.7, false)
				end
			end
			return pts
		end
		local n = rng:NextInteger(11, 15)
		local a0 = rng:NextNumber(0, TAU)
		local rays = {}
		for i = 1, n do
			local a = a0 + (i + rng:NextNumber(-0.32, 0.32)) / n * TAU
			local long = rng:NextNumber() < 0.26 + 0.08 * k
			local len = long and rng:NextNumber(1.3, 3.2) or rng:NextNumber(0.25, 0.95)
			rays[i] = grow(hit[1], hit[2], a, len, long and 1 or 0.8, long)
		end
		-- broken rings between neighbouring cracks, fewer further out
		for ring, r in ipairs({0.13, 0.23, 0.38, 0.62}) do
			local at = {}
			for i, pts in ipairs(rays) do
				for j = 2, #pts do
					local d0 = math.sqrt((pts[j - 1][1] - hit[1]) ^ 2 + (pts[j - 1][2] - hit[2]) ^ 2)
					local d1 = math.sqrt((pts[j][1] - hit[1]) ^ 2 + (pts[j][2] - hit[2]) ^ 2)
					local rr = r * (1 + 0.22 * math.sin(i * 2.4 + ring))
					if d0 <= rr and d1 > rr then
						local f = (rr - d0) / (d1 - d0)
						at[i] = {pts[j - 1][1] + (pts[j][1] - pts[j - 1][1]) * f, pts[j - 1][2] + (pts[j][2] - pts[j - 1][2]) * f}
						break
					end
				end
			end
			for i = 1, n do
				local p, q = at[i], at[i % n + 1]
				if p and q and rng:NextNumber() < 0.95 - ring * 0.17 then table.insert(all, {p[1], p[2], q[1], q[2], 0.75 - ring * 0.1}) end
			end
		end
	end
end
function G.cracks(w, h, hits)
	local all = {}
	for k, hit in ipairs(hits) do crack(w, h, all, hit, k) end
	return all
end

-- The crack picture of a w x h pane, seen from its front (-Z) side: RGBA pixels, clear apart from the cracks.
-- Kept as a sheet so each new hit only draws its own cracks (a whole repaint would hitch the game).
function G.sheet(w, h) return {w = w, h = h, segs = {}, hits = 0, buf = buffer.create(G.W * G.H * 4)} end

-- the same picture seen from the other side
function G.mirror(buf)
	local W, out = G.W, buffer.create(G.W * G.H * 4)
	for y = 0, G.H - 1 do
		local a, b = y * W * 4, (y * W + W - 1) * 4
		for x = 0, W * 4 - 4, 4 do
			local v = buffer.readu32(buf, a + x)
			if v ~= 0 then buffer.writeu32(out, b - x, v) end
		end
	end
	return out
end

-- Cracks are pale with a thin dark edge so they show against both sky and dark rooms.
function G.add(sheet, hit)
	local W, H, w, h, buf = G.W, G.H, sheet.w, sheet.h, sheet.buf
	local first = #sheet.segs + 1
	sheet.hits += 1
	crack(w, h, sheet.segs, hit, sheet.hits)
	local kx, ky = -W / w, H / h
	local function put(x, y, r, g, b, a) -- lay a colour over what's there
		if x < 0 or y < 0 or x >= W or y >= H or a <= 0.004 then return end
		local o = (y * W + x) * 4
		local a0 = buffer.readu8(buf, o + 3) / 255
		local out = a + a0 * (1 - a)
		local new, was = a / out, a0 * (1 - a) / out
		buffer.writeu8(buf, o, r * new + buffer.readu8(buf, o) * was)
		buffer.writeu8(buf, o + 1, g * new + buffer.readu8(buf, o + 1) * was)
		buffer.writeu8(buf, o + 2, b * new + buffer.readu8(buf, o + 2) * was)
		buffer.writeu8(buf, o + 3, math.floor(out * 255 + 0.5))
	end
	local function line(x1, y1, x2, y2, half, r, g, b, a)
		local steep = math.abs(y2 - y1) > math.abs(x2 - x1)
		if steep then x1, y1, x2, y2 = y1, x1, y2, x2 end
		if x1 > x2 then x1, y1, x2, y2 = x2, y2, x1, y1 end
		local m = x2 - x1 > 0.01 and (y2 - y1) / (x2 - x1) or 0
		local fat = half * math.sqrt(1 + m * m)
		for px = math.floor(x1), math.floor(x2) do
			local y = y1 + (math.clamp(px + 0.5, x1, x2) - x1) * m
			for py = math.floor(y - fat - 0.5), math.floor(y + fat + 0.5) do
				local cover = math.clamp(fat + 0.5 - math.abs(py + 0.5 - y), 0, 1)
				if steep then put(py, px, r, g, b, a * cover) else put(px, py, r, g, b, a * cover) end
			end
		end
	end
	for pass = 1, 2 do
		for i = first, #sheet.segs do
			local s = sheet.segs[i]
			local x1, y1, x2, y2 = W / 2 + s[1] * kx, H / 2 - s[2] * ky, W / 2 + s[3] * kx, H / 2 - s[4] * ky
			if pass == 1 then line(x1 + 0.9, y1 + 1, x2 + 0.9, y2 + 1, 0.6, 26, 36, 42, 0.5 * s[5])
			else line(x1, y1, x2, y2, 0.25 + 0.45 * s[5], 232, 243, 246, 0.35 + 0.6 * s[5]) end
		end
	end
	-- the hit itself: crushed white glass round a small dark hole
	do
		local rng = Random.new(hit[3] + 7)
		local v = {}
		for i = 1, 26 do v[i] = rng:NextNumber(0, 1) end
		local function ragged(a, n) local x = (a / TAU % 1) * n; local i, f = math.floor(x), x % 1; return v[i % n + 1] * (1 - f) + v[(i + 1) % n + 1] * f end
		local cx, cy, R = W / 2 + hit[1] * kx, H / 2 - hit[2] * ky, 0.17
		for py = math.floor(cy - R * ky), math.ceil(cy + R * ky) do
			for px = math.floor(cx - R * math.abs(kx)), math.ceil(cx + R * math.abs(kx)) do
				local x, y = (px + 0.5 - cx) / kx, (cy - py - 0.5) / ky
				local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
				local hole, crush = 0.035 + 0.015 * ragged(a, 9), 0.075 + 0.09 * ragged(a, 26) ^ 2
				if r < hole then put(px, py, 14, 18, 20, 0.85)
				elseif r < crush then
					local k = (r - hole) / (crush - hole)
					put(px, py, 226, 238, 241, (1 - k) ^ 0.7 * (0.6 + 0.35 * v[(px * 7 + py * 13) % 26 + 1]))
				end
			end
		end
	end
end

local function clip(poly, axis, lim, sign) -- keep the part of a polygon where sign * coordinate <= lim
	local out = {}
	for i, p in ipairs(poly) do
		local q = poly[i % #poly + 1]
		local dp, dq = lim - sign * p[axis], lim - sign * q[axis]
		if dp >= 0 then table.insert(out, p) end
		if (dp >= 0) ~= (dq >= 0) then
			local f = dp / (dp - dq)
			table.insert(out, {p[1] + (q[1] - p[1]) * f, p[2] + (q[2] - p[2]) * f})
		end
	end
	return out
end

-- The pieces a pane breaks into when it goes at (x, y): slivers near the hit, long daggers and plates further out.
-- Returns {{x, y, area, pts = {{x, y}, ...} round the piece's middle}, ...}
function G.shards(w, h, x, y, seed)
	local rng = Random.new(seed)
	local n = 14
	local radii = {0.1, 0.3, 0.62, 1.15, 1.95, 3.1, 12}
	local a0 = rng:NextNumber(0, TAU)
	local P = {}
	for i = 1, n do
		local a = a0 + (i + rng:NextNumber(-0.3, 0.3)) / n * TAU
		P[i] = {}
		for j, r in ipairs(radii) do
			a += rng:NextNumber(-0.07, 0.07)
			local rr = r * rng:NextNumber(0.8, 1.2)
			P[i][j] = {x + math.cos(a) * rr, y + math.sin(a) * rr}
		end
	end
	local out = {}
	for i = 1, n do
		local A, B = P[i], P[i % n + 1]
		local j = 1
		while j < #radii do
			local to = j + 1
			if j > 1 and to < #radii and rng:NextNumber() < 0.35 then to += 1 end -- a long dagger
			local poly = {A[j], A[to], B[to], B[j]}
			for axis, lim in ipairs({w / 2, h / 2}) do poly = clip(clip(poly, axis, lim, 1), axis, lim, -1) end
			if #poly >= 3 then
				local area, cx, cy = 0, 0, 0
				for k, p in ipairs(poly) do
					local q = poly[k % #poly + 1]
					area += (p[1] * q[2] - q[1] * p[2]) / 2
					cx += p[1] / #poly; cy += p[2] / #poly
				end
				area = math.abs(area)
				if area > 0.004 then
					local pts = {}
					for k, p in ipairs(poly) do pts[k] = {p[1] - cx, p[2] - cy} end
					table.insert(out, {x = cx, y = cy, area = area, pts = pts})
				end
			end
			j = to
		end
	end
	return out
end

-- Jagged bits left standing in the frame: triangles {{x, y}, {x, y}, {x, y}}. Low along the bottom, where people climb through.
function G.stubs(w, h, seed)
	local rng = Random.new(seed + 3)
	local out = {}
	for side = 1, 4 do
		local along, half = side <= 2 and w or h, (side <= 2 and h or w) / 2
		local at = -along / 2
		while at < along / 2 - 0.05 do
			local to = math.min(along / 2, at + rng:NextNumber(0.14, 0.5))
			if rng:NextNumber() < 0.68 then
				local deep = rng:NextNumber(0.05, side == 1 and 0.13 or 0.42)
				local tip = at + (to - at) * rng:NextNumber(0.1, 0.9)
				local s = side % 2 == 1 and -1 or 1
				local tri = {{at, s * half}, {to, s * half}, {tip, s * (half - deep)}}
				if side > 2 then for _, p in ipairs(tri) do p[1], p[2] = p[2], p[1] end end
				table.insert(out, tri)
			end
			at = to
		end
	end
	return out
end

return G

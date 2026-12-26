-- Paints the bullet hole pictures (no image upload needed): a dark core with a broken, jagged outline, pale plaster torn
-- in streaks around it and brown paper flaps with a thin dark rim (references/bullet-holes-dec24-ref.png). Nothing
-- spreads past the torn paper: no cracks. Every hole is one of the pictures turned and stretched its own way.
-- Returns RGBA pixels in a buffer. Nothing Roblox-only in here apart from buffer, so it can be checked outside Studio.
local A = {}
A.SIZE = 80
A.VARIANTS = 19
-- first picture and how many: straight-on, glancing shots (the core sits off to one side, +X), brick and concrete,
-- wood (split along the grain, +X)
A.LOOKS = {soft = {1, 9}, glancing = {10, 4}, stone = {14, 3}, wood = {17, 3}}
A.WIDTH = 0.2      -- width of a soft wall's torn crater in studs (the black core is just under half of it)
A.HARD_WIDTH = 0.14 -- the chip left in brick, concrete, wood and floors
A.CORE = 0.44  -- core radius as a share of the crater's (which fills 0.8 of the picture's half width)

-- Where a hole sits. Same seed = same hole, so the shooter's own instant hole and the server's one match exactly.
-- pos, n: the spot and the way the surface faces; d: the way the bullet travels. Returns CFrame, size, picture.
-- hard: false for soft walls; true, or the part that was hit (so a wooden one splits along its grain), for the rest.
function A.place(pos, n, d, seed, hard)
	local rng = Random.new(seed)
	local r1, r2, r3, r4 = rng:NextNumber(0, 1), rng:NextNumber(0, 1), rng:NextNumber(0, 1), rng:NextNumber(0, 1)
	local flat = d - n * d:Dot(n)
	local glancing = not hard and flat.Magnitude > 0.5 -- 30 degrees or more off: the crater trails back towards the shooter
	local x
	local grain
	if typeof(hard) == "Instance" and (hard.Material == Enum.Material.Wood or hard.Material == Enum.Material.WoodPlanks) then
		local s, cf = hard.Size, hard.CFrame
		grain = s.X >= s.Y and s.X >= s.Z and cf.XVector or s.Y >= s.Z and cf.YVector or cf.ZVector -- boards are sawn along their length
		grain -= n * grain:Dot(n)
		if grain.Magnitude < 0.3 then grain = nil end
	end
	if hard and grain then x = grain.Unit * (r1 < 0.5 and 1 or -1)
	elseif glancing then x = flat.Unit
	else
		local u = n:Cross(math.abs(n.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis).Unit
		x = u * math.cos(r1 * math.pi * 2) + n:Cross(u) * math.sin(r1 * math.pi * 2)
	end
	local size = (hard and A.HARD_WIDTH or A.WIDTH) / 0.8 * (0.88 + r2 * 0.24)
	local set = A.LOOKS[hard and (grain and "wood" or "stone") or glancing and "glancing" or "soft"]
	local look = set[1] + math.min(set[2] - 1, math.floor(r3 * set[2]))
	-- no two alike: longer one way than the other as well
	local long = 1 + (rng:NextNumber(0, 1) - 0.5) * (glancing and 0.3 or 0.5)
	-- far enough off the surface not to flicker into it from across the map, each a hair apart from its neighbours
	local at = pos + n * (0.012 + math.floor(r4 * 12) * 0.001 - 0.01)
	return CFrame.fromMatrix(at, -x, (-n):Cross(-x), -n), Vector3.new(size * long, size / long, 0.02), look
end

local function smooth(a, b, x) x = math.clamp((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x) end

local TAU = math.pi * 2
function A.paint(variant)
	local rng = Random.new(variant * 97 + 5)
	local N = A.SIZE
	local buf = buffer.create(N * N * 4)
	local kind = variant >= A.LOOKS.wood[1] and "wood" or variant >= A.LOOKS.stone[1] and "stone" or variant >= A.LOOKS.glancing[1] and "glancing" or "soft"
	-- random curves round the circle, straight from one corner to the next: broken, not wavy
	local function jag(n, amp)
		local v, at = {}, rng:NextNumber()
		for i = 1, n do v[i] = rng:NextNumber(-amp, amp) end
		return function(a)
			local x = (a / TAU + at) % 1 * n
			local i, f = math.floor(x), x % 1
			return v[i % n + 1] * (1 - f) + v[(i + 1) % n + 1] * f
		end
	end
	-- the outline: a few big bites and tongues, then finer teeth
	local rim, rim2, teeth = jag(5, 0.2), jag(9, 0.14), jag(27, 0.09)
	local flap, flap2 = jag(7, 0.2), jag(23, 0.09)
	local streak, streak2 = jag(46, 1), jag(90, 1)
	-- the core is broken out of the plaster too: lopsided, with corners
	local core1, core2, core3 = jag(5, 0.24), jag(8, 0.2), jag(21, 0.12)
	local lean, squash = rng:NextNumber(0, math.pi), rng:NextNumber(0.72, 0.95)
	local lc, ls = math.cos(lean), math.sin(lean)
	local glancing = kind == "glancing"
	local cx, core = glancing and 0.3 or rng:NextNumber(-0.09, 0.09), glancing and 0.36 or A.CORE
	local cy = rng:NextNumber(-0.09, 0.09)
	-- loose fibres of paper and lath standing into the core: {angle, half width, how far in}
	local fibres = {}
	for i = 1, rng:NextInteger(3, 5) do fibres[i] = {rng:NextNumber(0, TAU), rng:NextNumber(0.07, 0.17), rng:NextNumber(0.25, 0.62)} end
	local shard = {} -- wood: splits running along the grain, {y, half height, left end, right end}
	for i = 1, 11 do local y = -0.62 + i * 0.105 + rng:NextNumber(-0.04, 0.04); local r = 1 - math.abs(y) * 1.1
		shard[i] = {y, rng:NextNumber(0.05, 0.085), -r * rng:NextNumber(0.35, 1), r * rng:NextNumber(0.35, 1), rng:NextNumber(0.75, 1.1)} end
	local SS = 2 -- samples per side, for soft edges

	-- colour at (x, y), hole-sized units; nil where the wall shows
	local function at(x, y)
		local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
		local dx, dy = x - cx, y - cy
		local ca = math.atan2(dy, dx)
		local ex, ey = dx * lc + dy * ls, (dy * lc - dx * ls) / squash
		local cr = math.sqrt(ex * ex + ey * ey)
		local c = core * (1 + core1(ca) + core2(ca) + core3(ca)) * 1.06
		for _, f in ipairs(fibres) do
			local off = math.abs((ca - f[1] + math.pi) % TAU - math.pi)
			if off < f[2] then c = math.min(c, core * (1 - f[3] * (1 - off / f[2]))) end
		end
		if kind == "wood" then
			c *= 0.8
			if cr < c then return 16, 12, 9 end
			for _, s in ipairs(shard) do
				local h = s[2]
				-- a split tapers to a point at both ends
				local t = x > 0 and x / s[4] or x / s[3]
				if t < 1 and math.abs(y - s[1]) < h * (1 - t * t) then
					local k = s[5] * (0.8 + 0.2 * streak2(y * 9)) * (0.35 + 0.65 * smooth(0, 0.3, cr - c))
					if math.abs(y - s[1]) > h * (1 - t * t) * 0.62 then k *= 0.6 end
					return 196 * k, 158 * k, 110 * k
				end
			end
			return nil
		end
		local edge = 0.84 + rim(a) + rim2(a) + teeth(a)
		edge = math.clamp(edge, 0.62, 1.2)
		if cr < c then
			-- depth: the broken thickness of the plaster shows under the top lip, then nothing but dark
			local inner = math.sqrt(ex * ex + (ey - 0.11 * 1) ^ 2)
			local k = smooth(c * 0.86, c * 1.08, inner) * 0.42
			return 11 + 120 * k, 10 + 104 * k, 9 + 84 * k
		elseif r < edge then
			local r8, g8, b8
			local out = r / edge
			local fl = 0.7 + flap(a) + flap2(a) -- where the paper starts
			local s = streak(ca) * 0.6 + streak2(ca) * 0.4
			if out > fl then -- torn paper
				local k = 0.86 + 0.16 * streak2(a) - 0.14 * smooth(fl, fl + 0.07, out)
				r8, g8, b8 = 158 * k, 118 * k, 78 * k
			else -- raw plaster, streaked outward
				local k = 0.9 + 0.12 * s
				r8, g8, b8 = 194 * k, 178 * k, 158 * k
				if fl - out < 0.05 then r8 *= 0.8; g8 *= 0.77; b8 *= 0.74 end
			end
			if kind == "stone" then local k = 0.8 + 0.18 * s + 0.12 * flap(a) * 5 * (1 - out); r8, g8, b8 = 118 * k, 112 * k, 106 * k end
			-- dirty and dark close to the core, further out along some streaks
			local d = 1 - 0.72 * (1 - smooth(0, 0.1 + 0.13 * math.max(0, s), cr - c))
			r8, g8, b8 = r8 * d, g8 * d, b8 * d
			-- thin dark line where the paper tore
			if edge - r < 0.04 and rim2(a + 1.3) > -0.05 then r8, g8, b8 = 62, 45, 32 end
			return r8, g8, b8
		end
		return nil
	end
	for py = 0, N - 1 do
		for px = 0, N - 1 do
			local R, G, B, Al = 0, 0, 0, 0
			for sy = 0, SS - 1 do
				for sx = 0, SS - 1 do
					local r, g, b = at(((px + (sx + 0.5) / SS) / N * 2 - 1) / 0.8, ((py + (sy + 0.5) / SS) / N * 2 - 1) / 0.8)
					if r then R += r; G += g; B += b; Al += 1 end
				end
			end
			if Al > 0 then
				local o = (py * N + px) * 4
				buffer.writeu8(buf, o, math.clamp(math.floor(R / Al + 0.5), 0, 255))
				buffer.writeu8(buf, o + 1, math.clamp(math.floor(G / Al + 0.5), 0, 255))
				buffer.writeu8(buf, o + 2, math.clamp(math.floor(B / Al + 0.5), 0, 255))
				buffer.writeu8(buf, o + 3, math.floor(Al / (SS * SS) * 255 + 0.5))
			end
		end
	end
	return buf
end

return A

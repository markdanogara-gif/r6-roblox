-- Paints the bullet hole picture (no image upload needed): a black core, pale plaster torn in streaks around it
-- and brown paint-paper flaps with a thin dark rim, like the reference (references/bullet-holes-dec24-ref.png).
-- Returns RGBA pixels in a buffer. Nothing Roblox-only in here apart from buffer, so it can be checked outside Studio.
local A = {}
A.SIZE = 64
A.VARIANTS = 8 -- 1-4 straight-on, 5-6 glancing shots (the core sits off to one side, +X), 7-8 hard surfaces
A.WIDTH = 0.2      -- width of a soft wall's torn crater in studs (the black core is just under half of it)
A.HARD_WIDTH = 0.14 -- the chip left in brick, concrete, wood and floors
A.CORE = 0.44  -- core radius as a share of the crater's (which fills 0.8 of the picture's half width)

-- Where a hole sits. Same seed = same hole, so the shooter's own instant hole and the server's one match exactly.
-- pos, n: the spot and the way the surface faces; d: the way the bullet travels. Returns CFrame, size, picture.
function A.place(pos, n, d, seed, hard)
	local rng = Random.new(seed)
	local r1, r2, r3, r4 = rng:NextNumber(0, 1), rng:NextNumber(0, 1), rng:NextNumber(0, 1), rng:NextNumber(0, 1)
	local flat = d - n * d:Dot(n)
	local glancing = not hard and flat.Magnitude > 0.5 -- 30 degrees or more off: the crater trails back towards the shooter
	local x
	if glancing then x = flat.Unit
	else
		local u = n:Cross(math.abs(n.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis).Unit
		x = u * math.cos(r1 * math.pi * 2) + n:Cross(u) * math.sin(r1 * math.pi * 2)
	end
	local size = (hard and A.HARD_WIDTH or A.WIDTH) / 0.8 * (0.88 + r2 * 0.24)
	local look = hard and 7 + math.min(1, math.floor(r3 * 2)) or glancing and 5 + math.min(1, math.floor(r3 * 2)) or 1 + math.min(3, math.floor(r3 * 4))
	-- far enough off the surface not to flicker into it from across the map, each a hair apart from its neighbours
	local at = pos + n * (0.012 + math.floor(r4 * 12) * 0.001 - 0.01)
	return CFrame.fromMatrix(at, -x, (-n):Cross(-x), -n), Vector3.new(size, size, 0.02), look
end

local function smooth(a, b, x) x = math.clamp((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x) end

function A.paint(variant)
	local rng = Random.new(variant * 97 + 5)
	local N = A.SIZE
	local buf = buffer.create(N * N * 4)
	local hard = variant > 6 -- chipped stone or wood: no paper, grey, smaller flakes
	local glancing = variant > 4 and not hard
	-- smooth random curves round the circle
	local TAU = math.pi * 2
	local function wobble(n, amp)
		local v = {}
		for i = 1, n do v[i] = rng:NextNumber(-amp, amp) end
		return function(a)
			local x = (a / TAU % 1) * n
			local i, f = math.floor(x), x % 1
			return v[i % n + 1] * (1 - f) + v[(i + 1) % n + 1] * f
		end
	end
	local rim, teeth, notch = wobble(9, 0.09), wobble(34, 0.07), wobble(15, 0.12)
	local flap, flap2 = wobble(11, 0.17), wobble(40, 0.07)
	local streak, streak2 = wobble(46, 1), wobble(90, 1)
	local coreW = wobble(12, 0.03)
	local cx, core = glancing and 0.3 or rng:NextNumber(-0.05, 0.05), glancing and 0.38 or A.CORE
	local cy = rng:NextNumber(-0.05, 0.05)
	-- a few crumbs just outside the rim
	local crumbs = {}
	for i = 1, 5 do local a, r = rng:NextNumber(0, TAU), rng:NextNumber(1.04, 1.2); crumbs[i] = {math.cos(a) * r, math.sin(a) * r, rng:NextNumber(0.012, 0.028)} end
	local SS = 3 -- samples per side, for soft edges
	for py = 0, N - 1 do
		for px = 0, N - 1 do
			local R, G, B, Al = 0, 0, 0, 0
			for sy = 0, SS - 1 do
				for sx = 0, SS - 1 do
					local x = ((px + (sx + 0.5) / SS) / N * 2 - 1) / 0.8
					local y = ((py + (sy + 0.5) / SS) / N * 2 - 1) / 0.8
					local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
					local edge = 0.94 + rim(a) + teeth(a) + math.min(0, notch(a))
					local dx, dy = x - cx, y - cy
					local cr, ca = math.sqrt(dx * dx + dy * dy), math.atan2(dy, dx)
					local c = core + coreW(ca)
					local r8, g8, b8, on
					if cr < c then r8, g8, b8, on = 12, 11, 11, true
					elseif r < edge then
						on = true
						local out = math.clamp((r - 0) / edge, 0, 1)
						local fl = 0.72 + flap(a) + flap2(a) -- where the paper starts
						local s = streak(ca) * 0.6 + streak2(ca) * 0.4
						if out > fl then -- torn paper
							local k = 0.86 + 0.16 * streak2(a) - 0.1 * smooth(fl, fl + 0.07, out)
							r8, g8, b8 = 158 * k, 112 * k, 68 * k
						else -- raw plaster, streaked outward
							local k = 0.9 + 0.11 * s
							r8, g8, b8 = 196 * k, 177 * k, 156 * k
						end
						if hard then local k = 0.8 + 0.16 * s; r8, g8, b8 = 118 * k, 112 * k, 106 * k end
						-- dirty and dark close to the core, further out along some streaks
						local soot = 1 - smooth(0, 0.13 + 0.13 * math.max(0, s), cr - c)
						local d = 1 - 0.78 * soot
						r8, g8, b8 = r8 * d, g8 * d, b8 * d
						-- thin dark line where the paper tore
						if edge - r < 0.045 and notch(a + 1.3) > -0.05 then r8, g8, b8 = 58, 40, 27 end
					else
						for _, m in ipairs(crumbs) do
							if (x - m[1]) ^ 2 + (y - m[2]) ^ 2 < m[3] ^ 2 then r8, g8, b8, on = 74, 54, 38, true end
						end
					end
					if on then R += r8; G += g8; B += b8; Al += 1 end
				end
			end
			local o = (py * N + px) * 4
			if Al > 0 then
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

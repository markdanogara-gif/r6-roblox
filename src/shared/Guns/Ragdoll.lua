-- How a dead operator falls: 16 points (hips, shoulders, neck, head, elbows, wrists, knees, ankles, toes) with weight, held
-- together by bone lengths and by how far joints bend, that hit the map and rub along it. Guns/Operator draws the body between
-- them. Nothing here is a Roblox part, so a body can never be bumped into, pushed, or thrown about by the engine.
--   local f = Ragdoll.New(skeleton, joints, velocity, push, {head = bool, blast = bool})
--   Ragdoll.Step(f, dt, raycastParams) -> false once he's lying still
--   f.p.neck, f.p.hip1, f.p["hip-1"], ... = where everything is
-- Falls are led by gravity: the knees give, he goes down close to where he stood, and what he was doing (his speed) and what hit
-- him only decide which way he ends up.
local R = {}
local V = Vector3.new
local RATE = 1 / 90
local G = 36            -- studs/s2: real gravity is 31.9 at 3.25 studs a metre; a little more reads as weight
local SPEED_MAX = 40
local RUB = 0.75        -- friction: clothes on a floor
local SKIN = 0.01
local WHIP = 13         -- studs/s: how much faster than the whole of him a limb may go
local SIDES = {1, -1}
local TOE = V(0, -0.14, -0.48) -- from the ankle, in the boot
R.TOE = TOE
local POINTS = { -- radius against the map, weight
	hip1 = {0.44, 4}, ["hip-1"] = {0.44, 4}, sh1 = {0.34, 3}, ["sh-1"] = {0.34, 3}, neck = {0.29, 3}, head = {0.44, 2},
	el1 = {0.23, 0.9}, ["el-1"] = {0.23, 0.9}, wr1 = {0.18, 0.6}, ["wr-1"] = {0.18, 0.6},
	kn1 = {0.30, 1.8}, ["kn-1"] = {0.30, 1.8}, an1 = {0.28, 1}, ["an-1"] = {0.28, 1}, to1 = {0.17, 0.4}, ["to-1"] = {0.17, 0.4},
}
local UPPER = {sh1 = true, ["sh-1"] = true, neck = true, head = true}
local OVER = {hip1 = true, ["hip-1"] = true, sh1 = true, ["sh-1"] = true, neck = true, head = true}
local NAMES = {}
for name in pairs(POINTS) do table.insert(NAMES, name) end
table.sort(NAMES)

-- {point, point, shortest, longest, rigid}; S = the skeleton's measurements (Guns/Operator)
local function bonesOf(S)
	local list, T = {}, S.TALL
	local function link(a, b, lo, hi) table.insert(list, {a = a, b = b, lo = lo, hi = hi or lo, wa = 1 / POINTS[a][2], wb = 1 / POINTS[b][2]}) end
	local shY, neckY = S.WAIST.Y + S.SHOULDER.Y - S.LEG.Y, S.WAIST.Y + S.NECK.Y - S.LEG.Y
	local rise, headY = S.NECK.Y - S.SHOULDER.Y, S.NECK.Y - S.SHOULDER.Y + S.HEADMID
	link("hip1", "hip-1", S.LEG.X * 2); link("sh1", "sh-1", S.SHOULDER.X * 2); link("neck", "head", S.HEADMID)
	link("kn1", "kn-1", 0.45 * T, 2.3 * T); link("an1", "an-1", 0.4 * T, 9); link("to1", "an-1", 0.32 * T, 9); link("to-1", "an1", 0.32 * T, 9)
	link("wr1", "wr-1", 0.3 * T, 9)
	for _, s in ipairs(SIDES) do
		local near, far = math.sqrt((S.SHOULDER.X - S.LEG.X) ^ 2 + shY ^ 2), math.sqrt((S.SHOULDER.X + S.LEG.X) ^ 2 + shY ^ 2)
		local spine, sh = math.sqrt(S.LEG.X ^ 2 + neckY ^ 2), math.sqrt(S.SHOULDER.X ^ 2 + headY ^ 2)
		link("hip" .. s, "sh" .. s, near * 0.87, near); link("hip" .. s, "sh" .. -s, far * 0.89, far); link("hip" .. s, "neck", spine * 0.88, spine)
		link("neck", "sh" .. s, math.sqrt(S.SHOULDER.X ^ 2 + rise ^ 2))
		link("head", "sh" .. s, sh * 0.8, sh * 1.08); link("head", "hip" .. s, (neckY + S.HEADMID) * 0.84, (neckY + S.HEADMID) * 1.04)
		link("sh" .. s, "el" .. s, S.UP); link("el" .. s, "wr" .. s, S.FORE); link("sh" .. s, "wr" .. s, 0.55 * T, 9)
		link("el" .. s, "neck", 0.66 * T, 9); link("el" .. s, "hip" .. s, 0.5 * T, 9); link("el" .. s, "sh" .. -s, 0.85 * T, 9)
		link("wr" .. s, "hip" .. s, 0.45 * T, 9); link("wr" .. s, "neck", 0.45 * T, 9); link("wr" .. s, "head", 0.5 * T, 9)
		link("hip" .. s, "kn" .. s, S.THIGH); link("kn" .. s, "an" .. s, S.SHIN); link("hip" .. s, "an" .. s, 0.85 * T, 9)
		link("kn" .. s, "hip" .. -s, 0.95 * T, 1.6 * T); link("kn" .. s, "neck", 1.05 * T, 9)
		link("an" .. s, "to" .. s, TOE.Magnitude); link("to" .. s, "kn" .. s, 1.14 * T, 1.47 * T)
	end
	return list
end

local function frame(at, x, y) -- axes from a rough right and an exact up
	y = y.Unit
	x = x - y * x:Dot(y)
	x = x.Magnitude > 1e-3 and x.Unit or y:Cross(V(0, 0, 1)).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end
function R.Torso(S, p) -- pelvis, chest
	local mid = (p.hip1 + p["hip-1"]) / 2
	local pelvis = frame(mid, p.hip1 - p["hip-1"], (p.sh1 + p["sh-1"]) / 2 - mid)
	return pelvis * CFrame.new(0, -S.LEG.Y, 0), frame(p.neck, p.sh1 - p["sh-1"], p.neck - pelvis * (S.WAIST - V(0, S.LEG.Y, 0))) * CFrame.new(-S.NECK)
end
R.Frame = frame

-- one point from where it was to where it wants to be, stopped and slowed by whatever is in the way -> where it gets to, hit?
local function slide(from, to, radius, params)
	local go, touched = to - from, false
	for _ = 1, 3 do
		local len = go.Magnitude
		if len < 1e-5 then break end
		local dir = go / len
		local hit = workspace:Spherecast(from, radius, dir * (len + SKIN), params)
		if not hit then
			-- a cast that starts inside something doesn't see it: never let the middle through
			if workspace:Raycast(from, go, params) then return from, true end
			return from + go, touched
		end
		touched = true
		local n = hit.Normal
		local free = math.clamp(hit.Distance - SKIN, 0, len)
		from += dir * free
		local rest = dir * (len - free)
		local deep = math.max(0, -rest:Dot(n))
		local along = rest + n * deep
		local far = along.Magnitude
		go = far > 1e-6 and along * math.max(0, 1 - RUB * deep / far) or Vector3.zero -- the harder it's pressed, the more it rubs
	end
	return from, touched
end

-- the thick parts of him that have no point of their own: chest and pack, belly, thighs, shins, hands
local function bulk(S, p)
	local _, chest = R.Torso(S, p)
	local face = frame(p.neck, chest.RightVector, p.head - p.neck)
	local t = {
		{face * V(0, 0.71, -0.2), 0.37, "head"},
		{chest * V(0, 0.75, 0.45), 0.36, "sh1", "sh-1", "neck"}, {chest * V(0, 0.62, -0.25), 0.38, "sh1", "sh-1", "neck"},
		{(p.hip1 + p["hip-1"] + p.sh1 + p["sh-1"]) / 4, 0.45, "hip1", "hip-1", "sh1", "sh-1"},
	}
	for _, s in ipairs(SIDES) do
		local fore = p["wr" .. s] - p["el" .. s]
		table.insert(t, {(p["hip" .. s] + p["kn" .. s]) / 2, 0.33, "hip" .. s, "kn" .. s})
		table.insert(t, {(p["kn" .. s] + p["an" .. s]) / 2, 0.25, "kn" .. s, "an" .. s})
		table.insert(t, {p["wr" .. s] + (fore.Magnitude > 1e-3 and fore.Unit * 0.29 or Vector3.zero), 0.13, "wr" .. s})
	end
	return t
end

function R.New(S, j, velocity, push, how)
	local rng = Random.new()
	local f = {S = S, p = {}, was = {}, bones = bonesOf(S), age = 0, still = 0, left = 0, how = how}
	local running = V(velocity.X, 0, velocity.Z).Magnitude
	local function point(name, at, carry, share, extra)
		local v = velocity * (carry * 0.8) + push * share + (extra or Vector3.zero) + V(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4))
		if v.Magnitude > SPEED_MAX then v = v.Unit * SPEED_MAX end
		f.p[name] = at; f.was[name] = at - v * RATE
	end
	local front = j.pelvis.LookVector * V(1, 0, 1)
	front = front.Magnitude > 0.05 and front.Unit or V(0, 0, -1)
	local spin = rng:NextNumber(-0.35, 0.35) -- one side takes more of it: he turns as he goes
	local up = math.clamp((j.pelvis.Position.Y - math.min(j[1].ankle.Y, j[-1].ankle.Y)) / 2.3, 0, 1) -- how much standing there is to lose
	local all = how.blast -- a blast takes the whole of him; a bullet only where it goes in
	local first = rng:NextNumber() < 0.5 and 1 or -1 -- one knee gives before the other, and he sags that way
	local sag = j.pelvis.RightVector * V(1, 0, 1) * (first * 1.3 * up)
	local drop = V(0, -1.6 * up, 0)
	point("neck", j.neck, 1.1, how.head and 0.6 or 1, sag); point("head", j.head, 1.15, how.head and 2.2 or 0.7, sag)
	for _, s in ipairs(SIDES) do
		local side, twist = j[s], 1 + s * spin
		local give = front * (2.6 * up) * (s == first and 1.5 or 0.4) * rng:NextNumber(0.8, 1.2) + V(0, -0.6 * up, 0) -- the knees go first
		point("sh" .. s, side.shoulder, 1.1, (how.head and 0.4 or 1) * twist, sag)
		point("hip" .. s, side.hip, 0.8, all and 0.9 or 0.3, drop)
		point("el" .. s, side.elbow, 0.85, all and 1 or 0.5, V(0, -2, 0)); point("wr" .. s, side.wrist, 0.85, all and 1 or 0.4, V(0, -3, 0))
		point("kn" .. s, side.knee, 0.45, all and 0.8 or 0.1, give)
		local plant = running > 6 and 0.25 or 0.2 -- the feet catch on the floor
		point("an" .. s, side.ankle, plant, all and 0.6 or 0); point("to" .. s, side.toe, plant, all and 0.6 or 0)
	end
	-- he may die bent further than a dead man lies: the limits close in from the pose he was in
	for _, b in ipairs(f.bones) do
		local d = (f.p[b.a] - f.p[b.b]).Magnitude
		b.lo0, b.hi0 = math.min(b.lo, d), math.max(b.hi, d)
	end
	-- how he comes to lie: limbs loosen out rather than staying balled up, one leg straighter than the other
	local bent = first
	f.side = j.pelvis.RightVector * V(first, 0, first)
	f.loose, f.over = {}, spin < 0 and -1 or 1
	for _, s in ipairs(SIDES) do
		table.insert(f.loose, {"hip" .. s, "an" .. s, s == bent and rng:NextNumber(1.65, 1.95) or rng:NextNumber(2.1, 2.26)})
		table.insert(f.loose, {"kn" .. s, "neck", s == bent and rng:NextNumber(2.0, 2.4) or rng:NextNumber(2.5, 2.7), 2})
		table.insert(f.loose, {"sh" .. s, "wr" .. s, rng:NextNumber(1.0, 1.6)})
	end
	return f
end

-- the middle joint of a limb only bends one way: push it back over if it's on the wrong side
local function hinge(p, a, b, c, way, give)
	local line = p[c] - p[a]
	local d = line.Magnitude > 1e-3 and line.Unit or V(0, -1, 0)
	way = way - d * way:Dot(d)
	if way.Magnitude < 0.2 then return end
	way = way.Unit
	local off = (p[b] - p[a]):Dot(way)
	if off < give then
		local fix = way * math.min((give - off) * 0.5, 0.05)
		p[b] += fix; p[a] -= fix * 0.25; p[c] -= fix * 0.25
	end
end
-- joints are stiff with tissue, not oiled: c trails on from a-b, and gives as much back
local function stiffen(v, a, b, c, k)
	local fix = ((v[a] + v[c]) / 2 - v[b]) * k
	v[b] += fix; v[a] -= fix / 2; v[c] -= fix / 2
end

local function step(f, params)
	local p, was, S = f.p, f.was, f.S
	local v = {}
	local since = f.downAt and f.age - f.downAt or 0
	local quiet = math.clamp((since - 0.25) / 0.45, 0, 1) -- how settled he should be by now
	local hips, feet = (p.hip1 + p["hip-1"]) / 2, math.min(p.kn1.Y, p["kn-1"].Y, p.an1.Y, p["an-1"].Y)
	local tip = f.downAt and since < 3 and hips.Y - feet > 0.6 and (p.hip1 - p["hip-1"]) * V(1, 0, 1) * (f.over * 45 * RATE * RATE) or nil -- never left balanced on his knees: over he goes
	local sat = p.neck - hips -- nor sitting up with nothing behind him
	local lean = f.downAt and since < 3 and sat.Y > 0.55 and (sat * V(1, 0, 1) + f.side * 0.15).Unit * (30 * RATE * RATE) or nil
	f.tipping = tip ~= nil or lean ~= nil
	local had = 0 -- energy, in steps
	for name, at in pairs(p) do
		v[name] = at - was[name]
		if tip and OVER[name] then v[name] += tip end
		if lean and UPPER[name] then v[name] += lean end
		had += POINTS[name][2] * v[name]:Dot(v[name]) / 2
	end
	for _, s in ipairs(SIDES) do
		stiffen(v, "hip" .. s, "kn" .. s, "an" .. s, 0.05); stiffen(v, "sh" .. s, "el" .. s, "wr" .. s, 0.05)
	end
	stiffen(v, "hip1", "neck", "head", 0.03); stiffen(v, "hip-1", "neck", "head", 0.03)
	if quiet > 0 then -- whatever still swings about dies away, but he can still slide down as one
		local all, mass = Vector3.zero, 0
		for name, x in pairs(v) do all += x * POINTS[name][2]; mass += POINTS[name][2] end
		all /= mass
		for name, x in pairs(v) do v[name] = (all + (x - all) * (1 - 0.16 * quiet)) * (1 - 0.03 * quiet) end
	end
	local start = {}
	for name, at in pairs(p) do
		local x = v[name] * 0.998
		if x.Magnitude > SPEED_MAX * RATE then x = x.Unit * SPEED_MAX * RATE end
		start[name] = at
		p[name] = at + x - V(0, G * RATE * RATE, 0)
	end
	local ease = math.clamp(f.age / 0.35, 0, 1)
	local loosen = math.clamp((f.age - 0.4) / 0.4, 0, 1) * (1 - quiet) * 0.012
	for _ = 1, 7 do
		for _, l in ipairs(f.loose) do
			local d = p[l[2]] - p[l[1]]
			local len = d.Magnitude
			-- (along the floor only: a dead man doesn't push himself up)
			if loosen > 0 and len < l[3] and len > 1e-3 then
				local fix = d * V(1, 0, 1) * ((len - l[3]) / len * loosen * 0.5 * (l[4] or 1))
				p[l[1]] += fix; p[l[2]] -= fix
			end
		end
		local pelvis, chest = R.Torso(S, p)
		for _, s in ipairs(SIDES) do
			hinge(p, "hip" .. s, "kn" .. s, "an" .. s, pelvis.LookVector + pelvis.UpVector * 0.4, 0.03)
			hinge(p, "sh" .. s, "el" .. s, "wr" .. s, chest.RightVector * s * 0.5 - chest.LookVector - chest.UpVector * 0.3, 0.02)
			local thigh = p["kn" .. s] - p["hip" .. s]
			local back = thigh:Dot(pelvis.LookVector) -- a thigh doesn't go far back
			if back < -0.35 then p["kn" .. s] += pelvis.LookVector * (-0.35 - back) * 0.5 end
			local fwd = (p["to" .. s] - p["an" .. s]):Dot(pelvis.LookVector + pelvis.UpVector * 0.5) -- and toes stay in front of the shin
			if fwd < 0.05 and thigh:Dot(pelvis.UpVector) < 0 then p["to" .. s] += pelvis.LookVector * math.min(0.05 - fwd, 0.05) end
		end
		for _, b in ipairs(f.bones) do
			local d = p[b.b] - p[b.a]
			local len = d.Magnitude
			local want = math.clamp(len, b.lo0 + (b.lo - b.lo0) * ease, b.hi0 + (b.hi - b.hi0) * ease)
			if want ~= len and len > 1e-4 then
				local fix = d * ((len - want) / len / (b.wa + b.wb))
				p[b.a] += fix * b.wa; p[b.b] -= fix * b.wb
			end
		end
	end
	-- (each remembers the last spot it was free in, so it's pushed back out and never sinks bit by bit)
	f.free = f.free or {}
	local free = f.free
	for i, now in ipairs(bulk(S, p)) do
		local from = free[i] and (free[i] - now[1]).Magnitude < 1.2 and free[i] or now[1]
		local at, hit = slide(from, now[1], now[2], params)
		free[i] = at
		if hit then
			local fix = at - now[1]
			for k = 3, #now do p[now[k]] += fix end
		end
	end
	local top = 0
	local down = false
	for _, name in ipairs(NAMES) do
		local at, hit = slide(start[name], p[name], POINTS[name][1], params)
		p[name] = at
		if hit and (name == "hip1" or name == "hip-1" or name == "neck" or name == "sh1" or name == "sh-1") then down = true end
		top = math.max(top, (at - start[name]).Magnitude)
	end
	-- nothing but falling makes him go faster: whatever joints and walls pushed in on top of that is taken out again, so he can
	-- never spring up, kick or fly off, and no limb whips round far faster than the rest of him
	local has, all, mass = 0, Vector3.zero, 0
	for name, at in pairs(p) do
		local x, m = at - start[name], POINTS[name][2]
		has += m * x:Dot(x) / 2; had -= m * G * RATE * RATE * x.Y; all += x * m; mass += m
	end
	all /= mass
	local keep = has > 1e-9 and math.min(1, math.sqrt(math.max(0, had) / has)) or 1
	for name, at in pairs(p) do
		local x = (at - start[name]) * keep
		local own = x - all * keep
		if own.Magnitude > WHIP * RATE then x = all * keep + own.Unit * WHIP * RATE end
		was[name] = at - x
	end
	if down and not f.downAt then f.downAt = f.age end
	return top / RATE
end

-- a knee on the floor or a gun arm through a wall: start clear of the map, on the side he's on
local function clear(f, params)
	local p = f.p
	local mid = (p.neck + p.hip1 + p["hip-1"]) / 3
	for name, at in pairs(p) do
		local r, to = POINTS[name][1], at
		local wall = workspace:Raycast(mid, at - mid, params)
		if wall then to = wall.Position + wall.Normal * (r + SKIN) end
		local floor = workspace:Raycast(V(to.X, math.max(to.Y, mid.Y), to.Z), V(0, -math.max(mid.Y - to.Y, 0) - r, 0), params)
		if floor then to = V(to.X, floor.Position.Y + r + SKIN, to.Z) end
		f.was[name] += to - at; p[name] = to
	end
end
function R.Step(f, dt, params)
	f.age += dt
	if f.asleep then
		if f.age > f.asleep then -- still something under him?
			f.asleep = f.age + 0.5
			if not workspace:Raycast((f.p.hip1 + f.p["hip-1"]) / 2, V(0, -1.2, 0), params) then f.asleep = nil; f.still = 0; f.downAt = f.age end
		end
		if f.asleep then return false end
	end
	if not f.begun then f.begun = true; clear(f, params) end
	f.left = math.min(f.left + dt, 0.05)
	while f.left >= RATE do
		f.left -= RATE
		f.still = step(f, params) < 0.45 and f.still + RATE or 0
	end
	if f.still > (f.tipping and 0.6 or 0.12) or f.downAt and f.age - f.downAt > 1.6 then f.asleep = f.age + 0.5 end
	return true
end

-- ===== the gun he drops: a stick with two ends, that ends up on its side =====
function R.Gun(cf, reach, velocity)
	local tip = cf * V(0, 0, -reach)
	local v = velocity + V(0, 0.8, 0)
	return {reach = reach, a = cf.Position, b = tip, va = v, vb = v + V(0, -1.5, 0), right = cf.RightVector, still = 0}
end
function R.GunStep(g, dt, params) -- -> its CFrame, or nil when it has come to rest
	if g.down then return nil end
	dt = math.min(dt, 0.05)
	local a0, b0 = g.a, g.b
	local a, b = a0 + (g.va - V(0, G * dt, 0)) * dt, b0 + (g.vb - V(0, G * dt, 0)) * dt
	local hitA, hitB
	for _ = 1, 2 do
		local d = b - a
		local fix = d * ((d.Magnitude - g.reach) / math.max(d.Magnitude, 1e-3) / 2)
		a, hitA = slide(a0, a + fix, 0.14, params); b, hitB = slide(b0, b - fix, 0.14, params)
	end
	local d = b - a -- (never stretched: whatever's left goes on the end that's free)
	if d.Magnitude > 1e-3 then if hitA then b = a + d.Unit * g.reach else a = b - d.Unit * g.reach end end
	g.va, g.vb = (a - a0) / dt, (b - b0) / dt
	g.a, g.b = a, b
	local look = (b - a).Unit
	local flat = V(0, g.right.Y < 0 and -1 or 1, 0)
	flat = flat - look * flat:Dot(look)
	local touch = hitA or hitB
	if flat.Magnitude > 0.2 then g.right = g.right:Lerp(flat.Unit, 1 - math.exp(-(touch and 16 or 3) * dt)) end
	g.still = touch and g.va.Magnitude < 0.6 and g.vb.Magnitude < 0.6 and g.still + dt or 0
	g.age = (g.age or 0) + dt
	if g.still > 0.25 or g.age > 4 then g.down = true end
	local x = (g.right - look * g.right:Dot(look)).Unit
	g.right = x
	return CFrame.fromMatrix(a, x, x:Cross(look), -look)
end
return R

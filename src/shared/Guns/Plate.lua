-- The wall reinforcement: what it is made of and how it goes up. An original design; the shapes are textured meshes from
-- Guns/Skin ("Plate", made by tools/models/plate.py) that each player's own client hangs on plain parts.
-- The server builds the plain parts (Build), says when it started, and locks them in place at the end; every client moves
-- its own copy each frame in between (ReinforceClient), so it's smooth for everybody.
-- Plate frame: the middle of the wall, +X right, +Y up the wall (on a hatch: away from whoever does it), +Z out of the wall.
--
-- Times in seconds. Siege's own is 4.5 s for a wall or a hatch (published); the split between the stages is estimated from
-- its makers' description: spring-loaded metal that locks together as it runs up to full length, then pistons that shoot
-- through the wall and open behind it.
local V, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local P = {}
P.HOLD = 4.5
P.DOUBLE_WIDTH = 10

-- Estimated reach and facing cone. The server has body yaw, the client also checks the actual aim point.
function P.WallTarget(part, position, look)
	local cf, s = part.CFrame, part.Size
	local o, d = cf:PointToObjectSpace(position), cf:VectorToObjectSpace(look)
	local side = o.Z >= 0 and 1 or -1
	local gap = math.abs(o.Z) - s.Z / 2
	if gap < 0 or gap > 4 or -side * d.Z < math.cos(math.rad(35)) then return nil end
	local hit = o + d * (-gap / (side * d.Z))
	if math.abs(hit.X) > s.X / 2 or math.abs(hit.Y) > s.Y / 2 then return nil end
	return hit
end
P.TIME = {
	Carry = 0.55,        -- the packed unit is swung up and carried to the wall
	Set = 0.8,           -- it stands against the wall
	Up1 = 1.0, Catch = 1.45, Up2 = 1.62, Top = 2.05, -- released: springs up, catches, runs on to the top
	Reach = 2.5,         -- hands on the lever
	Crank1 = 2.55, Back = 2.95, Crank2 = 3.15, Slam = 3.55, -- one stroke, back, the second stroke
	Fire = 3.7,          -- the lever goes over and the anchors fire, one row after another
	Rows = 0.05,         -- between rows
}
local T = P.TIME
local PACK = 0.24        -- how small it is packed (share of its height)
local LEVER = 0.7       -- the lever, as a share of the size it was modelled
P.PACK, P.GRIP = PACK, 1.62 * LEVER -- GRIP: how far from its pivot the lever is held
local STAR = 0.62        -- the petals on the far side, as a share of the size they were modelled
local PITCH = 0.25       -- one slat
local TRAVEL = 0.4       -- how far the jack drives the two shoes out
local MESH = { -- real sizes of the meshes (tools/models/plate.py) and where their middles are
	Slat = {V(3, 0.274, 0.138), 0.049, -0.003}, Beam = {V(3, 0.605, 0.295), 0.1275, -0.0225}, Foot = {V(3, 0.39, 0.35), 0.155, -0.005}, Bar = {V(3, 0.17, 0.122), 0.061, 0},
	Rail = {V(0.26, 1, 0.23), 0.095, 0}, Clip = {V(0.48, 0.3, 0.075), 0.0375, 0}, Bolt = {V(0.186, 0.186, 0.06), 0.03, 0}, Shoe = {V(0.38, 1.9, 0.34), 0.17, 0},
	Case = {V(1.62, 0.62, 0.43), 0.215, 0}, Tube = {V(2, 0.26, 0.26), 0, 0}, Collar = {V(0.16, 0.32, 0.32), 0, 0}, Rod = {V(2, 0.17, 0.17), 0, 0},
	Lever = {V(2.065, 0.267, 0.18), 0, 0}, Cap = {V(0.3, 0.3, 0.135), 0.0675, 0}, Pin = {V(0.13, 0.13, 1), 0, 0}, Star = {V(0.878, 0.798, 0.149), -0.0705, 0},
}
P.MESH = MESH
local C = Color3.fromRGB
local STEEL, DARK, RED, ZINC, BRASS, CHROME, RUST = C(78, 84, 84), C(44, 47, 50), C(124, 32, 29), C(141, 138, 120), C(151, 116, 58), C(170, 174, 178), C(78, 58, 42)
local METAL = Enum.Material.Metal

local function sm(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function span(t, a, b) return math.clamp((t - a) / (b - a), 0, 1) end

-- w, h: the wall's face. t: how thick the wall is. seed: which anchors go where. hatch: held by its frame alone, nothing comes
-- out underneath
function P.Build(w, h, t, seed, hatch)
	local m = Instance.new("Model"); m.Name = "Reinforcement"
	local rng = Random.new(seed or 1)
	t = t or 0.6
	-- name: what the gadgets know it by. key: its mesh. (x, y, z): the mesh's own origin. g: what it moves with, if not its own height
	local function put(name, key, x, y, z, color, len, role, g)
		local d = MESH[string.match(key, "%a+")]
		local p = Instance.new("Part")
		p.Name = name; p.Anchored = true; p.CanCollide = false; p.CastShadow = name == "Sheet" or name == "Rail"
		p.Size = len or d[1]; p.Color = color; p.Material = METAL
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p:SetAttribute("Reinforced", true); p:SetAttribute("Mesh", key)
		local L = CF(x, y + d[3], z + d[2])
		p:SetAttribute("L", L); p.CFrame = L
		if g then p:SetAttribute("G", g) end
		if role then p:SetAttribute("Role", role) end
		p.Parent = m
		return p
	end
	-- slats, edge to edge: the steel itself
	local n = math.max(4, math.round(h / PITCH))
	local pitch = h / n
	for i = 1, n do
		local p = put("Sheet", "Slat" .. (i - 1) % 4 + 1, 0, -h / 2 + (i - 0.5) * pitch, 0, STEEL, V(w, pitch * 1.096, 0.138))
		if i == math.ceil(n / 2) then m.PrimaryPart = p end
	end
	put("Rail", "Beam", 0, h / 2 - 0.28, 0, RED, V(w, 0.605, 0.295))
	put("Rail", "Foot", 0, -h / 2 + 0.2, 0, RED, V(w, 0.39, 0.35))
	local rails = math.max(2, math.round(h - 0.9))
	for i = 1, rails do
		local len = (h - 0.9) / rails
		for _, s in ipairs({-1, 1}) do put("Rail", "Rail", s * (w / 2 - 0.13), -h / 2 + 0.38 + (i - 0.5) * len, 0.02, DARK, V(0.26, len, 0.23)) end
	end
	-- red clamps, a long one with a short one on it, in rows that step left and right; the middle is left clear for the jack
	local clamps = {}
	local crows, ccols = math.max(2, math.floor(h / 1.6)), math.max(2, math.floor(w / 2.2))
	for r = 0, crows - 1 do
		local y = -h / 2 + 0.95 + r * (h - 1.9) / (crows - 1)
		if math.abs(y) > 0.9 then
			for c = 0, ccols - 1 do
				local x = -w / 2 + 0.95 + c * (w - 1.9) / (ccols - 1) + (r % 2 == 0 and 0.3 or -0.3)
				x = math.clamp(x, -w / 2 + 0.85, w / 2 - 0.85)
				put("Clamp", "Clip", x, y, 0.105, RED, V(1, 0.4, 0.09), nil, y)
				put("Clamp", "Clip", x, y + 0.3, 0.105, RED, V(0.7, 0.27, 0.075), nil, y)
				for _, s in ipairs({-1, 1}) do put("Bolt", "Bolt", x + s * 0.38, y, 0.18, BRASS, nil, nil, y) end
				table.insert(clamps, V(x, y + 0.12, 0))
			end
		end
	end
	-- the jack: one per wall, two side by side on a very wide one
	local units = w > P.DOUBLE_WIDTH and 2 or 1
	local uw = (w - 0.3) / units
	for u = 1, units do
		local cx = -w / 2 + 0.15 + uw * (u - 0.5)
		local reach = uw / 2 - 0.3 -- from the middle to a shoe
		put("Case", "Case", cx, 0, 0.11, DARK, nil, nil, 0)
		local x0, x1 = 0.8, math.max(0.95, reach - TRAVEL - 0.2)
		for _, s in ipairs({-1, 1}) do
			put("Tube", "Tube", cx + s * (x0 + x1) / 2, 0, 0.28, RED, V(x1 - x0, 0.26, 0.26), nil, 0)
			put("Tube", "Collar", cx + s * x1, 0, 0.28, ZINC, nil, nil, 0)
			put("Shoe", "Shoe", cx + s * reach, 0, 0.1, RED, nil, "Shoe", 0):SetAttribute("Dir", s)
			local rod = put("Rod", "Rod", cx + s * (x1 + reach) / 2, 0, 0.28, CHROME, V(reach - x1, 0.17, 0.17), "Shoe", 0)
			rod:SetAttribute("Dir", s)
		end
		local lever = put("Lever", "Lever", cx, 0, 0.555, ZINC, nil, "Lever", 0)
		lever:SetAttribute("L", CF(cx, 0, 0.555)); lever.Size = MESH.Lever[1] * LEVER
	end
	-- anchors: a cap on this side, a pin through the wall, four petals open on the far side. Scattered about 2.3 studs apart
	local cols, rows = math.max(2, math.floor(w / 2.3)), math.max(2, math.floor(h / 2))
	for r = 1, hatch and 0 or rows do
		for c = 1, cols do
			local x = -w / 2 + w * (c - 0.5) / cols + (r % 2 == 0 and -0.45 or 0.45) + rng:NextNumber(-0.35, 0.35)
			local y = -h / 2 + h * (r - 0.5) / rows + rng:NextNumber(-0.4, 0.4)
			if math.abs(x) < w / 2 - 0.35 and math.abs(y) < h / 2 - 0.35 then
				local covered = math.abs(y) < 0.5 or math.abs(x) > w / 2 - 0.5 -- behind the jack or a rail
				for _, k in ipairs(clamps) do covered = covered or math.abs(x - k.X) < 0.65 and math.abs(y - k.Y) < 0.5 end
				if not covered then put("Clamp", "Cap", x, y, 0.112, DARK, nil, "Cap"):SetAttribute("Row", r) end
				local far = -0.05 - t
				local pin = put("Anchor", "Pin", x, y, (0.1 + far) / 2 - 0.03, ZINC, V(0.1, 0.1, 0.1 - far + 0.02), "Pin"); pin:SetAttribute("Row", r); pin.Transparency = 1
				local star = put("BoltStar", "Star", x, y, far, RUST, V(STAR * MESH.Star[1].X, STAR * MESH.Star[1].Y, 0.09), "Star"); star:SetAttribute("Row", r); star.Transparency = 1; star.CastShadow = false
			end
		end
	end
	m:SetAttribute("W", w); m:SetAttribute("H", h)
	return m
end

-- how far up it is (PACK..1) at time t
local function height(t)
	local a = 1 - (1 - span(t, T.Up1, T.Catch)) ^ 2.2
	local b = span(t, T.Up2, T.Top)
	local f = 0.5 * a + 0.5 * b * b * (1.6 - 0.6 * b) -- slows into the catch, still going fast when it hits the top
	local after = t - T.Top
	if after > 0 then f -= 0.012 * math.exp(-after * 16) * math.abs(math.sin(after * 40)) end
	return PACK + (1 - PACK) * f
end
P.Height = height
-- which way the lever points: 0 = along the jack, 90 = straight up the wall
function P.Lever(t)
	local a = 14 * sm(span(t, T.Reach - 0.15, T.Crank1))
	a += 52 * sm(span(t, T.Crank1, T.Back)) - 42 * sm(span(t, T.Back, T.Crank2)) + 50 * sm(span(t, T.Crank2, T.Slam))
	return rad(a + 16 * span(t, T.Slam, T.Fire) ^ 2)
end
local function jack(t) return 0.4 * sm(span(t, T.Crank1 + 0.05, T.Back)) + 0.45 * sm(span(t, T.Crank2 + 0.05, T.Slam)) + 0.15 * span(t, T.Slam, T.Fire) end
local function jolt(t, at, size) local d = t - at; return d > 0 and size * math.exp(-d * 13) * math.sin(d * 62) or 0 end

-- where the whole unit is at time t, in the plate frame. carry: how far from the wall it starts
function P.Base(h, t, carry)
	local go = sm(span(t, 0, T.Set - 0.05))
	local up = sm(span(t, 0, T.Carry * 0.8)) * (1 - sm(span(t, T.Carry, T.Set)))
	local lean = rad(38) * (1 - sm(span(t, 0, T.Carry))) + rad(9) * (1 - sm(span(t, T.Carry, T.Set)))
	local z = (carry or 2) * (1 - go) + jolt(t, T.Set, 0.05) + jolt(t, T.Top, 0.04) + jolt(t, T.Fire, 0.09)
	local floor = CF(0, -h / 2 + 0.35 * up + jolt(t, T.Set, 0.03), math.max(z, -0.02))
	return floor * A(lean, 0, 0) * CF(0, h / 2, 0)
end

-- one part: its place in the unit, its size (or nil if that doesn't change) and how see-through it is
function P.Place(rec, h, t, f)
	local L, role = rec.L, rec.role
	local rest = (rec.g or L.Y) + h / 2                              -- how high up it sits when it's all the way out
	local y = math.max(rest - h * (1 - f), rest * PACK)              -- the top pulls the rest out of the pack, slat by slat
	local packed = 1 - math.clamp((y - rest * PACK) / math.max(rest * (1 - PACK), 0.01), 0, 1)
	local z = packed * (rec.nest or 0)
	local move = CF(0, y - rest, z)
	if not role then return move * L, nil, 0 end
	if role == "Shoe" then
		local back = -rec.dir * TRAVEL * (1 - jack(t))
		return move * CF(back, 0, 0) * L, nil, 0
	elseif role == "Lever" then
		return move * L * A(0, 0, P.Lever(t)) * CF(0.8975 * LEVER, 0, MESH.Lever[2] * LEVER), nil, 0
	end
	local since = t - (T.Fire + (rec.row - 1) * T.Rows)
	if role == "Cap" then -- stands proud, then slams in
		local out = since < 0 and 0.1 or 0.1 * math.max(0, 1 - since / 0.05)
		return move * CF(0, 0, out) * L, nil, 0
	end
	if since < 0 then return move * L, nil, 1 end
	if role == "Star" then -- comes out folded shut and springs open
		local open = math.clamp((since - 0.03) / 0.09, 0, 1)
		open += (1 - open) * open * 1.2
		local s = rec.size
		return L * CF(0, 0, -0.16 * (1 - math.clamp((since - 0.05) / 0.1, 0, 1))), V(s.X * (0.2 + 0.8 * open), s.Y * (0.2 + 0.8 * open), s.Z * (2.2 - 1.2 * math.min(1, open))), 0
	end
	return L, nil, 0
end
function P.Record(p, i)
	local L = p:GetAttribute("L")
	if not L then return nil end
	return {part = p, L = L, role = p:GetAttribute("Role"), g = p:GetAttribute("G"), dir = p:GetAttribute("Dir"), row = p:GetAttribute("Row"),
		nest = p:GetAttribute("Mesh") and string.find(p:GetAttribute("Mesh"), "Slat") and (tonumber(string.sub(p:GetAttribute("Mesh"), 5)) - 1) * 0.035 or 0, size = p.Size}
end
-- where a bullet's dent goes: just off the steel, -Z out of it, the scrape running the way the bullet went
function P.Dent(pos, n, dir)
	local along = dir - n * dir:Dot(n)
	local up = along.Magnitude > 0.05 and along.Unit or (math.abs(n.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis)
	return CFrame.lookAt(pos + n * 0.012, pos + n, up)
end
return P

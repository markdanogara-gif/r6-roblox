-- Destruction rules for the mechanics test range.
-- SoftPanel: plaster walls (two plaster skins, lath, studs, hollow; see "soft panels"). SoftFloor: wooden planks.
-- Damage cuts real holes: each plank is split around the hit, with a little random length per plank so
-- edges come out ragged, plus torn flaps bent away from the shot. Bullets wear an area (D.SOFT) into a small hole,
-- melee a ~1 stud punch hole, charges a big hole. Broken wood throws thin splinters, not blocks.
-- The original panel part stays hidden (no collide/query) and keeps the reinforce prompt; reinforcing patches it.
-- Glass cracks on the first bullets and breaks after a few (D.GLASS); one punch, vault or blast breaks it at once.
-- Hatch: charges, melee and shotguns only.
-- Barricades: 12 horizontal planks; each plank breaks on its own (see BARRICADE below).
-- Steel plates (attribute Reinforced = true) never break; the wall they're on still does, from its open side. Frames / Brick / Floor never break.
local Debris = game:GetService("Debris")
local CS = game:GetService("CollectionService")
local Fair = require(script.Parent:WaitForChild("Fair")) -- friendly fire
local D = {}
D.PanelLocked = Instance.new("BindableEvent")
local PLANK = 0.2        -- plank width in studs (smaller = denser, more detailed holes)
local MELEE_HOLE = 0.16  -- melee punch hole radius (~0.32 studs across; Mark: small, a touch bigger than 0.1)
local WOOD = Color3.fromRGB(176,142,98)
local panels = {}                               -- hidden panel part -> plank data
local plankOf = setmetatable({}, {__mode = "k"}) -- plank part -> {data, col}
D.WOOD = WOOD

-- ===== barricade tuning =====
-- 12 olive-green slats, one slat-height open along the bottom (drones / grenades pass); on the builder's side
-- ochre rails with bolts and a big brushed ochre X (see "===== barricades =====").
-- A bullet does Bullet to the slat it hits and Splash to the slats either side: ~20 well-spread AR hits
-- clear it, while hammering one spot only breaks that slat. Melee: each hit breaks MeleeSlats slats,
-- the second also opens a hole to vault through, and hit number MeleeHitsToClear smashes whatever is left.
D.BARRICADE = {Planks = 12, PlankHP = 100, Bullet = 55, Splash = 12, MeleeSlats = 2, MeleeHitsToClear = 3,
	VaultOver = 1.9, -- how high (studs) a doorway's slats are left standing by the second hit: you vault over those
	Buckles = {5, 9}, -- the rails' joint plates sit under these slats (counted from the top)
	WindowW = 4.3, WindowH = 6, WallFace = 0.5, -- a doorway barricade's size; WallFace = half the window frame's depth (a Glass part's own attribute WallFace wins)
	Thick = 0.22, Color = Color3.fromRGB(100,104,58), Paint = Color3.fromRGB(212,146,50), Stroke = 0.2, MarkSize = 0.5,
	Rail = Color3.fromRGB(186,124,46), RailT = 0.05, Bolt = Color3.fromRGB(118,96,72), BoltD = 0.1, Peg = Color3.fromRGB(150,148,140)}
-- Barricade timelines, in seconds of the hold (MechanicsServer hold = Done). Mark (Dec 21): build ~2.5 s,
-- tear down ~1.5 s, at normal speed. So the cues play TRIMMED versions of his recordings: Sfx cue `segments`
-- (BarricadeBuild / BarricadeRemove) jump over the quiet gaps of the original uploads. Times below are on the
-- trimmed clip (original recording time in brackets).
-- Build (2.2 s): the roll comes up (Up) and unrolls (Down) in silence, then at AudioStart the trimmed hammering
--   starts (Mark: the start of his recording is footsteps, cut out). FOUR staples (Mark): hits 0.63 0.99 1.22 1.56
--   [1.75 2.27 3.30 3.94 of the recording] -> top-left, top-right, bottom-left, bottom-right of the rails.
D.BARRICADE_TIME = {Up = 0.25, Down = 0.55, AudioStart = 0.6, Staples = {0.63, 0.99, 1.22, 1.56}, Done = 2.2}
-- Teardown (1.5 s): crowbar bites in (Reach), then each prying crack pops the next slat, top to bottom
--   (9 onsets of the recording's tearing [0.52-1.82] plus 3 in between, so 12 slats).
D.BARRICADE_REMOVE = {Reach = 0.1, Pops = {0.14, 0.23, 0.33, 0.50, 0.63, 0.77, 0.86, 0.95, 1.03, 1.17, 1.33, 1.44}, Done = 1.5}
-- Soft walls: a bullet on its own only leaves a bullet hole picture (see bulletMark); the wall stays whole.
-- Bullets wear the spot down though: BulletsPerHole hits within WearRadius studs of each other open a breach
-- (BulletHole radius), and firing on at its edge widens it. Melee still punches straight through.
-- GunServer sets these around a shotgun's hits: D.Wear = how many bullets each counts for, D.Quiet = no sound (pellets after the first)
D.SOFT = {BulletsPerHole = 12, WearRadius = 0.55, BulletHole = 0.42}

-- impact effects + sounds. Sounds are Sfx cues (ReplicatedStorage.Sfx), preloaded on every client:
-- WallPunch / WallBullet are cut from Mark's recordings (several variants each, picked at random).
local Sfx = require(game:GetService("ReplicatedStorage"):WaitForChild("Sfx"))
local Art = require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("HoleArt")) -- where bullet holes sit
local BULLET_HIT = "SoftHit5" -- the splinter: the one sound of a bullet going into something (Mark picked it)
-- ...except in a floor whose boards are gone: what a bullet meets down there is the ceiling's plaster or a steel beam, not wood
local PLASTER_HIT, BEAM_HIT = "WallBullet", "BeamHit"
-- an invisible anchor at pos for the dust particles; plays the sound cue there if one is given
local function sfx(pos, cue, vol)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1
	a.Size = Vector3.new(0.1,0.1,0.1); a.Position = pos; a.Parent = workspace
	Debris:AddItem(a, 3)
	if cue and not D.Quiet then Sfx.Play(cue, pos, vol) end
	return a
end
-- Everything that flies off a wall (splinters, boards, plaster, dust, smoke) is drawn by each player's own client
-- (WallClient): the server only says what broke, where and which way it went. Sent once a frame, all in one go.
local wallRemote = game:GetService("ReplicatedStorage"):FindFirstChild("WallRemote")
if not wallRemote then wallRemote = Instance.new("RemoteEvent"); wallRemote.Name = "WallRemote"; wallRemote.Parent = game:GetService("ReplicatedStorage") end
local pieces = {}
local steelWay -- while a wall with steel behind it is hit: the way back out. Nothing flies on through the steel
local function show(kind, at, ...)
	if #pieces >= 90 then return end
	local e = {kind, at, ...}
	for i = 3, steelWay and #e or 0 do
		if typeof(e[i]) == "Vector3" and e[i]:Dot(steelWay) < 0 then e[i] -= steelWay * (2 * e[i]:Dot(steelWay)) end
	end
	table.insert(pieces, e)
end
local function dust(at, color, n, size, speed)
	show("dust", at.Position, color, n, size, speed)
end
local function isProtected(p) return p:GetAttribute("Reinforced") == true and not D.SoftFace(p) end -- the wall in front of the steel still breaks (Reinforcement)

function D.spark(pos, normal) -- a few specks thrown off (bullets make their own on each screen: Guns/ShotFx)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.CastShadow = false
	a.Size = Vector3.new(0.05,0.05,0.05); a.Transparency = 1
	a.CFrame = normal and normal.Magnitude > 0.5 and CFrame.lookAt(pos + normal * 0.05, pos + normal) or CFrame.new(pos)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"; pe.LightEmission = 1; pe.LightInfluence = 0
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 214, 150)); pe.Size = NumberSequence.new(0.07, 0)
	pe.Lifetime = NumberRange.new(0.08, 0.22); pe.Speed = NumberRange.new(6, 16); pe.SpreadAngle = Vector2.new(60, 60)
	pe.Acceleration = Vector3.new(0, -60, 0); pe.EmissionDirection = Enum.NormalId.Front; pe.Rate = 90; pe.Parent = a
	a.Parent = workspace
	task.delay(0.08, function() pe.Enabled = false end)
	Debris:AddItem(a, 0.4)
end

-- Collision groups. Barricade slats are their own colliders (no invisible Blocker): a slat collides only
-- while it's actually there (shown during the build, not yet pried off / shot away), so the solid shape is
-- always exactly the remaining wood. Slats sit in group "BarricadeSlat", which collides with everything
-- (players, grenades "Projectile", debris); the group exists so the player's client-side "LegGuard"
-- (FPControls: legs don't collide, so without it a player could step up onto a low slat remnant) can
-- collide with slats and nothing else. "Projectile" (Grenade.GROUP, thrown grenades/flashbangs) collides
-- with everything as normal; it's registered here because the grenade code sets it on its RaycastParams.
D.SLAT_GROUP = "BarricadeSlat"
D.WALK_GROUP = "FloorWalk" -- an opened floor (see build): holds people up; thrown things and drones ("Projectile") fall through
do
	local PS = game:GetService("PhysicsService")
	for _, g in ipairs({"Projectile", D.SLAT_GROUP, D.WALK_GROUP}) do
		if not PS:IsCollisionGroupRegistered(g) then PS:RegisterCollisionGroup(g) end
	end
	PS:CollisionGroupSetCollidable(D.WALK_GROUP, "Projectile", false)
end

local function debrisFrom(part, n, push)
	for i = 1, n do
		local b = Instance.new("Part")
		b.Size = part.Size / math.max(2, n^(1/2)) * 0.9
		b.Size = Vector3.new(math.clamp(b.Size.X,0.2,1.2), math.clamp(b.Size.Y,0.2,1.2), math.clamp(b.Size.Z,0.2,1.2))
		b.CFrame = part.CFrame * CFrame.new((math.random()-0.5)*part.Size.X*0.6, (math.random()-0.5)*part.Size.Y*0.6, (math.random()-0.5)*part.Size.Z*0.6)
		b.Color = part.Color; b.Material = part.Material; b.Transparency = part.Transparency
		b.CanQuery = false; b.CanTouch = false; b.Massless = true
		b.CollisionGroup = "Default"
		b.Parent = workspace
		b.AssemblyLinearVelocity = (push or Vector3.zero) * (8 + math.random()*10) + Vector3.new(0, 6, 0)
		Debris:AddItem(b, 3)
	end
end

local function breakWhole(part, push)
	if not part.Parent then return end
	if part.Transparency >= 1 then part.Transparency = 0; part.Material = Enum.Material.Metal; part.Color = Color3.fromRGB(78, 84, 84) end -- a reinforced hatch: only the steel was left
	debrisFrom(part, 4, push)
	part:Destroy()
end

-- ===== glass =====
-- The pane keeps its hits as "x,y,seed;..." in the attribute Cracks and every client draws them. When it goes, the
-- pane is removed here and the clients drop the shards (GlassClient, shapes in Guns/GlassArt).
D.GLASS = {Bullets = 4} -- the shot that breaks it; the ones before it crack it
local glassRemote = game:GetService("ReplicatedStorage"):FindFirstChild("GlassRemote")
if not glassRemote then glassRemote = Instance.new("RemoteEvent"); glassRemote.Name = "GlassRemote"; glassRemote.Parent = game:GetService("ReplicatedStorage") end
-- power: how hard the pieces near the hit are thrown (studs/s)
local function breakGlass(part, pos, push, power, seed)
	if not part.Parent then return end
	local l, s = part.CFrame:PointToObjectSpace(pos), part.Size
	glassRemote:FireAllClients({parent = part.Parent, cf = part.CFrame, size = s, color = part.Color,
		x = math.clamp(l.X, -s.X / 2, s.X / 2), y = math.clamp(l.Y, -s.Y / 2, s.Y / 2),
		dir = push or Vector3.zero, power = power, seed = seed or math.random(1, 2 ^ 30)})
	Sfx.Play("GlassBreak", part.Position)
	part:Destroy()
end
local function shootGlass(part, pos, push, seed)
	local hits = (part:GetAttribute("Hits") or 0) + 1
	seed = seed or math.random(1, 2 ^ 30)
	if hits >= D.GLASS.Bullets then breakGlass(part, pos, push, 9, seed); return end
	part:SetAttribute("Hits", hits)
	local l = part.CFrame:PointToObjectSpace(pos)
	part:SetAttribute("Cracks", (part:GetAttribute("Cracks") or "") .. string.format("%.3f,%.3f,%d;", l.X, l.Y, seed))
	Sfx.Play("GlassCrack", pos)
end

-- ===== flying + falling debris =====
local floorParams = RaycastParams.new() -- for what lies under a blast: everything but the walls' own layers
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true
local builtFolders = {} -- every built wall's layers
-- Heavy bits that are real parts (steel from a cut reinforcement): flyPart throws one, landLater lays it on the floor.
local RunService = game:GetService("RunService")
local falling = {}
local DEBRIS_STAY = 6
local function landLater(b, life, stay)
	local res = workspace:Raycast(b.Position, Vector3.new(0, -40, 0), floorParams)
	if res then
		table.insert(falling, {part = b, y = res.Position.Y, t = os.clock()})
		Debris:AddItem(b, (stay or DEBRIS_STAY) + math.random() * 2)
	else
		Debris:AddItem(b, life)
	end
end
RunService.Heartbeat:Connect(function()
	for i = #falling, 1, -1 do
		local f = falling[i]
		local b = f.part
		if not b.Parent then
			table.remove(falling, i)
		elseif b.Position.Y <= f.y + 0.05 and os.clock() - f.t > 0.05 then
			b.Anchored = true
			b.AssemblyLinearVelocity = Vector3.zero
			-- lie flat on the floor: thinnest side up, random spin
			local sz = b.Size
			local flat, h = CFrame.identity, sz.Y
			if sz.Z <= sz.X and sz.Z <= sz.Y then flat, h = CFrame.Angles(math.pi/2, 0, 0), sz.Z
			elseif sz.X <= sz.Y then flat, h = CFrame.Angles(0, 0, math.pi/2), sz.X end
			b.CFrame = CFrame.new(b.Position.X, f.y + h / 2, b.Position.Z) * CFrame.Angles(0, math.random() * 6.28, 0) * flat
			table.remove(falling, i)
		elseif os.clock() - f.t > 4 then
			table.remove(falling, i)
		end
	end
end)

local function flyPart(size, cf, color, mat, push, spin, speed, lift, class)
	local b = Instance.new(class or "Part")
	b.Size = size; b.CFrame = cf
	b.Color = color; b.Material = mat
	b.CanCollide = false; b.CanQuery = false; b.CanTouch = false; b.Massless = true; b.CastShadow = false
	b.TopSurface = Enum.SurfaceType.Smooth; b.BottomSurface = Enum.SurfaceType.Smooth
	b.Parent = workspace
	b.AssemblyLinearVelocity = (push or Vector3.zero) * (speed * (0.5 + math.random()))
		+ Vector3.new((math.random()-0.5)*4, lift * (0.5 + math.random()), (math.random()-0.5)*4)
	b.AssemblyAngularVelocity = Vector3.new(math.random()-0.5, math.random()-0.5, math.random()-0.5) * spin
	return b
end

RunService.Heartbeat:Connect(function()
	if #pieces > 0 then wallRemote:FireAllClients(pieces); pieces = {} end
end)

-- n thin wood splinters from cf (X = the way the grain runs)
local function splinters(cf, color, n, push) show("wood", cf, color, n, push or Vector3.zero) end
-- n plaster crumbs
local function chunks(cf, color, n, push) show("plaster", cf, color, n, push or Vector3.zero) end

-- ===== plaster geometry =====
-- A plaster skin is a set of flat convex polygons in the wall's own (u, v) plane, starting as one rectangle.
-- A hole is a polygon taken out of every piece it touches, so the edge follows the hole's exact jagged outline
-- (the old way, a row of thin strips each cut to its own length, showed up as columns).
-- Pieces are drawn with blocks (rectangles) and pairs of wedges (triangles), so they collide and take raycasts.
-- plain {X, Y} tables: a hole does thousands of point sums, far quicker on these than on Vector2
local function pt(x, y) return {X = x, Y = y} end
local GEOM = {}
do
	local EPS, MIN_AREA = 1e-5, 1e-5

	function GEOM.area(poly)
		local s = 0
		for i, p in ipairs(poly) do
			local q = poly[i % #poly + 1]
			s += p.X * q.Y - q.X * p.Y
		end
		return s / 2
	end

	-- split a convex polygon by the line n.p = d: returns the n.p <= d part and the n.p >= d part (nil if empty)
	local function split(poly, nx, ny, d)
		local lo, hi = {}, {}
		for i, p in ipairs(poly) do
			local q = poly[i % #poly + 1]
			local sp, sq = nx * p.X + ny * p.Y - d, nx * q.X + ny * q.Y - d
			if sp <= EPS then table.insert(lo, p) end
			if sp >= -EPS then table.insert(hi, p) end
			if (sp > EPS and sq < -EPS) or (sp < -EPS and sq > EPS) then
				local t = sp / (sp - sq)
				local m = pt(p.X + (q.X - p.X) * t, p.Y + (q.Y - p.Y) * t)
				table.insert(lo, m); table.insert(hi, m)
			end
		end
		return (#lo >= 3 and GEOM.area(lo) > MIN_AREA) and lo or nil, (#hi >= 3 and GEOM.area(hi) > MIN_AREA) and hi or nil
	end

	function GEOM.bounds(poly)
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, p in ipairs(poly) do
			x0, y0 = math.min(x0, p.X), math.min(y0, p.Y)
			x1, y1 = math.max(x1, p.X), math.max(y1, p.Y)
		end
		return x0, y0, x1, y1
	end

	function GEOM.inside(poly, x, y)
		local r = false
		local j = #poly
		for i = 1, #poly do
			local a, b = poly[i], poly[j]
			if (a.Y > y) ~= (b.Y > y) and x < (b.X - a.X) * (y - a.Y) / (b.Y - a.Y) + a.X then r = not r end
			j = i
		end
		return r
	end

	-- convex piece minus a hole (counter-clockwise, star-shaped around c). Returns the convex pieces left,
	-- or nil if the hole doesn't touch this piece.
	function GEOM.subtract(piece, hole, c, convex)
		local x0, y0, x1, y1 = GEOM.bounds(hole)
		local px0, py0, px1, py1 = GEOM.bounds(piece)
		if px1 <= x0 or px0 >= x1 or py1 <= y0 or py0 >= y1 then return nil end
		if not convex then
			-- quick answers for pieces clear of the outline: too far out, or wholly inside it
			local far, near = 0, math.huge
			for i, a in ipairs(hole) do
				local b = hole[i % #hole + 1]
				local ax, ay, ex, ey = a.X - c.X, a.Y - c.Y, b.X - a.X, b.Y - a.Y
				local t = math.clamp(-(ax * ex + ay * ey) / (ex * ex + ey * ey), 0, 1)
				far = math.max(far, ax * ax + ay * ay)
				near = math.min(near, (ax + ex * t) ^ 2 + (ay + ey * t) ^ 2)
			end
			local dx, dy = math.max(px0 - c.X, 0, c.X - px1), math.max(py0 - c.Y, 0, c.Y - py1)
			if dx * dx + dy * dy >= far then return nil end
			local within = true
			for _, p in ipairs(piece) do
				if (p.X - c.X) ^ 2 + (p.Y - c.Y) ^ 2 > near then within = false; break end
			end
			if within then return {} end
		end
		local out = {}
		local rest = piece
		-- straight cuts along the hole's bounding box first: keeps big leftovers as plain rectangles
		for _, e in ipairs({{-1, 0, -x0}, {1, 0, x1}, {0, -1, -y0}, {0, 1, y1}}) do
			local keep, off = split(rest, e[1], e[2], e[3])
			if off then table.insert(out, off) end
			if not keep then return nil end
			rest = keep
		end
		local cutArea = 0
		for i, a in ipairs(hole) do
			local b = hole[i % #hole + 1]
			local nx, ny = b.Y - a.Y, a.X - b.X -- outward normal of edge a -> b
			local part = rest
			if not convex then
				-- only the slice of the piece between the rays c -> a and c -> b
				local ax, ay, bx, by = a.X - c.X, a.Y - c.Y, b.X - c.X, b.Y - c.Y
				local inA, inB = false, false
				for _, p in ipairs(rest) do
					local wx, wy = p.X - c.X, p.Y - c.Y
					inA = inA or ay * wx - ax * wy < 0
					inB = inB or bx * wy - by * wx < 0
				end
				part = inA and inB and split(rest, ay, -ax, ay * c.X - ax * c.Y) or nil
				if part then part = split(part, -by, bx, bx * c.Y - by * c.X) end
			end
			if part then
				local len = math.sqrt(nx * nx + ny * ny)
				local keep, off = split(part, nx / len, ny / len, (nx * a.X + ny * a.Y) / len)
				if off then table.insert(out, off) end
				if convex then
					if not keep then return nil end
					rest = keep
				elseif keep then
					cutArea += GEOM.area(keep)
				end
			end
		end
		if not convex and cutArea <= MIN_AREA then return nil end
		return out
	end

	-- drop repeated / in-line points
	local function clean(poly)
		local out = {}
		local n = #poly
		for i = 1, n do
			local a, p, b = out[#out] or poly[n], poly[i], poly[i % n + 1]
			local ux, uy, wx, wy = p.X - a.X, p.Y - a.Y, b.X - p.X, b.Y - p.Y
			local lu, lw = math.sqrt(ux * ux + uy * uy), math.sqrt(wx * wx + wy * wy)
			if lu > 1e-4 and lw > 1e-4 and math.abs(ux * wy - uy * wx) > 1e-4 * lu * lw then table.insert(out, p) end
		end
		return out
	end

	-- how to draw a convex piece: axis-aligned rectangles {rect = {x0,y0,x1,y1}} and right triangles
	-- {o = right-angle corner, a = , b = }
	function GEOM.shapes(poly)
		poly = clean(poly)
		local n = #poly
		if n < 3 then return {} end
		if n == 4 then
			local ok = true
			for i, p in ipairs(poly) do
				local q = poly[i % 4 + 1]
				if math.abs(p.X - q.X) > 1e-4 and math.abs(p.Y - q.Y) > 1e-4 then ok = false end
			end
			if ok then return {{rect = {GEOM.bounds(poly)}}} end
		end
		-- fan from the corner that avoids the thinnest triangles
		local best, bestQ = 1, -1
		for s = 1, n do
			local q = math.huge
			for k = 1, n - 2 do
				local a, b, c = poly[s], poly[(s + k - 1) % n + 1], poly[(s + k) % n + 1]
				local ab, bc, ca = (a.X-b.X)^2 + (a.Y-b.Y)^2, (b.X-c.X)^2 + (b.Y-c.Y)^2, (c.X-a.X)^2 + (c.Y-a.Y)^2
				q = math.min(q, math.abs(GEOM.area({a, b, c})) / math.sqrt(math.max(ab, bc, ca)))
			end
			if q > bestQ then best, bestQ = s, q end
		end
		local out = {}
		for k = 1, n - 2 do
			local a, b, c = poly[best], poly[(best + k - 1) % n + 1], poly[(best + k) % n + 1]
			-- c = corner opposite the longest side
			local ab, bc, ca = (a.X-b.X)^2 + (a.Y-b.Y)^2, (b.X-c.X)^2 + (b.Y-c.Y)^2, (c.X-a.X)^2 + (c.Y-a.Y)^2
			if bc >= ab and bc >= ca then a, b, c = b, c, a elseif ca >= ab and ca >= bc then a, b, c = c, a, b end
			local dx, dy = b.X - a.X, b.Y - a.Y
			local l2 = dx * dx + dy * dy
			if math.abs((a.X-c.X) * (b.X-c.X) + (a.Y-c.Y) * (b.Y-c.Y)) < 1e-4 * l2 then
				table.insert(out, {o = c, a = a, b = b}) -- already a right triangle
			else
				local t = ((c.X - a.X) * dx + (c.Y - a.Y) * dy) / l2
				local f = pt(a.X + dx * t, a.Y + dy * t)
				table.insert(out, {o = f, a = c, b = a})
				table.insert(out, {o = f, a = c, b = b})
			end
		end
		return out
	end

	-- do two convex pieces touch (share an edge or a corner)?
	function GEOM.touch(p, q)
		for _, pair in ipairs({{p, q}, {q, p}}) do
			local A, B = pair[1], pair[2]
			for i, a in ipairs(A) do
				local b = A[i % #A + 1]
				local nx, ny = b.Y - a.Y, a.X - b.X
				local len = math.sqrt(nx * nx + ny * ny)
				if len > 1e-4 then
					local gap = math.huge
					for _, v in ipairs(B) do gap = math.min(gap, ((v.X - a.X) * nx + (v.Y - a.Y) * ny) / len) end
					if gap > 0.004 then return false end
				end
			end
		end
		return true
	end

	-- jagged outline around (x, y): a lumpy circle with torn teeth
	function GEOM.star(x, y, r, n, lump, tooth)
		local p1, p2, p3 = math.random() * 6.28, math.random() * 6.28, math.random() * 6.28
		local pts = {}
		for i = 1, n do
			local a = (i + (math.random() - 0.5) * 0.6) / n * math.pi * 2
			local k = 1 + lump * (math.sin(2 * a + p1) + 0.7 * math.sin(3 * a + p2) + 0.5 * math.sin(5 * a + p3)) / 1.6
			k += (math.random() * 2 - 1) * tooth
			pts[i] = pt(x + math.cos(a) * r * k, y + math.sin(a) * r * k)
		end
		return pts
	end

	-- a broken outline around (x, y), about r across every way but never round: longer one way than the other, with a few
	-- bites, tongues and straight breaks. wild: how far it strays (1 = a punched hole; a blast's is close to its size)
	function GEOM.torn(x, y, r, n, wild)
		local lean, long = math.random() * math.pi, 1 + 0.3 * wild * math.random()
		local big, turn = {}, math.random()
		for i = 1, 5 do big[i] = (math.random() * 2 - 1) * 0.2 * wild end
		local ks, sum = {}, 0
		for i = 1, n do
			local a = (i + (math.random() - 0.5) * 0.7) / n * math.pi * 2
			local b = (i / n + turn) % 1 * 5
			local j = math.floor(b)
			local k = 1 + big[j % 5 + 1] * (1 - b % 1) + big[(j + 1) % 5 + 1] * (b % 1)
				+ (math.random() * 2 - 1) * (0.02 + 0.13 * wild)
			local c = math.cos(2 * (a - lean))
			k *= 1 + (long - 1) * c * 0.8
			ks[i] = {a, k}; sum += k * k
		end
		local even = r / math.sqrt(sum / n) -- the same opening as a circle of that radius
		local pts = {}
		for i, q in ipairs(ks) do
			local d = even * math.max(q[2], wild < 0.5 and 0.95 or 0.5) -- a blast's hole must stay big enough to vault
			pts[i] = pt(x + math.cos(q[1]) * d, y + math.sin(q[1]) * d)
		end
		return pts
	end
	-- the same break on the other face: the outline again, each corner up to `by` further out
	function GEOM.wider(pts, c, by)
		local out = {}
		for i, p in ipairs(pts) do
			local dx, dy = p.X - c.X, p.Y - c.Y
			local k = 1 + math.random() * by / math.sqrt(dx * dx + dy * dy)
			out[i] = pt(c.X + dx * k, c.Y + dy * k)
		end
		return out
	end

	-- half the width of a square hole with rounded corners, `y` above or below its middle (h = half its size)
	function GEOM.squareHalf(h, y)
		local R = h * 0.3
		local over = math.abs(y) - (h - R)
		if over <= 0 then return h end
		return over < R and h - R + math.sqrt(R * R - over * over) or 0
	end
	-- outline of that hole, counter-clockwise. rough: how far the edge wanders
	function GEOM.square(x, y, h, rough)
		local pts, R = {}, h * 0.3
		local function add(px, py)
			local k = 1 + (math.random() * 1.6 - 0.35) * rough
			table.insert(pts, pt(x + px * k, y + py * k))
		end
		for q = 0, 3 do -- one straight side, then the corner after it
			local c, s = math.cos(q * math.pi / 2), math.sin(q * math.pi / 2)
			local n = math.max(2, math.floor(2 * (h - R) / 0.3))
			for i = 0, n - 1 do
				local v = -(h - R) + 2 * (h - R) * i / n
				add(c * h - s * v, s * h + c * v)
			end
			for i = 0, 4 do
				local a = i / 5 * math.pi / 2
				local px, py = h - R + math.cos(a) * R, h - R + math.sin(a) * R
				add(c * px - s * py, s * px + c * py)
			end
		end
		return pts
	end

	-- small round-ish convex hole whose sides line up with the wall (cheapest to cut): bullets
	function GEOM.chip(x, y, r)
		local function k() return r * (0.35 + math.random() * 0.4) end
		local l, b, rt, t = x - r * (0.85 + math.random() * 0.3), y - r * (0.85 + math.random() * 0.3), x + r * (0.85 + math.random() * 0.3), y + r * (0.85 + math.random() * 0.3)
		return {pt(l + k(), b), pt(rt - k(), b), pt(rt, b + k()), pt(rt, t - k()),
			pt(rt - k(), t), pt(l + k(), t), pt(l, t - k()), pt(l, b + k())}
	end

	-- where the line x = at (or y = at) runs through a hole: lowest and highest crossing, or nil
	function GEOM.span(hole, axis, at)
		local lo, hi = math.huge, -math.huge
		for i, a in ipairs(hole) do
			local b = hole[i % #hole + 1]
			local a1, a2, b1, b2 = a.X, a.Y, b.X, b.Y
			if axis == "y" then a1, a2, b1, b2 = a.Y, a.X, b.Y, b.X end
			if (a1 > at) ~= (b1 > at) then
				local s = a2 + (b2 - a2) * (at - a1) / (b1 - a1)
				lo, hi = math.min(lo, s), math.max(hi, s)
			end
		end
		if hi > lo then return lo, hi end
		return nil
	end

	-- the stretches of [r0, r1] along a ray from (x, y) at angle a that are NOT over the hole
	function GEOM.outside(hole, x, y, a, spans)
		local dx, dy = math.cos(a), math.sin(a)
		local hits = {}
		for i, p in ipairs(hole) do
			local q = hole[i % #hole + 1]
			local ex, ey = q.X - p.X, q.Y - p.Y
			local den = dx * ey - dy * ex
			if math.abs(den) > 1e-9 then
				local wx, wy = p.X - x, p.Y - y
				local r, s = (wx * ey - wy * ex) / den, (wx * dy - wy * dx) / den
				if r > 0 and s >= 0 and s < 1 then table.insert(hits, r) end
			end
		end
		if #hits == 0 then return spans end
		table.sort(hits)
		if #hits % 2 == 1 then table.insert(hits, 1, 0) end -- the ray starts inside the hole
		for i = 1, #hits - 1, 2 do
			local h0, h1 = hits[i], hits[i + 1]
			local out = {}
			for _, s in ipairs(spans) do
				if h1 <= s[1] or h0 >= s[2] then table.insert(out, s)
				else
					if h0 > s[1] then table.insert(out, {s[1], h0}) end
					if h1 < s[2] then table.insert(out, {h1, s[2]}) end
				end
			end
			spans = out
		end
		return spans
	end
end

-- ===== soft panels =====
-- Walls (SoftPanel) are built like the reference: two plaster skins with a hollow between them,
-- horizontal wooden lath strips behind each skin, and vertical studs in the hollow.
--   t (thickness axis):  skin | lath | hollow + studs | lath | skin
-- Skins are flat polygons (see GEOM), so a hole's edge is one torn outline. Lath, studs and floor planks are
-- sets of strips ("columns") split into segments; damage cuts segments out of the strips.
-- Floors (SoftFloor) stay single-layer wooden planks.
-- Panels are only built on their first hit; until then the panel itself shows as plaster.
local AX = {X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis}
D.WALL = {
	Plaster = Color3.fromRGB(204,196,176), PlasterInside = Color3.fromRGB(176,168,150),
	Lath = Color3.fromRGB(148,92,64), Stud = Color3.fromRGB(186,150,104),
	SkinMat = Enum.Material.SmoothPlastic, -- flat paint: a textured material would show the pieces a torn wall is made of
	TornEdge = Color3.fromRGB(206,198,180), -- raw plaster showing along a torn edge (never near white)
	LathH = 0.2, LathGap = 0.08, -- lath strip height and gap between strips
	StudW = 0.28, StudPitch = 1.6,
	MaxBulletMarks = 160,    -- bullet holes kept per wall (oldest go first)
	MaxMarks = 1500,         -- torn edges / chips kept per panel (oldest go first)
}
-- Explosions on walls: soot burnt outward from the hole, scorch on the floor, smoke and rubble
D.SOOT = {Color = Color3.fromRGB(16,14,13), Reach = 0.95, Front = 0.8, Back = 0.4, Floor = 0.4, PPS = 40, MaxFloor = 14, MaxWall = 8} -- MaxWall: sheets per wall, both faces (oldest fades first)
D.RUBBLE = {Shards = 16, Boards = 9, Splinters = 26, Crumbs = 30, Stay = 20}

local function layerSpecs(data)
	local W = D.WALL
	local T = data.thick
	if data.floor then -- boards on steel beams, with a plastered ceiling hung under them. up: which way along tA the sky is
		local up = data.up
		local function between(a, z) return math.min(a * up, z * up), math.max(a * up, z * up) end
		local b0, b1 = between(T / 2 - T * 0.16, T / 2)
		local c0, c1 = between(-T / 2, -T / 2 + T * 0.09)
		return {
			{kind = "plank", run = "v", t0 = b0, t1 = b1, w = PLANK, mat = data.mat, color = data.baseColor, vary = true},
			{kind = "skin", side = -up, t0 = c0, t1 = c1, mat = W.SkinMat, color = data.ceilingColor},
		}
	end
	-- proportions for the 0.6 stud wall: skin 0.1, lath 0.06, hollow 0.28 (scaled for other thicknesses)
	local k = T / 0.6
	local skin, lath = 0.1 * k, 0.06 * k
	local h = T/2
	return {
		{kind = "skin", side = 1, t0 = h - skin, t1 = h, mat = W.SkinMat, color = data.baseColor},
		{kind = "lath", side = 1, run = "u", t0 = h - skin - lath, t1 = h - skin, w = W.LathH, gap = W.LathGap, mat = Enum.Material.Wood, color = W.Lath, vary = true},
		{kind = "stud", run = "v", t0 = -h + skin + lath, t1 = h - skin - lath, w = W.StudW, pitch = W.StudPitch, mat = Enum.Material.Wood, color = W.Stud},
		{kind = "lath", side = -1, run = "u", t0 = -h + skin, t1 = -h + skin + lath, w = W.LathH, gap = W.LathGap, mat = Enum.Material.Wood, color = W.Lath, vary = true},
		{kind = "skin", side = -1, t0 = -h, t1 = -h + skin, mat = W.SkinMat, color = data.baseColor},
	}
end

-- run axis (segments go along it) / cross axis of a layer, in panel-local space
local function axes(data, L)
	if L.run == "v" then return data.vA, data.uA, data.SV, data.SU end
	return data.uA, data.vA, data.SU, data.SV
end

-- The steel beams in a floor: they carry the boards, stop bullets and blasts, and nobody falls through between them.
-- They're where data.beams says (across the boards), whether the floor has been opened yet or not.
D.BEAM = {Pitch = 1.3, W = 0.34, Web = 0.07, Flange = 0.06, Color = Color3.fromRGB(92, 88, 84), Rust = Color3.fromRGB(104, 78, 62)}
local function beamSpan(data) -- from the ceiling to under the boards, along tA
	local T, up = data.thick, data.up
	local a, b = (-T / 2 + T * 0.1) * up, (T / 2 - T * 0.16) * up
	return math.min(a, b), math.max(a, b)
end
local function makeBeams(data)
	local B = D.BEAM
	local t0, t1 = beamSpan(data)
	for i, c in ipairs(data.beams) do
		for _, d in ipairs({{B.W, t0, t0 + B.Flange}, {B.Web, t0 + B.Flange, t1 - B.Flange}, {B.W, t1 - B.Flange, t1}}) do
			local p = Instance.new("Part")
			p.Name = "FloorBeam"; p.Anchored = true; p.Material = Enum.Material.Metal
			p.Color = B.Color:Lerp(B.Rust, (i * 0.37) % 1 * 0.6)
			p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
			p.Size = Vector3.new(data.SU, d[1], d[3] - d[2])
			p.CFrame = data.cf * CFrame.fromMatrix(data.vA * c + data.tA * ((d[2] + d[3]) / 2), data.uA, data.vA)
			p.Parent = data.folder
		end
	end
end
-- how far along a line through the floor (local start and way) a beam is, or nil
local function beamHit(data, lp, d)
	local dt = d:Dot(data.tA)
	if math.abs(dt) < 0.02 then return nil end
	local t0, t1 = beamSpan(data)
	local v, t, dv, W = lp:Dot(data.vA), lp:Dot(data.tA), d:Dot(data.vA), D.BEAM.W
	local a, b = (t0 - t) / dt, (t1 - t) / dt
	if a > b then a, b = b, a end
	a = math.max(a, 0)
	if b < a then return nil end
	local best
	for _, c in ipairs(data.beams) do
		for _, x in ipairs({a, b}) do if math.abs(v + dv * x - c) < W / 2 then best = math.min(best or math.huge, x) end end -- the flanges
		local x = math.abs(dv) > 0.01 and (c - v) / dv
		if x and x > a and x < b then best = math.min(best or math.huge, x) end -- the web between them
	end
	return best
end

local function makeSeg(data, L, col, a, b)
	local runA, crossA = axes(data, L)
	local s = Instance.new("Part")
	s.Name = L.kind == "plank" and "Plank" or ("Wall" .. L.kind)
	s.Anchored = true
	-- part X runs along the strip so the wood grain follows its length
	s.Size = Vector3.new(b - a, col.w, L.t1 - L.t0)
	s.CFrame = data.cf * CFrame.fromMatrix(crossA * col.c + runA * (a + b) / 2 + data.tA * ((L.t0 + L.t1) / 2), runA, crossA)
	s.Color = col.color; s.Material = L.mat
	s.TopSurface = Enum.SurfaceType.Smooth; s.BottomSurface = Enum.SurfaceType.Smooth
	s:SetAttribute("Plank", true)
	s.Parent = data.folder
	plankOf[s] = {data = data, layer = L, col = col}
	return {a = a, b = b, part = s}
end

-- pieces overlap by a hair so no light shows through the joins
local LAP = 0.002
-- one convex piece of plaster skin: a block, or wedges for the slanted bits
local function makePiece(data, L, poly)
	local piece = {poly = poly, parts = {}}
	piece.x0, piece.y0, piece.x1, piece.y1 = GEOM.bounds(poly)
	local uA, vA = data.uA, data.vA
	local tMid, T = data.tA * ((L.t0 + L.t1) / 2), L.t1 - L.t0
	for _, sh in ipairs(GEOM.shapes(poly)) do
		local s
		if sh.rect then
			local r = sh.rect
			s = Instance.new("Part")
			s.Size = Vector3.new(r[3] - r[1] + 2 * LAP, r[4] - r[2] + 2 * LAP, T)
			s.CFrame = data.cf * CFrame.fromMatrix(uA * (r[1] + r[3]) / 2 + vA * (r[2] + r[4]) / 2 + tMid, uA, vA)
		else
			local o = uA * sh.o.X + vA * sh.o.Y
			local toA, toB = uA * sh.a.X + vA * sh.a.Y - o, uA * sh.b.X + vA * sh.b.Y - o
			if toA.Magnitude > 0.002 and toB.Magnitude > 0.002 then
				-- a wedge's right angle is at its bottom back edge: up = towards a, back = away from b
				local y, z = toA.Unit, -toB.Unit
				s = Instance.new("WedgePart")
				local h, l = toA.Magnitude + 3 * LAP, toB.Magnitude + 3 * LAP
				s.Size = Vector3.new(T, h, l)
				s.CFrame = data.cf * CFrame.fromMatrix(o + y * (h / 2 - LAP) - z * (l / 2 - LAP) + tMid, y:Cross(z), y, z)
			end
		end
		if s then
			s.Name = "Wallskin"; s.Anchored = true
			s.Color = L.color; s.Material = L.mat
			s.TopSurface = Enum.SurfaceType.Smooth; s.BottomSurface = Enum.SurfaceType.Smooth
			s:SetAttribute("Plank", true)
			s.Parent = data.folder
			plankOf[s] = {data = data, layer = L}
			table.insert(piece.parts, s)
		end
	end
	return piece
end

-- Register a soft panel: it keeps its own part (and reinforce prompt) and looks like plaster until hit.
function D.Prepare(part)
	if panels[part] then return panels[part] end
	local floor = part:GetAttribute("SoftFloor") and not part:GetAttribute("SoftPanel")
	if part:GetAttribute("SoftPanel") then
		part.Material = D.WALL.SkinMat
		part.Color = part:GetAttribute("PlasterColor") or D.WALL.Plaster
	elseif floor then
		part.Material = Enum.Material.Wood; part.Color = part:GetAttribute("BoardColor") or WOOD -- (a map can bring its own colours)
	end
	local s = part.Size
	local dims = {X = s.X, Y = s.Y, Z = s.Z}
	local thin = "X"
	for _, k in ipairs({"Y","Z"}) do if dims[k] < dims[thin] then thin = k end end
	local others = {}
	for _, k in ipairs({"X","Y","Z"}) do if k ~= thin then table.insert(others, k) end end
	-- v = the most vertical axis (walls), or the longer one (floors)
	local cf = part.CFrame
	local function up(k) return math.abs(cf:VectorToWorldSpace(AX[k]).Y) end
	local vk, uk = others[1], others[2]
	if up(others[2]) > up(others[1]) + 0.1 or (math.abs(up(others[1]) - up(others[2])) <= 0.1 and dims[others[2]] > dims[others[1]]) then
		vk, uk = others[2], others[1]
	end
	if part:GetAttribute("Boards") == uk then vk, uk = uk, vk end -- a floor in several pieces says which way its boards run ("X", "Y" or "Z")
	local data = {panel = part, cf = cf, uA = AX[uk], vA = AX[vk], tA = AX[thin], floor = floor,
		SU = dims[uk], SV = dims[vk], thick = dims[thin], mat = part.Material, baseColor = part.Color,
		removed = 0, marks = {}, holes = {}, soot = {}, built = false}
	data.total = data.SU * data.SV * 2
	if floor then
		data.up = cf:VectorToWorldSpace(data.tA).Y >= 0 and 1 or -1
		data.ceilingColor = part:GetAttribute("CeilingColor") or D.WALL.Plaster
		data.beams = {}
		local n = math.max(1, math.round(data.SV / D.BEAM.Pitch))
		for i = 1, n do table.insert(data.beams, data.SV * ((i - 0.5) / n - 0.5)) end
		-- the ceiling, while it's whole
		local c = Instance.new("Part")
		c.Name = "Ceiling"; c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
		c.Color = data.ceilingColor; c.Material = D.WALL.SkinMat
		c.TopSurface = Enum.SurfaceType.Smooth; c.BottomSurface = Enum.SurfaceType.Smooth
		c.Size = data.uA * data.SU + data.vA * data.SV + data.tA * 0.02
		c.CFrame = cf * CFrame.new(data.tA * (-data.up * (data.thick / 2 + 0.008)))
		c.Parent = part.Parent
		data.ceiling = c
	end
	part:SetAttribute("Integrity", 1)
	panels[part] = data
	CS:AddTag(part, "SoftWall") -- the clients put the paint or boards on it (WallClient)
	part.AncestryChanged:Connect(function()
		if not part.Parent then
			if data.folder then data.folder:Destroy() end
			if data.decor then data.decor:Destroy() end
			if data.ceiling then data.ceiling:Destroy() end
			panels[part] = nil
		end
	end)
	return data
end
D.fracture = D.Prepare -- old name

-- where a panel's marks live. Bullet holes go here before the wall has been cut open, too
local function decorOf(data)
	if not data.decor then
		data.decor = Instance.new("Folder"); data.decor.Name = "Marks"; data.decor.Parent = data.panel.Parent
	end
	return data.decor
end

-- Swap the panel for its layers (first time it's cut).
local function build(data)
	if data.built then return data end
	local part = data.panel
	data.built = true
	data.folder = Instance.new("Folder"); data.folder.Name = part.Name .. "_Planks"
	decorOf(data).Parent = data.folder -- keeps the bullet holes it already had
	data.layers = layerSpecs(data)
	local h, sat, v = data.baseColor:ToHSV()
	local rng = Random.new(math.floor(data.cf.Position.X * 7 + data.cf.Position.Z * 13))
	for _, L in ipairs(data.layers) do
		local _, _, runLen, crossLen = axes(data, L)
		L.cols = {}
		if L.kind == "skin" then
			local U, V = data.SU / 2, data.SV / 2
			L.pieces = {makePiece(data, L, {pt(-U, -V), pt(U, -V), pt(U, V), pt(-U, V)})}
			continue
		end
		local function addCol(c, w, color)
			local col = {c = c, w = w, color = color}
			col.segs = {makeSeg(data, L, col, -runLen/2, runLen/2)}
			table.insert(L.cols, col)
		end
		local function tint(base)
			if not L.vary then return base end
			local bh, bs, bv = base:ToHSV()
			return Color3.fromHSV(bh, math.clamp(bs * rng:NextNumber(0.92, 1.08), 0, 1), math.clamp(bv * rng:NextNumber(0.9, 1.05), 0, 1))
		end
		if L.pitch then -- studs: one every pitch, plus one at each end
			local n = math.max(1, math.floor(crossLen / L.pitch))
			for i = 0, n do
				local c = math.clamp(-crossLen/2 + i * crossLen / n, -crossLen/2 + L.w/2, crossLen/2 - L.w/2)
				addCol(c, L.w, tint(L.color))
			end
		elseif L.gap then -- lath: strips with gaps between them
			local pitch = L.w + L.gap
			local n = math.max(1, math.floor((crossLen + L.gap) / pitch))
			local start = -(n * pitch - L.gap) / 2
			for i = 1, n do addCol(start + (i - 1) * pitch + L.w / 2, L.w, tint(L.color)) end
		else -- solid: floor planks fill the panel
			local n = math.max(1, math.round(crossLen / L.w))
			local w = crossLen / n
			for i = 1, n do
				local color = L.kind == "plank"
					and Color3.fromHSV(h, math.clamp(sat * rng:NextNumber(0.95, 1.05), 0, 1), math.clamp(v * rng:NextNumber(0.95, 1.03), 0, 1))
					or L.color
				addCol(-crossLen/2 + w * (i - 0.5), w, color)
			end
		end
	end
	data.folder:SetAttribute("At", data.cf); data.folder:SetAttribute("Out", data.cf:VectorToWorldSpace(data.tA))
	if data.floor then makeBeams(data); if data.ceiling then data.ceiling:Destroy(); data.ceiling = nil end end
	if data.floor then data.folder:SetAttribute("Run", data.cf:VectorToWorldSpace(data.vA)) end
	CS:AddTag(data.folder, "SoftLayers")
	data.folder.Parent = part.Parent
	builtFolders[data.folder] = true
	local list = {}
	for f in pairs(builtFolders) do if f.Parent then table.insert(list, f) else builtFolders[f] = nil end end
	floorParams.FilterDescendantsInstances = list
	part:SetAttribute("OrigTransparency", part.Transparency)
	-- a floor stays there for feet and nothing else: you walk across the beams, everything thrown drops between them
	if data.floor then part.CollisionGroup = D.WALK_GROUP end
	part.Transparency = 1; part.CanCollide = data.floor == true; part.CanQuery = false; part.CanTouch = false
	part:SetAttribute("Fractured", true)
	return data
end
function D.Build(part) local d = D.Prepare(part); return build(d) end

local function setIntegrity(data)
	data.panel:SetAttribute("Integrity", math.clamp(1 - data.removed / data.total, 0, 1))
end

local function debrisFor(data, L, cf, color, n, push)
	if L.kind == "skin" then chunks(cf, color, n, push) else splinters(cf, color, n, push) end
end

-- cut [r0, r1] (along the strip) out of one strip
local function cut(data, L, col, r0, r1, push, nDebris)
	local keep = {}
	local runA, crossA = axes(data, L)
	for _, seg in ipairs(col.segs) do
		if seg.b <= r0 or seg.a >= r1 or not seg.part.Parent then
			if seg.part.Parent then table.insert(keep, seg) end
		else
			local lo, hi = math.max(seg.a, r0), math.min(seg.b, r1)
			if L.kind == "plank" then data.removed += (hi - lo) * col.w end
			local n = nDebris or math.clamp(math.ceil((hi - lo) * 3), 1, 4)
			if n > 0 then
				debrisFor(data, L, data.cf * CFrame.fromMatrix(crossA * col.c + runA * (lo + hi) / 2 + data.tA * ((L.t0 + L.t1) / 2), runA, crossA), col.color, n, push)
			end
			seg.part:Destroy()
			if r0 - seg.a > 0.03 then table.insert(keep, makeSeg(data, L, col, seg.a, r0)) end
			if seg.b - r1 > 0.03 then table.insert(keep, makeSeg(data, L, col, r1, seg.b)) end
		end
	end
	col.segs = keep
end

local function segAt(col, x)
	for _, seg in ipairs(col.segs) do if x >= seg.a and x <= seg.b and seg.part.Parent then return seg end end
end

-- torn end of a wooden strip left on the hole's edge, bent away from the shot
local function flap(data, L, col, x, side, push, maxLen)
	local seg = segAt(col, x); if not seg then return end
	local runA, crossA = axes(data, L)
	local dirT = ((push or Vector3.zero):Dot(data.cf:VectorToWorldSpace(data.tA)) >= 0) and 1 or -1
	local len = maxLen and (maxLen * (0.4 + math.random() * 0.6)) or (0.15 + math.random() * 0.35)
	local f = Instance.new("Part")
	f.Name = "Flap"; f.Anchored = true; f.CanCollide = false; f.CanQuery = false; f.CanTouch = false; f.CastShadow = false
	f.Size = Vector3.new(len, col.w * (0.5 + math.random() * 0.5), math.max(0.03, (L.t1 - L.t0) * 0.6))
	local bend = math.rad(25 + math.random() * 45) * (crossA:Cross(runA * side):Dot(data.tA) * dirT > 0 and -1 or 1) -- the way the shot went
	local tMid = (L.t0 + L.t1) / 2
	f.CFrame = data.cf * CFrame.new(crossA * col.c + runA * x + data.tA * tMid)
		* CFrame.fromAxisAngle(crossA, -bend) * CFrame.fromMatrix(runA * (side * len / 2), runA, crossA)
	f.Color = col.color:Lerp(Color3.fromRGB(235,215,180), 0.35); f.Material = Enum.Material.Wood
	f.Parent = seg.part
end

-- marks (torn edges, chips) whose spot is inside a new hole go with it. side: only that face's marks
local function dropMarks(data, pts, side)
	local x0, y0, x1, y1 = GEOM.bounds(pts)
	for i = #data.marks, 1, -1 do
		local m = data.marks[i]
		local k = m.r or 0 -- bullet holes: gone as soon as the cut reaches well into them
		if m.u >= x0 - k and m.u <= x1 + k and m.v >= y0 - k and m.v <= y1 + k and (not side or not m.side or m.side == side)
			and (GEOM.inside(pts, m.u, m.v) or k > 0 and (GEOM.inside(pts, m.u + k, m.v) or GEOM.inside(pts, m.u - k, m.v)
				or GEOM.inside(pts, m.u, m.v + k) or GEOM.inside(pts, m.u, m.v - k))) then
			m.part:Destroy(); table.remove(data.marks, i)
		end
	end
end

-- cut an outline out of one plaster skin
local function cutSkin(data, L, pts, c, convex)
	local keep = {}
	for _, piece in ipairs(L.pieces) do
		local left = GEOM.subtract(piece.poly, pts, c, convex)
		if left then
			data.removed += GEOM.area(piece.poly)
			for _, p in ipairs(piece.parts) do p:Destroy() end
			for _, poly in ipairs(left) do
				data.removed -= GEOM.area(poly)
				table.insert(keep, makePiece(data, L, poly))
			end
		else
			table.insert(keep, piece)
		end
	end
	L.pieces = keep
end

-- is there still plaster on that face at (u, v)?
local function onSkin(data, side, u, v)
	for _, L in ipairs(data.layers) do
		if L.kind == "skin" and L.side == side then
			for _, p in ipairs(L.pieces) do
				if u >= p.x0 and u <= p.x1 and v >= p.y0 and v <= p.y1 and GEOM.inside(p.poly, u, v) then return true end
			end
		end
	end
	return false
end

-- raw plaster along a hole's torn edge. The clients add the crumbling lip and the torn paper (WallClient)
local function tornEdge(data, L, pts)
	local W = D.WALL
	for i, a in ipairs(pts) do
		local b = pts[i % #pts + 1]
		local dx, dy = b.X - a.X, b.Y - a.Y
		local len = math.sqrt(dx * dx + dy * dy)
		if len > 0.03 then
			local nx, ny = dy / len, -dx / len -- away from the hole
			local mu, mv = (a.X + b.X) / 2, (a.Y + b.Y) / 2
			local hu, hv = mu + nx * 0.05, mv + ny * 0.05
			if onSkin(data, L.side, hu, hv) then
				local w = 0.024 + math.random() * 0.03
				local p = Instance.new("Part")
				p.Name = "TornEdge"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
				p.Size = Vector3.new(len + 0.01, w, L.t1 - L.t0 + 0.004)
				p.Color = W.TornEdge:Lerp(L.color, math.random() * 0.4); p.Material = W.SkinMat
				p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
				p.CFrame = data.cf * CFrame.fromMatrix(data.uA * (mu + nx * (w / 2 - 0.008)) + data.vA * (mv + ny * (w / 2 - 0.008)) + data.tA * ((L.t0 + L.t1) / 2),
					(data.uA * dx + data.vA * dy) / len, data.uA * nx + data.vA * ny)
				p.Parent = data.decor
				table.insert(data.marks, {part = p, u = hu, v = hv, side = L.side})
			end
		end
	end
	while #data.marks > W.MaxMarks do
		local i = 1
		while data.marks[i] and data.marks[i].bullet do i += 1 end -- bullet holes have a limit of their own
		table.remove(data.marks, i).part:Destroy()
	end
end

-- snapped wood: the strip's end splits along the grain to a point, a thick one in two layers of different lengths.
-- The clients add the loose fibres (WallClient). x = where the strip ends, dir = which way it points
local function snapTip(data, L, col, x, dir, len)
	local seg = segAt(col, x - dir * 0.01); if not seg then return end
	local runA, crossA = axes(data, L)
	local up = math.random() < 0.5 and 1 or -1
	local n = L.kind == "stud" and 2 or 1
	local t = (L.t1 - L.t0) / n
	for i = 1, n do
		local l = i == 1 and len or len * (0.35 + math.random() * 0.5)
		local y, z = crossA * (i == 1 and up or -up), -runA * dir
		local w = Instance.new("WedgePart")
		w.Name = "Flap"; w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.CastShadow = false
		w.Size = Vector3.new(t, col.w, l)
		w.CFrame = data.cf * CFrame.fromMatrix(crossA * col.c + runA * (x + dir * l / 2) + data.tA * (L.t0 + t * (i - 0.5)), y:Cross(z), y, z)
		w.Color = col.color:Lerp(Color3.fromRGB(226,200,158), 0.35); w.Material = L.mat
		w.Parent = seg.part
	end
end

-- cut a wall's lath or studs along the hole's outline; ends stick out past the plaster by up to `poke`
-- tip (optional): the longest the splinters on the ends may be
local function cutStrips(data, L, pts, push, poke, nDebris, tip)
	local limit = select(3, axes(data, L)) / 2
	for _, col in ipairs(L.cols) do
		local lo, hi = GEOM.span(pts, L.run == "v" and "x" or "y", col.c)
		if lo then
			local r0, r1 = lo + (math.random() ^ 2 * 1.3 - 0.2) * poke, hi - (math.random() ^ 2 * 1.3 - 0.2) * poke
			if r1 - r0 > 0.02 then
				cut(data, L, col, r0, r1, push, nDebris)
				if tip ~= 0 and r0 > -limit then snapTip(data, L, col, r0, 1, math.min((r1 - r0) * 0.45, tip or math.huge, col.w * (0.4 + math.random() ^ 2 * 2))) end
				if tip ~= 0 and r1 < limit then snapTip(data, L, col, r1, -1, math.min((r1 - r0) * 0.45, tip or math.huge, col.w * (0.4 + math.random() ^ 2 * 2))) end
			end
		end
	end
end

-- Nothing hangs in the air: wood that has lost its support and plaster cut off from the wall's edges falls down.
local function dropLoose(data, push)
	local studs
	for _, L in ipairs(data.layers) do if L.kind == "stud" then studs = L end end
	if not studs and not data.floor then return end
	local U, V = data.SU / 2 - 0.02, data.SV / 2 - 0.02
	for _, L in ipairs(data.layers) do
		if L.kind == "plank" then -- a floorboard needs a beam under it
			for _, col in ipairs(L.cols) do
				for i = #col.segs, 1, -1 do
					local seg, held = col.segs[i], false
					for _, c in ipairs(data.beams) do held = held or c >= seg.a - 0.1 and c <= seg.b + 0.1 end
					if not held then
						data.removed += (seg.b - seg.a) * col.w
						splinters(seg.part.CFrame, col.color, 2, push)
						seg.part:Destroy(); table.remove(col.segs, i)
					end
				end
			end
		elseif L.kind == "stud" or L.kind == "lath" then
			for _, col in ipairs(L.cols) do
				for i = #col.segs, 1, -1 do
					local seg = col.segs[i]
					local held
					if L.kind == "stud" then
						held = seg.a <= -V or seg.b >= V
					else
						held = seg.a <= -U or seg.b >= U
						for _, st in ipairs(studs.cols) do
							if held then break end
							held = st.c >= seg.a and st.c <= seg.b and segAt(st, col.c) ~= nil
						end
					end
					if not held then
						splinters(seg.part.CFrame, col.color, 2, push)
						seg.part:Destroy(); table.remove(col.segs, i)
					end
				end
			end
		elseif L.kind == "skin" and #L.pieces > 1 then
			-- flood fill from the pieces on the panel's border; a 1-stud grid finds neighbours quickly
			local queue, seen, grid = {}, {}, {}
			local function cells(p, f)
				for i = math.floor(p.x0 - 0.01), math.floor(p.x1 + 0.01) do
					for j = math.floor(p.y0 - 0.01), math.floor(p.y1 + 0.01) do f(i * 4096 + j) end
				end
			end
			for _, p in ipairs(L.pieces) do
				local held = p.x0 <= -U or p.x1 >= U or p.y0 <= -V or p.y1 >= V
				for _, c in ipairs(data.beams or {}) do held = held or p.y0 < c and p.y1 > c end -- a ceiling is fixed to the beams too
				if held then seen[p] = true; table.insert(queue, p)
				else cells(p, function(k) grid[k] = grid[k] or {}; table.insert(grid[k], p) end) end
			end
			while #queue > 0 do
				local p = table.remove(queue)
				cells(p, function(k)
					local list = grid[k]
					if not list then return end
					for i = #list, 1, -1 do
						local q = list[i]
						if seen[q] then
							list[i] = list[#list]; list[#list] = nil
						elseif q.x0 <= p.x1 + 0.01 and q.x1 >= p.x0 - 0.01 and q.y0 <= p.y1 + 0.01 and q.y1 >= p.y0 - 0.01
							and GEOM.touch(p.poly, q.poly) then
							seen[q] = true; table.insert(queue, q)
							list[i] = list[#list]; list[#list] = nil
						end
					end
				end)
			end
			local rest = {}
			for _, p in ipairs(L.pieces) do if not seen[p] then table.insert(rest, p) end end
			if #rest > 0 then
				local keep = {}
				for _, p in ipairs(L.pieces) do if seen[p] then table.insert(keep, p) end end
				L.pieces = keep
				table.sort(rest, function(p, q) return (p.x1 - p.x0) * (p.y1 - p.y0) > (q.x1 - q.x0) * (q.y1 - q.y0) end)
				local slabs = {}
				for i, p in ipairs(rest) do
					data.removed += GEOM.area(p.poly)
					for _, b in ipairs(p.parts) do plankOf[b] = nil; b:Destroy() end
					if i <= 14 then -- enough to see it come down
						table.insert(slabs, {data.cf * CFrame.fromMatrix(data.uA * (p.x0 + p.x1) / 2 + data.vA * (p.y0 + p.y1) / 2 + data.tA * ((L.t0 + L.t1) / 2), data.uA, data.vA),
							p.x1 - p.x0, p.y1 - p.y0})
					end
				end
				show("slabs", slabs, L.color, push or Vector3.zero)
				-- edges / chips that sat on it
				for i = #data.marks, 1, -1 do
					local m = data.marks[i]
					if m.side == L.side then
						for _, p in ipairs(rest) do
							if GEOM.inside(p.poly, m.u, m.v) then m.part:Destroy(); table.remove(data.marks, i); break end
						end
					end
				end
			end
		end
	end
end

-- ===== soot =====
-- Drawn as streaks running outward from the blast on a see-through sheet just off the surface, each fading
-- to nothing. Streaks know which stretches lie over plaster, so none is left hanging over a later hole.
local function drawStreak(sheet, st)
	for _, f in ipairs(st.frames) do f:Destroy() end
	st.frames = {}
	local PPS = D.SOOT.PPS
	local dx, dy = math.cos(st.ang), math.sin(st.ang)
	for _, s in ipairs(st.spans) do
		local a, b = s[1], s[2]
		if b - a > 0.05 then
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0; f.BackgroundColor3 = D.SOOT.Color
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			local m = (a + b) / 2
			f.Position = UDim2.fromOffset(sheet.toX(st.x + dx * m), sheet.toY(st.y + dy * m))
			f.Size = UDim2.fromOffset((b - a) * PPS, math.max(1, st.w * PPS))
			f.Rotation = math.deg(math.atan2(-dy, dx * sheet.flip))
			local keys = {}
			for k = 0, 4 do
				local t = math.clamp((a + (b - a) * k / 4 - st.r0) / (st.r1 - st.r0), 0, 1)
				keys[k + 1] = NumberSequenceKeypoint.new(k / 4, 1 - st.alpha * (1 - t) ^ 1.5)
			end
			local g = Instance.new("UIGradient"); g.Transparency = NumberSequence.new(keys); g.Parent = f
			f.Parent = sheet.gui
			table.insert(st.frames, f)
		end
	end
end

-- cf: middle of the surface, facing out of it (-Z), Y up. flip: +1 if x runs to the viewer's right.
-- W, H: size of the surface. (x, y): blast centre on it. edge(angle): how far out the soot starts.
local function sootSheet(cf, flip, W, H, x, y, reach, strength, edge, holes, parent)
	local PPS = D.SOOT.PPS
	-- the sheet only covers what the soot can reach
	local x0, x1 = math.max(-W/2, x - reach), math.min(W/2, x + reach)
	local y0, y1 = math.max(-H/2, y - reach), math.min(H/2, y + reach)
	if x1 - x0 < 0.1 or y1 - y0 < 0.1 then return end
	local p = Instance.new("Part")
	p.Name = "Soot"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(x1 - x0, y1 - y0, 0.01)
	-- seen from the front, the viewer's right is the part's -X
	p.CFrame = cf * CFrame.new(-flip * (x0 + x1) / 2, (y0 + y1) / 2, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front; gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; gui.PixelsPerStud = PPS
	gui.LightInfluence = 1; gui.ClipsDescendants = true; gui.Parent = p
	local sheet = {part = p, gui = gui, flip = flip, streaks = {},
		toX = function(sx) return (flip > 0 and sx - x0 or x1 - sx) * PPS end,
		toY = function(sy) return (y1 - sy) * PPS end}
	local function streak(ang, r1, w, alpha)
		local dx, dy = math.cos(ang), math.sin(ang)
		local r0 = edge(ang) - w * 0.1
		r1 = math.max(r1, r0 + 0.4)
		-- stay on the surface, corners of the streak included
		local a, b = r0, math.min(r1, reach)
		local bx, by = w / 2 * math.abs(dy), w / 2 * math.abs(dx)
		for _, ax in ipairs({{x, dx, x0 + bx, x1 - bx}, {y, dy, y0 + by, y1 - by}}) do
			if math.abs(ax[2]) > 1e-6 then
				local t0, t1 = (ax[3] - ax[1]) / ax[2], (ax[4] - ax[1]) / ax[2]
				a = math.max(a, math.min(t0, t1)); b = math.min(b, math.max(t0, t1))
			elseif ax[1] < ax[3] or ax[1] > ax[4] then b = a end
		end
		if b - a < 0.05 then return end
		if w > 0.2 then r1 = math.min(r1, b) end -- broad smudges fade out before the wall's edge, no square ends
		local st = {x = x, y = y, ang = ang, r0 = r0, r1 = r1, w = w, alpha = alpha, spans = {{a, b}}, frames = {}}
		for _, h in ipairs(holes) do st.spans = GEOM.outside(h, x, y, ang, st.spans) end
		drawStreak(sheet, st)
		table.insert(sheet.streaks, st)
	end
	local r = math.max(edge(0), 0.8)
	-- how far it reaches and how black it is change slowly round the hole, so it reads as a burn, not as rays
	local lobes = {}
	for i = 1, 11 do lobes[i] = math.random() end
	local function lobe(ang, turn)
		local x = (ang / (2 * math.pi) + turn) % 1 * 11
		local i, f = math.floor(x), x % 1
		f = f * f * (3 - 2 * f)
		return lobes[i % 11 + 1] * (1 - f) + lobes[(i + 1) % 11 + 1] * f
	end
	-- three passes: a solid black collar, softer smudges further out, then short, thin streaks for the burnt edge
	local n = math.clamp(math.floor(2 * math.pi * r / 0.2), 40, 100)
	local step = 2 * math.pi / n
	for i = 1, n do
		local ang = (i + math.random() * 0.5) * step
		local up = 1 + 0.2 * math.sin(ang) -- heat rises
		local w = step * r
		local L = lobe(ang, 0)
		streak(ang, r + (reach - r) * (0.24 + L * 0.2) * up, w * 3 + 0.05, strength * (0.4 + L * 0.2))
		if i % 2 == 0 then streak(ang, r + (reach - r) * (0.4 + lobe(ang, 0.37) * 0.45) * up, w * 4.5 + 0.1, strength * (0.15 + L * 0.13)) end
		if math.random() < 0.6 then
			streak(ang, r + (reach - r) * (0.2 + L * 0.25 + math.random() ^ 2 * 0.2) * up, 0.03 + math.random() * 0.06, strength * (0.15 + math.random() * 0.3))
		end
	end
	p.Parent = parent
	return sheet
end

-- a new hole takes the soot over it away
local function clearSoot(data, pts)
	for _, sheet in ipairs(data.soot) do
		for _, st in ipairs(sheet.streaks) do
			local spans = GEOM.outside(pts, st.x, st.y, st.ang, st.spans)
			if spans ~= st.spans then
				local same = #spans == #st.spans
				for i, s in ipairs(spans) do same = same and s[1] == st.spans[i][1] and s[2] == st.spans[i][2] end
				st.spans = spans
				if not same then drawStreak(sheet, st) end
			end
		end
	end
end

-- soot on one face of a wall, burnt outward from the hole
local function sootWall(data, side, pts, c, r, strength)
	local n = data.tA * side
	local flip = (data.vA:Cross(n)):Dot(data.uA) > 0 and 1 or -1
	local cf = data.cf * CFrame.fromMatrix(n * (data.thick / 2 + 0.002), data.vA:Cross(-n), data.vA, -n)
	local function at(a)
		local far = 0
		local spans = GEOM.outside(pts, c.X, c.Y, a, {{0, 1000}})
		if spans[1] then far = spans[1][1] end
		return far
	end
	local sheet = sootSheet(cf, flip, data.SU, data.SV, c.X, c.Y, r * (1 + D.SOOT.Reach), strength,
		function(a) return math.max(at(a - 0.05), at(a), at(a + 0.05)) + 0.03 end, data.holes, data.decor)
	if not sheet then return end
	table.insert(data.soot, sheet)
	if #data.soot > D.SOOT.MaxWall then table.remove(data.soot, 1).part:Destroy() end
end

-- kinds: set of layer kinds to cut (default skins + lath + planks). sphere: hole radius shrinks away from pos
-- in the thickness direction (blasts); otherwise the hole goes straight through (melee / bullets).
local CUT_SOFT = {skin = true, lath = true, plank = true}

-- One slightly uneven silhouette for both faces and the lath behind them.
local function fist(x,y,r)
	local pts={}
	for i,k in ipairs({1,.94,1.08,.99,1.04,.91,1.02,1.07,.94,1,.93,1.06}) do
		local a=i*math.pi/6
		pts[i]=pt(x+r*k*math.cos(a),y+r*k*math.sin(a))
	end
	return pts
end

-- floors: every board is cut on its own, with ragged ends; the ceiling is one torn outline; the beams stay
local function hole(data, pos, r, push, kinds, sphere, melee)
	build(data)
	kinds = kinds or CUT_SOFT
	local lp = data.cf:PointToObjectSpace(pos)
	local cu, cv, ct = lp:Dot(data.uA), lp:Dot(data.vA), lp:Dot(data.tA)
	for _, L in ipairs(data.layers) do
		if kinds[L.kind] and L.kind ~= "skin" then
			local rr = r
			if sphere then
				local dt = math.abs(ct - (L.t0 + L.t1) / 2)
				rr = dt < r and math.sqrt(r * r - dt * dt) or 0
			end
			if rr > 0 then
				local x0, c0 = cv, cu
				if L.run == "u" then x0, c0 = cu, cv end
				for _, col in ipairs(L.cols) do
					local dc = math.max(0, math.abs(col.c - c0) - col.w / 2)
					if dc < rr then
						if melee then
							local at=math.clamp(c0,col.c-col.w/2,col.c+col.w/2)
							local lo,hi=GEOM.span(fist(cu,cv,rr),L.run=="v" and "x" or "y",at)
							if lo then cut(data,L,col,lo,hi,push) end
							continue
						end
						local half = math.sqrt(rr * rr - dc * dc) * (0.7 + math.random() * 0.6)
						local r0, r1 = x0 - half, x0 + half
						cut(data, L, col, r0, r1, push, sphere and 1 or nil)
						snapTip(data, L, col, r0, 1, math.min(half * 0.7, col.w * (0.4 + math.random() ^ 2 * 2)))
						snapTip(data, L, col, r1, -1, math.min(half * 0.7, col.w * (0.4 + math.random() ^ 2 * 2)))
						if math.random() < 0.3 then flap(data, L, col, r1 + 0.02, 1, push) end
						if math.random() < 0.3 then flap(data, L, col, r0 - 0.02, -1, push) end
					end
				end
			end
		end
	end
	dropMarks(data, GEOM.star(cu, cv, r + 0.08, 12, 0, 0), data.up)
	for _, L in ipairs(data.layers) do
		if kinds.skin and L.kind == "skin" then
			local rr = r
			if sphere then
				local dt = math.abs(ct - (L.t0 + L.t1) / 2)
				rr = dt < r and math.sqrt(r * r - dt * dt) or 0
			end
			if rr > 0.1 then
				local c = pt(cu, cv)
				local pts = melee and fist(cu,cv,rr) or GEOM.torn(cu, cv, rr, math.clamp(math.floor(2 * math.pi * rr / 0.26), 11, 60), rr > 1 and 0.4 or 0.9)
				cutSkin(data, L, pts, c)
				dropMarks(data, pts, L.side)
				tornEdge(data, L, pts)
				table.insert(data.holes, pts)
				if sphere then clearSoot(data, pts) end
			end
		end
	end
	dropLoose(data, push)
	setIntegrity(data)
end

-- small through-hole in a plaster wall (melee, worn-out bullet spots), fixed outline for melee only
-- clean: from a fist or a gun butt: so small that wood standing into it would block it
local dropWeak
local function punch(data, pos, r, push, clean)
	build(data)
	local lp = data.cf:PointToObjectSpace(pos)
	local c = pt(lp:Dot(data.uA), lp:Dot(data.vA))
	local dirT = ((push or Vector3.zero):Dot(data.cf:VectorToWorldSpace(data.tA)) >= 0) and 1 or -1
	local n = math.clamp(math.floor(2 * math.pi * r / 0.17), 11, 18)
	for _, L in ipairs(data.layers) do
		if L.kind == "skin" then
			local pts = clean and fist(c.X,c.Y,L.side == dirT and r*1.12 or r) or GEOM.torn(c.X, c.Y, L.side == dirT and r * 1.12 or r, n, 1) -- exit side a bit wider
			cutSkin(data, L, pts, c)
			dropMarks(data, pts, L.side)
			tornEdge(data, L, pts)
			if L.side == dirT then table.insert(data.holes, pts); clearSoot(data, pts) end
		elseif L.kind == "lath" then
			if clean then cutStrips(data, L, fist(c.X, c.Y, r * 1.2), push, 0, nil, 0)
			else cutStrips(data, L, GEOM.torn(c.X, c.Y, r, 11, 0.7), push, r * 0.45) end
		end
	end
	dropLoose(data, push)
	setIntegrity(data)
	dropWeak(data, c.X, c.Y, math.max(r * 1.6, 0.5), push) -- slivers and bits of lath left between this hole and the ones next to it
end

-- a few slivers of lath standing into a small hole from its left and right edges (the grain runs that way), all
-- different, so it reads as broken wood without anything spreading out over the plaster around it
local function punchRim(data, u, v, r, side)
	local W = D.WALL
	local rng = Random.new(195)
	for i = 1, 3 do
		local dv = (rng:NextNumber() * 1.5 - 0.75) * r
		local dir = i % 2 == 0 and 1 or -1 -- which way it points
		local x = u - dir * math.sqrt(r * r - dv * dv)
		local len = r * (0.12 + rng:NextNumber() * 0.2)
		local hu, hv = x - dir * 0.05, v + dv
		-- its root is in the plaster just outside the hole, so it goes when that goes (no floating chips, Mark)
		if onSkin(data, side, hu, hv) then
			local p = Instance.new("WedgePart")
			p.Name = "Chip"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
			p.Size = Vector3.new(0.012 + rng:NextNumber() * 0.02, r * (0.1 + rng:NextNumber() * 0.16), len + 0.05); p.Material = Enum.Material.Wood
			p.Color = W.Lath:Lerp(Color3.fromRGB(214,178,130), rng:NextNumber() * 0.8)
			local y, z = data.vA * (rng:NextNumber() < 0.5 and 1 or -1), -data.uA * dir
			p.CFrame = data.cf * CFrame.fromMatrix(data.uA * (x + dir * (len - 0.05) / 2) + data.vA * hv + data.tA * (side * (data.thick / 2 - 0.03 - rng:NextNumber() * 0.06)), y:Cross(z), y, z)
				* CFrame.Angles((rng:NextNumber() - 0.5) * 0.4, (rng:NextNumber() - 0.5) * 0.3, 0)
			p.Parent = data.decor
			table.insert(data.marks, {part = p, u = hu, v = hv, side = side})
		end
	end
end

local function holePart(pos, n, d, seed, hard)
	seed = seed or math.random(1, 2 ^ 30)
	local p = Instance.new("Part")
	p.Locked = true; p.Name = "BulletHole"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Transparency = 1
	local cf, size, look = Art.place(pos, n, d, seed, hard)
	p.Size = size; p.CFrame = cf
	p:SetAttribute("Look", look); p:SetAttribute("Shot", seed)
	return p
end

-- One bullet hole: a see-through square just off the plaster. The picture (torn paper, raw plaster, black core)
-- is drawn on it by each player's own client (HoleClient, HoleArt). d = the way the bullet travels, wall-local.
local function bulletMark(data, u, v, side, d, seed)
	if data.built and not onSkin(data, side, u, v) then return end
	local n = data.tA * side
	local p = holePart(data.cf * (data.uA * u + data.vA * v + n * (data.thick / 2)), data.cf:VectorToWorldSpace(n), data.cf:VectorToWorldSpace(d), seed, false)
	p.Parent = decorOf(data)
	CS:AddTag(p, "BulletHole")
	table.insert(data.marks, {part = p, u = u, v = v, side = side, r = Art.WIDTH * 0.3, bullet = true})
	local count, oldest = 0, nil
	for i, m in ipairs(data.marks) do
		if m.bullet then count += 1; oldest = oldest or i end
	end
	if count > D.WALL.MaxBulletMarks then table.remove(data.marks, oldest).part:Destroy() end
end

-- Bullets on anything solid (brick, beams, floors, steel plates): a small chip that goes when the part goes.
local hardHoles = {}
function D.HardMark(part, pos, normal, dir, seed)
	if not part.Anchored or part.Transparency > 0.9 or part:GetAttribute("Glass") or part:GetAttribute("GadgetPart") then return end
	for i = #hardHoles, 1, -1 do if not hardHoles[i].Parent then table.remove(hardHoles, i) end end
	local folder = workspace:FindFirstChild("BulletHoles")
	if not folder then folder = Instance.new("Folder"); folder.Name = "BulletHoles"; folder.Parent = workspace end
	local p = holePart(pos, normal, dir, seed, part)
	p.Parent = folder
	CS:AddTag(p, "BulletHole")
	table.insert(hardHoles, p)
	if #hardHoles > 200 then table.remove(hardHoles, 1):Destroy() end
	part.Destroying:Once(function() p:Destroy() end)
end

-- ===== shotguns =====
-- GunServer puts D.BeginShot(gun) and D.EndShot() round a shot. In between, what hits a soft wall or floor is only
-- noted down (D.Shot.k = how hard it still hits, 1 = all of it). EndShot then cuts ONE hole in each wall, where the most pellets
-- landed together: gun.Blast.Hole wide for the whole pattern, less for a part of it. Too little, and it's pellet marks.
local MIN_HOLE = 0.3   -- radius: a smaller hole than this isn't cut
local STUD_HOLE = 0.35 -- holes this big break the wooden studs in the wall too (so a rotate can be climbed through)
function D.BeginShot(g) D.Shot = {gun = g, k = 1, walls = {}} end

-- Bullets on soft walls: a bullet hole on both faces, dust, and wear. Only enough hits on one spot open the wall.
-- stopped: a floor beam is in the way, so it doesn't come out the other side
-- cue: what it sounds like (nothing said = the splinter)
local function softBullet(data, pos, push, seed, stopped, cue)
	if D.Shot then
		local list = D.Shot.walls[data]
		if not list then list = {}; D.Shot.walls[data] = list end
		table.insert(list, {pos = pos, push = push, seed = seed, k = D.Shot.k, cue = cue})
		return
	end
	local S, W = D.SOFT, D.WALL
	if data.floor then build(data) end
	local lp = data.cf:PointToObjectSpace(pos)
	local u, v = lp:Dot(data.uA), lp:Dot(data.vA)
	local tW = data.cf:VectorToWorldSpace(data.tA)
	local dirT = ((push or Vector3.zero):Dot(tW) >= 0) and 1 or -1 -- direction the bullet travels along tA
	local fx = sfx(pos, cue or BULLET_HIT)
	local color = data.floor and cue ~= PLASTER_HIT and data.baseColor or W.Plaster
	dust(fx, color, 5, 0.3, 4)
	local exitPos = data.cf:PointToWorldSpace(data.uA * u + data.vA * v + data.tA * (dirT * data.thick / 2))
	if not stopped then dust(sfx(exitPos), data.floor and dirT ~= data.up and W.Plaster or color, 4, 0.3, 5) end
	if data.floor then
		local d = data.cf:VectorToObjectSpace(push)
		local function mark(side, mu, mv, s) -- a hole in the boards or in the ceiling, if there's any of it left there
			if side ~= data.up then bulletMark(data, mu, mv, side, d, s); return end
			local whole = false
			for _, col in ipairs(data.layers[1].cols) do whole = whole or math.abs(col.c - mu) <= col.w / 2 and segAt(col, mv) ~= nil end
			if not whole then return end
			local n = data.tA * side
			local p = holePart(data.cf * (data.uA * mu + data.vA * mv + n * (data.thick / 2)), data.cf:VectorToWorldSpace(n), push, s, data.panel)
			p.Parent = data.decor
			CS:AddTag(p, "BulletHole")
			table.insert(data.marks, {part = p, u = mu, v = mv, side = side, r = 0.05, bullet = true})
			splinters(CFrame.new(p.Position), color, 2, side == dirT and push or -push)
		end
		if math.abs(lp:Dot(data.tA) + dirT * data.thick / 2) < 0.1 then mark(-dirT, u, v, seed) end
		if not stopped then
			local along = math.abs(d:Dot(data.tA))
			local k = along > 0.2 and math.abs(dirT * data.thick / 2 - lp:Dot(data.tA)) / along or 0
			mark(dirT, u + d:Dot(data.uA) * k, v + d:Dot(data.vA) * k)
		end
	else
		local d = data.cf:VectorToObjectSpace(push)
		bulletMark(data, u, v, -dirT, d, seed)
		-- a slanted shot comes out a little further along
		local k = math.abs(d:Dot(data.tA)) > 0.2 and data.thick / math.abs(d:Dot(data.tA)) or 0
		bulletMark(data, u + d:Dot(data.uA) * k, v + d:Dot(data.vA) * k, dirT, d)
		chunks(data.cf * CFrame.new(data.uA * u + data.vA * v - data.tA * (dirT * data.thick / 2)), data.baseColor, 1, -push)
		-- a couple of lath splinters out of the exit hole
		splinters(CFrame.new(exitPos), W.Lath, 2, push)
	end
	data.wear = data.wear or {}
	local best
	for _, w in ipairs(data.wear) do
		if (Vector2.new(w.u, w.v) - Vector2.new(u, v)).Magnitude <= S.WearRadius then best = w; break end
	end
	if not best then best = {u = u, v = v, n = 0}; table.insert(data.wear, best) end
	best.n += D.Wear or 1
	local k = (D.Wear or 1) / best.n
	best.u += (u - best.u) * k; best.v += (v - best.v) * k
	if best.n >= S.BulletsPerHole then
		table.remove(data.wear, table.find(data.wear, best))
		local at = data.cf:PointToWorldSpace(data.uA * best.u + data.vA * best.v)
		if data.floor then hole(data, at, S.BulletHole, push) else punch(data, at, S.BulletHole, push) end
	end
end

-- Where holes run together, thin bridges and points of plaster are left between them. They break off with the shot,
-- so a rotate ends up as one opening you can climb through instead of a web of slivers.
local NECK = 0.24 -- plaster gone this far off on two opposite sides = too thin to stay
function dropWeak(data, u, v, reach, push)
	local near = 0
	for _, h in ipairs(data.holes) do
		local x0, y0, x1, y1 = GEOM.bounds(h)
		if u + reach > x0 and u - reach < x1 and v + reach > y0 and v - reach < y1 then near += 1 end
	end
	if near < 2 then return end -- a hole on its own keeps its torn edge
	local U, V = data.SU / 2, data.SV / 2
	for _, L in ipairs(data.layers) do
		if L.kind == "skin" then
			local close, weak = {}, {}
			for _, p in ipairs(L.pieces) do
				if p.x0 < u + reach and p.x1 > u - reach and p.y0 < v + reach and p.y1 > v - reach then table.insert(close, p) end
			end
			local function solid(x, y)
				if x < -U or x > U or y < -V or y > V then return true end -- whatever the wall is fixed to
				for _, p in ipairs(close) do
					if x >= p.x0 and x <= p.x1 and y >= p.y0 and y <= p.y1 and GEOM.inside(p.poly, x, y) then return true end
				end
				return x < u - reach or x > u + reach or y < v - reach or y > v + reach
			end
			local n = 0
			for _, p in ipairs(close) do
				if p.x1 - p.x0 < 0.9 and p.y1 - p.y0 < 0.9 then
					local x, y = 0, 0
					for _, q in ipairs(p.poly) do x += q.X / #p.poly; y += q.Y / #p.poly end
					for k = 0, 3 do
						local dx, dy = math.cos(k * math.pi / 4) * NECK, math.sin(k * math.pi / 4) * NECK
						if not solid(x + dx, y + dy) and not solid(x - dx, y - dy) then weak[p] = true; n += 1; break end
					end
				end
			end
			if n > 0 then
				local keep, bits = {}, 0
				for _, p in ipairs(L.pieces) do
					if weak[p] then
						data.removed += GEOM.area(p.poly)
						if bits < 6 and p.parts[1] and GEOM.area(p.poly) > 0.01 then bits += 1; chunks(p.parts[1].CFrame, L.color, 1, push) end
						for _, b in ipairs(p.parts) do b:Destroy() end
					else table.insert(keep, p) end
				end
				L.pieces = keep
				for i = #data.marks, 1, -1 do -- and what sat on them
					local m = data.marks[i]
					if (not m.side or m.side == L.side) and math.abs(m.u - u) < reach and math.abs(m.v - v) < reach and not onSkin(data, L.side, m.u, m.v) then
						m.part:Destroy(); table.remove(data.marks, i)
					end
				end
			end
		end
	end
	-- lath sticking far out into the opening snaps off near the plaster too
	local OUT, limit = 0.12, U
	for _, L in ipairs(data.layers) do
		if L.kind == "lath" then
			for _, col in ipairs(L.cols) do
				if math.abs(col.c - v) < reach then
					for _, seg in ipairs(table.clone(col.segs)) do
						for _, e in ipairs({{seg.a, 1}, {seg.b, -1}}) do -- each end, and the way back along the strip
							if math.abs(e[1] - u) < reach and math.abs(e[1]) < limit - 0.05 then
								local d = 0
								while d < 1.5 and d < seg.b - seg.a and not onSkin(data, L.side, e[1] + e[2] * d, col.c) do d += 0.08 end
								if d > OUT + 0.1 then
									local to = e[1] + e[2] * (d - OUT)
									cut(data, L, col, math.min(e[1], to), math.max(e[1], to), push, 1)
									snapTip(data, L, col, to, -e[2], 0.05 + math.random() * 0.08)
								end
							end
						end
					end
				end
			end
		end
	end
	dropLoose(data, push)
	setIntegrity(data)
end

local function blastHole(data, pos, r, push, cue)
	build(data)
	local lp = data.cf:PointToObjectSpace(pos)
	local u, v = lp:Dot(data.uA), lp:Dot(data.vA)
	local color = data.floor and cue ~= PLASTER_HIT and data.baseColor or D.WALL.Plaster
	dust(sfx(pos, cue or BULLET_HIT), color, 14, 0.5, 6)
	dust(sfx(pos + push * data.thick), color, 12, 0.5, 9)
	if data.floor then hole(data, pos, r, push); return end
	if r >= STUD_HOLE then
		for _, L in ipairs(data.layers) do
			if L.kind == "stud" then cutStrips(data, L, GEOM.star(u, v, r, 11, 0.05, 0.05), push, r * 0.25, 2) end
		end
	end
	punch(data, pos, r, push) -- after the studs: it also drops what the cut studs were holding
end

function D.EndShot()
	local shot = D.Shot
	D.Shot = nil
	if not shot then return end
	local g = shot.gun
	local B, first = g.Blast, true
	for data, list in pairs(shot.walls) do
		-- the spot with the most pellets within a hole's reach of it
		local best, bestK = nil, 0
		for _, a in ipairs(list) do
			local near, k = {}, 0
			for _, b in ipairs(list) do
				if (b.pos - a.pos).Magnitude <= B.Hole * 1.3 then table.insert(near, b); k += b.k end
			end
			if k > bestK then best, bestK = near, k end
		end
		local r, at = best and B.Hole * math.sqrt(bestK / (g.Pellets or 1)) or 0, nil
		D.Quiet = not first or nil
		if r >= MIN_HOLE then
			local sum, push, wood = Vector3.zero, Vector3.zero, 0
			for _, b in ipairs(best) do sum += b.pos; push += b.push; wood += b.cue and -1 or 1 end
			at = sum / #best
			blastHole(data, at, r, push.Unit, wood < 0 and PLASTER_HIT or nil)
			first = false
		end
		-- pellets outside it leave their own marks and wear, like any bullet
		for _, b in ipairs(list) do
			if not at or (b.pos - at).Magnitude > r * 1.15 then
				D.Quiet = not first or nil
				D.Wear = g.Wear
				softBullet(data, b.pos, b.push, b.seed, nil, b.cue)
				D.Wear = nil
				first = false
			end
		end
	end
	D.Quiet = nil
end

-- Reinforcing a damaged panel patches it: the layers go, the original panel comes back solid.
function D.Repair(part)
	local data = panels[part]
	if not data then return end
	panels[part] = nil
	if data.folder then data.folder:Destroy() end
	if data.decor then data.decor:Destroy() end
	if data.ceiling then data.ceiling:Destroy() end
	if data.floor then part.CollisionGroup = "Default" end
	if data.built then part.Transparency = part:GetAttribute("OrigTransparency") or 0 end
	part.CanCollide = true; part.CanQuery = true; part.CanTouch = true
	part:SetAttribute("Fractured", nil); part:SetAttribute("Integrity", nil)
end
D.StyleSoft = D.Prepare -- old name

local function isSoft(p) return (p:GetAttribute("SoftPanel") or p:GetAttribute("SoftFloor")) and not p:GetAttribute("Hatch") end

-- kind: "bullet" | "melee". Returns true if the hit was on something breakable (for penetration).

-- seed: the shooter's own number for this shot (see HoleArt.place)
function D.Damage(part, pos, kind, dir, seed, shooter)
	if not part or not part.Parent then return false end
	if part:GetAttribute("PropIndex") and (kind == "bullet" or kind == "melee") then
		if part:GetAttribute("Bookshelf") then
			local now=os.clock()
			if now-(part:GetAttribute("PageTime") or -1)>.13 then
				part:SetAttribute("PageTime",now)
				part:SetAttribute("Pages",CFrame.new(pos)*CFrame.Angles(now,0,0))
			end
			return false
		end
		if not part:GetAttribute("Impact") then
			part.CanCollide, part.CanQuery = false, false
			part:SetAttribute("Impact", pos)
		end
		return false
	end
	if part:GetAttribute("GadgetPart") then -- placed gadgets (GadgetServer). Always false: a shot that went on would skip the 1.1 studs behind, wall included
		if D.GadgetHit then D.GadgetHit(part, pos, kind, dir, shooter) end
		return false
	end
	if isProtected(part) then D.spark(pos); return false end
	if part.Name == "FloorBeam" and kind == "bullet" then sfx(pos, BEAM_HIT); D.spark(pos); return false end
	local push = dir or Vector3.zero
	if part:GetAttribute("Glass") then
		if D.Shot and not D.Shot.gun.Pellets then part:SetAttribute("Hits", (part:GetAttribute("Hits") or 0) + 1) end -- a slug counts double
		if kind == "bullet" then shootGlass(part, pos, push, seed) else breakGlass(part, pos, push, 12) end
		return true
	end
	if part:GetAttribute("BarricadePlank") then
		D.HitBarricade(part, pos, kind, push)
		return true
	end
	if part:GetAttribute("Barricade") then
		local hp = (part:GetAttribute("HP") or 4) - (kind == "melee" and 4 or 1)
		if hp <= 0 then breakWhole(part, push) else part:SetAttribute("HP", hp) end
		return true
	end
	if part:GetAttribute("Hatch") then
		if kind == "melee" or D.Shot then
			local hp = (part:GetAttribute("HP") or 3) - (D.Shot and D.Shot.gun.Blast.Hatch * D.Shot.k or 1)
			if D.Shot and D.Shot.k > 0.3 then debrisFrom(part, 1, push) end
			if hp <= 0 then breakWhole(part, push) else part:SetAttribute("HP", hp) end
			if D.Shot then return part.Parent == nil end -- once it's gone the rest of the shot goes on through
			return false
		end
		-- a bullet only makes a hole in the wood and goes on through it
		local n = Vector3.yAxis * (push.Y > 0 and -1 or 1)
		D.HardMark(part, pos, n, push, seed); D.HardMark(part, pos + push * (part.Size.Y / math.max(0.2, math.abs(push.Y))), -n, push)
		return true
	end
	local data
	local info = plankOf[part]
	if info then data = info.data
	elseif isSoft(part) then data = D.Prepare(part) end
	if data then
		if isProtected(data.panel) then D.spark(pos); return false end
		if kind == "melee" then
			local fx = sfx(pos, "WallPunch")
			dust(fx, data.floor and D.WOOD or D.WALL.Plaster, 18, 0.5, 6)
			if data.floor then hole(data, pos, MELEE_HOLE, push,nil,nil,true) else punch(data, pos, MELEE_HOLE, push, true) end
			if not data.floor then
				local lp = data.cf:PointToObjectSpace(pos)
				local dirT = (push:Dot(data.cf:VectorToWorldSpace(data.tA)) >= 0) and 1 or -1
				-- no chipped-plaster flakes or hairline cracks (Mark): just torn wood at the rim on both faces
				punchRim(data, lp:Dot(data.uA), lp:Dot(data.vA), MELEE_HOLE, -dirT)
				punchRim(data, lp:Dot(data.uA), lp:Dot(data.vA), MELEE_HOLE * 1.1, dirT)
				chunks(CFrame.new(pos), D.WALL.Plaster, 8, push)
			end
		else
			local lp, d = data.cf:PointToObjectSpace(pos), data.cf:VectorToObjectSpace(push)
			local beam = data.floor and push.Magnitude > 0 and beamHit(data, lp, d)
			local plaster -- through a gap in the boards, or from the room below: the ceiling
			if data.floor then
				if info then plaster = info.layer.kind ~= "plank" else plaster = d:Dot(data.tA) * data.up > 0 end
			end
			softBullet(data, pos, push, seed, beam, plaster and PLASTER_HIT or nil)
			if beam then D.spark(pos + push * beam); return false end
		end
		return true
	end
	return false
end

-- lingering smoke
local function smoke(pos, radius, n)
	show("smoke", pos, radius, n)
end

-- slabs of plaster, snapped lath and splinters thrown out of a blasted wall; they stay on the floor for a while
local function rubble(data, c, r, push)
	local U, V = data.SU / 2, data.SV / 2 -- nothing starts past the wall's own edges
	show("rubble", data.cf * CFrame.fromMatrix(data.uA * c.X + data.vA * c.Y, data.uA, data.vA), r, push,
		{-U - c.X, U - c.X, -V - c.Y, V - c.Y}, D.RUBBLE, data.baseColor, D.WALL.Lath)
end

-- An explosion on a plaster wall: one jagged outline through both skins, broken lath and studs round it, soot
-- on both faces (heavy on the side it went off on) and rubble. normal: the way the charged face looks, if known.
-- square: a square hole with rounded corners (hard breach charge), radius = half its width
local function blastWall(data, pos, radius, normal, square)
	build(data)
	local lp = data.cf:PointToObjectSpace(pos)
	local c, ct = pt(lp:Dot(data.uA), lp:Dot(data.vA)), lp:Dot(data.tA)
	local tW = data.cf:VectorToWorldSpace(data.tA)
	local front = ct >= 0 and 1 or -1
	if normal and math.abs(normal:Dot(tW)) > 0.5 then front = normal:Dot(tW) > 0 and 1 or -1 end
	local push = tW * -front
	local dt = math.max(0, math.abs(ct) - data.thick / 2)
	local r = dt < radius and math.sqrt(radius * radius - dt * dt) or 0
	if r < 0.3 then return end
	steelWay = not square and D.SteelWay(data.panel) or nil
	local pts = square and GEOM.square(c.X, c.Y, radius, 0.02)
		or GEOM.torn(c.X, c.Y, r * 1.02, math.clamp(math.floor(2 * math.pi * r / 0.26), 14, 88), 0.3)
	local far = GEOM.wider(pts, c, 0.12) -- the side it comes out of breaks a little further
	-- the blast can be next to this panel rather than on it: is any of it actually inside the outline?
	local before = data.removed
	for _, L in ipairs(data.layers) do
		if L.kind == "skin" then cutSkin(data, L, L.side == front and pts or far, c) end
	end
	dropMarks(data, pts, front); dropMarks(data, far, -front)
	for _, L in ipairs(data.layers) do
		if L.kind == "skin" then tornEdge(data, L, L.side == front and pts or far)
		elseif L.kind == "lath" then cutStrips(data, L, pts, push, square and 0.12 or math.min(0.6, r * 0.2), 0)
		elseif L.kind == "stud" then cutStrips(data, L, pts, push, square and 0.12 or math.min(0.9, r * 0.25), 0) end
	end
	table.insert(data.holes, far)
	clearSoot(data, far)
	sootWall(data, front, pts, c, r, D.SOOT.Front)
	sootWall(data, -front, far, c, r, D.SOOT.Back)
	dropLoose(data, push)
	if data.removed - before > 0.5 then rubble(data, c, r, push) end
	setIntegrity(data)
	dust(sfx(pos), D.WALL.Plaster, 30, 1, 10)
	steelWay = nil
end

-- scorched floor under an explosion (solid floors only: wooden planks can be blown away)
local floorSheets = {}
local function scorchFloor(pos, radius)
	smoke(pos, radius, 22)
	local res = workspace:Raycast(pos + Vector3.new(0, 0.2, 0), Vector3.new(0, -radius * 1.4, 0), floorParams)
	local f = res and res.Instance
	if not f or not f:IsA("Part") or not f.Anchored or isSoft(f) or plankOf[f] or f:GetAttribute("BarricadePlank") or res.Normal.Y < 0.95 then return end
	-- the floor part's axis that points up, and the two along it
	local up
	for _, k in ipairs({"X", "Y", "Z"}) do
		local d = f.CFrame:VectorToWorldSpace(AX[k]).Y
		if math.abs(d) > 0.95 then up = {k = k, a = AX[k] * (d > 0 and 1 or -1)} end
	end
	if not up then return end
	local yk = up.k == "Z" and "X" or "Z"
	local xk = up.k == "X" and "Y" or (up.k == "Y" and "X" or "Y")
	local n, y = up.a, AX[yk]
	local right = y:Cross(n) -- viewer's right
	local flip = right:Dot(AX[xk]) > 0 and 1 or -1
	local lp = f.CFrame:PointToObjectSpace(res.Position)
	local size = f.Size
	local cf = f.CFrame * CFrame.fromMatrix(n * (size[up.k] / 2 + 0.012), y:Cross(-n), y, -n)
	local sheet = sootSheet(cf, flip, size[xk], size[yk], lp:Dot(AX[xk]), lp:Dot(y), radius * 1.3, D.SOOT.Floor,
		function() return 0.05 end, {}, workspace)
	if sheet then
		table.insert(floorSheets, sheet.part)
		if #floorSheets > D.SOOT.MaxFloor then table.remove(floorSheets, 1):Destroy() end
	end
end

-- opts.noHatch: grenades don't open hatches (charges do). opts.normal: the way the charged face looks.
-- opts.square: a square hole in walls (see blastWall). opts.noHurt: the caller deals with people itself (D.Hurt)
function D.Blast(pos, radius, opts)
	local hit = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius)) do
		if p.Parent and not isProtected(p) then
			local info = plankOf[p]
			if info then hit[info.data] = true
			elseif isSoft(p) then hit[D.Prepare(p)] = true
			elseif p:GetAttribute("BarricadePlank") then D.HurtPlank(p, math.huge, (p.Position - pos).Unit)
			elseif p:GetAttribute("Glass") then breakGlass(p, pos, p.Position - pos, 26)
			elseif p:GetAttribute("Barricade") or (p:GetAttribute("Hatch") and not (opts and opts.noHatch)) then
				breakWhole(p, (p.Position - pos).Unit)
			end
		end
	end
	for data in pairs(hit) do
		if not isProtected(data.panel) then
			if data.floor then
				local lp = data.cf:PointToObjectSpace(pos)
				local above = lp:Dot(data.tA) * data.up > 0
				local push = Vector3.yAxis * (above and -1 or 1)
				hole(data, pos, radius, push, CUT_SOFT, true)
				local c = pt(lp:Dot(data.uA), lp:Dot(data.vA))
				local dt = math.max(0, math.abs(lp:Dot(data.tA)) - data.thick / 2)
				if dt < radius then
					local r = math.sqrt(radius * radius - dt * dt)
					local pts = GEOM.star(c.X, c.Y, r * 0.8, 24, 0, 0)
					sootWall(data, above and data.up or -data.up, pts, c, r * 0.8, D.SOOT.Floor)
					if math.abs(c.X) < data.SU / 2 and math.abs(c.Y) < data.SV / 2 then rubble(data, c, r, push) end
				end
			else
				blastWall(data, pos, radius, opts and opts.normal, opts and opts.square)
			end
		end
	end
	scorchFloor(pos, radius)
	if D.GadgetBlast then D.GadgetBlast(pos, radius, opts and opts.by) end
	-- people
	local seen = {}
	for _, p in ipairs(opts and opts.noHurt and {} or workspace:GetPartBoundsInRadius(pos, radius * 2)) do
		local m = p:FindFirstAncestorOfClass("Model")
		local h = m and m:FindFirstChildOfClass("Humanoid")
		if h and not m:GetAttribute("Downed") and not seen[h] then
			seen[h] = true
			local root = m:FindFirstChild("HumanoidRootPart") or p
			local d = (root.Position - pos).Magnitude
			local by = opts and opts.by
			local dmg = Fair.deal(by, m, math.max(0, 120 * (1 - d / (radius * 2))), opts and opts.gun)
			if by and dmg >= 1 then h:SetAttribute("LastHitBy", by.UserId); h:SetAttribute("LastHitGun", opts.gun); h:SetAttribute("LastHitHead", false) end
			h:TakeDamage(dmg)
		end
	end
	local e = Instance.new("Explosion")
	e.Position = pos; e.BlastRadius = 0; e.BlastPressure = 0; e.DestroyJointRadiusPercent = 0
	e.Parent = workspace
end

-- Hurts everyone in reach of a blast: e.Damage out to e.Full, falling to nothing at e.Max, stopped by solid cover.
-- ahead (optional): a direction; behind it only the first stud or so is dangerous (claymores)
function D.Hurt(pos, e, by, gun, ahead)
	local chars = {}
	for _, h in ipairs(workspace:GetDescendants()) do
		if h:IsA("Humanoid") and h.Health > 0 and h.Parent then table.insert(chars, h.Parent) end
	end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = chars; rp.RespectCanCollide = true
	for _, ch in ipairs(chars) do
		local h, root = ch:FindFirstChildOfClass("Humanoid"), ch:FindFirstChild("HumanoidRootPart")
		local to = root and root.Position - pos
		local d = to and to.Magnitude or math.huge
		if d < e.Max and not (ahead and d > 3.25 and to.Unit:Dot(ahead) < 0) then
			local head = ch:FindFirstChild("Head")
			if not workspace:Raycast(pos, to, rp) or head and not workspace:Raycast(pos, head.Position - pos, rp) then
				local x = math.clamp((d - e.Full) / (e.Max - e.Full), 0, 1)
				local dmg = ch:GetAttribute("Downed") and 0 or Fair.deal(by, ch, e.Damage * (1 - x) ^ 2, gun)
				if dmg >= 1 then
					if by then h:SetAttribute("LastHitBy", by.UserId); h:SetAttribute("LastHitGun", gun); h:SetAttribute("LastHitHead", false) end
					h:TakeDamage(dmg)
				end
			end
		end
	end
end

-- ===== barricades =====
-- Our own take on the reference: olive-green horizontal slats; on the BUILDER's side only, two ochre rails
-- (each 3 segments with a joint plate) with a row of bolts, round mounting pegs at the 4 corners and a big
-- brushed ochre X with paint drips. The other side has the same slats and X, without rails / bolts / pegs.
-- Every rail piece, bolt, peg and the paint all belong to one slat (children of it, or its SurfaceGui), so a
-- slat that's shot away takes its share of the rails / bolts / X with it and nothing is left floating.
-- Each slat is its own collider while it's there (see D.SLAT_GROUP): shown slats collide + take raycasts,
-- hidden / popped / destroyed ones don't, so collision always matches the wood you can see. No jumping in
-- this game, so there's no ladder to climb; players' LegGuard (FPControls) stops stepping up onto low remnants.
-- Built in three steps for the hold animation: BarricadeStart (hidden + roll), BarricadePose(el), BarricadeFinish.
-- Torn down (builder's side only) with BarricadeRemoveStart / BarricadeRemovePose(el) / ...Cancel / ...Finish.
local function frameFor(slot, fromPos)
	local B = D.BARRICADE
	local s = slot.Size
	local dims = {X = s.X, Y = s.Y, Z = s.Z}
	local thin = "X"
	for _, k in ipairs({"Y","Z"}) do if dims[k] < dims[thin] then thin = k end end
	local AXV = {X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis}
	local others = {}
	for _, k in ipairs({"X","Y","Z"}) do if k ~= thin then table.insert(others, k) end end
	local cf = slot.CFrame
	local function upness(k) return math.abs(cf:VectorToWorldSpace(AXV[k]).Y) end
	local vk, uk = others[1], others[2]
	if upness(uk) > upness(vk) then vk, uk = uk, vk end
	local uW, vW, tW = cf:VectorToWorldSpace(AXV[uk]), cf:VectorToWorldSpace(AXV[vk]), cf:VectorToWorldSpace(AXV[thin])
	if vW.Y < 0 then vW = -vW end
	local side = (fromPos and (fromPos - cf.Position):Dot(tW) < 0) and -1 or 1
	if side < 0 then tW = -tW end -- tW now points at the builder
	if uW:Cross(vW):Dot(tW) < 0 then uW = -uW end -- so slat local +X = builder's right, +Z = toward the builder
	local centre = cf.Position + tW * (math.max(0, dims[thin] / 2 - B.Thick / 2))
	return centre, uW, vW, tW, dims[uk] + 0.3, dims[vk]
end

-- which of the 4 staples (D.BARRICADE_TIME.Staples index) fastens rail segment seg (1 = top) on side (-1 left,
-- 1 right): the top staples fix the top + middle segments, the bottom staples the bottom one
local function stapleIndex(seg, side) return (seg <= 2 and 0 or 2) + (side < 0 and 1 or 2) end
local function segOfRow(row) local b = D.BARRICADE.Buckles; return row <= b[1] and 1 or row <= b[2] and 2 or 3 end

-- The brushed X with drips, in "mark" coordinates (studs, origin = centre of the X, x = builder's right, y up).
-- GUI clipping can't cut rotated frames at a slat's edge (they either spill over the next slat or vanish),
-- so the 45-degree strokes are drawn as thin horizontal slices, each cut exactly to its slat: every slat
-- draws only its own part of the X, so a slat that's shot or pried off takes its part of the X with it.
--   bands: diagonal brush bands {c = centre, d = unit direction, a = half length, b = half width, col, tr, rough}
--   rects: axis-aligned drips {x0, x1, y0, y1, col, tr}
local function paintDesign(rng, s, B)
	local bands, rects = {}, {}
	local sw = s * B.Stroke
	local a = s * 0.707 * 0.95 -- half length of a stroke (corner to corner of the s x s square, a little short)
	for _, sgn in ipairs({1, -1}) do
		local d = Vector2.new(1, sgn).Unit -- real Vector2s here: these get scaled and added below
		local n = Vector2.new(-d.Y, d.X)
		local base = B.Paint
		-- main coat: ragged, dry-brushed ends and slightly uneven edges
		table.insert(bands, {c = d * rng:NextNumber(-0.02, 0.02) * s, d = d, a = a, b = sw / 2, col = base, tr = 0, rough = true})
		-- brush streaks inside the coat: faint lighter / darker bands along the stroke
		for k = 1, 3 do
			local off = (k - 2) * sw * 0.28 + rng:NextNumber(-0.04, 0.04) * sw
			local col = base:Lerp(rng:NextNumber() < 0.5 and Color3.fromRGB(238,186,100) or Color3.fromRGB(150,94,30), rng:NextNumber(0.3, 0.55))
			table.insert(bands, {c = n * off + d * rng:NextNumber(-0.05, 0.05) * s, d = d, a = a * rng:NextNumber(0.6, 0.85),
				b = sw * rng:NextNumber(0.04, 0.08), col = col, tr = rng:NextNumber(0.45, 0.7)})
		end
		-- drips: run straight down from the stroke's lower edge
		local nDown = n.Y > 0 and -n or n -- across the stroke, pointing down
		for _ = 1, rng:NextInteger(2, 4) do
			local p = d * rng:NextNumber(-0.8, 0.8) * a + nDown * (sw * 0.45)
			local len = rng:NextNumber(0.08, 0.3) * s
			local w = rng:NextNumber(0.025, 0.045)
			table.insert(rects, {x0 = p.X - w / 2, x1 = p.X + w / 2, y0 = p.Y - len, y1 = p.Y + 0.02,
				col = base:Lerp(Color3.fromRGB(160,100,30), 0.15), tr = rng:NextNumber(0, 0.15)})
			table.insert(rects, {x0 = p.X - w * 0.8, x1 = p.X + w * 0.8, y0 = p.Y - len - w * 0.9, y1 = p.Y - len + w * 0.6,
				col = base:Lerp(Color3.fromRGB(160,100,30), 0.15), tr = 0}) -- the blob at the end of the run
		end
	end
	return {bands = bands, rects = rects}, s / 2 + sw, -(s / 2 + sw + s * 0.32) -- design, top and bottom extent
end

-- x range of a diagonal band along the horizontal line at height y (nil if it doesn't cross it)
local function bandSpan(bd, y, a, b)
	local c, d = bd.c, bd.d
	local dy = y - c.Y
	-- along: |(x - cx) d.X + dy d.Y| <= a   (d.X > 0)
	local lo, hi = (-a - dy * d.Y) / d.X, (a - dy * d.Y) / d.X
	-- across: |-(x - cx) d.Y + dy d.X| <= b
	local e1, e2 = (dy * d.X - b) / d.Y, (dy * d.X + b) / d.Y
	lo, hi = math.max(lo, math.min(e1, e2)), math.min(hi, math.max(e1, e2))
	if hi <= lo then return nil end
	return c.X + lo, c.X + hi
end

local PPS_PAINT = 90 -- SurfaceGui pixels per stud
local SLICE = 0.03   -- studs per horizontal slice of the diagonal strokes
-- this slat's part of the design. yOff = height of the mark centre above the slat centre; ph = slat height
-- face: Back = slat local +Z = the builder's side, Front = the other side (canvas mirrored, so the same
-- design lands in the same place: the X is centred and symmetric)
local function paintSlat(p, design, yOff, ph, W, rng, face, shift)
	local g = Instance.new("SurfaceGui")
	g.Name = "Paint"; g.Face = face or Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = PPS_PAINT
	g.LightInfluence = 1; g.ClipsDescendants = true
	local y0, y1 = -yOff - ph / 2, -yOff + ph / 2 -- the slat's band in mark coordinates
	local count = 0
	local function rect(x0, x1, ya, yb, col, tr)
		x0, x1 = math.max(x0 + shift, -W / 2), math.min(x1 + shift, W / 2)
		ya, yb = math.max(ya, y0), math.min(yb, y1)
		if x1 - x0 < 0.004 or yb - ya < 0.004 then return end
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0; f.BackgroundColor3 = col; f.BackgroundTransparency = tr
		-- mark coords -> canvas pixels (y down); a pixel of overlap so slices don't show hairline gaps
		f.Position = UDim2.fromOffset(math.floor((W / 2 + x0) * PPS_PAINT), math.floor((y1 - yb) * PPS_PAINT))
		f.Size = UDim2.fromOffset(math.ceil((x1 - x0) * PPS_PAINT) + 1, math.ceil((yb - ya) * PPS_PAINT) + 1)
		f.Parent = g
		count += 1
	end
	local n = math.max(1, math.ceil(ph / SLICE))
	local h = ph / n
	for _, bd in ipairs(design.bands) do
		for i = 0, n - 1 do
			local ya = y0 + i * h
			local a, b = bd.a, bd.b
			if bd.rough then -- dry-brush: every slice ends at a slightly different point, edges a touch uneven
				a += rng:NextNumber(-0.07, 0.03) * bd.a
				b += rng:NextNumber(-0.012, 0.012)
			end
			local x0, x1 = bandSpan(bd, ya + h / 2, a, b)
			if x0 then
				local col = bd.rough and bd.col:Lerp(Color3.fromRGB(235,180,95), rng:NextNumber(0, 0.12)) or bd.col
				rect(x0, x1, ya, ya + h, col, bd.tr)
			end
		end
	end
	for _, r in ipairs(design.rects) do rect(r.x0, r.x1, r.y0, r.y1, r.col, r.tr) end
	if count == 0 then g:Destroy(); return nil end
	g.Parent = p
	return g
end

-- a seam line along the top of each slat, both faces (the boards read as separate planks)
local function seamSlat(p)
	for _, face in ipairs({Enum.NormalId.Back, Enum.NormalId.Front}) do
		local g = Instance.new("SurfaceGui")
		g.Name = "Seam"; g.Face = face; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40
		g.LightInfluence = 1; g.ClipsDescendants = true
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.fromRGB(20,22,12); f.BackgroundTransparency = 0.45
		f.Size = UDim2.new(1, 0, 0, 1); f.Parent = g
		g.Parent = p
	end
end

local function deco(p, name, size, cf, color, mat, shape)
	local c = Instance.new("Part")
	c.Name = name; c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false
	c.Size = size; c.CFrame = cf; c.Color = color; c.Material = mat
	if shape then c.Shape = shape end
	c.TopSurface = Enum.SurfaceType.Smooth; c.BottomSurface = Enum.SurfaceType.Smooth
	c.Parent = p
	return c
end
local FACING = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis along the slat's Z (facing the builder)

function D.BarricadeStart(slot, fromPos)
	local B = D.BARRICADE
	local T = D.BARRICADE_TIME
	local centre, uW, vW, tW, W, H = frameFor(slot, fromPos)
	if slot:GetAttribute("Window") then
		-- same barricade as a doorway's, hung on the face of the wall: its bottom buckle is level with the sill
		local sill = slot.Position - vW * (H / 2)
		W, H = B.WindowW, B.WindowH
		centre = sill + vW * (H / 2 - H * (B.Planks - B.Buckles[2]) / B.Planks) + tW * ((slot:GetAttribute("WallFace") or B.WallFace) + B.Thick / 2 + 0.01)
	end
	-- doorways leave one slat-height open along the bottom (drones / grenades); windows have no gap
	local gap = slot:GetAttribute("DoorSlot") and 1 or 0
	-- A rolling drone sweeps up to .572 studs above the floor.
	local clearance = gap == 1 and math.max(.68,H/(B.Planks+1)) or 0
	local pitch = (H-clearance)/B.Planks
	local bottom = centre - vW * (H/2) + vW * clearance
	local m = Instance.new("Model"); m.Name = "Barricade"
	m:SetAttribute("Up", vW); m:SetAttribute("MeleeHits", 0)
	m:SetAttribute("Top", centre + vW * (H/2)); m:SetAttribute("Bottom", bottom)
	m:SetAttribute("U", uW); m:SetAttribute("T", tW); m:SetAttribute("W", W); m:SetAttribute("Pitch", pitch)
	m:SetAttribute("Door", gap == 1); m:SetAttribute("Floor", centre - vW * (H/2))
	local rng = Random.new()
	local h0, s0, v0 = B.Color:ToHSV()
	local areaH = pitch * B.Planks
	local wide = W >= 7
	local markS = math.min(W * (wide and .32 or B.MarkSize), areaH * .75)
	local offsets = wide and {-W*.235, W*.235} or {0}
	local markY = areaH * 0.52 -- X centre (from the bottom slat's bottom edge), a touch above the middle
	local design, dTop, dBot = paintDesign(rng, markS, B)
	local railW = math.clamp(W * 0.065, 0.2, 0.32)
	local railX = (W - 0.3) / 2 - railW / 2 - 0.03 -- just inside the opening (the slats run 0.15 under the frame each side)
	local ph = pitch + 0.012 -- slight overlap: no see-through seams
	for i = 1, B.Planks do
		local row = B.Planks - i + 1 -- 1 = top slat
		local p = Instance.new("Part")
		p.Name = "Plank"; p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CollisionGroup = D.SLAT_GROUP
		p.Size = Vector3.new(W, ph, B.Thick)
		p.CFrame = CFrame.fromMatrix(bottom + vW * (pitch * (i - 0.5)), uW, vW)
		p.Color = Color3.fromHSV(h0, s0 * rng:NextNumber(0.88, 1.1), v0 * rng:NextNumber(0.8, 1.1)) -- visible individual slats
		p.Material = Enum.Material.Wood
		p:SetAttribute("BarricadePlank", true); p:SetAttribute("HP", B.PlankHP); p:SetAttribute("Row", row)
		local pass = Instance.new("PathfindingModifier"); pass.PassThrough = true; pass.Parent = p -- bots plan through it and break it
		seamSlat(p)
		-- the part of the X that crosses this slat
		local yOff = markY - pitch * (i - 0.5) -- mark centre relative to this slat's centre
		if -yOff + ph / 2 >= dBot and -yOff - ph / 2 <= dTop then -- the X on both faces (only rails/bolts are one-sided)
			for _,offset in offsets do
				paintSlat(p, design, yOff, ph, W, rng, Enum.NormalId.Back, offset)
				paintSlat(p, design, yOff, ph, W, rng, Enum.NormalId.Front, offset)
			end
		end
		-- rails, bolts, joints, pegs (builder's side only)
		local seg = segOfRow(row)
		local zF = B.Thick / 2
		for _, sx in ipairs({-1, 1}) do
			local at = T.Staples[stapleIndex(seg, sx)]
			local rc = B.Rail:Lerp(Color3.fromRGB(120,80,30), rng:NextNumber(0, 0.12))
			deco(p, "Rail", Vector3.new(railW, ph, B.RailT), p.CFrame * CFrame.new(sx * railX, 0, zF + B.RailT / 2), rc, Enum.Material.Wood)
			if pitch >= 0.35 or row % 2 == 1 then -- a bolt per slat (every other slat on the narrow window slats)
				local bolt = deco(p, "Bolt", Vector3.new(0.035, B.BoltD, B.BoltD),
					p.CFrame * CFrame.new(sx * railX, 0, zF + B.RailT + 0.0175) * FACING, B.Bolt, Enum.Material.Metal, Enum.PartType.Cylinder)
				bolt:SetAttribute("At", at)
			end
			if row == B.Buckles[1] or row == B.Buckles[2] then -- joint plate where two rail segments meet
				local j = deco(p, "Joint", Vector3.new(railW + 0.05, 0.07, B.RailT + 0.02),
					p.CFrame * CFrame.new(sx * railX, -pitch / 2, zF + B.RailT / 2), B.Rail:Lerp(Color3.new(0,0,0), 0.3), Enum.Material.Metal)
				j:SetAttribute("At", at)
			end
			if row == 1 or row == B.Planks then -- round mounting pegs at the corners
				local y = (row == 1 and 1 or -1) * (pitch / 2 + 0.08)
				local pg = deco(p, "Peg", Vector3.new(0.08, 0.15, 0.15), p.CFrame * CFrame.new(sx * railX, y, zF + 0.04) * FACING, B.Peg,
					Enum.Material.Metal, Enum.PartType.Cylinder)
				pg:SetAttribute("At", at)
			end
		end
		p.Parent = m
	end
	-- the roll of slats that gets pulled down across the opening
	local roll = Instance.new("Part")
	roll.Name = "Roll"; roll.Shape = Enum.PartType.Cylinder; roll.Anchored = true; roll.CanCollide = false; roll.CanQuery = false
	roll.Size = Vector3.new(W, 0.9, 0.9); roll.Color = B.Color; roll.Material = Enum.Material.Wood
	roll.CFrame = CFrame.fromMatrix(centre + vW * (H/2) + tW * 0.5, uW, vW)
	roll.Parent = m
	D.BarricadePose(m, 0)
	m.Parent = slot.Parent
	return m
end

-- show / hide one slat with everything on it. el: parts with an "At" time (bolts, joints, pegs) only show
-- once the hammer hit that fastens them has happened.
-- A shown slat is solid (collides + takes raycasts), a hidden one is neither. Order matters: CanQuery
-- can only be off while CanCollide is off.
local function showSlat(p, shown, el)
	p.Transparency = shown and 0 or 1
	if shown then p.CanQuery = true; p.CanCollide = true else p.CanCollide = false; p.CanQuery = false end
	for _, c in ipairs(p:GetChildren()) do
		if c:IsA("BasePart") then
			local at = c:GetAttribute("At")
			c.Transparency = (shown and (not at or el >= at)) and 0 or 1
		elseif c:IsA("SurfaceGui") then
			c.Enabled = shown
		end
	end
end

-- el = seconds into the hold (see D.BARRICADE_TIME): the roll comes up to the top, then unrolls down,
-- revealing slats behind it; then each hammer hit fastens one rail segment (its bolts appear).
function D.BarricadePose(m, el)
	local T = D.BARRICADE_TIME
	local top, bottom, vW, tW = m:GetAttribute("Top"), m:GetAttribute("Bottom"), m:GetAttribute("Up"), m:GetAttribute("T")
	local roll = m:FindFirstChild("Roll")
	local d = math.clamp((el - T.Up) / (T.Down - T.Up), 0, 1)
	local y = top - vW * ((top - bottom):Dot(vW) * d)
	if roll then
		if el >= T.Down then roll.Transparency = 1
		else
			roll.Transparency = 0
			local dia = 0.9 - 0.55 * d
			roll.Size = Vector3.new(roll.Size.X, dia, dia)
			local rise = math.clamp(el / T.Up, 0, 1)
			roll.CFrame = (roll.CFrame - roll.CFrame.Position) + y + tW * (0.25 + dia / 2) - vW * (1 - rise) * 1.5
		end
	end
	for _, p in ipairs(m:GetChildren()) do
		if p:GetAttribute("BarricadePlank") then
			showSlat(p, (p.Position - y):Dot(vW) > -0.05 and d > 0, el)
		end
	end
end

-- world point of hammer hit i (rail segment centre on that side, just in front of the rail)
function D.BarricadeStaplePos(m, i)
	local B = D.BARRICADE
	local top, bottom, vW, uW, tW, W = m:GetAttribute("Top"), m:GetAttribute("Bottom"), m:GetAttribute("Up"), m:GetAttribute("U"), m:GetAttribute("T"), m:GetAttribute("W")
	local seg, sx = (i <= 2) and 1 or 3, (i % 2 == 1) and -1 or 1
	local h = (top - bottom):Dot(vW)
	return top - vW * (h * (seg == 1 and B.Buckles[1] / 2 or (B.Buckles[2] + B.Planks) / 2) / B.Planks) + uW * sx * ((W - 0.3) / 2 - 0.17) + tW * (B.Thick / 2 + B.RailT + 0.05)
end

function D.BarricadeFinish(m)
	D.BarricadePose(m, math.huge) -- every slat shown (and solid)
	local roll = m:FindFirstChild("Roll"); if roll then roll:Destroy() end
end

-- old one-shot builder, kept for scripts/tests
function D.BuildBarricade(slot, fromPos)
	local m = D.BarricadeStart(slot, fromPos); D.BarricadeFinish(m); return m
end

local function planksOf(m)
	local t = {}
	for _, c in ipairs(m:GetChildren()) do if c:GetAttribute("BarricadePlank") then table.insert(t, c) end end
	return t
end

-- A hit on a window's barricade carries on into the pane behind it: a punch shatters it, a bullet counts as a hit on
-- the glass. Only where there is glass behind that spot, not where the barricade hangs over the frame or the wall.
local function glassBehind(pos, kind, push)
	if push.Magnitude < 0.1 then return end
	local list = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, 3)) do if p:GetAttribute("Glass") then table.insert(list, p) end end
	if #list == 0 then return end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = list
	-- (bullets: GunServer picks the shot up again 1.1 studs on, so anything past that it hits by itself)
	local res = workspace:Raycast(pos, push.Unit * (kind == "melee" and 3 or 1.1), rp)
	if not res then return end
	if kind == "melee" then breakGlass(res.Instance, res.Position, push, 12) else shootGlass(res.Instance, res.Position, push) end
end

-- A swing through the hole an earlier one made still counts on that barricade (Mark: 2 hits, then vault): the slat
-- nearest to where the swing crosses it, and that spot. far: how far the swing got before it met something else.
function D.BarricadeAcross(origin, dir, far)
	local seen, best, spot = {}, nil, nil
	for _, p in ipairs(workspace:GetPartBoundsInRadius(origin, far + 1)) do
		local m = p:GetAttribute("BarricadePlank") and p.Parent
		if m and not seen[m] then
			seen[m] = true
			local T, foot, top = m:GetAttribute("T"), m:GetAttribute("Bottom"), m:GetAttribute("Top")
			local into = T and foot and top and dir:Dot(T) or 0
			local t = math.abs(into) > 0.2 and (foot - origin):Dot(T) / into or -1
			local at = origin + dir * t
			if t > 0 and t <= far and math.abs((at - foot):Dot(m:GetAttribute("U"))) <= m:GetAttribute("W") / 2 then
				local up = m:GetAttribute("Up")
				local h = (at - foot):Dot(up)
				if h >= 0 and h <= (top - foot):Dot(up) then
					far, best, spot = t, nil, at
					for _, pl in ipairs(planksOf(m)) do
						if not best or math.abs((pl.Position - at):Dot(up)) < math.abs((best.Position - at):Dot(up)) then best = pl end
					end
				end
			end
		end
	end
	return best, spot
end

function D.HitBarricade(part, pos, kind, push)
	local B = D.BARRICADE
	local m = part.Parent
	glassBehind(pos, kind=="hammer" and "melee" or kind, push)
	local up = m:GetAttribute("Up") or Vector3.yAxis
	if kind == "melee" or kind=="hammer" then
		local fx = sfx(pos, "BarricadeMelee"); dust(fx, Color3.fromRGB(170,150,110), 14, 0.6, 8)
		splinters(CFrame.new(pos), B.Color, 6, push)
		local hits = (m:GetAttribute("MeleeHits") or 0) + 1
		m:SetAttribute("MeleeHits", hits)
		if kind=="hammer" or hits >= B.MeleeHitsToClear then
			for _, pl in ipairs(planksOf(m)) do D.HurtPlank(pl, math.huge, push) end
			return
		end
		-- the slat you hit plus its nearest neighbour toward the hit
		local list = planksOf(m)
		table.sort(list, function(a, b) return math.abs((a.Position - pos):Dot(up)) < math.abs((b.Position - pos):Dot(up)) end)
		for i = 1, math.min(B.MeleeSlats, #list) do D.HurtPlank(list[i], math.huge, push) end
		-- the hit before the last leaves a hole you can vault through (Mark), wherever the two landed: at a window from the sill up,
		-- in a doorway from hip height up. The top slats and the ones below stay
		if hits >= B.MeleeHitsToClear - 1 then
			local foot, half = m:GetAttribute("Floor"), (m:GetAttribute("Pitch") or 0.5) / 2
			for _, pl in ipairs(planksOf(m)) do
				local row = pl:GetAttribute("Row") or 1
				local open
				if m:GetAttribute("Door") then open = row > 1 and foot and (pl.Position - foot):Dot(up) - half >= B.VaultOver
				else open = row > 2 and row <= B.Buckles[2] end
				if open then D.HurtPlank(pl, math.huge, push) end
			end
		end
		return
	end
	local fx = sfx(pos, BULLET_HIT)
	dust(fx, Color3.fromRGB(150,160,120), 4, 0.25, 4)
	splinters(CFrame.new(pos), part.Color, 1, -push)
	for _, pl in ipairs(planksOf(m)) do
		local dmg = 0
		if pl == part then dmg = B.Bullet
		elseif math.abs((pl.Position - part.Position):Dot(up)) <= pl.Size.Y * 1.2 then dmg = B.Splash end
		if dmg > 0 then D.HurtPlank(pl, dmg, push) end
	end
end

-- Damage one slat. First hit: it darkens, cracks loose and sags (clear damaged state).
-- At 0 HP it splinters away (with its rail pieces, bolts and paint, and its collision); with no slats
-- left the barricade is gone.
function D.HurtPlank(p, dmg, push)
	if not p.Parent then return end
	local hp = (p:GetAttribute("HP") or 100) - dmg
	local m = p.Parent
	if hp <= 0 then
		splinters(p.CFrame, p.Color, 5, push)
		p:Destroy()
		if #planksOf(m) == 0 then m:Destroy() end
		return
	end
	if not p:GetAttribute("Cracked") then
		p:SetAttribute("Cracked", true)
		p.Color = p.Color:Lerp(Color3.fromRGB(30,24,18), 0.35)
		local tilt = CFrame.Angles(0, 0, math.rad((math.random() < 0.5 and -1 or 1) * (2 + math.random() * 3)))
		local shift = CFrame.new(0, -0.03, ((push or Vector3.zero):Dot(p.CFrame.LookVector) >= 0 and 1 or -1) * 0.04)
		local new = p.CFrame * shift * tilt
		for _, n in ipairs(p:GetChildren()) do if n:IsA("BasePart") then n.CFrame = new * p.CFrame:ToObjectSpace(n.CFrame) end end
		p.CFrame = new
	end
	p:SetAttribute("HP", hp)
end

-- ===== tearing a barricade down (crowbar) =====
-- Timeline D.BARRICADE_REMOVE (seconds, timed to Mark's "Barricade Removal" recording): the crowbar hooks
-- the top slat by Reach, then pries the slats off one by one from the top down, one per prying hit
-- (Pops[row], row 1 = top). Popped slats tumble down and lie on the floor for a few seconds.
local CROW = Color3.fromRGB(40,42,46)
local CROW_WORN = Color3.fromRGB(96,98,102)
-- hex bar between two points: three boxes turned 0/60/120 degrees make a hexagonal cross-section
local function hexSeg(model, a, b, dia, color)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	for k = 0, 2 do
		local p = Instance.new("Part")
		p.Name = "Crowbar"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Size = Vector3.new(dia / math.sqrt(3), dia, len + dia * 0.35)
		p.CFrame = cf * CFrame.Angles(0, 0, math.rad(60 * k))
		p.Color = color; p.Material = Enum.Material.Metal
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
	end
end
-- Built around its pivot = the hook point (top edge of the slat being pried, mid-thickness).
-- Local axes: X = along the slat, Y = up, Z = toward the builder. The gooseneck hooks over the slat's
-- top edge and its split claw drops behind the slat; the long bar hangs down in front.
local function buildCrowbar(thick)
	local m = Instance.new("Model"); m.Name = "Crowbar"
	local d = 0.085
	local zF = thick / 2 + 0.07
	local c = Vector3.new(0, 0.05, (zF - (thick / 2 + 0.05)) / 2)
	local r = (zF + thick / 2 + 0.05) / 2
	local prev = c + Vector3.new(0, 0, r)
	for i = 1, 6 do -- the gooseneck: half circle over the slat's top edge, front to back
		local th = math.pi * i / 6
		local pt = c + Vector3.new(0, r * math.sin(th), r * math.cos(th))
		hexSeg(m, prev, pt, d, CROW)
		prev = pt
	end
	-- split, flattened claw behind the slat
	for _, sx in ipairs({-1, 1}) do
		local p = Instance.new("Part")
		p.Name = "Crowbar"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Size = Vector3.new(0.04, 0.17, 0.03)
		p.CFrame = CFrame.new(prev + Vector3.new(sx * 0.024, -0.07, 0.01)) * CFrame.Angles(math.rad(-10), 0, 0)
		p.Color = CROW_WORN; p.Material = Enum.Material.Metal; p.Parent = m
	end
	-- the long bar down the front, with a slight bend and flat chisel at the far end
	local a = c + Vector3.new(0, 0, r)
	local b = a + Vector3.new(0, -1.5, 0.05)
	hexSeg(m, a, b, d, CROW)
	local e = b + Vector3.new(0, -0.18, 0.07)
	hexSeg(m, b, e, d, CROW)
	local tip = Instance.new("Part")
	tip.Name = "Crowbar"; tip.Anchored = true; tip.CanCollide = false; tip.CanQuery = false; tip.CanTouch = false
	tip.Size = Vector3.new(0.1, 0.1, 0.03); tip.CFrame = CFrame.lookAt(e, e + (e - b)) * CFrame.new(0, 0, -0.04) * CFrame.Angles(math.rad(90), 0, 0)
	tip.Color = CROW_WORN; tip.Material = Enum.Material.Metal; tip.Parent = m
	m.WorldPivot = CFrame.identity
	return m
end

local loose = {}    -- falling slats: {m, cf, vel, ang, spin, axis, floorY, thick}
local looseOf = {}  -- barricade -> its popped (falling / lying) slats, removed again if the teardown is cancelled
RunService.Heartbeat:Connect(function(dt)
	for i = #loose, 1, -1 do
		local f = loose[i]
		if not f.m.Parent then table.remove(loose, i)
		else
			f.vel += Vector3.new(0, -workspace.Gravity * 0.35 * dt, 0)
			local pos = f.cf.Position + f.vel * dt
			f.ang += f.spin * dt
			local rot = CFrame.fromAxisAngle(f.axis, f.ang) * (f.cf - f.cf.Position)
			if pos.Y <= f.floorY + 0.3 then
				-- lie flat on the floor, face up or down depending on how it fell
				local up = rot.ZVector.Y >= 0 and Vector3.yAxis or -Vector3.yAxis
				local x = rot.XVector; x = Vector3.new(x.X, 0, x.Z); if x.Magnitude < 0.1 then x = Vector3.xAxis end
				x = x.Unit
				f.m:PivotTo(CFrame.fromMatrix(Vector3.new(pos.X, f.floorY + f.thick / 2 + 0.01, pos.Z), x, up:Cross(x)))
				table.remove(loose, i)
			else
				f.m:PivotTo(CFrame.new(pos) * rot)
				f.cf = CFrame.new(pos) * (f.cf - f.cf.Position)
			end
		end
	end
end)

local function popSlat(m, p)
	local tW, uW = m:GetAttribute("T"), m:GetAttribute("U")
	local mod = Instance.new("Model"); mod.Name = "LooseSlat"
	local c = p:Clone()
	for name in pairs(c:GetAttributes()) do c:SetAttribute(name, nil) end
	c.CanCollide = false; c.CanQuery = false; c.CollisionGroup = "Default" -- loose slats are just visuals
	for _, x in ipairs(c:GetDescendants()) do if x:IsA("BasePart") then x.CanQuery = false; x.CastShadow = false end end
	c.Parent = mod
	mod.WorldPivot = c.CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude; params.RespectCanCollide = true
	local ex = {m}
	for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do if pl.Character then table.insert(ex, pl.Character) end end
	params.FilterDescendantsInstances = ex
	local start = p.Position + tW * 0.4
	local hit = workspace:Raycast(start, Vector3.new(0, -30, 0), params)
	local floorY = hit and hit.Position.Y or (p.Position.Y - 6)
	mod.Parent = workspace
	table.insert(loose, {m = mod, cf = c.CFrame, vel = tW * (2.2 + math.random() * 1.2) + Vector3.new(0, 1.5 + math.random(), 0),
		ang = 0, spin = (math.random() < 0.5 and -1 or 1) * (1 + math.random()) + 2.5, axis = uW, floorY = floorY, thick = p.Size.Z})
	Debris:AddItem(mod, 7)
	looseOf[m] = looseOf[m] or {}
	table.insert(looseOf[m], mod)
	splinters(p.CFrame * CFrame.new(0, p.Size.Y / 2, p.Size.Z / 2), p.Color, 3, tW)
	-- placeholder knock per slat until the BarricadeRemove recording is imported
	if #Sfx.idsOf("BarricadeRemove") == 0 then sfx(p.Position, "BarricadeMelee", 0.35) end
end

local function popTime(row)
	local R = D.BARRICADE_REMOVE
	local n = D.BARRICADE.Planks
	if n == #R.Pops then return R.Pops[row] end
	local f = (row - 1) / math.max(1, n - 1) * (#R.Pops - 1) + 1
	local i = math.floor(f)
	local a, b = R.Pops[i], R.Pops[math.min(i + 1, #R.Pops)]
	return a + (b - a) * (f - i)
end

-- top-edge hook point of slat row (1 = top), world space
local function hookAt(m, row)
	local n, pitch = D.BARRICADE.Planks, m:GetAttribute("Pitch")
	local bottom, vW, uW, W = m:GetAttribute("Bottom"), m:GetAttribute("Up"), m:GetAttribute("U"), m:GetAttribute("W")
	return bottom + vW * (pitch * (n - row + 1)) - uW * (W * 0.1)
end

function D.BarricadeRemoveStart(m)
	local crow = buildCrowbar(D.BARRICADE.Thick)
	D.BarricadeRemovePose(m, 0, crow)
	crow.Parent = m.Parent
	return crow
end

local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
-- el = seconds into the teardown hold. Pure function of el (el = 0 puts every slat back).
function D.BarricadeRemovePose(m, el, crow)
	local R = D.BARRICADE_REMOVE
	local n = D.BARRICADE.Planks
	for _, p in ipairs(m:GetChildren()) do
		local row = p:GetAttribute("BarricadePlank") and p:GetAttribute("Row")
		if row then
			local popped = el >= popTime(row)
			if popped and not p:GetAttribute("Popped") then
				p:SetAttribute("Popped", true); popSlat(m, p); showSlat(p, false, math.huge)
			elseif not popped and p:GetAttribute("Popped") then
				p:SetAttribute("Popped", nil); showSlat(p, true, math.huge)
			end
		end
	end
	if not crow then return end
	local uW, vW, tW = m:GetAttribute("U"), m:GetAttribute("Up"), m:GetAttribute("T")
	-- which slat the crowbar is working on, and how far between the previous pop and its pop
	local row, f = n + 1, 1
	for r = 1, n do
		if el < popTime(r) then
			local prev = r == 1 and R.Reach or popTime(r - 1)
			row, f = r, (el - prev) / math.max(0.01, popTime(r) - prev)
			break
		end
	end
	local pos, pry, side
	if row > n then -- all off: the bar swings back out of the way
		local k = ease((el - popTime(n)) / 0.25)
		pos = hookAt(m, n) + tW * (0.4 * k) - vW * (0.3 * k)
		pry, side = 40 + 30 * k, 55
	else
		local from = hookAt(m, math.max(1, row - 1))
		local to = hookAt(m, row)
		pos = from:Lerp(to, ease(f / 0.35))
		-- pull: the bar's lower end comes toward the builder, then snaps back as the slat pops
		pry = 12 + 30 * ease((f - 0.35) / 0.65)
		side = 55 * (row - 1) / math.max(1, n - 1) -- lower slats: lean the bar sideways so it stays off the floor
		if el < R.Reach then -- bringing it up to the top slat
			local k = ease(el / R.Reach)
			pos = (to + tW * 1.4 - vW * 1.2):Lerp(to, k)
			pry = 60 - 48 * k
		end
	end
	crow:PivotTo(CFrame.fromMatrix(pos, uW, vW) * CFrame.Angles(0, 0, math.rad(side)) * CFrame.Angles(math.rad(-pry), 0, 0))
end

function D.BarricadeRemoveCancel(m, crow)
	if crow then crow:Destroy() end
	if m.Parent then D.BarricadeRemovePose(m, 0) end
	for _, x in ipairs(looseOf[m] or {}) do x:Destroy() end
	looseOf[m] = nil
end

function D.BarricadeRemoveFinish(m, crow)
	if crow then crow:Destroy() end
	looseOf[m] = nil
	if m.Parent then m:Destroy() end
end

-- ===== Reinforcement =====
-- The steel is made of plain parts by Guns/Plate, which also has the timeline; every client dresses them and moves them while
-- it goes up (ReinforceClient). Here: where it goes, locking it in, what bullets and blasts do to it, and hard breaches.
-- The wall keeps its own face on the far side, with the anchors opened on it. That face, its lath and studs still break
-- from there and show the steel, which only gets marked. A hard breach charge is the one thing that goes through.
local Plate = require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("Plate"))
local plateOf = {} -- plate model -> its wall
local onWall = {}  -- wall -> {m = plate model, frame, soot = {}, hits = {}}

-- Where the plate goes. Returns final CFrame (local +Z points away from the wall, toward the reinforcer), width, height, isHatch
function D.PlateFrame(part, fromPos)
	local cf, s = part.CFrame, part.Size
	if part:GetAttribute("Hatch") then
		-- hatch: flat on top of it (it's only done from above). It runs out away from you
		local n = Vector3.yAxis
		local away = (part.Position - fromPos) * Vector3.new(1, 0, 1)
		local ax, az = cf.RightVector, cf.LookVector
		local up, w, h = az, s.X, s.Z
		if math.abs(away:Dot(ax)) > math.abs(away:Dot(az)) then up, w, h = ax, s.Z, s.X end
		if away:Dot(up) < 0 then up = -up end
		return CFrame.fromMatrix(part.Position + n * (s.Y / 2 + 0.05), up:Cross(n), up, n), w, h, true
	end
	-- walls are built with thickness on local Z
	local n = cf.LookVector
	if (fromPos - part.Position):Dot(n) < 0 then n = -n end
	local right = Vector3.yAxis:Cross(n).Unit
	local pos = part.Position + n * (s.Z/2 + 0.05)
	return CFrame.fromMatrix(pos, right, Vector3.yAxis, n), s.X, s.Y, false
end

-- t: how thick the wall is; seed: the same wall always gets the same clips and anchors
function D.BuildPlate(w, h, t, seed, hatch) return Plate.Build(w, h, t, seed, hatch) end
function D.PlateSeed(part) local p = part.Position; return math.floor(p.X * 7 + p.Y * 13 + p.Z * 17) end

-- everything in its place at hold progress k (0..1)
function D.Pose(m, cf, w, h, isHatch, k)
	local t = k * Plate.HOLD
	local f, base = Plate.Height(t), cf * Plate.Base(h, t, m:GetAttribute("Carry"))
	local parts, cfs = {}, {}
	for _, p in ipairs(m:GetChildren()) do
		local rec = p:IsA("BasePart") and Plate.Record(p)
		if rec then
			local L, size, clear = Plate.Place(rec, h, t, f)
			if size then p.Size = size end
			if p.Transparency ~= clear then p.Transparency = clear end
			table.insert(parts, p); table.insert(cfs, base * L)
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Start an animated hold: the server leaves it in the first pose, the clients play the rest (by: who's doing it)
function D.PlateStart(m, cf, w, h, isHatch, by)
	D.Pose(m, cf, w, h, isHatch, 0)
	m:SetAttribute("Frame", cf); m:SetAttribute("Hatch", isHatch or nil)
	m:SetAttribute("By", by); m:SetAttribute("T0", workspace:GetServerTimeNow())
	CS:AddTag(m, "Reinforcement")
end

-- Lock the plate in: final pose, solid.
function D.LockPlate(m, cf, part, w, h)
	D.Pose(m, cf, w, h, false, 1)
	for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") then p.CanCollide = p.Name == "Sheet" end end
	m:SetAttribute("Frame", cf); m:SetAttribute("Locked", true)
	if not CS:HasTag(m, "Reinforcement") then CS:AddTag(m, "Reinforcement") end
end

-- ----- what breaks in front of the steel -----
local blastAt -- while a blast is being worked out: where it went off
-- the wall behind a plate can be broken, except by a blast on the steel's own side
function D.SoftFace(p)
	local e = onWall[p]
	return e ~= nil and isSoft(p) and not (blastAt and e.frame:PointToObjectSpace(blastAt).Z > -0.05)
end
-- is this spot, against a reinforced wall, on the side that still has its plaster (or had)? The steel then stops the blast
function D.BeforeSteel(pos)
	for _, e in pairs(onWall) do
		local l = e.frame:PointToObjectSpace(pos)
		if l.Z < 0 and l.Z > -1.2 and math.abs(l.X) < e.size.X / 2 and math.abs(l.Y) < e.size.Y / 2 then return true end
	end
	return false
end
function D.SteelWay(wall) return onWall[wall] and -onWall[wall].frame.ZVector end
local function hitSteel(e, pos, dir) -- the steel a bullet going that way meets, or nil (a hard breach went through there)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = {e.m}
	return workspace:Raycast(pos - dir * 0.05, dir * 4, rp)
end
local steelMarks = {}
local function steelMark(part, pos, normal, dir, seed) -- a dent with a bright scrape; the clients paint it (ReinforceClient)
	local folder = workspace:FindFirstChild("BulletHoles")
	if not folder then folder = Instance.new("Folder"); folder.Name = "BulletHoles"; folder.Parent = workspace end
	local p = Instance.new("Part")
	p.Name = "SteelDent"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Transparency = 1; p.Size = Vector3.new(0.24, 0.24, 0.01)
	p.CFrame = Plate.Dent(pos, normal, dir)
	p:SetAttribute("Shot", seed or math.random(1, 2 ^ 30))
	p.Parent = folder
	CS:AddTag(p, "SteelDent")
	table.insert(steelMarks, p)
	if #steelMarks > 120 then table.remove(steelMarks, 1):Destroy() end
	part.Destroying:Once(function() p:Destroy() end)
end
local plainMark = D.HardMark
function D.HardMark(part, pos, normal, dir, seed)
	if part:GetAttribute("PropIndex") or plankOf[part] or onWall[part] or part.Name == "BoltStar" then return end -- the plaster over a plate has its own bullet holes
	if plateOf[part.Parent] then steelMark(part, pos, normal, dir, seed) else plainMark(part, pos, normal, dir, seed) end
end
-- marks made on the steel through the plaster, shown once the plaster over them is gone
local function showHits(wall, e)
	local data = panels[wall]
	if not data or not data.built then return end
	local near = data.cf:VectorToWorldSpace(data.tA):Dot(e.frame.ZVector) > 0 and 1 or -1
	for i = #e.hits, 1, -1 do
		local x = e.hits[i]
		local lp = data.cf:PointToObjectSpace(x[2])
		if not onSkin(data, near, lp:Dot(data.uA), lp:Dot(data.vA)) and not onSkin(data, -near, lp:Dot(data.uA), lp:Dot(data.vA)) then
			table.remove(e.hits, i)
			if x[1].Parent then steelMark(x[1], x[2], x[3], x[4]) end
		end
	end
end
function D.ReinforcementAt(p)
	if not p then return nil end
	local plank = plankOf[p]
	local wall = plateOf[p.Parent] or (plank and plank.data.panel) or p
	return onWall[wall] and wall or nil
end
local damage = D.Damage
function D.Damage(part, pos, kind, dir, seed, shooter)
	if part and part.Name == "BoltStar" and plateOf[part.Parent] and dir and dir.Magnitude > 0 then -- an anchor's petals are thin: what's behind them gets it
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {part.Parent}
		local hit = workspace:Raycast(pos - dir.Unit * 0.02, dir.Unit * 2, rp)
		if not hit then D.spark(pos); return false end
		part, pos = hit.Instance, hit.Position
	end
	local info = part and plankOf[part]
	local wall = info and info.data.panel or part
	local e = wall and onWall[wall]
	if not e then return damage(part, pos, kind, dir, seed, shooter) end
	local steel = dir and dir.Magnitude > 0 and hitSteel(e, pos, dir.Unit)
	steelWay = steel and -e.frame.ZVector or nil
	local ok, soft = pcall(damage, part, pos, kind, dir, seed, shooter)
	steelWay = nil
	if not ok then warn("Destruction: " .. tostring(soft)) end
	if not steel then return soft end
	if kind == "bullet" then
		table.insert(e.hits, {steel.Instance, steel.Position, steel.Normal, dir.Unit})
		if #e.hits > 60 then table.remove(e.hits, 1) end
	else D.spark(steel.Position, steel.Normal) end
	showHits(wall, e)
	return false -- it stops at the steel
end
-- a shotgun's hole in a wall with steel behind it: cut wall by wall, so only that one's splinters come back out
local endShot = D.EndShot
function D.EndShot()
	local shot = D.Shot
	for data, list in pairs(shot and shot.walls or {}) do
		local e = onWall[data.panel]
		if e then
			shot.walls[data] = nil
			D.Shot = {gun = shot.gun, k = shot.k, walls = {[data] = list}}
			steelWay = -e.frame.ZVector
			local ok, err = pcall(endShot)
			steelWay, D.Shot = nil, nil
			if not ok then D.Quiet, D.Wear = nil, nil; warn("Destruction: " .. tostring(err)) end
			showHits(data.panel, e)
		end
	end
	D.Shot = shot
	endShot()
end
local blast = D.Blast
function D.Blast(pos, radius, opts)
	blastAt = pos
	local ok, err = pcall(blast, pos, radius, opts)
	blastAt, steelWay = nil, nil
	if not ok then warn("Destruction: " .. tostring(err)) end
	for wall, e in pairs(onWall) do
		local at = e.frame:PointToObjectSpace(pos)
		local s = e.size
		local dx, dy = math.max(0, math.abs(at.X) - s.X / 2), math.max(0, math.abs(at.Y) - s.Y / 2)
		if at.Z < -0.05 and dx * dx + dy * dy + at.Z * at.Z < radius * radius then
			if not wall:GetAttribute("Hatch") then
				-- anchors in the blast are sheared off, and the bared steel is burnt
				local r2 = radius * radius - at.Z * at.Z
				for _, p in ipairs(e.m:GetChildren()) do
					if p.Name == "BoltStar" then
						local l = e.frame:PointToObjectSpace(p.Position)
						if (l.X - at.X) ^ 2 + (l.Y - at.Y) ^ 2 < r2 then
							local b = flyPart(Vector3.new(0.4, 0.09, 0.06), p.CFrame, p.Color, Enum.Material.Metal, -e.frame.ZVector, 18, 12, 4)
							landLater(b, 2, D.RUBBLE.Stay)
							p:Destroy()
						end
					end
				end
				local data = panels[wall]
				if data and data.decor then
					local sheet = sootSheet(e.frame * CFrame.new(0, 0, -0.045), -1, s.X, s.Y, at.X, at.Y, math.sqrt(r2) * 1.3, D.SOOT.Front, function() return 0.1 end, {}, data.decor)
					if sheet then table.insert(e.soot, sheet.part) end
					if #e.soot > 3 then table.remove(e.soot, 1):Destroy() end
				end
				showHits(wall, e)
			end
		end
	end
end

-- Hard breach: a square hole with rounded corners (r = half its width) through a reinforced wall, steel and all (a reinforced hatch goes completely).
-- The rest of the wall stays reinforced. Returns true if there was a reinforced wall at pos.
local BURNT = Color3.fromRGB(22, 19, 18)
local function cutPlate(m, c, r) -- c: the hole's middle in the plate's own frame
	local frame = m:GetAttribute("Frame")
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local L = frame:ToObjectSpace(p.CFrame)
			local s, R, U = p.Size, L.XVector, L.YVector
			local Z = L.ZVector
			local w = math.abs(R.X) * s.X + math.abs(U.X) * s.Y + math.abs(Z.X) * s.Z
			local h = math.abs(R.Y) * s.X + math.abs(U.Y) * s.Y + math.abs(Z.Y) * s.Z
			local x, y = L.X - c.X, L.Y - c.Y
			local dy = math.max(0, math.abs(y) - h / 2) -- its nearest line to the middle of the hole
			if dy < r and math.abs(x) - w / 2 < GEOM.squareHalf(r, dy) then
				local plain = math.max(math.abs(R.X), math.abs(R.Y)) > 0.99 and math.max(math.abs(U.X), math.abs(U.Y)) > 0.99
				if plain and (w > 1.5 or h > 1.5 or p.Name == "Sheet" or p.Name == "Rail") then -- long pieces keep their ends
					-- a slat is cut straight through; only where the corner curves across it is it cut in thinner strips
					local steps = math.max(1, math.ceil(h / 0.3))
					for i = 1, steps do
						local y0, hh = y - h / 2 + (i - 0.5) * h / steps, h / steps
						local a, b = GEOM.squareHalf(r, y0 - hh / 2), GEOM.squareHalf(r, y0 + hh / 2)
						local fine = math.abs(a - b) > 0.1
						-- what's left between `from` and `to` studs sideways of the hole's middle, on one side of it
						local function piece(side, from, to, yy, hf, bare)
							local lo = math.max(x - w / 2, side < 0 and -to or from)
							local hi = math.min(x + w / 2, side < 0 and -from or to)
							if hi - lo < 0.04 then return end
							local q = p:Clone()
							q.Size = Vector3.new(hi - lo, hf, math.abs(Z.Z) * s.Z)
							q.CFrame = frame * CFrame.new(c.X + (lo + hi) / 2, c.Y + yy, L.Z)
							if bare then q:SetAttribute("Mesh", nil) end
							q.Parent = m
							return true
						end
						local function slag(side, half, yy, hf) -- the melted, blackened end
							local k = p:Clone()
							k.Name = "Slag"; k:SetAttribute("Mesh", nil); k.CanCollide = false; k.CanQuery = false; k.Color = BURNT; k.Material = Enum.Material.Slate
							local len = 0.05 + math.random() * 0.12
							k.Size = Vector3.new(len, hf * (0.8 + math.random() * 0.35), 0.17)
							k.CFrame = frame * CFrame.new(c.X + side * (half + len / 2 - 0.03), c.Y + yy, L.Z)
							k.Parent = m
						end
						local whole = math.max(a, b) + (fine and 0.04 or math.random() * 0.06)
						if whole < 0.1 then whole = 0 end
						for _, side in ipairs({-1, 1}) do
							local there = piece(side, whole, math.huge, y0, hh)
							for j = 1, fine and 3 or 1 do
								local yy, hf = fine and y0 - hh / 2 + (j - 0.5) * hh / 3 or y0, fine and hh / 3 or hh
								local half = fine and GEOM.squareHalf(r, yy) or whole
								if fine then there = piece(side, half, whole, yy, hf, true) or there end
								if there and half > 0 and p.Name == "Sheet" then slag(side, half, yy, hf) end
							end
						end
					end
				end
				p:Destroy()
			end
		end
	end
end
function D.HardBreach(pos, normal, r)
	local seen, any = {}, false
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, r * 1.35)) do -- out to the corners
		local m = p.Parent
		local wall = m and plateOf[m]
		local frame = wall and m:GetAttribute("Frame")
		-- the wall it's on and any beside it in the same line, not one that meets it at a corner
		if wall and not seen[m] and (wall:GetAttribute("Hatch") and (p:GetClosestPointOnSurface(pos) - pos).Magnitude < r
			or not wall:GetAttribute("Hatch") and frame and math.abs(frame.ZVector:Dot(normal)) > 0.7 and math.abs(frame:PointToObjectSpace(pos).Z) < 1.2) then
			seen[m] = true; any = true
			if wall:GetAttribute("Hatch") then breakWhole(wall, -normal)
			elseif m:GetAttribute("Frame") then
				local c = m:GetAttribute("Frame"):PointToObjectSpace(pos)
				cutPlate(m, c, r)
				local e = onWall[wall]
				if e then for _, x in ipairs(e.soot) do x:Destroy() end; e.soot = {} end
				if isSoft(wall) then blastWall(D.Prepare(wall), pos, r, normal, true) end
				-- the cut edge stays hot for a moment
				local at = m:GetAttribute("Frame") * CFrame.new(c.X, c.Y, 0.08)
				local edge = GEOM.square(0, 0, r, 0)
				for i, a in ipairs(edge) do
					local b = edge[i % #edge + 1]
					local dx, dy = b.X - a.X, b.Y - a.Y
					local e = Instance.new("Part"); e.Name = "HotEdge"; e.Anchored = true; e.CanCollide = false; e.CanQuery = false; e.CanTouch = false; e.CastShadow = false
					e.Size = Vector3.new(math.sqrt(dx * dx + dy * dy) + 0.02, 0.05, 0.16); e.CFrame = at * CFrame.new((a.X + b.X) / 2, (a.Y + b.Y) / 2, 0) * CFrame.Angles(0, 0, math.atan2(dy, dx))
					e.Material = Enum.Material.Neon; e.Color = Color3.fromRGB(255, 122, 40); e.Parent = workspace
					game:GetService("TweenService"):Create(e, TweenInfo.new(5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Color = Color3.fromRGB(40, 14, 8), Transparency = 1}):Play()
					Debris:AddItem(e, 5.1)
				end
			end
		end
	end
	return any
end

-- Instant reinforce (no animation), kept for scripts/tests.
function D.Reinforce(part, fromPos)
	if not part.Parent or part:GetAttribute("Reinforced") then return false end
	local cf, w, h = D.PlateFrame(part, fromPos)
	D.Repair(part)
	local m = D.BuildPlate(w, h, part:GetAttribute("Hatch") and part.Size.Y or part.Size.Z, D.PlateSeed(part), part:GetAttribute("Hatch"))
	D.LockPlate(m, cf, part, w, h)
	m.Parent = part.Parent
	D.Attach(part, m)
	return true
end

function D.Attach(part, m)
	part:SetAttribute("Reinforced", true)
	plateOf[m] = part
	onWall[part] = {m = m, frame = m:GetAttribute("Frame"), size = Vector3.new(m:GetAttribute("W"), m:GetAttribute("H"), 0), soot = {}, hits = {}}
	if part:GetAttribute("Hatch") then -- its own wood goes: only the steel is left, with nothing through it or under it
		part.Transparency = 1; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
	end
	part.AncestryChanged:Connect(function() if not part.Parent then plateOf[m] = nil; onWall[part] = nil; m:Destroy() end end)
end

return D

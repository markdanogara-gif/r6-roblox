-- Destruction rules for the mechanics test range.
-- SoftPanel: plaster walls (two plaster skins, lath, studs, hollow; see "soft panels"). SoftFloor: wooden planks.
-- Damage cuts real holes: each plank is split around the hit, with a little random length per plank so
-- edges come out ragged, plus torn flaps bent away from the shot. Bullets wear an area (D.SOFT) into a small hole,
-- melee a ~1 stud punch hole, charges a big hole. Broken wood throws thin splinters, not blocks.
-- The original panel part stays hidden (no collide/query) and keeps the reinforce prompt; reinforcing patches it.
-- Glass shatters on any hit.
-- Hatch: charges and melee only.
-- Barricades: 12 horizontal planks; each plank breaks on its own (see BARRICADE below).
-- Anything with attribute Reinforced = true never breaks. Frames / Brick / Floor never break.
local Debris = game:GetService("Debris")
local D = {}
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
-- and hit number MeleeHitsToClear smashes whatever is left.
D.BARRICADE = {Planks = 12, PlankHP = 100, Bullet = 55, Splash = 12, MeleeSlats = 2, MeleeHitsToClear = 3,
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
-- Soft walls: bullets wear an area down; SoftBulletsPerHole hits within SoftWearRadius studs
-- of each other punch a small hole (SoftBulletHole radius). Melee still punches straight through.
D.SOFT = {BulletsPerHole = 20, WearRadius = 0.5, BulletHole = 0.3}

-- impact effects + sounds. Sounds are Sfx cues (ReplicatedStorage.Sfx), preloaded on every client:
-- WallPunch / WallBullet are cut from Mark's recordings (several variants each, picked at random).
local Sfx = require(game:GetService("ReplicatedStorage"):WaitForChild("Sfx"))
-- Soft-wall BULLET impact sound, picked in the test map's Settings -> Sound (preview buttons there).
-- 0 = Mark's recording (WallBullet), 1-5 = the earlier candidates. Same order as SOFT_HIT in Settings.client.lua.
D.SOFT_HIT_OPTIONS = {[0] = "WallBullet", "SoftHit1", "SoftHit2", "SoftHit3", "SoftHit4", "SoftHit5"}
D.SoftHit = 0
-- an invisible anchor at pos for the dust particles; plays the sound cue there if one is given
local function sfx(pos, cue, vol)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1
	a.Size = Vector3.new(0.1,0.1,0.1); a.Position = pos; a.Parent = workspace
	Debris:AddItem(a, 3)
	if cue then Sfx.Play(cue, pos, vol) end
	return a
end
local function dust(at, color, n, size, speed)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color); pe.LightEmission = 0; pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 2.5)})
	pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1)})
	pe.Lifetime = NumberRange.new(0.4, 0.8); pe.Speed = NumberRange.new(speed * 0.5, speed); pe.SpreadAngle = Vector2.new(35, 35)
	pe.Drag = 4; pe.Enabled = false; pe.Parent = at
	pe:Emit(n)
end
local function isProtected(p) return p:GetAttribute("Reinforced") == true end

function D.spark(pos, normal)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.CastShadow = false
	a.Size = Vector3.new(0.25,0.25,0.25); a.Material = Enum.Material.Neon; a.Color = Color3.fromRGB(255,200,120)
	a.CFrame = CFrame.new(pos + (normal or Vector3.zero)*0.05)
	a.Parent = workspace
	Debris:AddItem(a, 0.08)
end

-- Collision groups. Barricade slats are their own colliders (no invisible Blocker): a slat collides only
-- while it's actually there (shown during the build, not yet pried off / shot away), so the solid shape is
-- always exactly the remaining wood. Slats sit in group "BarricadeSlat", which collides with everything
-- (players, grenades "Projectile", debris); the group exists so the player's client-side "LegGuard"
-- (FPControls: legs don't collide, so without it a player could step up onto a low slat remnant) can
-- collide with slats and nothing else. "Projectile" (Grenade.GROUP, thrown grenades/flashbangs) collides
-- with everything as normal; it's registered here because the grenade code sets it on its RaycastParams.
D.SLAT_GROUP = "BarricadeSlat"
do
	local PS = game:GetService("PhysicsService")
	for _, g in ipairs({"Projectile", D.SLAT_GROUP}) do
		if not PS:IsCollisionGroupRegistered(g) then PS:RegisterCollisionGroup(g) end
	end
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
	debrisFrom(part, part:GetAttribute("Glass") and 6 or 4, push)
	part:Destroy()
end

-- ===== flying + falling debris =====
-- Splinters, lath bits and plaster chunks fly off, then land and stay on the floor for a while.
-- Non-colliding (a colliding part can't opt out of raycasts and would soak up bullets), so each piece
-- raycasts for the floor once and is anchored there when it gets down to it.
local RunService = game:GetService("RunService")
local falling = {}
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
local DEBRIS_STAY = 6
floorParams.RespectCanCollide = true
local builtFolders = {} -- every built wall's layers: debris must not land on the wall it came out of
local function landLater(b, life)
	local res = workspace:Raycast(b.Position, Vector3.new(0, -40, 0), floorParams)
	if res then
		table.insert(falling, {part = b, y = res.Position.Y, t = os.clock()})
		Debris:AddItem(b, DEBRIS_STAY + math.random() * 2)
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

local function flyPart(size, cf, color, mat, push, spin, speed, lift)
	local b = Instance.new("Part")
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

-- thin wood splinters
local function splinters(cf, color, n, push)
	for i = 1, n do
		local b = flyPart(Vector3.new(0.03 + math.random()*0.05, 0.03 + math.random()*0.03, 0.15 + math.random()*0.45),
			cf * CFrame.new((math.random()-0.5)*0.3, (math.random()-0.5)*0.3, 0) * CFrame.Angles(math.random()*6.28, math.random()*6.28, math.random()*6.28),
			color:Lerp(Color3.fromRGB(230,205,160), math.random()*0.5), Enum.Material.Wood, push, 20, 10, 4)
		landLater(b, 1 + math.random() * 0.6)
	end
end

-- plaster chunks: small irregular flakes, chalky white inside
local function chunks(cf, color, n, push)
	for i = 1, n do
		local s = 0.04 + math.random() * 0.12
		local b = flyPart(Vector3.new(s * (0.8 + math.random()), s * (0.5 + math.random() * 0.6), 0.02 + math.random() * 0.06),
			cf * CFrame.new((math.random()-0.5)*0.3, (math.random()-0.5)*0.3, 0) * CFrame.Angles(math.random()*6.28, math.random()*6.28, math.random()*6.28),
			color:Lerp(Color3.fromRGB(238,234,224), math.random() * 0.6), Enum.Material.Plaster, push, 14, 7, 3)
		landLater(b, 1.2)
	end
end

-- ===== soft panels =====
-- Walls (SoftPanel) are built like the reference: two plaster skins with a hollow between them,
-- horizontal wooden lath strips behind each skin, and vertical studs in the hollow.
--   t (thickness axis):  skin | lath | hollow + studs | lath | skin
-- Every layer is a set of strips ("columns") split into segments; damage cuts segments out of the strips.
-- Skin strips are 0.1 wide, so bullet holes come out small and round-ish.
-- Floors (SoftFloor) stay single-layer wooden planks.
-- Panels are only built on their first hit; until then the panel itself shows as plaster.
local AX = {X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis}
D.WALL = {
	Plaster = Color3.fromRGB(204,196,176), PlasterInside = Color3.fromRGB(176,168,150),
	Lath = Color3.fromRGB(150,82,58), Stud = Color3.fromRGB(186,150,104),
	SkinCol = 0.1,           -- skin strip width (hole resolution)
	LathH = 0.28, LathGap = 0.09, -- lath strip height and gap between strips
	StudW = 0.28, StudPitch = 1.6,
	BulletSkinHole = 0.07,   -- radius of the hole each bullet leaves in each skin
	MaxMarks = 1500,         -- chip / crack decals kept per panel (oldest go first)
}

local function layerSpecs(data)
	local W = D.WALL
	local T = data.thick
	if data.floor then
		return {{kind = "plank", run = "v", t0 = -T/2, t1 = T/2, w = PLANK, mat = data.mat, color = data.baseColor, vary = true}}
	end
	-- proportions for the 0.6 stud wall: skin 0.1, lath 0.06, hollow 0.28 (scaled for other thicknesses)
	local k = T / 0.6
	local skin, lath = 0.1 * k, 0.06 * k
	local h = T/2
	return {
		{kind = "skin", side = 1, run = "v", t0 = h - skin, t1 = h, w = W.SkinCol, mat = Enum.Material.Plaster, color = data.baseColor},
		{kind = "lath", side = 1, run = "u", t0 = h - skin - lath, t1 = h - skin, w = W.LathH, gap = W.LathGap, mat = Enum.Material.Wood, color = W.Lath, vary = true},
		{kind = "stud", run = "v", t0 = -h + skin + lath, t1 = h - skin - lath, w = W.StudW, pitch = W.StudPitch, mat = Enum.Material.Wood, color = W.Stud},
		{kind = "lath", side = -1, run = "u", t0 = -h + skin, t1 = -h + skin + lath, w = W.LathH, gap = W.LathGap, mat = Enum.Material.Wood, color = W.Lath, vary = true},
		{kind = "skin", side = -1, run = "v", t0 = -h, t1 = -h + skin, w = W.SkinCol, mat = Enum.Material.Plaster, color = data.baseColor},
	}
end

-- run axis (segments go along it) / cross axis of a layer, in panel-local space
local function axes(data, L)
	if L.run == "v" then return data.vA, data.uA, data.SV, data.SU end
	return data.uA, data.vA, data.SU, data.SV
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
	if L.kind ~= "skin" then s.CastShadow = true end
	s:SetAttribute("Plank", true)
	s.Parent = data.folder
	plankOf[s] = {data = data, layer = L, col = col}
	return {a = a, b = b, part = s}
end

-- Register a soft panel: it keeps its own part (and reinforce prompt) and looks like plaster until hit.
function D.Prepare(part)
	if panels[part] then return panels[part] end
	local floor = part:GetAttribute("SoftFloor") and not part:GetAttribute("SoftPanel")
	if part:GetAttribute("SoftPanel") then
		part.Material = Enum.Material.Plaster
		part.Color = part:GetAttribute("PlasterColor") or D.WALL.Plaster
	elseif floor then
		part.Material = Enum.Material.Wood; part.Color = WOOD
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
	local data = {panel = part, cf = cf, uA = AX[uk], vA = AX[vk], tA = AX[thin], floor = floor,
		SU = dims[uk], SV = dims[vk], thick = dims[thin], mat = part.Material, baseColor = part.Color,
		removed = 0, marks = {}, built = false}
	data.total = data.SU * data.SV * (floor and 1 or 2)
	part:SetAttribute("Integrity", 1)
	panels[part] = data
	part.AncestryChanged:Connect(function()
		if not part.Parent then if data.folder then data.folder:Destroy() end; panels[part] = nil end
	end)
	return data
end
D.fracture = D.Prepare -- old name

-- Swap the panel for its layers (first hit).
local function build(data)
	if data.built then return data end
	local part = data.panel
	data.built = true
	data.folder = Instance.new("Folder"); data.folder.Name = part.Name .. "_Planks"
	data.decor = Instance.new("Folder"); data.decor.Name = "Marks"; data.decor.Parent = data.folder
	data.layers = layerSpecs(data)
	local h, sat, v = data.baseColor:ToHSV()
	local rng = Random.new(math.floor(data.cf.Position.X * 7 + data.cf.Position.Z * 13))
	for _, L in ipairs(data.layers) do
		local _, _, runLen, crossLen = axes(data, L)
		L.cols = {}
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
		else -- solid: skins / floor planks fill the panel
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
	data.folder.Parent = part.Parent
	builtFolders[data.folder] = true
	local list = {}
	for f in pairs(builtFolders) do if f.Parent then table.insert(list, f) else builtFolders[f] = nil end end
	floorParams.FilterDescendantsInstances = list
	part:SetAttribute("OrigTransparency", part.Transparency)
	part.Transparency = 1; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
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
			if L.kind == "skin" or L.kind == "plank" then data.removed += (hi - lo) * col.w end
			local n = nDebris or math.clamp(math.ceil((hi - lo) * 3), 1, 4)
			if n > 0 then
				debrisFor(data, L, data.cf * CFrame.new(crossA * col.c + runA * (lo + hi) / 2 + data.tA * ((L.t0 + L.t1) / 2)), col.color, n, push)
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
	local bend = math.rad(25 + math.random() * 45) * dirT * side
	local tMid = (L.t0 + L.t1) / 2
	f.CFrame = data.cf * CFrame.new(crossA * col.c + runA * x + data.tA * tMid)
		* CFrame.fromAxisAngle(crossA, -bend) * CFrame.fromMatrix(runA * (side * len / 2), runA, crossA)
	f.Color = col.color:Lerp(Color3.fromRGB(235,215,180), 0.35); f.Material = Enum.Material.Wood
	f.Parent = seg.part
end

local function dropMarks(data, u, v, r)
	for i = #data.marks, 1, -1 do
		local m = data.marks[i]
		if (m.u - u)^2 + (m.v - v)^2 <= r * r then m.part:Destroy(); table.remove(data.marks, i) end
	end
end

-- kinds: set of layer kinds to cut (default skins + lath + planks). sphere: hole radius shrinks away from pos
-- in the thickness direction (blasts); otherwise the hole goes straight through (melee / bullets).
local CUT_SOFT = {skin = true, lath = true, plank = true}
-- flapLen: cap on the torn strip ends (melee keeps them short so they stay inside the small hole)
local function hole(data, pos, r, push, kinds, sphere, flapLen)
	build(data)
	kinds = kinds or CUT_SOFT
	local lp = data.cf:PointToObjectSpace(pos)
	local cu, cv, ct = lp:Dot(data.uA), lp:Dot(data.vA), lp:Dot(data.tA)
	for _, L in ipairs(data.layers) do
		if kinds[L.kind] then
			local rr = r
			if sphere then
				local dt = math.abs(ct - (L.t0 + L.t1) / 2)
				rr = dt < r and math.sqrt(r * r - dt * dt) or 0
			end
			-- exit side spalls a bit wider than the entry side
			if L.side and push then
				local dirT = push:Dot(data.cf:VectorToWorldSpace(data.tA))
				if dirT * L.side > 0 then rr *= 1.15 end
			end
			if rr > 0 then
				local x0, c0 = cv, cu
				if L.run == "u" then x0, c0 = cu, cv end
				for _, col in ipairs(L.cols) do
					local dc = math.max(0, math.abs(col.c - c0) - col.w / 2)
					if dc < rr then
						local half = math.sqrt(rr * rr - dc * dc) * (0.7 + math.random() * 0.6)
						local r0, r1 = x0 - half, x0 + half
						cut(data, L, col, r0, r1, push)
						if L.kind ~= "skin" then
							if math.random() < 0.5 then flap(data, L, col, r1 + 0.02, 1, push, flapLen) end
							if math.random() < 0.5 then flap(data, L, col, r0 - 0.02, -1, push, flapLen) end
						end
					end
				end
			end
		end
	end
	dropMarks(data, cu, cv, r + 0.08)
	setIntegrity(data)
end

-- chipped plaster ring + hairline cracks around a bullet hole on one face (side = +1 / -1 along tA)
local function holeDecor(data, u, v, r, side, big)
	local W = D.WALL
	local T = data.thick / 2 + 0.004
	local function put(size, du, dv, ang, color)
		local p = Instance.new("Part")
		p.Name = "Chip"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Size = size; p.Color = color; p.Material = Enum.Material.Plaster
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		local at = data.uA * (u + du) + data.vA * (v + dv) + data.tA * (side * T)
		local roll = math.cos(ang) * data.uA + math.sin(ang) * data.vA
		p.CFrame = data.cf * CFrame.fromMatrix(at, roll, data.tA:Cross(roll))
		p.Parent = data.decor
		table.insert(data.marks, {part = p, u = u + du, v = v + dv})
	end
	-- chipped ring: flakes of bare, chalkier plaster just outside the hole edge, plus a dark scorch rim
	local n = big and 7 or 5
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + math.random() * 0.6
		local d = r + 0.02 + math.random() * (big and 0.12 or 0.06)
		local s = (big and 0.07 or 0.045) + math.random() * 0.05
		put(Vector3.new(s * (1 + math.random()), s, 0.012), math.cos(a) * d, math.sin(a) * d, a + math.random(),
			W.Plaster:Lerp(Color3.fromRGB(240,236,228), 0.4 + math.random() * 0.4))
	end
	for i = 1, 3 do
		local a = i * math.pi * 2 / 3 + math.random()
		put(Vector3.new(0.05, 0.025, 0.013), math.cos(a) * (r + 0.005), math.sin(a) * (r + 0.005), a + math.pi/2, Color3.fromRGB(60,52,44))
	end
	-- hairline cracks running out from the hole
	for i = 1, math.random(2, big and 4 or 3) do
		local a = math.random() * math.pi * 2
		local len = 0.12 + math.random() * (big and 0.45 or 0.3)
		local d = r + len / 2
		put(Vector3.new(len, 0.012, 0.011), math.cos(a) * d, math.sin(a) * d, a, Color3.fromRGB(110,100,86))
	end
	while #data.marks > W.MaxMarks do
		local m = table.remove(data.marks, 1); m.part:Destroy()
	end
end

-- punch hole rim: short, jagged lath splinters poking inward from the hole's edge on one face, so the hole
-- reads as broken wood without anything spreading out over the plaster around it
local function punchRim(data, u, v, r, side)
	local W = D.WALL
	local T = data.thick / 2 - 0.02
	local n = 7
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + math.random() * 0.5
		local len = 0.04 + math.random() * 0.05
		local d = r - len / 2 + 0.01 -- starts at the edge, points into the hole
		local p = Instance.new("Part")
		p.Name = "Chip"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Size = Vector3.new(len, 0.02 + math.random() * 0.02, 0.03); p.Material = Enum.Material.Wood
		p.Color = W.Lath:Lerp(Color3.fromRGB(70,50,32), math.random() * 0.5)
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		local at = data.uA * (u + math.cos(a) * d) + data.vA * (v + math.sin(a) * d) + data.tA * (side * T)
		local dir = math.cos(a) * data.uA + math.sin(a) * data.vA
		p.CFrame = data.cf * CFrame.fromMatrix(at, dir, data.tA:Cross(dir)) * CFrame.Angles(0, 0, (math.random() - 0.5) * 0.6)
		p.Parent = data.decor
		table.insert(data.marks, {part = p, u = u, v = v})
	end
	while #data.marks > W.MaxMarks do
		local m = table.remove(data.marks, 1); m.part:Destroy()
	end
end

-- Bullets on soft walls: each one leaves a small hole in the plaster on both sides (entry + wider exit)
-- with a chipped ring and cracks; the lath behind only goes once enough hits wear one spot (D.SOFT).
local function softBullet(data, pos, push)
	local S, W = D.SOFT, D.WALL
	build(data)
	local lp = data.cf:PointToObjectSpace(pos)
	local u, v = lp:Dot(data.uA), lp:Dot(data.vA)
	local tW = data.cf:VectorToWorldSpace(data.tA)
	local dirT = ((push or Vector3.zero):Dot(tW) >= 0) and 1 or -1 -- direction the bullet travels along tA
	local fx = sfx(pos, D.SOFT_HIT_OPTIONS[D.SoftHit] or D.SOFT_HIT_OPTIONS[0])
	local color = data.floor and data.baseColor or W.Plaster
	dust(fx, color, 5, 0.3, 4)
	local exitPos = data.cf:PointToWorldSpace(data.uA * u + data.vA * v + data.tA * (dirT * data.thick / 2))
	dust(sfx(exitPos), color, 4, 0.3, 5)
	if data.floor then
		splinters(CFrame.new(pos), color, 2, -push)
		splinters(CFrame.new(exitPos), color, 2, push)
		local mk = Instance.new("Part")
		mk.Name = "BulletMark"; mk.Anchored = true; mk.CanCollide = false; mk.CanQuery = false; mk.CanTouch = false; mk.CastShadow = false
		mk.Size = Vector3.new(0.09, 0.09, 0.02); mk.Color = Color3.fromRGB(35,26,18); mk.Material = Enum.Material.SmoothPlastic
		local onFace = data.uA * u + data.vA * v + data.tA * -dirT * (data.thick / 2 + 0.01)
		mk.CFrame = CFrame.lookAt(data.cf:PointToWorldSpace(onFace), data.cf:PointToWorldSpace(onFace - data.tA * dirT))
		mk.Parent = data.decor
		table.insert(data.marks, {part = mk, u = u, v = v})
	else
		local r = W.BulletSkinHole * (0.85 + math.random() * 0.3)
		for _, L in ipairs(data.layers) do
			if L.kind == "skin" then
				local rr = (L.side == dirT) and r * 1.3 or r -- exit side spalls wider
				for _, col in ipairs(L.cols) do
					local dc = math.max(0, math.abs(col.c - u) - col.w / 2)
					if dc < rr then
						local half = math.sqrt(rr * rr - dc * dc) * (0.75 + math.random() * 0.5)
						cut(data, L, col, v - half, v + half, L.side == dirT and push or -push, 1)
					end
				end
			end
		end
		dropMarks(data, u, v, r * 1.3)
		holeDecor(data, u, v, r, -dirT, false)
		holeDecor(data, u, v, r * 1.3, dirT, true)
		-- a couple of lath splinters out of the exit hole
		splinters(CFrame.new(exitPos), W.Lath, 2, push)
		setIntegrity(data)
	end
	data.wear = data.wear or {}
	local best
	for _, w in ipairs(data.wear) do
		if (Vector2.new(w.u, w.v) - Vector2.new(u, v)).Magnitude <= S.WearRadius then best = w; break end
	end
	if not best then best = {u = u, v = v, n = 0}; table.insert(data.wear, best) end
	best.n += 1
	best.u += (u - best.u) / best.n; best.v += (v - best.v) / best.n
	if best.n >= S.BulletsPerHole then
		table.remove(data.wear, table.find(data.wear, best))
		hole(data, data.cf:PointToWorldSpace(data.uA * best.u + data.vA * best.v), S.BulletHole, push)
	end
end

-- Reinforcing a damaged panel patches it: the layers go, the original panel comes back solid.
function D.Repair(part)
	local data = panels[part]
	if not data then return end
	panels[part] = nil
	if data.folder then data.folder:Destroy() end
	if data.built then part.Transparency = part:GetAttribute("OrigTransparency") or 0 end
	part.CanCollide = true; part.CanQuery = true; part.CanTouch = true
	part:SetAttribute("Fractured", nil); part:SetAttribute("Integrity", nil)
end
D.StyleSoft = D.Prepare -- old name

local function isSoft(p) return (p:GetAttribute("SoftPanel") or p:GetAttribute("SoftFloor")) and not p:GetAttribute("Hatch") end

-- kind: "bullet" | "melee". Returns true if the hit was on something breakable (for penetration).

function D.Damage(part, pos, kind, dir)
	if not part or not part.Parent then return false end
	if isProtected(part) then D.spark(pos); return false end
	local push = dir or Vector3.zero
	if part:GetAttribute("Glass") then breakWhole(part, push); return true end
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
		if kind == "melee" then
			local hp = (part:GetAttribute("HP") or 3) - 1
			if hp <= 0 then breakWhole(part, push) else part:SetAttribute("HP", hp) end
		else D.spark(pos) end
		return false
	end
	local data
	local info = plankOf[part]
	if info then data = info.data
	elseif isSoft(part) then data = build(D.Prepare(part)) end
	if data then
		if isProtected(data.panel) then D.spark(pos); return false end
		if kind == "melee" then
			local fx = sfx(pos, "WallPunch")
			dust(fx, data.floor and D.WOOD or D.WALL.Plaster, 18, 0.5, 6)
			hole(data, pos, MELEE_HOLE, push, nil, nil, MELEE_HOLE * 0.6)
			if not data.floor then
				local lp = data.cf:PointToObjectSpace(pos)
				local dirT = (push:Dot(data.cf:VectorToWorldSpace(data.tA)) >= 0) and 1 or -1
				-- no chipped-plaster flakes or hairline cracks (Mark): just torn wood at the rim on both faces
				punchRim(data, lp:Dot(data.uA), lp:Dot(data.vA), MELEE_HOLE, -dirT)
				punchRim(data, lp:Dot(data.uA), lp:Dot(data.vA), MELEE_HOLE * 1.1, dirT)
				chunks(CFrame.new(pos), D.WALL.Plaster, 8, push)
			end
		else
			softBullet(data, pos, push)
		end
		return true
	end
	return false
end

-- opts.noHatch: grenades don't open hatches (charges do)
function D.Blast(pos, radius, opts)
	local hit = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius)) do
		if p.Parent and not isProtected(p) then
			local info = plankOf[p]
			if info then hit[info.data] = true
			elseif isSoft(p) then hit[D.Prepare(p)] = true
			elseif p:GetAttribute("BarricadePlank") then D.HurtPlank(p, math.huge, (p.Position - pos).Unit)
			elseif p:GetAttribute("Glass") or p:GetAttribute("Barricade") or (p:GetAttribute("Hatch") and not (opts and opts.noHatch)) then
				breakWhole(p, (p.Position - pos).Unit)
			end
		end
	end
	for data in pairs(hit) do
		if not isProtected(data.panel) then
			local push = (data.cf.Position - pos).Unit
			-- skins + lath go in the full radius; the studs only close to the charge
			hole(data, pos, radius, push, CUT_SOFT, true)
			hole(data, pos, radius * 0.55, push, {stud = true}, true)
			if not data.floor then dust(sfx(pos), D.WALL.Plaster, 30, 1, 10); chunks(CFrame.new(pos), D.WALL.Plaster, 14, push) end
		end
	end
	-- people
	local seen = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius * 2)) do
		local m = p:FindFirstAncestorOfClass("Model")
		local h = m and m:FindFirstChildOfClass("Humanoid")
		if h and not seen[h] then
			seen[h] = true
			local root = m:FindFirstChild("HumanoidRootPart") or p
			local d = (root.Position - pos).Magnitude
			h:TakeDamage(math.max(0, 120 * (1 - d / (radius * 2))))
		end
	end
	local e = Instance.new("Explosion")
	e.Position = pos; e.BlastRadius = 0; e.BlastPressure = 0; e.DestroyJointRadiusPercent = 0
	e.Parent = workspace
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
local function segOfRow(row, planks) return math.clamp(math.ceil(row / (planks / 3) - 1e-6), 1, 3) end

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
		local d = Vector2.new(1, sgn).Unit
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
local function paintSlat(p, design, yOff, ph, W, rng, face)
	local g = Instance.new("SurfaceGui")
	g.Name = "Paint"; g.Face = face or Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = PPS_PAINT
	g.LightInfluence = 1; g.ClipsDescendants = true
	local y0, y1 = -yOff - ph / 2, -yOff + ph / 2 -- the slat's band in mark coordinates
	local count = 0
	local function rect(x0, x1, ya, yb, col, tr)
		x0, x1 = math.max(x0, -W / 2), math.min(x1, W / 2)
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
	-- doorways leave one slat-height open along the bottom (drones / grenades); windows go all the way down
	local gap = slot:GetAttribute("DoorSlot") and 1 or 0
	local pitch = H / (B.Planks + gap)
	local bottom = centre - vW * (H/2) + vW * (pitch * gap)
	local m = Instance.new("Model"); m.Name = "Barricade"
	m:SetAttribute("Up", vW); m:SetAttribute("MeleeHits", 0)
	m:SetAttribute("Top", centre + vW * (H/2)); m:SetAttribute("Bottom", bottom)
	m:SetAttribute("U", uW); m:SetAttribute("T", tW); m:SetAttribute("W", W); m:SetAttribute("Pitch", pitch)
	m:SetAttribute("Door", gap == 1); m:SetAttribute("Floor", centre - vW * (H/2))
	local rng = Random.new()
	local h0, s0, v0 = B.Color:ToHSV()
	local areaH = pitch * B.Planks
	local markS = math.min(W * B.MarkSize, areaH * 0.75) -- X size: about half the width on a doorway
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
		seamSlat(p)
		-- the part of the X that crosses this slat
		local yOff = markY - pitch * (i - 0.5) -- mark centre relative to this slat's centre
		if -yOff + ph / 2 >= dBot and -yOff - ph / 2 <= dTop then -- the X on both faces (only rails/bolts are one-sided)
			paintSlat(p, design, yOff, ph, W, rng, Enum.NormalId.Back)
			paintSlat(p, design, yOff, ph, W, rng, Enum.NormalId.Front)
		end
		-- rails, bolts, joints, pegs (builder's side only)
		local seg = segOfRow(row, B.Planks)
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
			local last = math.floor(B.Planks / 3 + 0.5)
			if row % last == 0 and row < B.Planks then -- joint plate where two rail segments meet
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
	return top - vW * (h * (seg - 0.5) / 3) + uW * sx * ((W - 0.3) / 2 - 0.17) + tW * (B.Thick / 2 + B.RailT + 0.05)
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

function D.HitBarricade(part, pos, kind, push)
	local B = D.BARRICADE
	local m = part.Parent
	local up = m:GetAttribute("Up") or Vector3.yAxis
	if kind == "melee" then
		local fx = sfx(pos, "BarricadeMelee"); dust(fx, Color3.fromRGB(170,150,110), 14, 0.6, 8)
		splinters(CFrame.new(pos), B.Color, 6, push)
		local hits = (m:GetAttribute("MeleeHits") or 0) + 1
		m:SetAttribute("MeleeHits", hits)
		if hits >= B.MeleeHitsToClear then
			for _, pl in ipairs(planksOf(m)) do D.HurtPlank(pl, math.huge, push) end
			return
		end
		-- the slat you hit plus its nearest neighbour toward the hit
		local list = planksOf(m)
		table.sort(list, function(a, b) return math.abs((a.Position - pos):Dot(up)) < math.abs((b.Position - pos):Dot(up)) end)
		for i = 1, math.min(B.MeleeSlats, #list) do D.HurtPlank(list[i], math.huge, push) end
		return
	end
	local fx = sfx(pos, "BarricadeBullet")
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
-- Our own design: dark ribbed steel sheet, red clamp plates with bolt discs,
-- and a hydraulic bar across the middle that extends and locks when the hold finishes.
local TweenService = game:GetService("TweenService")
local STEEL = Color3.fromRGB(44,48,52)
local RED = Color3.fromRGB(150,38,34)
local BRASS = Color3.fromRGB(196,140,52)

-- Where the plate goes. Returns final CFrame (local +Z points away from the wall, toward the reinforcer), width, height, isHatch
function D.PlateFrame(part, fromPos)
	local cf, s = part.CFrame, part.Size
	if part:GetAttribute("Hatch") then
		-- hatch: plate sits underneath, facing down
		local pos = part.Position - Vector3.yAxis * (s.Y/2 + 0.05)
		return CFrame.fromMatrix(pos, cf.RightVector, -cf.LookVector, -Vector3.yAxis), s.X, s.Z, true
	end
	-- walls are built with thickness on local Z
	local n = cf.LookVector
	if (fromPos - part.Position):Dot(n) < 0 then n = -n end
	local right = Vector3.yAxis:Cross(n).Unit
	local pos = part.Position + n * (s.Z/2 + 0.05)
	return CFrame.fromMatrix(pos, right, Vector3.yAxis, n), s.X, s.Y, false
end

local function mk(model, name, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.CanCollide = false; p.CastShadow = true
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.Metal
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Reinforced", true)
	p.Parent = model
	return p
end

-- Builds the plate at the origin. Every part stores its plate-local CFrame in attribute "L";
-- moving parts (lever, rod) carry a Role. D.Pose places everything for a hold progress k (0..1).
local function piece(m, name, size, L, color, mat, shape, role)
	local p = mk(m, name, size, L, color, mat, shape)
	p:SetAttribute("L", L)
	if role then p:SetAttribute("Role", role) end
	return p
end
-- tall parts are cut into <=1 stud pieces so the plate can slide up out of the floor cleanly
local function vsplit(m, name, size, L, color, mat)
	local n = math.max(1, math.ceil(size.Y / 0.5 - 1e-6))
	local seg = size.Y / n
	for i = 0, n - 1 do
		piece(m, name, Vector3.new(size.X, seg, size.Z), L * CFrame.new(0, -size.Y/2 + seg*(i + 0.5), 0), color, mat)
	end
end
local DISC = CFrame.Angles(0, math.rad(90), 0) -- cylinder facing the viewer

function D.BuildPlate(w, h)
	local m = Instance.new("Model"); m.Name = "Reinforcement"
	vsplit(m, "Sheet", Vector3.new(w, h, 0.14), CFrame.new(0, 0, 0.07), STEEL, Enum.Material.DiamondPlate)
	-- horizontal corrugation ribs
	local ribs = math.floor(h / 0.5)
	for i = 0, ribs - 1 do
		local y = -h/2 + 0.25 + i * (h - 0.5) / math.max(1, ribs - 1)
		piece(m, "Rib", Vector3.new(w - 0.08, 0.2, 0.14), CFrame.new(0, y, 0.18), Color3.fromRGB(82,88,94), Enum.Material.Metal)
	end
	-- red clamp plates with bolts, staggered; middle band left clear for the jack
	local rows = math.max(2, math.floor(h / 1.6))
	for r = 0, rows - 1 do
		local y = -h/2 + 0.8 + r * (h - 1.6) / math.max(1, rows - 1)
		if math.abs(y) > 0.9 then
			local cols = math.max(2, math.floor(w / 2.2))
			for c2 = 0, cols - 1 do
				local x = -w/2 + 0.8 + c2 * (w - 1.6) / math.max(1, cols - 1) + ((r % 2 == 0) and 0.35 or -0.35)
				x = math.clamp(x, -w/2 + 0.6, w/2 - 0.6)
				piece(m, "Clamp", Vector3.new(1.0, 0.42, 0.1), CFrame.new(x, y, 0.33), RED, Enum.Material.Metal)
				piece(m, "Clamp", Vector3.new(0.7, 0.3, 0.1), CFrame.new(x, y + 0.3, 0.33), RED, Enum.Material.Metal)
				for _, bx in ipairs({-0.42, 0.42}) do
					piece(m, "Bolt", Vector3.new(0.08, 0.16, 0.16), CFrame.new(x + bx, y, 0.42) * DISC, Color3.fromRGB(40,40,42), Enum.Material.Metal, Enum.PartType.Cylinder)
				end
			end
		end
	end
	-- red edge rails
	for _, x in ipairs({-w/2 + 0.12, w/2 - 0.12}) do
		vsplit(m, "Rail", Vector3.new(0.24, h, 0.3), CFrame.new(x, 0, 0.22), RED, Enum.Material.Metal)
	end
	-- red top and bottom edges (the top edge is what you see rising first)
	piece(m, "Rail", Vector3.new(w, 0.3, 0.3), CFrame.new(0, h/2 - 0.15, 0.22), RED, Enum.Material.Metal)
	piece(m, "Rail", Vector3.new(w, 0.3, 0.3), CFrame.new(0, -h/2 + 0.15, 0.22), RED, Enum.Material.Metal)
	-- hydraulic jack across the middle: left mount, housing, brass collar, hub with lever, rod extends right
	local x0 = -w/2 + 0.4
	local hubX = math.min(w/2 - 1.6, 0.55)
	piece(m, "Mount", Vector3.new(0.14, 0.75, 0.75), CFrame.new(x0, 0, 0.5) * DISC, Color3.fromRGB(105,105,100), Enum.Material.Metal, Enum.PartType.Cylinder)
	local hEnd = hubX - 0.75
	piece(m, "Housing", Vector3.new(hEnd - x0, 0.42, 0.42), CFrame.new((x0 + hEnd)/2, 0, 0.55), Color3.fromRGB(165,160,145), Enum.Material.Metal, Enum.PartType.Cylinder)
	piece(m, "Collar", Vector3.new(0.2, 0.52, 0.52), CFrame.new(hEnd, 0, 0.55), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
	piece(m, "Hub", Vector3.new(1.1, 0.62, 0.5), CFrame.new(hubX - 0.15, 0, 0.55), Color3.fromRGB(64,66,60), Enum.Material.Metal)
	piece(m, "HubCap", Vector3.new(0.12, 0.5, 0.5), CFrame.new(hubX, 0, 0.86) * DISC, RED, Enum.Material.Metal, Enum.PartType.Cylinder)
	-- lever (swings on the hub cap)
	piece(m, "Lever", Vector3.new(2.6, 0.16, 0.16), CFrame.new(), RED, Enum.Material.Metal, nil, "Lever"):SetAttribute("Off", 1.35)
	piece(m, "LeverSleeve", Vector3.new(0.8, 0.24, 0.24), CFrame.new(), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder, "Lever"):SetAttribute("Off", 0.5)
	-- rod + right mount
	piece(m, "Rod", Vector3.new(0.3, 0.24, 0.24), CFrame.new(), Color3.fromRGB(195,195,200), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, "Rod")
	piece(m, "RodTip", Vector3.new(0.14, 0.75, 0.75), CFrame.new(), Color3.fromRGB(105,105,100), Enum.Material.Metal, Enum.PartType.Cylinder, "RodTip")
	m:SetAttribute("Pivot", Vector3.new(hubX, 0, 0.92))
	m:SetAttribute("RodStart", hubX + 0.4)
	m:SetAttribute("RodFull", (w/2 - 0.4) - (hubX + 0.4))
	return m
end

-- Timeline (5 s hold, seconds = k * 5), Siege-style and deliberate:
--   0.0-1.2s  carried in front of you, folded down (compressed), leaning back toward you, gentle sway
--   1.2-1.6s  pressed flat against the wall
--   1.6-2.6s  lifted into place: it extends up and down to full height (slow ease-out)
--   2.6-3.6s  hands work the jack
--   3.6-4.6s  lever pushed up from ~20 deg to vertical, rod extends to the far edge
--   4.6-5.0s  hold; locks on completion
-- The plate is visible the whole time. Model attribute "Carry" = how far from the wall it starts (studs).
local FOLD = 0.3
local function sm(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
function D.Pose(m, cf, w, h, isHatch, k)
	local T = k * 5
	local base, f = nil, 1
	if isHatch then
		local s = math.clamp((T - 1.2) / 1.4, 0, 1); s = 1 - (1 - s)^3
		base = cf * CFrame.new(0, 0, 3 * (1 - s))
	else
		local carry = m:GetAttribute("Carry") or 2
		local press = sm((T - 1.2) / 0.4)
		local ext = math.clamp((T - 1.6) / 1.0, 0, 1); ext = 1 - (1 - ext)^3
		f = FOLD + (1 - FOLD) * ext
		local carried = 1 - press
		local approach = sm(T / 1.2)
		local dz = (carry + 0.6 - (carry + 0.1) * approach) * carried -- walks in to 0.5 from the wall, then pressed flat
		local yOff = (-h/2 + 1.6) * (1 - ext) + math.sin(T * 7) * 0.06 * carried
		local tilt = math.rad(10) * carried
		base = cf * CFrame.new(0, yOff, dz) * CFrame.Angles(tilt, 0, 0)
	end
	local lv = math.clamp((k - 0.72) / 0.2, 0, 1); lv = lv * lv * (3 - 2 * lv)
	local theta = math.rad(20 + 70 * lv)
	local pivot = m:GetAttribute("Pivot")
	local rodStart, rodFull = m:GetAttribute("RodStart"), m:GetAttribute("RodFull")
	local rodLen = 0.3 + (rodFull - 0.3) * lv
	local floorY = cf.Position.Y - h/2
	local parts, cfs = {}, {}
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local L = p:GetAttribute("L")
			if f ~= 1 then L = CFrame.new(L.X, L.Y * f, L.Z) * L.Rotation end
			local role = p:GetAttribute("Role")
			if role == "Lever" then
				L = CFrame.new(pivot) * CFrame.Angles(0, 0, theta) * CFrame.new(p:GetAttribute("Off"), 0, 0)
			elseif role == "Rod" then
				L = CFrame.new(rodStart + rodLen/2, 0, 0.55)
				p.Size = Vector3.new(rodLen, p.Size.Y, p.Size.Z)
			elseif role == "RodTip" then
				L = CFrame.new(rodStart + rodLen, 0, 0.5) * DISC
			end
			local wcf = base * L
			table.insert(parts, p); table.insert(cfs, wcf)
			if not isHatch then p.Transparency = (wcf.Position.Y < floorY) and 1 or 0 end
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Attacker side: pale plywood skin over the wall with a grid of four-point star bolt heads.
local PLY = Color3.fromRGB(236,210,158)
local BOLT = Color3.fromRGB(78,58,42)
function D.BuildFarSide(m, part, cf, w, h)
	local t = part:GetAttribute("Hatch") and part.Size.Y or part.Size.Z
	local pos = cf.Position - cf.ZVector * (t + 0.1)
	local far = CFrame.fromMatrix(pos, -cf.XVector, cf.YVector, -cf.ZVector)
	local skin = mk(m, "Plywood", Vector3.new(w, h, 0.05), far * CFrame.new(0, 0, 0.025), PLY, Enum.Material.Wood)
	skin.CanCollide = false
	-- sparse, slightly irregular scatter (~2.3 studs apart), same pattern every time for the same wall
	local p0 = part.Position
	local rng = Random.new(math.floor(p0.X * 7 + p0.Y * 13 + p0.Z * 17))
	local cols = math.max(2, math.floor(w / 2.3))
	local rows = math.max(2, math.floor(h / 2.0))
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local x = -w/2 + w * (c + 0.5) / cols + ((r % 2 == 0) and -0.45 or 0.45) + rng:NextNumber(-0.35, 0.35)
			local y = -h/2 + h * (r + 0.5) / rows + rng:NextNumber(-0.4, 0.4)
			if math.abs(x) < w/2 - 0.35 and math.abs(y) < h/2 - 0.35 then
				local base = far * CFrame.new(x, y, 0.07)
				-- four-point star: two thin crossed spikes + a small diamond centre
				mk(m, "BoltStar", Vector3.new(0.5, 0.07, 0.04), base, BOLT, Enum.Material.Metal)
				mk(m, "BoltStar", Vector3.new(0.07, 0.5, 0.04), base, BOLT, Enum.Material.Metal)
				mk(m, "BoltStar", Vector3.new(0.16, 0.16, 0.05), base * CFrame.Angles(0, 0, math.rad(45)), BOLT, Enum.Material.Metal)
			end
		end
	end
end

-- Lock the plate in: final pose, solid, bolts through to the other side.
function D.LockPlate(m, cf, part, w, h)
	local isHatch = part and part:GetAttribute("Hatch") or false
	D.Pose(m, cf, w, h, isHatch, 1)
	for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") then p.Transparency = 0; p.CanCollide = (p.Name == "Sheet") end end
	if part and w then D.BuildFarSide(m, part, cf, w, h) end
end

-- Start pose for an animated hold.
function D.PlateStart(m, cf, w, h, isHatch)
	D.Pose(m, cf, w, h, isHatch, 0)
end

-- Instant reinforce (no animation), kept for scripts/tests.
function D.Reinforce(part, fromPos)
	if not part.Parent or part:GetAttribute("Reinforced") then return false end
	local cf, w, h = D.PlateFrame(part, fromPos)
	D.Repair(part)
	local m = D.BuildPlate(w, h)
	m.Parent = part.Parent
	D.LockPlate(m, cf, part, w, h)
	D.Attach(part, m)
	return true
end

function D.Attach(part, m)
	part:SetAttribute("Reinforced", true)
	part.AncestryChanged:Connect(function() if not part.Parent then m:Destroy() end end)
end

return D

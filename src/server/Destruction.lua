-- Destruction rules for the mechanics test range.
-- SoftPanel / SoftFloor: wooden panels built from narrow vertical planks (slight colour variation, wood grain).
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
local MELEE_HOLE = 0.4   -- melee punch hole radius (~0.8 studs across)
local WOOD = Color3.fromRGB(176,142,98)
local panels = {}                               -- hidden panel part -> plank data
local plankOf = setmetatable({}, {__mode = "k"}) -- plank part -> {data, col}
D.WOOD = WOOD

-- ===== barricade tuning =====
-- 12 solid green slats with a yellow X, one slat-height open along the bottom (drones / grenades pass).
-- A bullet does Bullet to the slat it hits and Splash to the slats either side: ~20 well-spread AR hits
-- clear it, while hammering one spot only breaks that slat. Melee: each hit breaks MeleeSlats slats,
-- and hit number MeleeHitsToClear smashes whatever is left.
D.BARRICADE = {Planks = 12, PlankHP = 100, Bullet = 55, Splash = 12, MeleeSlats = 2, MeleeHitsToClear = 3,
	Thick = 0.22, Color = Color3.fromRGB(74,98,64), Paint = Color3.fromRGB(205,160,45), Stroke = 0.26, MarkSize = 0.36}
-- barricading timeline in seconds (MechanicsServer hold = Done): roll up, unroll, then 4 staples over ~2 s
D.BARRICADE_TIME = {Up = 0.25, Down = 1.25, Staples = {1.45, 1.95, 2.45, 2.95}, Done = 3.3}
-- Soft walls: bullets wear an area down; SoftBulletsPerHole hits within SoftWearRadius studs
-- of each other punch a small hole (SoftBulletHole radius). Melee still punches straight through.
D.SOFT = {BulletsPerHole = 20, WearRadius = 0.5, BulletHole = 0.3}

-- impact effects + sounds (free Creator Store audio)
local SFX = {MeleeWood = 126645609816652, BulletWood = 131036980739699}
-- Candidate soft-wall BULLET impact sounds for Mark to choose from (Settings -> Sound has preview buttons
-- that also switch the one used in game). Option 0 is the current one until Mark picks.
-- Keep this list in the same order as SOFT_HIT in Settings.client.lua.
D.SOFT_HIT_OPTIONS = {
	[0] = {id = 131036980739699, pitch = 1.0, vol = 0.5},  -- current (wood_solid_impact_bullet5)
	{id = 79898560742269, pitch = 1.0, vol = 0.5},          -- 1: wood impact, dry knock
	{id = 100725736694571, pitch = 1.0, vol = 0.5},         -- 2: wood impact, heavier
	{id = 93187250058836, pitch = 1.0, vol = 0.45},         -- 3: generic bullet hit, sharp
	{id = 6962153997, pitch = 0.85, vol = 0.4},             -- 4: bullet hit (concrete set), pitched down, crack + debris
	{id = 126645609816652, pitch = 1.7, vol = 0.3},         -- 5: small splintering crack
}
D.SoftHit = 0
local function sfx(pos, id, vol, pitch)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1
	a.Size = Vector3.new(0.1,0.1,0.1); a.Position = pos; a.Parent = workspace
	local snd = Instance.new("Sound"); snd.SoundId = "rbxassetid://" .. id; snd.Volume = vol or 1
	snd.PlaybackSpeed = (pitch or 1) * (0.92 + math.random() * 0.16)
	snd.RollOffMinDistance = 6; snd.RollOffMaxDistance = 80; snd.Parent = a; snd:Play()
	Debris:AddItem(a, 3)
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

-- Collision groups for thrown grenades/flashbangs (Grenade.GROUP): a doorway barricade's player Blocker
-- leaves its bottom gap a hair too low for a rolling grenade, so projectiles ignore it and hit a separate
-- ProjectileBlocker that only starts a little higher (covering the slats). Window barricades keep one
-- Blocker down to the sill that everything hits.
do
	local PS = game:GetService("PhysicsService")
	for _, g in ipairs({"Projectile", "BarricadeBlocker", "ProjectileBlocker"}) do
		if not PS:IsCollisionGroupRegistered(g) then PS:RegisterCollisionGroup(g) end
	end
	PS:CollisionGroupSetCollidable("Projectile", "BarricadeBlocker", false)
	PS:CollisionGroupSetCollidable("ProjectileBlocker", "Default", false)
	PS:CollisionGroupSetCollidable("ProjectileBlocker", "BarricadeBlocker", false)
	PS:CollisionGroupSetCollidable("ProjectileBlocker", "Projectile", true)
end
D.PROJECTILE_GAP = 0.75 -- studs of clear space under a doorway barricade for grenades (the slat gap is ~0.5)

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

-- thin wood splinters instead of blocks
local function splinters(cf, color, n, push)
	for i = 1, n do
		local b = Instance.new("Part")
		b.Size = Vector3.new(0.06 + math.random()*0.06, 0.06, 0.25 + math.random()*0.5)
		b.CFrame = cf * CFrame.new((math.random()-0.5)*0.3, (math.random()-0.5)*0.3, 0)
			* CFrame.Angles(math.random()*6.28, math.random()*6.28, math.random()*6.28)
		b.Color = color:Lerp(Color3.fromRGB(230,205,160), math.random()*0.5); b.Material = Enum.Material.Wood
		-- non-colliding: CanQuery only switches off when CanCollide is off, and colliding splinters soaked up bullets
		b.CanCollide = false; b.CanQuery = false; b.CanTouch = false; b.Massless = true; b.CastShadow = false
		b.Parent = workspace
		b.AssemblyLinearVelocity = (push or Vector3.zero) * (6 + math.random()*10) + Vector3.new((math.random()-0.5)*4, 3 + math.random()*4, (math.random()-0.5)*4)
		b.AssemblyAngularVelocity = Vector3.new(math.random()-0.5, math.random()-0.5, math.random()-0.5) * 20
		Debris:AddItem(b, 1 + math.random() * 0.6)
	end
end

-- ===== plank panels =====
local AX = {X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis}

local function makeSeg(data, col, a, b)
	local len = b - a
	local s = Instance.new("Part")
	s.Name = "Plank"; s.Anchored = true
	-- part X runs along the plank so the wood grain follows its length
	s.Size = Vector3.new(len, col.w - 0.002, data.thick)
	s.CFrame = data.cf * CFrame.fromMatrix(data.uA * col.u + data.vA * (a + b) / 2, data.vA, data.uA)
	s.Color = col.color; s.Material = data.mat
	s.TopSurface = Enum.SurfaceType.Smooth; s.BottomSurface = Enum.SurfaceType.Smooth
	s:SetAttribute("Plank", true)
	s.Parent = data.folder
	plankOf[s] = {data = data, col = col}
	return {a = a, b = b, part = s}
end

-- Swap a soft panel for planks. The panel itself is hidden but kept (it carries the reinforce prompt).
function D.Prepare(part)
	if panels[part] then return panels[part] end
	if part:GetAttribute("SoftPanel") then part.Material = Enum.Material.Wood; part.Color = WOOD end
	local s = part.Size
	local dims = {X = s.X, Y = s.Y, Z = s.Z}
	local thin = "X"
	for _, k in ipairs({"Y","Z"}) do if dims[k] < dims[thin] then thin = k end end
	local others = {}
	for _, k in ipairs({"X","Y","Z"}) do if k ~= thin then table.insert(others, k) end end
	-- planks run along the most vertical axis (walls), or the longer one (floors)
	local cf = part.CFrame
	local function up(k) return math.abs(cf:VectorToWorldSpace(AX[k]).Y) end
	local vk, uk = others[1], others[2]
	if up(others[2]) > up(others[1]) + 0.1 or (math.abs(up(others[1]) - up(others[2])) <= 0.1 and dims[others[2]] > dims[others[1]]) then
		vk, uk = others[2], others[1]
	end
	local folder = Instance.new("Folder"); folder.Name = part.Name .. "_Planks"
	local data = {panel = part, folder = folder, cf = cf, uA = AX[uk], vA = AX[vk], tA = AX[thin],
		SU = dims[uk], SV = dims[vk], thick = dims[thin], mat = part.Material, cols = {}, removed = 0}
	local n = math.max(1, math.round(data.SU / PLANK))
	local w = data.SU / n
	local h, sat, v = part.Color:ToHSV()
	local rng = Random.new(math.floor(cf.Position.X * 7 + cf.Position.Z * 13))
	for i = 1, n do
		local col = {u = -data.SU/2 + w * (i - 0.5), w = w,
			color = Color3.fromHSV(h, math.clamp(sat * rng:NextNumber(0.95, 1.05), 0, 1), math.clamp(v * rng:NextNumber(0.95, 1.03), 0, 1))}
		col.segs = {makeSeg(data, col, -data.SV/2, data.SV/2)}
		data.cols[i] = col
	end
	data.total = data.SU * data.SV
	folder.Parent = part.Parent
	part:SetAttribute("OrigTransparency", part.Transparency)
	part.Transparency = 1; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
	part:SetAttribute("Fractured", true); part:SetAttribute("Integrity", 1)
	panels[part] = data
	part.AncestryChanged:Connect(function() if not part.Parent then folder:Destroy(); panels[part] = nil end end)
	return data
end
D.fracture = D.Prepare -- old name

-- cut [r0, r1] (along the plank) out of one plank column
local function cut(data, col, r0, r1, push)
	local keep = {}
	for _, seg in ipairs(col.segs) do
		if seg.b <= r0 or seg.a >= r1 or not seg.part.Parent then
			if seg.part.Parent then table.insert(keep, seg) end
		else
			local lo, hi = math.max(seg.a, r0), math.min(seg.b, r1)
			data.removed += (hi - lo) * col.w
			splinters(data.cf * CFrame.new(data.uA * col.u + data.vA * (lo + hi) / 2), col.color, math.clamp(math.ceil((hi - lo) * 3), 1, 4), push)
			seg.part:Destroy()
			if r0 - seg.a > 0.06 then table.insert(keep, makeSeg(data, col, seg.a, r0)) end
			if seg.b - r1 > 0.06 then table.insert(keep, makeSeg(data, col, r1, seg.b)) end
		end
	end
	col.segs = keep
end

local function segAt(col, v)
	for _, seg in ipairs(col.segs) do if v >= seg.a and v <= seg.b and seg.part.Parent then return seg end end
end

-- torn flap of wood left hanging on the hole's edge, bent away from the shot
local function flap(data, col, v, side, push)
	local seg = segAt(col, v); if not seg then return end
	local dirT = ((push or Vector3.zero):Dot(data.cf:VectorToWorldSpace(data.tA)) >= 0) and 1 or -1
	local len = 0.2 + math.random() * 0.3
	local f = Instance.new("Part")
	f.Name = "Flap"; f.Anchored = true; f.CanCollide = false; f.CanQuery = false; f.CanTouch = false; f.CastShadow = false
	f.Size = data.uA * (col.w * (0.6 + math.random() * 0.5)) + data.vA * len + data.tA * 0.05
	local axisU = data.uA
	local bend = math.rad(25 + math.random() * 40) * dirT * side
	f.CFrame = data.cf * CFrame.new(data.uA * col.u + data.vA * v + data.tA * (data.thick / 2 * dirT))
		* CFrame.fromAxisAngle(axisU, -bend) * CFrame.new(data.vA * (-side * len / 2))
	f.Color = col.color:Lerp(Color3.fromRGB(235,220,190), 0.45); f.Material = Enum.Material.Wood
	f.Parent = seg.part
end

-- punch a ragged hole of radius r around world position pos
local function hole(data, pos, r, push)
	local lp = data.cf:PointToObjectSpace(pos)
	local dt = math.abs(lp:Dot(data.tA))
	if dt >= r then return end
	r = math.sqrt(r * r - dt * dt)
	local cu, cv = lp:Dot(data.uA), lp:Dot(data.vA)
	for _, col in ipairs(data.cols) do
		local du = math.max(0, math.abs(col.u - cu) - col.w / 2)
		if du < r then
			local half = math.sqrt(r * r - du * du) * (0.7 + math.random() * 0.6)
			local r0, r1 = cv - half, cv + half
			cut(data, col, r0, r1, push)
			if math.random() < 0.45 then flap(data, col, r1 + 0.02, 1, push) end
			if math.random() < 0.45 then flap(data, col, r0 - 0.02, -1, push) end
		end
	end
	data.panel:SetAttribute("Integrity", math.clamp(1 - data.removed / data.total, 0, 1))
end

-- Bullets on soft walls: a dark bullet mark each hit; enough hits close together wear a small hole.
local function softBullet(data, seg, pos, push)
	local S = D.SOFT
	local lp = data.cf:PointToObjectSpace(pos)
	local u, v = lp:Dot(data.uA), lp:Dot(data.vA)
	local tW = data.cf:VectorToWorldSpace(data.tA)
	local face = ((push or Vector3.zero):Dot(tW) >= 0) and -1 or 1 -- the side the shot came from
	local o = D.SOFT_HIT_OPTIONS[D.SoftHit] or D.SOFT_HIT_OPTIONS[0]
	local fx = sfx(pos, o.id, o.vol, o.pitch)
	dust(fx, data.cols[1] and data.cols[1].color or D.WOOD, 3, 0.25, 4)
	splinters(CFrame.new(pos), data.cols[1] and data.cols[1].color or D.WOOD, 1, -push)
	if seg and seg.Parent then
		local mk = Instance.new("Part")
		mk.Name = "BulletMark"; mk.Anchored = true; mk.CanCollide = false; mk.CanQuery = false; mk.CanTouch = false; mk.CastShadow = false
		mk.Size = Vector3.new(0.09, 0.09, 0.02); mk.Color = Color3.fromRGB(35,26,18); mk.Material = Enum.Material.SmoothPlastic
		local onFace = data.uA * u + data.vA * v + data.tA * face * (data.thick / 2 + 0.01)
		mk.CFrame = CFrame.lookAt(data.cf:PointToWorldSpace(onFace), data.cf:PointToWorldSpace(onFace + data.tA * face))
		mk.Parent = seg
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

-- Reinforcing a damaged panel patches it: planks go, the original panel comes back solid.
function D.Repair(part)
	local data = panels[part]
	if not data then return end
	panels[part] = nil
	data.folder:Destroy()
	part.Transparency = part:GetAttribute("OrigTransparency") or 0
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
	-- the invisible Blocker is what bullets/melee actually hit first (a colliding part can't opt out of
	-- raycasts), so route it to the nearest slat; that's why barricades seemed indestructible
	if part.Name == "Blocker" and part.Parent and part.Parent.Name == "Barricade" then
		local best
		for _, c in ipairs(part.Parent:GetChildren()) do
			if c:GetAttribute("BarricadePlank") and (not best or (c.Position - pos).Magnitude < (best.Position - pos).Magnitude) then best = c end
		end
		if not best then return true end
		part = best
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
		if kind == "melee" then
			local hp = (part:GetAttribute("HP") or 3) - 1
			if hp <= 0 then breakWhole(part, push) else part:SetAttribute("HP", hp) end
		else D.spark(pos) end
		return false
	end
	local info = plankOf[part]
	if not info and isSoft(part) then
		D.Prepare(part)
		local seg
		for _, c in ipairs(panels[part].folder:GetChildren()) do
			if c:IsA("BasePart") and (not seg or (c.Position - pos).Magnitude < (seg.Position - pos).Magnitude) then seg = c end
		end
		info = seg and plankOf[seg]
		part = seg
	end
	if info then
		local data = info.data
		if isProtected(data.panel) then D.spark(pos); return false end
		if kind == "melee" then
			sfx(pos, SFX.MeleeWood, 0.8, 1.1); dust(sfx(pos, SFX.BulletWood, 0), D.WOOD, 10, 0.5, 6)
			hole(data, pos, MELEE_HOLE, push)
		else
			softBullet(data, part, pos, push)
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
		if not isProtected(data.panel) then hole(data, pos, radius, (data.cf.Position - pos).Unit) end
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
-- Solid green slats with a yellow X painted across them, one slat-height open along the bottom.
-- The slats don't collide; one invisible Blocker does, so the gaps can't be climbed like a ladder.
-- Built in three steps for the hold animation: BarricadeStart (hidden + roll), BarricadePose(k), BarricadeFinish.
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
	if uW:Cross(vW):Dot(tW) < 0 then uW = -uW end
	local centre = cf.Position + tW * (math.max(0, dims[thin] / 2 - B.Thick / 2))
	return centre, uW, vW, tW, dims[uk] + 0.3, dims[vk]
end

function D.BarricadeStart(slot, fromPos)
	local B = D.BARRICADE
	local centre, uW, vW, tW, W, H = frameFor(slot, fromPos)
	-- doorways leave one slat-height open along the bottom (drones / grenades); windows go all the way down
	local gap = slot:GetAttribute("DoorSlot") and 1 or 0
	local pitch = H / (B.Planks + gap)
	local bottom = centre - vW * (H/2) + vW * (pitch * gap)
	local m = Instance.new("Model"); m.Name = "Barricade"
	m:SetAttribute("Up", vW); m:SetAttribute("MeleeHits", 0)
	m:SetAttribute("Top", centre + vW * (H/2)); m:SetAttribute("Bottom", bottom)
	m:SetAttribute("U", uW); m:SetAttribute("T", tW); m:SetAttribute("W", W)
	m:SetAttribute("Door", gap == 1); m:SetAttribute("Floor", centre - vW * (H/2))
	local rng = Random.new()
	local h0, s0, v0 = B.Color:ToHSV()
	-- a smaller painted X in the middle (not corner to corner), built as 45-degree brush pieces per slat
	local areaH = pitch * B.Planks
	local markS = math.min(W, areaH) * B.MarkSize
	local markY = areaH / 2
	for i = 1, B.Planks do
		local p = Instance.new("Part")
		p.Name = "Plank"; p.Anchored = true; p.CanCollide = false; p.CanTouch = false
		p.Size = Vector3.new(W, pitch + 0.01, B.Thick) -- slight overlap: no see-through seams
		p.CFrame = CFrame.fromMatrix(bottom + vW * (pitch * (i - 0.5)), uW, vW)
		p.Color = Color3.fromHSV(h0, s0 * rng:NextNumber(0.85, 1.1), v0 * rng:NextNumber(0.78, 1.1)) -- visible individual slats
		p.Material = Enum.Material.Wood
		p:SetAttribute("BarricadePlank", true); p:SetAttribute("HP", B.PlankHP)
		-- yellow X: the piece of each 45-degree stroke that crosses this slat, on both faces
		local y = pitch * (i - 0.5) - markY
		if math.abs(y) <= markS / 2 + pitch * 0.3 then
			for _, sgn in ipairs({-1, 1}) do
				local x = sgn * y
				for _, face in ipairs({-1, 1}) do
					local c = Instance.new("Part")
					c.Name = "Paint"; c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
					c.Size = Vector3.new(B.Stroke * rng:NextNumber(0.85, 1.15), pitch * 1.414, 0.02)
					c.Color = B.Paint:Lerp(Color3.fromRGB(120,95,30), rng:NextNumber(0, 0.25)); c.Material = Enum.Material.SmoothPlastic
					c.Transparency = 0.1
					c.CFrame = p.CFrame * CFrame.new(x + rng:NextNumber(-0.03, 0.03), 0, face * (B.Thick/2 + 0.011)) * CFrame.Angles(0, 0, -sgn * math.rad(45))
					c.Parent = p
					if rng:NextNumber() < 0.25 and y < 0 then -- paint drip
						local d = c:Clone(); d.Name = "Paint"
						d.Size = Vector3.new(0.05, rng:NextNumber(0.2, 0.5), 0.02)
						d.CFrame = p.CFrame * CFrame.new(x + rng:NextNumber(-0.1, 0.1), -d.Size.Y / 2, face * (B.Thick/2 + 0.012))
						d.Parent = p
					end
				end
			end
		end
		for _, x in ipairs({-1, 1}) do -- staples at each end
			local n = Instance.new("Part")
			n.Name = "Staple"; n.Anchored = true; n.CanCollide = false; n.CanQuery = false; n.CanTouch = false; n.CastShadow = false
			n.Size = Vector3.new(0.05, 0.22, 0.03); n.Color = Color3.fromRGB(150,150,150); n.Material = Enum.Material.Metal
			n.CFrame = p.CFrame * CFrame.new(x * (W/2 - 0.12), 0, B.Thick/2 + 0.015)
			n.Parent = p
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

-- el = seconds into the hold (see D.BARRICADE_TIME): the roll comes up to the top, then unrolls down,
-- revealing slats behind it; after that come the staples (MechanicsServer plays those).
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
			local shown = (p.Position - y):Dot(vW) > -0.05 and d > 0
			local t = shown and 0 or 1
			p.Transparency = t; p.CanQuery = shown
			for _, c in ipairs(p:GetChildren()) do if c:IsA("BasePart") then c.Transparency = shown and (c.Name == "Paint" and 0.1 or 0) or 1 end end
		end
	end
end

function D.BarricadeFinish(m)
	D.BarricadePose(m, math.huge)
	local roll = m:FindFirstChild("Roll"); if roll then roll:Destroy() end
	local top, bottom, vW, uW, tW = m:GetAttribute("Top"), m:GetAttribute("Bottom"), m:GetAttribute("Up"), m:GetAttribute("U"), m:GetAttribute("T")
	local h = (top - bottom):Dot(vW)
	local blk = Instance.new("Part")
	blk.Name = "Blocker"; blk.Anchored = true; blk.Transparency = 1; blk.CanQuery = false; blk.CanTouch = false
	blk.Size = Vector3.new(m:GetAttribute("W"), h, D.BARRICADE.Thick)
	blk.CFrame = CFrame.fromMatrix(bottom + vW * (h/2), uW, vW)
	blk.Parent = m
	if m:GetAttribute("Door") then
		-- doorway: grenades/flashbangs ignore the player Blocker and hit this one instead, which leaves
		-- D.PROJECTILE_GAP studs open above the floor so they can roll under the slats
		blk.CollisionGroup = "BarricadeBlocker"
		local floor = m:GetAttribute("Floor") or bottom
		local pb0 = floor + vW * math.max(D.PROJECTILE_GAP, (bottom - floor):Dot(vW))
		local ph = (top - pb0):Dot(vW)
		if ph > 0.1 then
			local pb = blk:Clone(); pb.Name = "ProjectileBlocker"; pb.CollisionGroup = "ProjectileBlocker"
			pb.Size = Vector3.new(m:GetAttribute("W"), ph, D.BARRICADE.Thick)
			pb.CFrame = CFrame.fromMatrix(pb0 + vW * (ph/2), uW, vW)
			pb.Parent = m
		end
	end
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
		sfx(pos, SFX.MeleeWood, 1)
		local fx = sfx(pos, SFX.MeleeWood, 0); dust(fx, Color3.fromRGB(170,150,110), 14, 0.6, 8)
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
	local fx = sfx(pos, SFX.BulletWood, 0.6)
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
-- At 0 HP it splinters away; with no slats left the barricade (and its Blocker) is gone.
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

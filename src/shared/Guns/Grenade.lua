-- Frag grenade model (original, modelled after a classic olive "egg" frag: round body,
-- fuse head on top, spoon lever down one side, pull ring). Built from parts.
-- G.Build(anchored) -> model, list of {part, offsetCFrame from the body centre}
-- "Body" is the round collider; everything else is visual (non-colliding, massless).
-- Parts named "Spoon*" fly off when thrown, "Ring*" come off when the pin is pulled.

local G = {}
-- SIZE (Mark, Dec 21: smaller so they roll under doorway barricades). The models below are authored at the
-- old size (frag body radius 0.24) and G.Build scales every part - size and offset - by G.SCALE, for both the
-- held viewmodel and the thrown world model, frag and flash, part-built or Blender mesh. G.RADIUS is the
-- thrown collider (the Spherecast in G.Step, so also the arc preview) and matches the scaled frag body.
-- Doorway barricade bottom gap = one slat pitch = H / (Planks + 1) ~ 0.5 studs; diameter 0.288 = ~58% of it.
-- (If the Blender meshes are ever re-exported at the small size, set G.SCALE = 1 and AUTHORED_R to match.)
local AUTHORED_R = 0.24
G.SCALE = 0.6
G.RADIUS = AUTHORED_R * G.SCALE -- 0.144: body radius (studs); the thrown collider and the arc preview use this

local OLIVE = Color3.fromRGB(96, 98, 62)
local OLIVE_D = Color3.fromRGB(80, 82, 52)
local FUSE = Color3.fromRGB(104, 100, 70)
local STEEL = Color3.fromRGB(150, 150, 145)
local MET, PLA = Enum.Material.Metal, Enum.Material.SmoothPlastic
local V = Vector3.new
local CYL_UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis along Y

-- {name, size, offset, colour, material, shape}  (authored at full size; G.Build applies G.SCALE)
local R = AUTHORED_R
local SPEC = {
	{"Body", V(2*R, 2*R, 2*R), CFrame.new(), OLIVE, MET, Enum.PartType.Ball},
	{"Seam", V(0.03, 2*R + 0.01, 2*R + 0.01), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, 0), OLIVE_D, MET, Enum.PartType.Cylinder},
	{"Neck", V(0.07, 0.15, 0.15), CFrame.new(0, R + 0.02, 0) * CYL_UP, OLIVE_D, MET, Enum.PartType.Cylinder},
	{"FuseBody", V(0.12, 0.17, 0.17), CFrame.new(0, R + 0.1, 0) * CYL_UP, FUSE, MET, Enum.PartType.Cylinder},
	{"FuseCap", V(0.05, 0.13, 0.13), CFrame.new(0, R + 0.18, 0) * CYL_UP, FUSE, MET, Enum.PartType.Cylinder},
	{"Striker", V(0.07, 0.07, 0.14), CFrame.new(0, R + 0.14, -0.06), FUSE, MET},
	-- spoon: runs over the top, then down the side, flaring away from the body
	{"SpoonTop", V(0.08, 0.025, 0.2), CFrame.new(0, R + 0.215, 0.03), FUSE, MET},
	{"SpoonBend", V(0.08, 0.1, 0.025), CFrame.new(0, R + 0.17, 0.14) * CFrame.Angles(math.rad(-20), 0, 0), FUSE, MET},
	{"SpoonSide", V(0.08, 0.36, 0.025), CFrame.new(0, R - 0.06, 0.2) * CFrame.Angles(math.rad(-12), 0, 0), FUSE, MET},
	{"SpoonTip", V(0.08, 0.08, 0.025), CFrame.new(0, -0.07, 0.24) * CFrame.Angles(math.rad(-30), 0, 0), FUSE, MET},
}
-- pull ring: a loop of short steel segments beside the fuse
do
	local c = CFrame.new(0.16, R + 0.08, 0.02)
	local n, rr = 10, 0.1
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * math.pi * 2
		local seg = 2 * math.pi * rr / n + 0.01
		table.insert(SPEC, {"Ring" .. i, V(0.022, seg, 0.022),
			c * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(math.cos(a) * rr, math.sin(a) * rr, 0) * CFrame.Angles(0, 0, a),
			STEEL, MET})
	end
	table.insert(SPEC, {"RingPin", V(0.12, 0.022, 0.022), CFrame.new(0.07, R + 0.1, 0.0), STEEL, MET})
end

-- The Blender mesh (tools/blender/grenade.py, imported into Studio as ReplicatedStorage.Guns.GrenadeMesh)
-- is used when present; the part-built version below is the fallback.
local function fromMesh(src, anchored)
	local model = src:Clone(); model.Name = "Grenade"
	local body = model:FindFirstChild("Body")
	if not body then model:Destroy(); return end
	local list = {}
	local S = G.SCALE
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = anchored; p.CanTouch = false; p.CanQuery = false; p.CastShadow = not anchored
			p.CanCollide = (not anchored) and p == body
			p.Massless = p ~= body
			local off = body.CFrame:ToObjectSpace(p.CFrame)
			if S ~= 1 then
				p.Size = p.Size * S -- MeshParts scale their mesh with Size
				off = off - off.Position + off.Position * S
				for _, d in ipairs(p:GetChildren()) do
					if d:IsA("SpecialMesh") then d.Scale = d.Scale * S; d.Offset = d.Offset * S end
				end
			end
			table.insert(list, {p, off})
		end
	end
	model.PrimaryPart = body
	return model, list
end

-- Flashbang (modelled after the reference: steel can with rows of round vents, a green band,
-- hex end caps, fuse + spoon + ring on top). Part-built until a Blender mesh "FlashMesh" is imported.
local GREY, DARKG, GREEN, HOLE = Color3.fromRGB(120, 122, 118), Color3.fromRGB(78, 80, 78), Color3.fromRGB(110, 140, 110), Color3.fromRGB(20, 20, 20)
local FR, FH = 0.13, 0.5
local FLASH = {
	{"Body", V(FH, 2*FR, 2*FR), CYL_UP, GREY, MET, Enum.PartType.Cylinder},
	{"Band", V(0.1, 2*FR + 0.01, 2*FR + 0.01), CYL_UP, GREEN, PLA, Enum.PartType.Cylinder},
	{"CapTop", V(0.08, 2*FR + 0.05, 2*FR + 0.05), CFrame.new(0, FH/2 - 0.02, 0) * CYL_UP, DARKG, MET, Enum.PartType.Cylinder},
	{"CapBottom", V(0.08, 2*FR + 0.05, 2*FR + 0.05), CFrame.new(0, -FH/2 + 0.02, 0) * CYL_UP, DARKG, MET, Enum.PartType.Cylinder},
	{"FuseBody", V(0.1, 0.13, 0.13), CFrame.new(0, FH/2 + 0.07, 0) * CYL_UP, DARKG, MET, Enum.PartType.Cylinder},
	{"Striker", V(0.06, 0.06, 0.12), CFrame.new(0, FH/2 + 0.12, -0.04), DARKG, MET},
	{"SpoonTop", V(0.07, 0.02, 0.16), CFrame.new(0, FH/2 + 0.14, 0.04), GREY, MET},
	{"SpoonSide", V(0.07, FH, 0.02), CFrame.new(0, 0.03, FR + 0.05) * CFrame.Angles(math.rad(-4), 0, 0), GREY, MET},
}
for row = -1, 1 do
	for i = 0, 5 do
		if row ~= 0 then
			local a = i / 6 * math.pi * 2 + (row > 0 and 0.5 or 0)
			table.insert(FLASH, {"Vent", V(0.012, 0.07, 0.07),
				CFrame.new(math.cos(a) * FR, row * 0.15, math.sin(a) * FR) * CFrame.Angles(0, -a, 0), HOLE, PLA, Enum.PartType.Cylinder})
		end
	end
end
do
	local c = CFrame.new(0.12, FH/2 + 0.06, 0)
	for i = 0, 9 do
		local a = (i + 0.5) / 10 * math.pi * 2
		table.insert(FLASH, {"Ring" .. i, V(0.02, 0.07, 0.02),
			c * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(math.cos(a) * 0.1, math.sin(a) * 0.1, 0) * CFrame.Angles(0, 0, a), STEEL, MET})
	end
end
local SPECS = {Frag = {SPEC, "GrenadeMesh"}, Flash = {FLASH, "FlashMesh"}}

local Gadgets = require(script.Parent:WaitForChild("Gadgets")) -- smoke, EMP, impact, nitro cell, alarm, drone
function G.Build(anchored, kind)
	if kind and not SPECS[kind] and Gadgets.Has(kind) then return Gadgets.Build(kind, anchored) end
	local def = SPECS[kind or "Frag"] or SPECS.Frag
	local src = script.Parent:FindFirstChild(def[2])
	if src then
		local model, list = fromMesh(src, anchored)
		if model then return model, list end
	end
	local model = Instance.new("Model"); model.Name = "Grenade"
	local list, body = {}, nil
	local S = G.SCALE
	for _, d in ipairs(def[1]) do
		local p = Instance.new("Part")
		p.Name = d[1]; p.Size = d[2] * S; p.Color = d[4]; p.Material = d[5]
		if d[6] then p.Shape = d[6] end
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = anchored; p.CanTouch = false; p.CastShadow = not anchored
		local isBody = d[1] == "Body"
		p.CanCollide = (not anchored) and isBody
		p.CanQuery = false
		p.Massless = not isBody
		p.Parent = model
		if isBody then body = p end
		table.insert(list, {p, d[3] - d[3].Position + d[3].Position * S})
	end
	model.PrimaryPart = body
	return model, list
end

-- Unanchored grenade at cf: visuals welded to the body.
function G.BuildPhysical(cf)
	local model, list = G.Build(false)
	for _, e in ipairs(list) do
		e[1].CFrame = cf * e[2]
		if e[1] ~= model.PrimaryPart then
			local w = Instance.new("WeldConstraint"); w.Part0 = model.PrimaryPart; w.Part1 = e[1]; w.Parent = e[1]
		end
	end
	return model
end

-- ===== flight: one shared simulation, so the client's arc preview is exactly where the server's grenade goes =====
-- THROW RANGE: G.SPEED is the launch speed (studs/s) along your aim, G.LIFT an extra upward push.
-- Raise SPEED to throw farther (55 was the old value). The arc preview uses the same numbers.
G.FUSE, G.SPEED, G.LIFT, G.SPAWN = 3.5, 78, 9, 1.6
-- FRAG: cookable. Pressing X pulls the pin and starts the G.FUSE (3.5 s) fuse; release to throw. It goes off
-- when the fuse runs out wherever it is - in the air, on the floor, or in your hand if you hold too long.
-- The throw crosshair pulses red while it cooks (Mark, Dec 20: cooking restored).
G.FRAG_COOK = true
-- FLASHBANG: not cookable. Goes off G.IMPACT_FUSE s after it first touches a surface, or G.AIR_FUSE s after
-- the throw if it never does. (With FRAG_COOK = false the frag uses this rule too.)
G.AIR_FUSE, G.IMPACT_FUSE = 3, 2
G.FLASH_AIR, G.FLASH_IMPACT = G.AIR_FUSE, G.IMPACT_FUSE -- old names

-- ===== SOUNDS =====
-- Grenade and flashbang sounds are Sfx cues (ReplicatedStorage.Sfx), one per stage, each played on its event:
-- <Frag|Flash>Equip (key pressed), Throw (released), Impact (first touch), Bounce, Roll, then FragExplode /
-- FlashBang. TINNITUS_SOUND: ringing for a deafened player (played locally by GrenadeClient), 0 = none yet.
G.TINNITUS_SOUND, G.TINNITUS_VOLUME = 0, 0.5

-- ===== FRAG DAMAGE (Mark, Dec 20). Siege scale: 1 m = 3.25 studs. =====
-- Full damage within FRAG_FULL m, then falling off fast (quadratic) to 0 at FRAG_MAX m. Solid cover between
-- the blast and the target blocks it. Max damage by armour class (humanoid or player attribute "Armor",
-- 1/2/3; no attribute = 1): 142 / 120 / 105. Health is 100 and there is no downed state yet, so all of
-- these kill at full damage; with a downed state, damage that leaves a player above 0 should down instead.
G.METRE = 3.25
G.FRAG_FULL, G.FRAG_MAX = 3, 6
G.FRAG_DAMAGE = {142, 120, 105}

-- ===== FLASHBANG EFFECTS (Mark, Dec 20), distances in metres from the detonation =====
-- Facing it (within FLASH_FACING_DEG of your view centre at the moment it goes off) and not behind cover:
--   blinded out to FLASH_VIS_MAX m, fully blind at FLASH_FULL m or closer, partial (fading with distance) beyond.
-- Facing away: only within FLASH_CLOSE m.  Within FLASH_CLOSE m: fully blind whatever the facing or cover.
-- Hearing loss (muffled sound + ringing) within FLASH_HEAR m, whatever the facing or cover.
G.FLASH_VIS_MAX, G.FLASH_FULL, G.FLASH_CLOSE, G.FLASH_HEAR = 15, 11, 3, 8
G.FLASH_FACING_DEG = 60
G.FLASH_BLIND_HOLD, G.FLASH_BLIND_FADE = 2.5, 2.5 -- full blindness: seconds solid white, then seconds fading out
G.FLASH_DEAF_TIME = 6 -- seconds of muffled hearing at point blank (shorter further away)

-- ===== collisions =====
-- Thrown grenades/flashbangs use collision group "Projectile" (registered in Destruction.lua); it collides with
-- everything, including barricade slats (group "BarricadeSlat"), which are solid only while they're actually there.
G.GROUP = "Projectile"

-- NEARBY WARNING: an arrow toward any live grenade/flashbang within WARN_RANGE studs (5 m), red for a frag
-- within WARN_DANGER studs (2 m). Siege scale 3.25 studs = 1 m.
G.WARN_RANGE, G.WARN_DANGER = 16.25, 6.5
G.DT = 1 / 60
G.BOUNCE = 0.3      -- fraction of the into-surface speed kept on a bounce
G.KEEP = 0.6         -- fraction of the along-surface speed kept on a bounce
G.ROLL_DRAG = 9      -- per second, while sliding / rolling on a surface
G.MIN_BOUNCE = 6     -- slower impacts than this just land and roll

function G.Launch(origin, dir)
	dir = dir.Unit
	-- right up against a wall it starts on your side of it, not SPAWN studs ahead inside or behind it
	local reach, skip = G.SPAWN, {}
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true; rp.CollisionGroup = G.GROUP
	for _ = 1, 8 do
		rp.FilterDescendantsInstances = skip
		local hit = workspace:Spherecast(origin, G.RADIUS, dir * G.SPAWN, rp)
		if not hit then break end
		local m = hit.Instance:FindFirstAncestorOfClass("Model")
		while m and not m:FindFirstChildOfClass("Humanoid") do m = m:FindFirstAncestorOfClass("Model") end
		if not m then reach = math.max(0, hit.Distance - 0.02); break end
		table.insert(skip, m) -- people don't count, the thrower's own arms least of all
	end
	return origin + dir * reach, dir * G.SPEED + Vector3.new(0, G.LIFT, 0)
end

-- One fixed step. Returns new position, velocity, whether it bounced off something this step, whether it touched
-- something, and what it hit (RaycastResult). radius: for things that aren't grenade-sized (drones).
-- Window glass gives way to anything thrown hard enough (G.SMASH studs/s straight into it): it goes on through, a little slower, and
-- the pane comes back as the sixth result for the server to break.
G.SMASH, G.SMASH_KEEP = 14, 0.8
function G.Smashes(part, v, n) return part:GetAttribute("Glass") ~= nil and -v:Dot(n) >= G.SMASH end
function G.Step(p, v, params, radius)
	local dt = G.DT
	local nv = v + Vector3.new(0, -workspace.Gravity, 0) * dt
	local delta = (v + nv) * 0.5 * dt
	if delta.Magnitude < 1e-5 then return p, Vector3.zero, false end
	local hit = workspace:Spherecast(p, radius or G.RADIUS, delta, params)
	if not hit then return p + delta, nv, false, false end
	local n = hit.Normal
	if G.Smashes(hit.Instance, nv, n) then
		params:AddToFilter(hit.Instance)
		return p + delta, nv * G.SMASH_KEEP, false, false, nil, hit
	end
	p = p + delta.Unit * hit.Distance + n * 0.02
	local into = -nv:Dot(n)
	local vt = nv + n * into
	if into > G.MIN_BOUNCE then
		return p, vt * G.KEEP + n * into * G.BOUNCE, true, true, hit
	end
	vt = vt * math.max(0, 1 - G.ROLL_DRAG * dt)
	if vt.Magnitude < 0.3 then vt = Vector3.zero end
	return p, vt, false, true, hit
end

-- Place an anchored (viewmodel) grenade.
function G.Place(list, cf)
	for _, e in ipairs(list) do e[1].CFrame = cf * e[2] end
end

return G

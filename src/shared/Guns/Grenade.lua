-- Frag grenade model (original, modelled after a classic olive "egg" frag: round body,
-- fuse head on top, spoon lever down one side, pull ring). Built from parts.
-- G.Build(anchored) -> model, list of {part, offsetCFrame from the body centre}
-- "Body" is the round collider; everything else is visual (non-colliding, massless).
-- Parts named "Spoon*" fly off when thrown, "Ring*" come off when the pin is pulled.

local G = {}
G.RADIUS = 0.24 -- body radius (studs); the thrown collider and the arc preview use this

local OLIVE = Color3.fromRGB(96, 98, 62)
local OLIVE_D = Color3.fromRGB(80, 82, 52)
local FUSE = Color3.fromRGB(104, 100, 70)
local STEEL = Color3.fromRGB(150, 150, 145)
local MET, PLA = Enum.Material.Metal, Enum.Material.SmoothPlastic
local V = Vector3.new
local CYL_UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis along Y

-- {name, size, offset, colour, material, shape}
local R = G.RADIUS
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
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = anchored; p.CanTouch = false; p.CanQuery = false; p.CastShadow = not anchored
			p.CanCollide = (not anchored) and p == body
			p.Massless = p ~= body
			table.insert(list, {p, body.CFrame:ToObjectSpace(p.CFrame)})
		end
	end
	model.PrimaryPart = body
	return model, list
end

function G.Build(anchored)
	local src = script.Parent:FindFirstChild("GrenadeMesh")
	if src then
		local model, list = fromMesh(src, anchored)
		if model then return model, list end
	end
	local model = Instance.new("Model"); model.Name = "Grenade"
	local list, body = {}, nil
	for _, d in ipairs(SPEC) do
		local p = Instance.new("Part")
		p.Name = d[1]; p.Size = d[2]; p.Color = d[4]; p.Material = d[5]
		if d[6] then p.Shape = d[6] end
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = anchored; p.CanTouch = false; p.CastShadow = not anchored
		local isBody = d[1] == "Body"
		p.CanCollide = (not anchored) and isBody
		p.CanQuery = false
		p.Massless = not isBody
		p.Parent = model
		if isBody then body = p end
		table.insert(list, {p, d[3]})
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
G.FUSE, G.SPEED, G.LIFT, G.SPAWN = 5.0, 55, 8, 1.6
G.DT = 1 / 60
G.BOUNCE = 0.35      -- fraction of the into-surface speed kept on a bounce
G.KEEP = 0.75        -- fraction of the along-surface speed kept on a bounce
G.ROLL_DRAG = 3      -- per second, while sliding / rolling on a surface
G.MIN_BOUNCE = 6     -- slower impacts than this just land and roll

function G.Launch(origin, dir)
	dir = dir.Unit
	return origin + dir * G.SPAWN, dir * G.SPEED + Vector3.new(0, G.LIFT, 0)
end

-- One fixed step. Returns new position, velocity, and whether it bounced off something this step.
function G.Step(p, v, params)
	local dt = G.DT
	local nv = v + Vector3.new(0, -workspace.Gravity, 0) * dt
	local delta = (v + nv) * 0.5 * dt
	if delta.Magnitude < 1e-5 then return p, Vector3.zero, false end
	local hit = workspace:Spherecast(p, G.RADIUS, delta, params)
	if not hit then return p + delta, nv, false end
	local n = hit.Normal
	p = p + delta.Unit * hit.Distance + n * 0.02
	local into = -nv:Dot(n)
	local vt = nv + n * into
	if into > G.MIN_BOUNCE then
		return p, vt * G.KEEP + n * into * G.BOUNCE, true
	end
	vt = vt * math.max(0, 1 - G.ROLL_DRAG * dt)
	if vt.Magnitude < 0.3 then vt = Vector3.zero end
	return p, vt, false
end

-- Place an anchored (viewmodel) grenade.
function G.Place(list, cf)
	for _, e in ipairs(list) do e[1].CFrame = cf * e[2] end
end

return G

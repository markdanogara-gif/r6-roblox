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

function G.Build(anchored)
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

-- Place an anchored (viewmodel) grenade.
function G.Place(list, cf)
	for _, e in ipairs(list) do e[1].CFrame = cf * e[2] end
end

return G

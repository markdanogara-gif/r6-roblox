-- Blocky original gun models, built from parts. Origin = the firing hand's grip point.
-- -Z is forward (muzzle), +Y is up. Each part: {name, size, pos, rotXdeg, colour, material}
-- Points: Sight = where the eye lines up when aiming, Muzzle, LeftHand = support hand.

local M = {}
local COL = {
	metal = Color3.fromRGB(34, 36, 40),
	poly = Color3.fromRGB(56, 60, 64),
	tan = Color3.fromRGB(138, 118, 90),
	olive = Color3.fromRGB(78, 84, 62),
	steel = Color3.fromRGB(90, 94, 100),
	glass = Color3.fromRGB(120, 160, 170),
	dot = Color3.fromRGB(255, 50, 40),
	glow = Color3.fromRGB(230, 255, 120),
}
local V = Vector3.new
local MET, PLA, GLS, NEO = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Glass, Enum.Material.Neon

M.Specs = {
	Ridgeback = {
		parts = {
			{"Receiver", V(.28,.36,1.3), V(0,.25,-.35), 0, "metal", MET},
			{"Handguard", V(.27,.3,1.0), V(0,.26,-1.48), 0, "tan", PLA},
			{"GuardVent", V(.29,.08,.8), V(0,.3,-1.48), 0, "metal", MET},
			{"Barrel", V(.09,.09,.6), V(0,.28,-2.25), 0, "metal", MET},
			{"Brake", V(.15,.15,.22), V(0,.28,-2.62), 0, "steel", MET},
			{"Stock", V(.18,.3,.9), V(0,.18,.75), 0, "tan", PLA},
			{"StockTube", V(.12,.12,.5), V(0,.3,.3), 0, "metal", MET},
			{"ButtPad", V(.22,.48,.08), V(0,.12,1.22), 0, "metal", PLA},
			{"Grip", V(.16,.42,.22), V(0,-.1,.08), -15, "tan", PLA},
			{"TriggerGuard", V(.06,.04,.34), V(0,.02,-.14), 0, "metal", MET},
			{"Mag", V(.16,.56,.3), V(0,-.14,-.68), 12, "poly", PLA},
			{"Rail", V(.14,.05,1.4), V(0,.455,-.7), 0, "metal", MET},
			{"SightBase", V(.18,.08,.34), V(0,.52,-.36), 0, "metal", MET},
			{"SightPostL", V(.03,.22,.05), V(-.1,.66,-.46), 0, "metal", MET},
			{"SightPostR", V(.03,.22,.05), V(.1,.66,-.46), 0, "metal", MET},
			{"SightTop", V(.23,.03,.05), V(0,.785,-.46), 0, "metal", MET},
			{"SightLens", V(.17,.2,.01), V(0,.66,-.46), 0, "glass", GLS, 0.8},
			{"Dot", V(.018,.018,.005), V(0,.65,-.47), 0, "dot", NEO},
		},
		Sight = V(0,.65,-.46), Muzzle = V(0,.28,-2.75), LeftHand = V(-.02,.12,-1.45), Mag = "Mag",
	},
	Hornet = {
		parts = {
			{"Receiver", V(.26,.34,1.0), V(0,.22,-.3), 0, "olive", PLA},
			{"Upper", V(.24,.1,1.0), V(0,.42,-.3), 0, "metal", MET},
			{"Shroud", V(.2,.22,.5), V(0,.24,-1.05), 0, "metal", MET},
			{"Barrel", V(.08,.08,.32), V(0,.26,-1.45), 0, "metal", MET},
			{"StockBarL", V(.04,.04,.8), V(-.07,.24,.6), 0, "steel", MET},
			{"StockBarR", V(.04,.04,.8), V(.07,.24,.6), 0, "steel", MET},
			{"StockPad", V(.2,.32,.06), V(0,.17,1.0), 0, "metal", PLA},
			{"Grip", V(.15,.4,.2), V(0,-.1,.06), -12, "olive", PLA},
			{"Mag", V(.13,.62,.2), V(0,-.22,-.5), 0, "poly", PLA},
			{"Foregrip", V(.12,.36,.14), V(0,-.08,-1.0), 0, "metal", PLA},
			{"SightBase", V(.16,.06,.3), V(0,.5,-.3), 0, "metal", MET},
			{"SightHood", V(.2,.03,.22), V(0,.72,-.36), 0, "metal", MET},
			{"SightSideL", V(.03,.2,.22), V(-.085,.62,-.36), 0, "metal", MET},
			{"SightSideR", V(.03,.2,.22), V(.085,.62,-.36), 0, "metal", MET},
			{"SightLens", V(.14,.17,.01), V(0,.62,-.46), 0, "glass", GLS, 0.8},
			{"Dot", V(.02,.02,.005), V(0,.6,-.47), 0, "glow", NEO},
		},
		Sight = V(0,.6,-.4), Muzzle = V(0,.26,-1.63), LeftHand = V(0,-.18,-1.0), Mag = "Mag",
	},
	Warden = {
		parts = {
			{"Slide", V(.16,.2,.86), V(0,.3,-.3), 0, "metal", MET},
			{"Frame", V(.15,.12,.76), V(0,.15,-.28), 0, "poly", PLA},
			{"Grip", V(.15,.5,.24), V(0,-.1,.04), -12, "poly", PLA},
			{"TriggerGuard", V(.05,.04,.26), V(0,.03,-.18), 0, "poly", PLA},
			{"Mag", V(.12,.1,.2), V(0,-.36,.08), -12, "metal", MET},
			{"Barrel", V(.07,.07,.06), V(0,.3,-.75), 0, "steel", MET},
			{"RearL", V(.035,.05,.04), V(-.045,.425,.08), 0, "metal", MET},
			{"RearR", V(.035,.05,.04), V(.045,.425,.08), 0, "metal", MET},
			{"Front", V(.025,.05,.03), V(0,.425,-.68), 0, "metal", MET},
			{"FrontDot", V(.012,.012,.005), V(0,.43,-.696), 0, "glow", NEO},
		},
		Sight = V(0,.43,.08), Muzzle = V(0,.3,-.8), LeftHand = V(-.06,-.1,.02), Mag = "Mag",
	},
}

-- Returns {model, list of {part, offsetCFrame}}. anchored = true for the first-person viewmodel.
function M.Build(id, anchored)
	local spec = M.Specs[id]
	local model = Instance.new("Model"); model.Name = id
	local list = {}
	for _, d in ipairs(spec.parts) do
		local p = Instance.new("Part")
		p.Name = d[1]; p.Size = d[2]; p.Color = COL[d[5]]; p.Material = d[6]
		p.Transparency = d[7] or 0
		p.Anchored = anchored; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Massless = true; p.CastShadow = not anchored
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		local off = CFrame.new(d[3]) * CFrame.Angles(math.rad(d[4]), 0, 0)
		p.Parent = model
		table.insert(list, {p, off})
	end
	return model, list
end

return M

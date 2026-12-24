-- Blocky original gun models, built from parts. Origin = the firing hand's grip point.
-- -Z is forward (muzzle), +Y is up. Each part: {name, size, pos, rotXdeg, colour, material}
-- Points: Sight = where the eye lines up when aiming, Muzzle. RightHand / LeftHand = where the first-person hands
-- go (see Guns/Arms for what each LeftPose holds).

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
		Sight = V(0,.65,-.46), Muzzle = V(0,.28,-2.75), LeftPose = "Support", LeftHand = CFrame.new(-.02,.11,-1.45), Mag = "Mag",
	},
	-- SMG 11: compact boxy machine pistol, mag through the grip, short threaded barrel,
	-- front hand strap, wire stock, top rail with a Holo A style sight (open hood, ring + dot).
	Hornet = {
		parts = {
			{"Receiver", V(.24,.3,1.0), V(0,.25,-.28), 0, "metal", MET},
			{"LowerFrame", V(.22,.06,.8), V(0,.07,-.32), 0, "poly", PLA},
			{"EjectPort", V(.01,.08,.24), V(.121,.31,-.36), 0, "steel", MET},
			{"BoltKnob", V(.06,.05,.06), V(0,.425,-.7), 0, "steel", MET},
			{"Grip", V(.15,.4,.22), V(0,-.12,.03), -6, "poly", PLA},
			{"Mag", V(.11,.62,.17), V(0,-.47,.06), -6, "metal", MET},
			{"TriggerGuard", V(.05,.035,.32), V(0,-.02,-.22), 0, "poly", PLA},
			{"GuardFront", V(.05,.14,.035), V(0,.04,-.37), 0, "poly", PLA},
			{"Trigger", V(.03,.09,.03), V(0,.03,-.17), 8, "steel", MET},
			{"Barrel", V(.09,.09,.26), V(0,.3,-.9), 0, "metal", MET},
			{"Thread", V(.11,.11,.1), V(0,.3,-1.08), 0, "steel", MET},
			{"StrapLoop", V(.2,.05,.05), V(0,.1,-.74), 0, "poly", PLA},
			{"Strap", V(.17,.26,.03), V(0,-.04,-.8), 0, "poly", PLA},
			{"StockHinge", V(.22,.08,.08), V(0,.3,.25), 0, "steel", MET},
			{"StockBarL", V(.03,.03,.72), V(-.085,.3,.6), 0, "steel", MET},
			{"StockBarR", V(.03,.03,.72), V(.085,.3,.6), 0, "steel", MET},
			{"StockBarLow", V(.03,.03,.6), V(0,.12,.66), 14, "steel", MET},
			{"ButtPlate", V(.22,.3,.05), V(0,.2,.97), 0, "metal", PLA},
			{"Rail", V(.12,.04,.92), V(0,.42,-.28), 0, "metal", MET},
			{"RailN1", V(.14,.02,.03), V(0,.445,.1), 0, "metal", MET},
			{"RailN2", V(.14,.02,.03), V(0,.445,.0), 0, "metal", MET},
			{"RailN3", V(.14,.02,.03), V(0,.445,-.5), 0, "metal", MET},
			{"RailN4", V(.14,.02,.03), V(0,.445,-.6), 0, "metal", MET},
			-- Holo A style sight
			{"HoloMount", V(.15,.06,.34), V(0,.47,-.27), 0, "metal", MET},
			{"HoloBody", V(.21,.09,.38), V(0,.545,-.27), 0, "poly", PLA},
			{"HoloButtons", V(.1,.03,.08), V(0,.6,-.1), 0, "steel", MET},
			{"HoloBattery", V(.05,.07,.14), V(.13,.545,-.32), 0, "metal", MET},
			{"HoloSideL", V(.03,.21,.26), V(-.095,.695,-.33), 0, "poly", PLA},
			{"HoloSideR", V(.03,.21,.26), V(.095,.695,-.33), 0, "poly", PLA},
			{"HoloHood", V(.22,.03,.28), V(0,.815,-.33), 0, "poly", PLA},
			{"HoloLens", V(.16,.2,.01), V(0,.695,-.45), 0, "glass", GLS, 0.85},
			{"Reticle", V(.14,.14,.005), V(0,.69,-.44), 0, "glow", PLA, 1},
		},
		Sight = V(0,.69,-.33), Muzzle = V(0,.3,-1.15), LeftPose = "Grip", LeftHand = CFrame.new(0,.02,-.88), Mag = "Mag",
		Reticle = {part = "Reticle", color = Color3.fromRGB(255, 60, 50)},
		-- Blender mesh (tools/blender/smg11.py) imported as ReplicatedStorage.Guns.SMG11Mesh; when it's there
		-- it replaces every part except the ones in Keep. The Holo A sight stays part-built (clear window,
		-- reticle on a part), so the mesh's own "Holo" piece is skipped.
		Mesh = "SMG11Mesh", SkipMesh = {Holo = true},
		Keep = {HoloMount = true, HoloBody = true, HoloButtons = true, HoloBattery = true, HoloSideL = true,
			HoloSideR = true, HoloHood = true, HoloLens = true, Reticle = true},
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
		Sight = V(0,.43,.08), Muzzle = V(0,.3,-.8), LeftPose = "Hold", LeftHand = CFrame.new(-.05,-.04,-.05), Mag = "Mag",
	},
}

for _, spec in pairs(M.Specs) do -- the firing hand goes round the Grip part
	for _, d in ipairs(spec.parts) do
		if d[1] == "Grip" then spec.RightHand = CFrame.new(d[3]) * CFrame.Angles(math.rad(d[4]), 0, 0) * CFrame.new(0, .1, -.08) end
	end
end

-- Optics are shrunk about their foot on the rail (so they stay mounted) to block less of the screen.
-- The Sight point moves with them, so ADS still lines the reticle up with the crosshair.
-- keep = parts whose size stays (tiny dots that would get too small), only their position moves.
local SIGHT_SCALE = 0.7
local function shrinkSight(spec, names, pivot, keep)
	local k = SIGHT_SCALE
	for _, d in ipairs(spec.parts) do
		if names[d[1]] then
			if not (keep and keep[d[1]]) then d[2] = d[2] * k end
			d[3] = pivot + (d[3] - pivot) * k
		end
	end
	spec.Sight = pivot + (spec.Sight - pivot) * k
end
shrinkSight(M.Specs.Ridgeback, {SightBase = true, SightPostL = true, SightPostR = true, SightTop = true,
	SightLens = true, Dot = true}, V(0, .48, -.36), {Dot = true})
shrinkSight(M.Specs.Hornet, M.Specs.Hornet.Keep, V(0, .44, -.27))

-- Returns {model, list of {part, offsetCFrame}}. anchored = true for the first-person viewmodel.
function M.Build(id, anchored)
	local spec = M.Specs[id]
	local model = Instance.new("Model"); model.Name = id
	local list = {}
	local src = spec.Mesh and script.Parent:FindFirstChild(spec.Mesh)
	local origin = src and src:FindFirstChild("Origin")
	if origin then
		for _, m in ipairs(src:GetDescendants()) do
			if m:IsA("BasePart") and m ~= origin and not (spec.SkipMesh and spec.SkipMesh[m.Name]) then
				local p = m:Clone()
				p.Anchored = anchored; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
				p.Massless = true; p.CastShadow = not anchored
				p.Parent = model
				table.insert(list, {p, origin.CFrame:ToObjectSpace(m.CFrame)})
			end
		end
	end
	for _, d in ipairs(spec.parts) do
		if origin and not (spec.Keep and spec.Keep[d[1]]) then continue end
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
	-- holo reticle: a red ring with a centre dot, drawn on the face that looks back at the eye (+Z)
	local r = spec.Reticle and model:FindFirstChild(spec.Reticle.part)
	if r then
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back; g.LightInfluence = 0; g.Brightness = 2
		g.CanvasSize = Vector2.new(200, 200); g.Parent = r
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(.5, .5); ring.Position = UDim2.fromScale(.5, .5)
		ring.Size = UDim2.fromOffset(150, 150); ring.BackgroundTransparency = 1; ring.Parent = g
		Instance.new("UICorner", ring).CornerRadius = UDim.new(.5, 0)
		local st = Instance.new("UIStroke", ring); st.Thickness = 9; st.Color = spec.Reticle.color
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(.5, .5); dot.Position = UDim2.fromScale(.5, .5)
		dot.Size = UDim2.fromOffset(16, 16); dot.BorderSizePixel = 0
		dot.BackgroundColor3 = spec.Reticle.color; dot.Parent = g
		Instance.new("UICorner", dot).CornerRadius = UDim.new(.5, 0)
	end
	return model, list
end

return M

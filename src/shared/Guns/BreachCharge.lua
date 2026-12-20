-- Breach charge model + fold-out animation (shared by the viewmodel in ChargeClient and the placed charge
-- in MechanicsServer). Original model in the style of Mark's reference (references/breach-charge-reference.png).
--
-- Frame of the charge: X = width, Y = up, +Z = out of the wall (front), back face on the wall at z = 0.
-- Six panels: Bot/Top (centre, bottom/top half) and LB/LT/RB/RT (left/right wings, bottom/top half).
-- Folded (u = 0): the wings fold behind the centre, then the top half folds down behind the bottom half,
-- leaving a small pad with the igniter box facing you. Unfolding (u 0 -> 1): the top half swings up first,
-- then the wings swing out to the sides. Mesh: tools/blender/breach_charge.py (same fold math, previews
-- in project files models/breach-charge-stages.jpg). Until the mesh is imported into
-- ReplicatedStorage.Guns.BreachMesh, a part-built version with the same panels is used.
--
-- B.Build(anchored) -> model, list of {part, restOffset, panel}
-- B.Pose(list, frameCF, u)   place every part for unfold progress u (0 folded .. 1 flat)

local B = {}
B.PLACE_TIME = 2 -- seconds holding Interact to place (Mark, Dec 20)

-- ===== audio (Mark will provide these) =====
-- Put the Roblox audio ids here once uploaded (Asset Manager > Import). 0 = placeholder sound below.
B.PLACE_SOUND = 0      -- breach-place: ~2 s clip played from the start of the hold (unfold, press to wall)
B.PLACE_VOLUME = 0.8
B.DETONATE_SOUND = 0   -- breach-detonate: the blast
B.DETONATE_VOLUME = 1.4
-- placeholders (free Creator Store SFX already used elsewhere in the map)
B.PLACE_FALLBACK = {
	{t = 0.25, id = 9116785204, vol = 0.5, pitch = 1.1, start = 0.08},  -- unclip
	{t = 0.95, id = 9113451892, vol = 0.45, pitch = 1.2, start = 0.10}, -- top half flips open
	{t = 1.5, id = 9116673944, vol = 0.5, pitch = 1.25, start = 0.0},   -- wings snap out
	{t = 1.95, id = 9116673944, vol = 0.7, pitch = 0.8, start = 0.0},   -- pressed onto the wall
}
B.DETONATE_FALLBACK = {id = 134825578212679, vol = 1.5, pitch = 0.8, start = 0}

local W, WW, HH, WH, T = 0.9, 0.38, 1.2, 1.08, 0.07 -- centre width, wing width, half height, wing half height, thickness
B.SIZE = Vector3.new(W + 2 * WW, 2 * HH, T)
local hw, wo = W / 2, W / 2 + WW
local V = Vector3.new

local PAD = Color3.fromRGB(70, 82, 58)
local PIPE = Color3.fromRGB(96, 108, 78)
local STEEL = Color3.fromRGB(160, 160, 156)
local DARK = Color3.fromRGB(24, 25, 24)
local function colourFor(name)
	if name:find("_Steel") then return STEEL, Enum.Material.Metal end
	if name:find("_Dark") then return DARK, Enum.Material.SmoothPlastic end
	if name:find("_Pipe") then return PIPE, Enum.Material.SmoothPlastic end
	return PAD, Enum.Material.SmoothPlastic
end

-- ===== fold pose =====
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
function B.PanelCF(panel, u)
	local tt = math.pi * (1 - ease(u / 0.5))         -- top half (folded behind the bottom half)
	local tw = math.pi * (1 - ease((u - 0.5) / 0.5)) -- wings (folded behind the centre)
	local cf = CFrame.identity
	local c = panel:sub(1, 1)
	if c == "L" or c == "R" then
		local side = c == "L" and -1 or 1
		cf = CFrame.new(side * hw, 0, 0) * CFrame.Angles(0, side * tw, 0) * CFrame.new(-side * hw, 0, 0) * cf
	end
	if panel == "Top" or panel == "LT" or panel == "RT" then
		cf = CFrame.new(0, 0, -T) * CFrame.Angles(-tt, 0, 0) * CFrame.new(0, 0, T) * cf
	end
	return cf
end
function B.Pose(list, frame, u)
	local cache = {}
	for _, e in ipairs(list) do
		local pcf = cache[e[3]]
		if not pcf then pcf = B.PanelCF(e[3], u); cache[e[3]] = pcf end
		e[1].CFrame = frame * pcf * e[2]
	end
end

-- ===== markings (SurfaceGuis on the front faces) =====
local function handMark(parent, x, y, s)
	-- square outline with a simple open hand and PRESS under it
	local box = Instance.new("Frame"); box.AnchorPoint = Vector2.new(0.5, 0.5); box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(x, y); box.Size = UDim2.fromOffset(s, s); box.Parent = parent
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(225, 228, 215); st.Thickness = 2; st.Transparency = 0.25; st.Parent = box
	local function bar(px, py, w, h)
		local f = Instance.new("Frame"); f.BackgroundColor3 = Color3.fromRGB(225, 228, 215); f.BackgroundTransparency = 0.2
		f.BorderSizePixel = 0; f.Position = UDim2.fromOffset(px, py); f.Size = UDim2.fromOffset(w, h); f.Parent = box
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = f
	end
	local k = s / 30
	bar(9 * k, 12 * k, 12 * k, 10 * k)                          -- palm
	for i, hgt in ipairs({7, 9, 8.5, 6.5}) do bar((8.6 + (i - 1) * 3.2) * k, (12 - hgt) * k, 2.4 * k, (hgt + 2) * k) end -- fingers
	bar(5.2 * k, 13.5 * k, 5 * k, 2.4 * k)                     -- thumb
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Text = "PRESS"; t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.fromRGB(225, 228, 215); t.TextTransparency = 0.2; t.TextScaled = true
	t.Size = UDim2.fromOffset(16 * k, 4 * k); t.Position = UDim2.fromOffset(7 * k, 23.5 * k); t.Parent = box
end
local function addMarkings(model)
	local PPS = 100
	local function gui(part, face)
		local g = Instance.new("SurfaceGui"); g.Name = "Markings"; g.Face = face; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = PPS; g.LightInfluence = 1; g.Parent = part
		return g
	end
	local top, bot = model:FindFirstChild("Top"), model:FindFirstChild("Bot")
	-- the front of the charge is +Z, which is a part's Back face
	if top then handMark(gui(top, Enum.NormalId.Back), W * PPS / 2, HH * PPS * 0.42, 30) end
	if bot then
		local g = gui(bot, Enum.NormalId.Back)
		handMark(g, W * PPS / 2, HH * PPS * 0.4, 30)
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold
		t.Text = "DEMOLITION PAD  DP-3\nTHIS SIDE OUT"; t.TextColor3 = Color3.fromRGB(205, 180, 70); t.TextTransparency = 0.15
		t.TextScaled = true; t.Size = UDim2.fromOffset(32, 9); t.Position = UDim2.fromOffset(W * PPS / 2 + 17, HH * PPS - 27); t.Parent = g
	end
end

-- ===== part-built fallback (same panels and layout as the Blender mesh) =====
local function partSpec()
	local s = {}
	local function add(name, size, cf, shape) table.insert(s, {name, size, cf, shape}) end
	add("Bot", V(W, HH, T), CFrame.new(0, -HH / 2, T / 2))
	add("Top", V(W, HH, T), CFrame.new(0, HH / 2, T / 2))
	add("LB", V(WW, WH, T), CFrame.new(-(hw + WW / 2), -WH / 2, T / 2))
	add("LT", V(WW, WH, T), CFrame.new(-(hw + WW / 2), WH / 2, T / 2))
	add("RB", V(WW, WH, T), CFrame.new(hw + WW / 2, -WH / 2, T / 2))
	add("RT", V(WW, WH, T), CFrame.new(hw + WW / 2, WH / 2, T / 2))
	local r, z = 0.032, T + 0.018
	local function pipe(name, x0, y0, x1, y1)
		local a, b = V(x0, y0, z), V(x1, y1, z)
		local x = (b - a).Unit -- cylinder axis (part X) along the pipe, which lies in the panel plane
		add(name, V((b - a).Magnitude + 2 * r, 2 * r, 2 * r), CFrame.fromMatrix((a + b) / 2, x, Vector3.zAxis:Cross(x)), Enum.PartType.Cylinder)
	end
	for _, sx in ipairs({-1, 1}) do
		pipe("Top_Pipe", sx * 0.27, 0.03, sx * 0.27, HH - 0.42)
		pipe("Top_Pipe2", sx * 0.18, 0.03, sx * 0.18, HH - 0.48)
		pipe("Bot_Pipe", sx * 0.27, -0.03, sx * 0.27, -HH + 0.42)
		pipe("Bot_Pipe2", sx * 0.18, -0.03, sx * 0.18, -HH + 0.5)
		pipe("Bot_Pipe", sx * 0.27, -HH + 0.42, sx * 0.13, -HH + 0.3)
		local pre = sx < 0 and "L" or "R"
		local xo, xi = sx * (wo - 0.09), sx * (hw + 0.07)
		pipe(pre .. "T_Pipe", xo, 0.03, xo, WH - 0.24); pipe(pre .. "T_Pipe", xo, WH - 0.24, xi, WH - 0.12)
		pipe(pre .. "B_Pipe", xo, -0.03, xo, -WH + 0.24); pipe(pre .. "B_Pipe", xo, -WH + 0.24, xi, -WH + 0.12)
		add("Top_Steel", V(0.012, 0.1, 0.1), CFrame.new(sx * (hw - 0.13), HH - 0.13, T + 0.006) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		add("Bot_Steel", V(0.012, 0.1, 0.1), CFrame.new(sx * (hw - 0.13), -HH + 0.13, T + 0.006) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
	end
	-- arch over the top of the centre channels
	for i = 0, 7 do
		local a0, a1 = math.pi * i / 8, math.pi * (i + 1) / 8
		for _, rr in ipairs({0.27, 0.18}) do
			local cy = HH - (rr > 0.2 and 0.42 or 0.48)
			pipe("Top_Pipe", rr * math.cos(a0), cy + rr * math.sin(a0), rr * math.cos(a1), cy + rr * math.sin(a1))
		end
	end
	add("Bot_Dark", V(0.3, 0.2, 0.09), CFrame.new(0, -HH + 0.22, T + 0.045))
	add("Bot_DarkCap", V(0.05, 0.11, 0.11), CFrame.new(-0.05, -HH + 0.22, T + 0.11) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
	add("Bot_Light", V(0.03, 0.03, 0.03), CFrame.new(0.09, -HH + 0.26, T + 0.095))
	return s
end

local function finishPart(p, anchored)
	p.Anchored = anchored; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = true; p.Massless = true
end

local function fromMesh(src, anchored)
	local model = src:Clone(); model.Name = "BreachCharge"
	local origin = model:FindFirstChild("Origin")
	if not origin or not model:FindFirstChild("Bot") then model:Destroy(); return end
	local base = CFrame.new(origin.Position) -- marker is axis-aligned with the charge frame
	origin:Destroy()
	local list = {}
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			finishPart(p, anchored)
			p.Color, p.Material = colourFor(p.Name)
			table.insert(list, {p, base:ToObjectSpace(p.CFrame), p.Name:match("^([^_]+)")})
		end
	end
	return model, list
end

function B.Build(anchored)
	local src = script.Parent:FindFirstChild("BreachMesh")
	local model, list
	if src then model, list = fromMesh(src, anchored) end
	if not model then
		model = Instance.new("Model"); model.Name = "BreachCharge"
		list = {}
		for _, d in ipairs(partSpec()) do
			local p = Instance.new("Part")
			p.Name = d[1]; p.Size = d[2]
			if d[4] then p.Shape = d[4] end
			p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
			p.Color, p.Material = colourFor(d[1])
			finishPart(p, anchored)
			p.Parent = model
			table.insert(list, {p, d[3], d[1]:match("^([^_]+)")})
		end
	end
	-- small red status light on the igniter
	local led = model:FindFirstChild("Bot_Light")
	if not led then
		led = Instance.new("Part"); led.Name = "Bot_Light"; led.Size = V(0.03, 0.03, 0.03); finishPart(led, anchored)
		led.Parent = model
		table.insert(list, {led, CFrame.new(0.09, -HH + 0.26, T + 0.095), "Bot"})
	end
	led.Color = Color3.fromRGB(255, 45, 35); led.Material = Enum.Material.Neon; led.CastShadow = false
	addMarkings(model)
	model.PrimaryPart = model:FindFirstChild("Bot")
	return model, list
end

return B

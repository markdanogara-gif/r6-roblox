-- Down but not out, on your screen: the red edges and the bar while you bleed, holding the wound (Interact), your hands; kneeling over a
-- teammate to revive them; the marks over teammates who are down; and the blood somebody leaves crawling away.
-- Everything is read from attributes the server sets (Downed there). Stance and speed are FPControls', the bodies Guns/Operator's.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local Binds = require(RS:WaitForChild("Binds"))
local Arms = require(RS:WaitForChild("Guns"):WaitForChild("Arms"))
local remote = RS:WaitForChild("MechRemotes"):WaitForChild("Downed")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local WHITE, DARK, RED = Color3.fromRGB(245, 245, 240), Color3.fromRGB(16, 16, 16), Color3.fromRGB(214, 40, 34)
local FAM = "rbxasset://fonts/families/BuilderSans.json"
local FB, FX = Font.new(FAM, Enum.FontWeight.Bold), Font.new(FAM, Enum.FontWeight.ExtraBold)
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function near(v, to, step) return v + math.clamp(to - v, -step, step) end

local function bleedLeft(char) -- seconds
	local left, at = char:GetAttribute("BleedLeft"), char:GetAttribute("BleedAt")
	if not left or not at then return 0 end
	return math.max(0, left - math.max(0, workspace:GetServerTimeNow() - at) * (char:GetAttribute("BleedRate") or 1))
end
local FULL = 30 -- as BLEED in Downed on the server
local function reviveDone(char) -- 0 to 1
	local at, long = char:GetAttribute("ReviveAt"), char:GetAttribute("ReviveTime")
	return at and long and char:GetAttribute("Treated") and math.clamp((workspace:GetServerTimeNow() - at) / long, 0, 1) or 0
end

-- ===== the screen while you're down =====
local gui = Instance.new("ScreenGui")
gui.Name = "DownedHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 2; gui.Enabled = false
gui.Parent = plr:WaitForChild("PlayerGui")
local edges = {}
for _, e in ipairs({ -- where, size, which way it fades
	{UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.34), 90}, {UDim2.fromScale(0, 0.66), UDim2.fromScale(1, 0.34), -90},
	{UDim2.fromScale(0, 0), UDim2.fromScale(0.26, 1), 0}, {UDim2.fromScale(0.74, 0), UDim2.fromScale(0.26, 1), 180},
}) do
	local f = Instance.new("Frame"); f.Position = e[1]; f.Size = e[2]; f.BackgroundColor3 = Color3.fromRGB(96, 4, 6); f.BorderSizePixel = 0; f.Parent = gui
	local g = Instance.new("UIGradient"); g.Rotation = e[3]; g.Transparency = NumberSequence.new(0, 1); g.Parent = f
	table.insert(edges, f)
end
local root = Instance.new("Frame")
root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0.5); root.Position = UDim2.fromScale(0.5, 0.5); root.Parent = gui
local scale = Instance.new("UIScale"); scale.Parent = root -- laid out at 1080p, like GameHUD
local function resize() local v = cam.ViewportSize; local s = math.max(v.Y, 1) / 1080; scale.Scale = s; root.Size = UDim2.fromOffset(v.X / s, v.Y / s) end
resize(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
local function label(y, size, font)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0); t.Position = UDim2.new(0.5, 0, 0.5, y)
	t.Size = UDim2.fromOffset(700, size + 6); t.TextSize = size; t.FontFace = font; t.TextColor3 = WHITE; t.TextStrokeTransparency = 0.6; t.Text = ""; t.Parent = root
	return t
end
local title, hint = label(196, 30, FX), label(252, 19, FB)
local track = Instance.new("Frame"); track.AnchorPoint = Vector2.new(0.5, 0); track.Position = UDim2.new(0.5, 0, 0.5, 236); track.Size = UDim2.fromOffset(320, 7)
track.BackgroundColor3 = DARK; track.BackgroundTransparency = 0.4; track.BorderSizePixel = 0; track.Parent = root
local fill = Instance.new("Frame"); fill.BorderSizePixel = 0; fill.Size = UDim2.fromScale(1, 1); fill.Parent = track
local grade = Instance.new("ColorCorrectionEffect"); grade.Name = "DownedGrade"; grade.Enabled = false; grade.Parent = cam

-- ===== you =====
local hold = false -- a hand on the wound
local hurtK, holdK = 0, 0 -- 0 to 1: how far into being down, and into holding it
local crawl = 0
local model, rig -- your arms, while they're on screen
local helping -- {char, from = the look before it, to, k}
local function wantHold(on)
	if on == hold then return end
	hold = on; _G.HoldingWound = on or nil
	remote:FireServer(on)
end
local function mine() local c = plr.Character; local h = c and c:FindFirstChildOfClass("Humanoid"); return h and h.Health > 0 and c or nil end
plr:GetAttributeChangedSignal("Downed"):Connect(function()
	if plr:GetAttribute("Downed") and _G.GadgetStow then _G.GadgetStow() end -- drop what you were setting up
end)

-- who I'm helping
local function patient(char)
	if not char or not char:GetAttribute("Reviving") then return nil end
	local r = char:FindFirstChild("HumanoidRootPart")
	local best, bestD
	local function try(c)
		local at = c and c ~= char and c:GetAttribute("Downed") and c:GetAttribute("Treated") and c:FindFirstChild("HumanoidRootPart")
		local d = at and r and (at.Position - r.Position).Magnitude
		if d and d < (bestD or 11) then best, bestD = c, d end
	end
	for _, p in ipairs(Players:GetPlayers()) do try(p.Character) end
	for _, b in ipairs(CS:GetTagged("MatchBot")) do try(b) end
	return best
end
local function woundOf(char) -- the body lies out behind its head (Guns/Operator): the belly is about a stud and a half back
	local r = char:FindFirstChild("HumanoidRootPart")
	local h = char:FindFirstChildOfClass("Humanoid")
	if not r or not h then return nil end
	local legs = h.RigType == Enum.HumanoidRigType.R6 and 2 or 0
	return (r.CFrame * CF(0, -r.Size.Y / 2 - h.HipHeight - legs + 0.75, 0.6)).Position
end
local EYES = {Stand = 4.7, Crouch = 2.65, Prone = 1.25} -- (FPControls)
RunService:BindToRenderStep("DownedView", Enum.RenderPriority.Camera.Value + 3, function(dt)
	dt = math.min(dt, 0.1)
	local char = mine()
	local down = char and char:GetAttribute("Downed") == true
	hurtK = near(hurtK, down and 1 or 0, dt / 0.5)
	wantHold(down == true and not _G.MechMenuOpen and not char:GetAttribute("Treated") and Binds.down("Interact") or false)
	holdK = near(holdK, down and (hold or char:GetAttribute("Treated")) and 1 or 0, dt / 0.3)
	-- beside a teammate: down on a knee, eyes on the wound
	local who = not down and patient(char)
	local at = who and woundOf(who)
	if at and not helping then helping = {k = 0, from = cam.CFrame.Rotation} end
	if helping then
		helping.k = math.clamp(helping.k + (at and dt / 0.45 or -dt / 0.35), 0, 1)
		if at then helping.at = at end
		local eye = cam.CFrame.Position
		if char and not _G.CamsOpen and (helping.at - eye).Magnitude > 0.3 then
			cam.CFrame = (CF(eye) * helping.from):Lerp(CFrame.lookAt(eye, helping.at + V(0, 0.35, 0)), ease(helping.k))
		end
		_G.ReviveKneel = math.max(0, (EYES[_G.MechStance and _G.MechStance() or "Stand"] or 4.7) - 2.5) * ease(helping.k)
		if helping.k <= 0 or not char then helping = nil; _G.ReviveKneel = nil end
	end
end)
-- lying on your side a little, breathing hard. After FPControls' own tilt. Roblox's camera carries on from the way this leaves you
-- looking and only drops the roll, so the breathing adds just what's new each frame: the whole of it would pile up and tip you skyward
local breath = 0
RunService:BindToRenderStep("DownedSway", Enum.RenderPriority.Camera.Value + 5, function()
	if not mine() then breath = 0; return end
	if hurtK <= 0 and breath == 0 or _G.CamsOpen then return end
	local t = os.clock()
	local to = rad(0.5) * math.sin(t * 2.1) * hurtK
	cam.CFrame = cam.CFrame * ANG(to - breath, 0, rad(5 + 0.8 * math.sin(t * 1.3)) * ease(hurtK))
	breath = to
end)
RunService:BindToRenderStep("DownedHands", Enum.RenderPriority.Camera.Value + 6, function(dt)
	local char = mine()
	local down = hurtK > 0 and char ~= nil
	local help = helping and helping.k > 0.05 and char and helping.at
	if not (down or help) or _G.CamsOpen then
		if model then model:Destroy(); model, rig = nil, nil end
		return
	end
	if not model then model = Instance.new("Model"); model.Name = "DownedArms"; model.Parent = cam; rig = Arms.New(model) end
	local view = cam.CFrame
	if help then -- both hands on the wound, leaning into it
		local k = ease(helping.k)
		local press = 0.5 + 0.5 * math.sin(os.clock() * 7)
		local l = view:PointToObjectSpace(helping.at)
		local reach = V(math.clamp(l.X, -0.25, 0.25), math.clamp(l.Y, -0.95, -0.45), math.clamp(l.Z, -1.9, -1.2))
		for _, s in ipairs({-1, 1}) do
			local p = reach + V(s * 0.13, 0.06 * (s + 1) - 0.08 * press - 1.6 * (1 - k), 0.05 * s)
			Arms.Pose(rig, s, "Open", view * CF(p) * ANG(rad(-38 - 5 * press), rad(-s * 24), 0), Arms.Shoulder(view, s))
		end
		return
	end
	local r = char:FindFirstChild("HumanoidRootPart")
	local v = r and r.AssemblyLinearVelocity or Vector3.zero
	crawl += math.min(V(v.X, 0, v.Z).Magnitude, 4) * math.min(dt, 0.1) * 2.4
	local up, k = ease(hurtK), ease(holdK)
	-- the left hand never leaves the belly; the right one pulls you along, and joins it when you hold the wound
	local left = CF(-0.16, -0.72 - 1.2 * (1 - up) + 0.1 * k, -0.95) * ANG(rad(-8), rad(-62), rad(24))
	local pull = math.sin(crawl)
	local right = CF(0.42, -0.62 - 1.2 * (1 - up) + 0.1 * math.max(0, math.cos(crawl)), -1.35 - 0.35 * pull) * ANG(rad(-6 + 8 * pull), rad(8), 0)
	right = right:Lerp(CF(0.12, -0.6 + 0.02 * math.sin(os.clock() * 5), -0.98) * ANG(rad(-10), rad(58), rad(-22)), k)
	Arms.Pose(rig, -1, "Open", view * left, Arms.Shoulder(view, -1))
	Arms.Pose(rig, 1, "Open", view * right, Arms.Shoulder(view, 1))
end)

-- ===== teammates who are down: a mark you see through walls, emptying as they bleed =====
local marks = {} -- character -> {gui, fill, text}
local function mark(char, at)
	local bb = Instance.new("BillboardGui"); bb.Name = "DownedMark"; bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.ResetOnSpawn = false
	bb.Size = UDim2.fromOffset(60, 62); bb.StudsOffsetWorldSpace = V(0, 1.6, 0); bb.Adornee = at; bb.Parent = plr.PlayerGui
	local function box(pos, size, color, tr, parent)
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.Position = pos; f.Size = size; f.BackgroundColor3 = color; f.BackgroundTransparency = tr or 0; f.Parent = parent or bb
		return f
	end
	local disc = box(UDim2.fromOffset(15, 0), UDim2.fromOffset(30, 30), RED); Instance.new("UICorner", disc).CornerRadius = UDim.new(1, 0)
	box(UDim2.fromOffset(12, 6), UDim2.fromOffset(6, 18), WHITE, 0, disc); box(UDim2.fromOffset(6, 12), UDim2.fromOffset(18, 6), WHITE, 0, disc)
	local bar = box(UDim2.fromOffset(8, 35), UDim2.fromOffset(44, 5), DARK, 0.35)
	local left = box(UDim2.new(), UDim2.fromScale(1, 1), RED, 0, bar)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Position = UDim2.fromOffset(0, 42); t.Size = UDim2.fromOffset(60, 16); t.TextSize = 13; t.FontFace = FB
	t.TextColor3 = WHITE; t.TextStrokeTransparency = 0.5; t.Parent = bb
	return {gui = bb, fill = left, text = t}
end

-- ===== blood on the floor behind somebody crawling =====
local BLOOD, EVERY, LAST = 70, 0.9, 25 -- how many spots at once, studs between them, seconds
local pool, nextSpot, lastAt = {}, 1, {}
local floorParams = RaycastParams.new(); floorParams.FilterType = Enum.RaycastFilterType.Exclude; floorParams.RespectCanCollide = true
local function spot(char, at)
	local skip = {cam, char}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(skip, p.Character) end end
	for _, b in ipairs(CS:GetTagged("MatchBot")) do table.insert(skip, b) end
	floorParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at, V(0, -6, 0), floorParams)
	if not hit then return end
	local p = pool[nextSpot]
	if not p then
		p = Instance.new("Part"); p.Name = "BloodSpot"; p.Shape = Enum.PartType.Cylinder; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.CastShadow = false; p.Material = Enum.Material.SmoothPlastic; p.Reflectance = 0.04; p.Color = Color3.fromRGB(64, 6, 8); p.Parent = cam
		pool[nextSpot] = p
	end
	nextSpot = nextSpot % BLOOD + 1
	local size = 0.35 + math.random() * 0.5
	p.Size = V(0.03, size, size * (0.6 + math.random() * 0.4)); p.Transparency = 0.1
	p.CFrame = CFrame.lookAt(hit.Position + hit.Normal * (0.005 + math.random() * 0.01), hit.Position + hit.Normal * 2) * ANG(0, math.pi / 2, 0) * ANG(math.random() * 6, 0, 0)
	p:SetAttribute("Till", os.clock() + LAST)
end

local lastCheck = 0
RunService.RenderStepped:Connect(function()
	local char = mine()
	local down = char and char:GetAttribute("Downed") == true
	local showing = hurtK > 0 and char ~= nil and not _G.CamsOpen
	if gui.Enabled ~= showing then gui.Enabled = showing end
	if grade.Enabled ~= showing then grade.Enabled = showing end
	if showing then
		local left = down and bleedLeft(char) / FULL or 1
		local helped = down and char:GetAttribute("Treated")
		local beat = 0.5 + 0.5 * math.sin(os.clock() * (helped and 3 or 5.5))
		for _, f in ipairs(edges) do f.BackgroundTransparency = 1 - ease(hurtK) * (0.62 + 0.25 * (1 - left) + 0.1 * beat) end
		grade.Saturation = -0.55 * hurtK - 0.3 * (1 - left) * hurtK; grade.Brightness = -0.05 * hurtK * (1 - left); grade.TintColor = WHITE:Lerp(Color3.fromRGB(255, 214, 208), hurtK)
		root.Visible = down == true
		if helped then
			title.Text = "BEING REVIVED"; hint.Text = ""
			fill.BackgroundColor3 = WHITE; fill.Size = UDim2.fromScale(reviveDone(char), 1)
		elseif down then
			title.Text = "YOU'RE DOWN"
			hint.Text = hold and "HOLDING THE WOUND" or "HOLD " .. Binds.label("Interact") .. " TO SLOW THE BLEEDING"
			fill.BackgroundColor3 = RED; fill.Size = UDim2.fromScale(math.clamp(left, 0, 1), 1)
		end
	end
	local now = os.clock()
	if now - lastCheck < 0.1 then return end
	lastCheck = now
	local seen, team = {}, plr:GetAttribute("HUDTeam")
	local function each(c, who)
		local at = c and c:GetAttribute("Downed") and c:FindFirstChild("HumanoidRootPart")
		if not at then return end
		seen[c] = true
		if not lastAt[c] or (lastAt[c] - at.Position).Magnitude > EVERY then
			lastAt[c] = at.Position
			spot(c, at.Position + at.CFrame.LookVector * -1.2 + V(math.random() - 0.5, 0, math.random() - 0.5) * 0.5)
		end
		if c == plr.Character or team and who:GetAttribute("HUDTeam") ~= team then return end
		local m = marks[c]
		if not m then m = mark(c, at); marks[c] = m end
		local helped = c:GetAttribute("Treated")
		m.fill.BackgroundColor3 = helped and WHITE or RED
		m.fill.Size = UDim2.fromScale(helped and reviveDone(c) or math.clamp(bleedLeft(c) / FULL, 0, 1), 1)
		m.text.Text = string.format("%dm", math.floor((cam.CFrame.Position - at.Position).Magnitude / 3.25 + 0.5))
	end
	for _, p in ipairs(Players:GetPlayers()) do each(p.Character, p) end
	for _, b in ipairs(CS:GetTagged("MatchBot")) do each(b, b) end
	for c, m in pairs(marks) do if not seen[c] then m.gui:Destroy(); marks[c] = nil end end
	for c in pairs(lastAt) do if not seen[c] then lastAt[c] = nil end end
	for _, p in pairs(pool) do
		local over = now - (p:GetAttribute("Till") or 0)
		if over > 0 then p.Transparency = 1 elseif over > -3 then p.Transparency = 1 + over / 3 * 0.9 end
	end
end)

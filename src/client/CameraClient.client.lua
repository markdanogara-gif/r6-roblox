-- Watching through cameras and drones.
--   Drone (5): open / close. LeanLeft / LeanRight (Q / E): previous / next. Mouse: look round.
--   Attackers see their side's drones; defenders see the wall cameras and their bulletproof cameras.
--   Your own drone: WASD drives, Vault (Space) hops, once every 3 s. Ping (Z) works from any view.
--   Hold Fire on an enemy you can see to scan them: everyone on your side gets a marker where they stood.
-- A camera that's been shot or hit by an EMP shows static. _G.CamsOpen = true while watching.
-- Views are the models tagged ObsCam (GadgetServer): attributes Side, Label, Eye (CFrame), Turn (degrees each way).
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Guns = RS:WaitForChild("Guns")
local Gd = require(Guns:WaitForChild("Gadgets"))
local Grenade = require(Guns:WaitForChild("Grenade"))
local Binds = require(RS:WaitForChild("Binds"))
local Sfx = require(RS:WaitForChild("Sfx"))
local remotes = RS:WaitForChild("MechRemotes")
local droneRemote, scanRemote = remotes:WaitForChild("Drone"), remotes:WaitForChild("Scan")
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local I = Gd.INFO.Drone
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

-- ===== the views you have =====
local function views()
	local side, t = plr:GetAttribute("TestSide"), {}
	for _, m in ipairs(CS:GetTagged("ObsCam")) do
		if m:IsDescendantOf(workspace) and m:GetAttribute("Side") == side and m.PrimaryPart then table.insert(t, m) end
	end
	local function rank(m)
		local mine = m:GetAttribute("Owner") == plr.UserId
		return (m:GetAttribute("Order") or (mine and 50 or 100)) * 1000 + m.PrimaryPart.Position.X % 100
	end
	table.sort(t, function(a, b) return rank(a) < rank(b) end)
	return t
end

-- ===== the overlay =====
local gui = Instance.new("ScreenGui"); gui.Name = "CameraHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 6; gui.Enabled = false
gui.Parent = plr:WaitForChild("PlayerGui")
local WHITE, RED, DIM = Color3.fromRGB(235, 238, 240), Color3.fromRGB(230, 60, 48), Color3.fromRGB(150, 156, 160)
local function box(parent, size, pos, color, tr, anchor)
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos; f.BackgroundColor3 = color; f.BackgroundTransparency = tr or 0; f.BorderSizePixel = 0
	f.AnchorPoint = anchor or Vector2.zero; f.Parent = parent; return f
end
local function text(parent, str, size, pos, align, anchor, font, w)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Text = str; t.TextSize = size; t.Font = font or Enum.Font.GothamBold; t.TextColor3 = WHITE
	t.Size = UDim2.fromOffset(w or 420, size + 8); t.Position = pos; t.AnchorPoint = anchor or Vector2.zero; t.TextXAlignment = align; t.TextStrokeTransparency = 0.75; t.Parent = parent; return t
end
local LEFT, MIDDLE, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
for _, v in ipairs({{UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0), 90}, {UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0.8), -90}, {UDim2.fromScale(0.16, 1), UDim2.fromScale(0, 0), 0}, {UDim2.fromScale(0.16, 1), UDim2.fromScale(0.84, 0), 180}}) do
	local f = box(gui, v[1], v[2], Color3.new(0, 0, 0)); local g = Instance.new("UIGradient"); g.Rotation = v[3]
	g.Transparency = NumberSequence.new(0.45, 1); g.Parent = f -- darker towards the edges
end
for _, c in ipairs({{0, 0}, {1, 0}, {0, 1}, {1, 1}}) do -- corner brackets
	local x, y = c[1], c[2]
	local at = UDim2.new(x, x == 0 and 46 or -46, y, y == 0 and 46 or -46)
	box(gui, UDim2.fromOffset(34, 2), at, WHITE, 0.25, Vector2.new(x, y)); box(gui, UDim2.fromOffset(2, 34), at, WHITE, 0.25, Vector2.new(x, y))
end
local dot = box(gui, UDim2.fromOffset(10, 10), UDim2.fromOffset(66, 69), RED); Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
local name = text(gui, "", 20, UDim2.fromOffset(84, 60), LEFT)
local count = text(gui, "", 14, UDim2.fromOffset(84, 86), LEFT, nil, Enum.Font.GothamMedium); count.TextColor3 = DIM
local clock = text(gui, "", 16, UDim2.new(1, -62, 0, 62), RIGHT, Vector2.new(1, 0), Enum.Font.Code)
local help = text(gui, "", 13, UDim2.new(0.5, 0, 1, -44), MIDDLE, Vector2.new(0.5, 1), Enum.Font.GothamMedium, 900); help.TextColor3 = Color3.fromRGB(205, 210, 212)
local strip = box(gui, UDim2.fromOffset(0, 40), UDim2.new(0.5, 0, 1, -76), Color3.new(0, 0, 0), 1, Vector2.new(0.5, 1))
local row = Instance.new("UIListLayout"); row.FillDirection = Enum.FillDirection.Horizontal; row.Padding = UDim.new(0, 6); row.HorizontalAlignment = Enum.HorizontalAlignment.Center; row.VerticalAlignment = Enum.VerticalAlignment.Center; row.Parent = strip
for _, d in ipairs({{0, -11, 1, 8}, {0, 11, 1, 8}, {-11, 0, 8, 1}, {11, 0, 8, 1}}) do box(gui, UDim2.fromOffset(d[3] == 1 and 2 or 8, d[4] == 1 and 2 or 8), UDim2.new(0.5, d[1], 0.5, d[2]), WHITE, 0.2, Vector2.new(0.5, 0.5)) end
local scanText = text(gui, "", 13, UDim2.new(0.5, 0, 0.5, 26), MIDDLE, Vector2.new(0.5, 0))
local scanBar = box(gui, UDim2.fromOffset(120, 4), UDim2.new(0.5, 0, 0.5, 50), Color3.new(0, 0, 0), 0.5, Vector2.new(0.5, 0)); scanBar.Visible = false
local scanFill = box(scanBar, UDim2.fromScale(0, 1), UDim2.new(), Color3.fromRGB(255, 190, 60))
local jumpBar = box(gui, UDim2.fromOffset(90, 3), UDim2.new(0.5, 0, 1, -128), Color3.new(0, 0, 0), 0.5, Vector2.new(0.5, 1))
local jumpFill = box(jumpBar, UDim2.fromScale(1, 1), UDim2.new(), WHITE)
-- static: a grid of grey squares that changes every frame
local static = box(gui, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(14, 15, 17), 0); static.ZIndex = 0; static.Visible = false
local specks = {}
for _ = 1, 150 do table.insert(specks, box(static, UDim2.new(), UDim2.new(), WHITE, 0.5)) end
local noSignal = text(static, "NO SIGNAL", 26, UDim2.fromScale(0.5, 0.5), MIDDLE, Vector2.new(0.5, 0.5)); noSignal.ZIndex = 3
local grade = Instance.new("ColorCorrectionEffect"); grade.Name = "CameraGrade"; grade.Saturation = -0.55; grade.Contrast = 0.12; grade.TintColor = Color3.fromRGB(224, 238, 240); grade.Enabled = false; grade.Parent = Lighting

local function icon(m, on) -- one square in the strip along the bottom
	local kind, bad = m:GetAttribute("Gadget"), m:GetAttribute("Dead") or m:GetAttribute("Disabled")
	local f = box(strip, UDim2.fromOffset(on and 46 or 38, on and 36 or 30), UDim2.new(), on and WHITE or Color3.fromRGB(20, 22, 24), on and 0 or 0.35)
	local col = bad and RED or on and Color3.fromRGB(20, 22, 24) or WHITE
	local c = box(f, UDim2.fromOffset(30, 20), UDim2.fromScale(0.5, 0.5), col, 1, Vector2.new(0.5, 0.5))
	if kind == "Drone" then
		box(c, UDim2.fromOffset(6, 16), UDim2.fromOffset(4, 2), col); box(c, UDim2.fromOffset(6, 16), UDim2.fromOffset(20, 2), col); box(c, UDim2.fromOffset(12, 6), UDim2.fromOffset(9, 7), col)
	else
		box(c, UDim2.fromOffset(17, 10), UDim2.fromOffset(4, 5), col); box(c, UDim2.fromOffset(5, 6), UDim2.fromOffset(22, 7), col)
		if kind == "BPCam" then for _, x in ipairs({0, 28}) do box(c, UDim2.fromOffset(2, 18), UDim2.fromOffset(x, 1), col) end else box(c, UDim2.fromOffset(3, 5), UDim2.fromOffset(8, 15), col) end
	end
	if bad then local x = box(f, UDim2.new(1.1, 0, 0, 2), UDim2.fromScale(0.5, 0.5), RED, 0, Vector2.new(0.5, 0.5)); x.Rotation = -38 end
end

-- ===== opening, closing, changing view =====
local open, cur = false, nil
local look = {} -- view -> {yaw, pitch}
local saved = {}
local burst = 0
local drive -- {model, pos, vel, yaw, sent, hop}
local HIDE = {"GameHUD", "MechHUD", "TestGroundHUD", "GadgetHUD", "RappelHUD", "GunHUD", "Minimap", "ThrowCrosshair"}
local smoked = false
local function smokeHidden(on) -- bulletproof cameras see through smoke
	if on == smoked and not on then return end
	smoked = on
	for _, c in ipairs(CS:GetTagged("SmokeCloud")) do
		for _, e in ipairs(c:GetDescendants()) do if e:IsA("ParticleEmitter") then pcall(function() e.LocalTransparencyModifier = on and 1 or 0 end) end end
	end
end
local function strip2()
	for _, c in ipairs(strip:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local list = views()
	for i, m in ipairs(list) do icon(m, m == cur); if m == cur then count.Text = i .. " / " .. #list end end
end
local function helpText()
	local l = Binds.label
	local mine = cur and cur:GetAttribute("Gadget") == "Drone" and cur:GetAttribute("Owner") == plr.UserId
	help.Text = (mine and ("WASD drive   ·   " .. l("Vault") .. " hop   ·   ") or "") .. l("LeanLeft") .. " / " .. l("LeanRight") .. " change view   ·   hold " .. l("Fire") .. " scan   ·   " .. l("Ping") .. " ping   ·   " .. l("Drone") .. " leave"
	jumpBar.Visible = mine == true
end
local function watch(m)
	if cur and cur ~= m then burst = os.clock() + 0.16; Sfx.Play("CamSwitch") end
	if drive and drive.model.Parent then
		for _, p in ipairs(drive.model:GetDescendants()) do if p:IsA("BasePart") then p.LocalTransparencyModifier = 0 end end
	end
	cur, drive = m, nil
	if not m then return end
	name.Text = m:GetAttribute("Label") or "CAMERA"
	if m:GetAttribute("Gadget") == "Drone" then
		local _, yaw = m.PrimaryPart.CFrame:ToOrientation()
		look[m] = look[m] or {yaw, 0}
		if m:GetAttribute("Owner") == plr.UserId then drive = {model = m, pos = m.PrimaryPart.Position, vel = Vector3.zero, sent = 0, hop = 0} end
	else look[m] = look[m] or {0, 0} end
	smokeHidden(m:GetAttribute("Gadget") == "BPCam")
	strip2(); helpText()
end
local function leave()
	if not open then return end
	open = false; _G.CamsOpen = nil; _G.MechMenuOpen = _G.TestMenuOpen == true
	saved.last = cur
	watch(nil); smokeHidden(false)
	gui.Enabled = false; grade.Enabled = false
	for g, on in pairs(saved.guis) do if g.Parent then g.Enabled = on end end
	cam.CFrame = saved.cf; cam.CameraType = Enum.CameraType.Custom
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
	Sfx.Play("CamClose")
	local tool = saved.tool
	if hum and hum.Health > 0 and tool and tool.Parent == plr.Backpack and not char:FindFirstChildOfClass("Tool") then hum:EquipTool(tool) end
end
local function enter()
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or _G.MechMenuOpen or _G.GadgetBusy or plr:GetAttribute("Vaulting") or plr:GetAttribute("MatchBusy") then return end
	if not plr:GetAttribute("TestSide") or MS:GetAttribute("Mode") == "Match" then return end
	local list = views()
	if #list == 0 then
		if _G.GadgetNote then _G.GadgetNote(plr:GetAttribute("TestSide") == "Attack" and "NO DRONES OUT: " .. Binds.label("DroneThrow") .. " THROWS ONE" or "NO CAMERAS LEFT", 2.5) end
		return
	end
	open = true
	local last = saved.last
	saved = {cf = cam.CFrame, tool = char:FindFirstChildOfClass("Tool") or _G.GadgetStow and _G.GadgetStow() or nil, guis = {}}
	hum:UnequipTools()
	for _, n in ipairs(HIDE) do local g = plr.PlayerGui:FindFirstChild(n); if g and g:IsA("ScreenGui") then saved.guis[g] = g.Enabled; g.Enabled = false end end
	_G.CamsOpen = true; _G.MechMenuOpen = true -- the game's keys rest; FPControls keeps the mouse locked
	cam.CameraType = Enum.CameraType.Scriptable
	gui.Enabled = true; grade.Enabled = true
	Sfx.Play("CamOpen")
	watch(last and table.find(list, last) and last or list[1])
end
local function cycle(d)
	local list = views()
	if #list == 0 then leave(); return end
	local i = table.find(list, cur) or 1
	watch(list[(i - 1 + d) % #list + 1])
end

UIS.InputBegan:Connect(function(i, gp)
	if gp then return end
	if Binds.is(i, "Drone") then if open then leave() else enter() end; return end
	if not open then return end
	if Binds.is(i, "LeanLeft") then cycle(-1) elseif Binds.is(i, "LeanRight") then cycle(1) end
end)
_G.DroneHop = function() -- FPControls owns the Vault key and passes it on
	if drive and drive.ground and os.clock() - drive.hop > I.JumpWait then drive.hop = os.clock(); drive.jump = true; Sfx.Play("DroneHop", drive.model.PrimaryPart) end
end
UIS.InputChanged:Connect(function(i)
	if not open or not cur or not look[cur] or i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	local l = look[cur]
	local k = 0.0042 * UIS.MouseDeltaSensitivity
	l[1] -= i.Delta.X * k; l[2] -= i.Delta.Y * k
	if cur:GetAttribute("Gadget") == "Drone" then l[2] = math.clamp(l[2], rad(-45), rad(60))
	else local t = rad(cur:GetAttribute("Turn") or 45); l[1] = math.clamp(l[1], -t, t); l[2] = math.clamp(l[2], -t * 0.7, t * 0.7) end
end)
local function hook(char) char:WaitForChild("Humanoid").Died:Connect(leave) end
plr.CharacterAdded:Connect(function(c) leave(); hook(c) end)
if plr.Character then task.spawn(hook, plr.Character) end
plr:GetAttributeChangedSignal("InMenu"):Connect(function() if plr:GetAttribute("InMenu") then leave() end end)
MS:GetAttributeChangedSignal("Mode"):Connect(leave)

-- ===== driving: a small ball that slides along whatever it touches =====
local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.RespectCanCollide = true; params.CollisionGroup = Grenade.GROUP
local GRAV, R = 60, I.Size
local function slowed(pos)
	for _, m in ipairs(CS:GetTagged("BarbedWire")) do
		if m:IsDescendantOf(workspace) and m:GetAttribute("Side") ~= "Attack" and (m:GetPivot().Position - pos).Magnitude < Gd.INFO.Wire.Radius then return Gd.INFO.Wire.DroneSlow end
	end
	return 1
end
local function step(d, dt)
	local ignore = {d.model, cam}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ignore, p.Character) end end
	params.FilterDescendantsInstances = ignore
	local l = look[d.model]
	local face = ANG(0, l[1], 0)
	local want = V((UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0), 0, (UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0))
	if want.Magnitude > 0 then want = face:VectorToWorldSpace(want.Unit) * I.Speed * slowed(d.pos) end
	local flat = V(d.vel.X, 0, d.vel.Z)
	flat += (want - flat) * math.min(1, dt * (d.ground and 9 or 2.5))
	local vy = d.vel.Y - GRAV * dt
	if d.jump then vy = math.sqrt(2 * GRAV * I.Jump); d.jump = nil end
	-- a stair or kerb in the way: hop up it
	if d.ground and flat.Magnitude > 2 then
		local dir = flat.Unit
		if workspace:Raycast(d.pos - V(0, R * 0.5, 0), dir * (R + 0.35), params) then
			local top = workspace:Raycast(d.pos + V(0, 1.25, 0) + dir * (R + 0.45), V(0, -1.6, 0), params)
			local h = top and top.Position.Y - (d.pos.Y - R)
			if h and h > 0.05 and h < 1.2 and not workspace:Raycast(d.pos, V(0, h + R + 0.1, 0), params) then vy = math.max(vy, math.sqrt(2 * GRAV * (h + 0.12))) end
		end
	end
	local vel = V(flat.X, vy, flat.Z)
	local left = vel * dt
	d.ground = false
	for _ = 1, 4 do
		if left.Magnitude < 1e-4 then break end
		local hit = workspace:Spherecast(d.pos, R, left, params)
		if not hit then d.pos += left; break end
		local go = left.Unit * math.max(0, hit.Distance - 0.01)
		d.pos += go; left -= go
		local n = hit.Normal
		if n.Y > 0.6 then d.ground = true end
		left -= n * math.min(0, left:Dot(n)); vel -= n * math.min(0, vel:Dot(n))
		d.pos += n * 0.004
	end
	if not d.ground and workspace:Spherecast(d.pos, R * 0.9, V(0, -0.09, 0), params) then d.ground = true end
	d.vel = vel
	if d.pos.Y < -60 then d.pos = d.safe or d.pos; d.vel = Vector3.zero elseif d.ground then d.safe = d.pos end
end

-- ===== scanning =====
local scanT, scanOn
local function enemies()
	local t, side = {}, plr:GetAttribute("TestSide")
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr and p.Character and p:GetAttribute("TestSide") and p:GetAttribute("TestSide") ~= side and not p:GetAttribute("InMenu") then table.insert(t, p.Character) end
	end
	for _, m in ipairs(workspace:GetChildren()) do if m:IsA("Model") and (m.Name == "Target" or m.Name == "TestDummy") then table.insert(t, m) end end
	return t
end
local sight = RaycastParams.new(); sight.FilterType = Enum.RaycastFilterType.Exclude
local function spotted()
	local best, bestDot = nil, 0.985
	for _, m in ipairs(enemies()) do
		local head, hum = m:FindFirstChild("Head"), m:FindFirstChildOfClass("Humanoid")
		local root = m:FindFirstChild("HumanoidRootPart") or head
		if root and hum and hum.Health > 0 then
			local to = root.Position - cam.CFrame.Position
			local d = to.Unit:Dot(cam.CFrame.LookVector)
			if to.Magnitude < 3 then d += 0.1 end
			if d > bestDot then
				sight.FilterDescendantsInstances = {m, cur, cam, plr.Character}
				if not workspace:Raycast(cam.CFrame.Position, to, sight) then best, bestDot = m, d end
			end
		end
	end
	return best
end
scanRemote.OnClientEvent:Connect(function(target, secs) -- a marker where they were standing
	local root = target and (target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart)
	if not root then return end
	local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1; a.Size = V(0.2, 0.2, 0.2); a.Position = root.Position; a.Parent = cam
	local bb = Instance.new("BillboardGui"); bb.AlwaysOnTop = true; bb.Size = UDim2.fromOffset(40, 40); bb.Adornee = a; bb.ResetOnSpawn = false; bb.Parent = plr.PlayerGui
	local d = box(bb, UDim2.fromOffset(20, 20), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(255, 176, 40), 0, Vector2.new(0.5, 0.5)); d.Rotation = 45
	local s = Instance.new("UIStroke"); s.Color = Color3.new(0, 0, 0); s.Transparency = 0.4; s.Thickness = 2; s.Parent = d
	box(bb, UDim2.fromOffset(3, 8), UDim2.fromScale(0.5, 0.45), Color3.new(0, 0, 0), 0, Vector2.new(0.5, 0.5)); box(bb, UDim2.fromOffset(3, 3), UDim2.fromScale(0.5, 0.64), Color3.new(0, 0, 0), 0, Vector2.new(0.5, 0.5))
	Sfx.Play("ScanDone")
	task.delay(secs or 5, function() bb:Destroy(); a:Destroy() end)
end)

local lastList = 0
RunService:BindToRenderStep("CameraView", Enum.RenderPriority.Last.Value, function(dt)
	if not open then return end
	if not cur or not cur.Parent then burst = os.clock() + 0.4; look[cur or 0] = nil; cycle(1); if not open or not cur then return end end
	local kind, l = cur:GetAttribute("Gadget"), look[cur]
	local bad = cur:GetAttribute("Dead") or cur:GetAttribute("Disabled")
	if drive then
		if not bad then
			dt = math.min(dt, 0.1)
			local n = math.max(1, math.ceil(dt / (1 / 60)))
			for _ = 1, n do step(drive, dt / n) end
		end
		local cf = CF(drive.pos) * ANG(0, l[1], 0)
		cur.PrimaryPart.CFrame = cf
		for _, p in ipairs(cur:GetDescendants()) do if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 end end
		if os.clock() - drive.sent > 0.05 and (not drive.last or (drive.last.Position - cf.Position).Magnitude > 0.005 or drive.last.LookVector:Dot(cf.LookVector) < 0.99999) then
			drive.sent = os.clock(); drive.last = cf; droneRemote:FireServer("Drive", cur, cf)
		end
		cam.CFrame = cf * CF(0, 0.1, 0) * ANG(l[2], 0, 0) * CF(0, 0, -0.12)
		jumpFill.Size = UDim2.fromScale(math.clamp((os.clock() - drive.hop) / I.JumpWait, 0, 1), 1)
	elseif kind == "Drone" then cam.CFrame = cur.PrimaryPart.CFrame * CF(0, 0.1, -0.22)
	else cam.CFrame = cur:GetAttribute("Eye") * ANG(0, l[1], 0) * ANG(l[2], 0, 0) end
	cam.FieldOfView = kind == "Drone" and 80 or 72
	local char = plr.Character -- from out here you can see yourself
	if char then for _, p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") then p.LocalTransparencyModifier = 0 end end end
	-- static
	local snow = bad or os.clock() < burst
	static.Visible = snow == true
	static.BackgroundTransparency = bad and 0 or 0.35
	noSignal.Text = cur:GetAttribute("Dead") and "CAMERA DESTROYED" or bad and "SIGNAL JAMMED" or ""
	if snow then
		for _, s in ipairs(specks) do
			local g = math.random()
			s.Size = UDim2.new(0.01 + math.random() * 0.12, 0, 0, math.random(1, 5)); s.Position = UDim2.fromScale(math.random(), math.random())
			s.BackgroundColor3 = Color3.new(g, g, g); s.BackgroundTransparency = 0.35 + math.random() * 0.5
		end
	end
	dot.Visible = not bad and os.clock() % 1.2 < 0.7
	clock.Text = os.date("%H:%M:%S") .. string.format(":%02d", (os.clock() * 25) % 25)
	-- scan
	local seen = not bad and Binds.down("Fire") and spotted() or nil
	if seen and seen == scanOn then
		if scanT and os.clock() - scanT >= 1 then scanRemote:FireServer(seen); scanT = nil
		end
	else scanOn = seen; scanT = seen and os.clock() or nil end
	scanBar.Visible = scanT ~= nil; scanText.Text = scanT and "SCANNING" or ""
	scanFill.Size = UDim2.fromScale(scanT and math.min(1, os.clock() - scanT) or 0, 1)
	if os.clock() - lastList > 0.5 then lastList = os.clock(); strip2(); if smoked then smokeHidden(true) end end
end)
task.spawn(function() -- how many views there are, for the HUD
	while true do plr:SetAttribute("HUD_Cams", #views()); task.wait(0.5) end
end)

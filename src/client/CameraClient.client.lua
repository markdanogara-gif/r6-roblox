-- Watching through cameras and drones.
--   Drone (5): open / close. LeanLeft / LeanRight (Q / E): previous / next. Mouse: look round.
--   Attackers see their side's drones; defenders see the wall cameras and their bulletproof cameras.
--   Your own drone: WASD drives, hold Sprint (Shift) to boost, Vault (Space) hops, every INFO.Drone.JumpWait seconds. Ping (Z) works from any view.
--   Hold Grenade (X) for a second to scan: every opponent in the picture gets a red ping where they stand, for everyone on your side.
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
local Melee = require(Guns:WaitForChild("Melee"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local I = Gd.INFO.Drone
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

-- ===== the views you have =====
local seen = 0
local function views()
	local side, t = plr:GetAttribute("TestSide"), {}
	for _, m in ipairs(CS:GetTagged("ObsCam")) do
		if m:IsDescendantOf(workspace) and m:GetAttribute("Side") == side and m.PrimaryPart then
			table.insert(t, m)
			if not m:GetAttribute("Seen") then seen += 1; m:SetAttribute("Seen", seen) end
		end
	end
	local function rank(m) -- wall cameras, then your own, then your team's, each in the order they turned up
		return (m:GetAttribute("Order") or (m:GetAttribute("Owner") == plr.UserId and 50 or 100)) * 1e5 + m:GetAttribute("Seen")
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
local edges, hurtAt = {}, -9 -- they flash red when you're hit
for _, v in ipairs({{UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0), 90}, {UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0.8), -90}, {UDim2.fromScale(0.16, 1), UDim2.fromScale(0, 0), 0}, {UDim2.fromScale(0.16, 1), UDim2.fromScale(0.84, 0), 180}}) do
	local f = box(gui, v[1], v[2], Color3.new(0, 0, 0)); local g = Instance.new("UIGradient"); g.Rotation = v[3]
	g.Transparency = NumberSequence.new(0.45, 1); g.Parent = f; f.Visible = false; table.insert(edges, f)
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
local left = text(gui, "", 24, UDim2.new(0.5, 0, 0, 56), MIDDLE, Vector2.new(0.5, 0)) -- a match's clock
local help = text(gui, "", 13, UDim2.new(0.5, 0, 1, -44), MIDDLE, Vector2.new(0.5, 1), Enum.Font.GothamMedium, 900); help.TextColor3 = Color3.fromRGB(205, 210, 212)
local strip = box(gui, UDim2.fromOffset(0, 40), UDim2.new(0.5, 0, 1, -76), Color3.new(0, 0, 0), 1, Vector2.new(0.5, 1))
local row = Instance.new("UIListLayout"); row.FillDirection = Enum.FillDirection.Horizontal; row.Padding = UDim.new(0, 6); row.HorizontalAlignment = Enum.HorizontalAlignment.Center; row.VerticalAlignment = Enum.VerticalAlignment.Center; row.Parent = strip
for _, d in ipairs({{0, -11, 1, 8}, {0, 11, 1, 8}, {-11, 0, 8, 1}, {11, 0, 8, 1}}) do box(gui, UDim2.fromOffset(d[3] == 1 and 2 or 8, d[4] == 1 and 2 or 8), UDim2.new(0.5, d[1], 0.5, d[2]), WHITE, 0.2, Vector2.new(0.5, 0.5)) end
local scanText = text(gui, "", 13, UDim2.new(0.5, 0, 0.5, 34), MIDDLE, Vector2.new(0.5, 0))
local scanBar = box(gui, UDim2.fromOffset(120, 4), UDim2.new(0.5, 0, 0.5, 24), Color3.new(0, 0, 0), 0.5, Vector2.new(0.5, 0)); scanBar.Visible = false -- fills while you hold the scan key
local scanFill = box(scanBar, UDim2.fromScale(0, 1), UDim2.new(), WHITE)
local jumpBar = box(gui, UDim2.fromOffset(90, 3), UDim2.new(0.5, 0, 1, -128), Color3.new(0, 0, 0), 0.5, Vector2.new(0.5, 1))
local jumpFill = box(jumpBar, UDim2.fromScale(1, 1), UDim2.new(), WHITE)
-- static: a grid of grey squares that changes every frame
local static = box(gui, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(14, 15, 17), 0); static.ZIndex = 0; static.Visible = false
local specks = {}
for _ = 1, 150 do table.insert(specks, box(static, UDim2.new(), UDim2.new(), WHITE, 0.5)) end
local noSignal = text(static, "NO SIGNAL", 26, UDim2.fromScale(0.5, 0.5), MIDDLE, Vector2.new(0.5, 0.5)); noSignal.ZIndex = 3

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
-- The ability HUD stays visible on Relay's drone feed.
do
	local ability = remotes:WaitForChild("OperatorAbility")
	local roster = require(RS:WaitForChild("Loadouts")).ById
	local layer = Instance.new("ScreenGui")
	layer.Name, layer.ResetOnSpawn, layer.DisplayOrder = "OperatorAbility",false,22
	layer.Parent = plr.PlayerGui
	local label = Instance.new("TextLabel")
	label.AnchorPoint, label.Position = Vector2.new(1,1),UDim2.new(.97,0,.78,0)
	label.Size = UDim2.fromOffset(260,34)
	label.Font, label.TextSize = Enum.Font.GothamBold,14
	label.BackgroundColor3, label.BackgroundTransparency = Color3.fromRGB(15,22,32),.18
	label.BorderSizePixel, label.Visible, label.Parent = 0,false,layer
	local note, untilTime = "",0
	ability.OnClientEvent:Connect(function(reason) note,untilTime = reason,os.clock()+1.6 end)
	local function current()
		local c = plr.Character
		local op = c and roster[c:GetAttribute("OperatorReady")]
		if not op or plr:GetAttribute("InMenu") or plr:GetAttribute("MatchFrozen") or c:GetAttribute("Downed")
			or not c:FindFirstChildOfClass("Humanoid") or c.Humanoid.Health <= 0 then return end
		if open then
			if op.Id ~= "Relay" then return end
		elseif _G.MechMenuOpen then return end
		return op,c
	end
	UIS.InputBegan:Connect(function(input,processed)
		if processed or not Binds.is(input,"Ability") then return end
		local op = current()
		if not op then return end
		ability:FireServer(cam.CFrame.LookVector,open and cur or nil)
	end)
	local nextDraw = 0
	RunService.Heartbeat:Connect(function()
		if os.clock() < nextDraw then return end
		nextDraw = os.clock()+.1
		local op,c = current()
		label.Visible = op ~= nil
		if not op then return end
		local left = c:GetAttribute("AbilityUses") or 0
		local waitFor = math.ceil((c:GetAttribute("AbilityNext") or 0)-workspace:GetServerTimeNow())
		local suffix = left == 0 and "EMPTY" or waitFor > 0 and waitFor.."s" or tostring(left)
		label.TextColor3 = left>0 and waitFor<=0 and Color3.fromRGB(255,195,95) or Color3.fromRGB(180,186,196)
		label.Text = os.clock()<untilTime and note or string.format("[%s]   %s    /    %s",Binds.label("Ability"),op.Ability,suffix)
	end)
end
local scan -- set below
local look = {} -- view -> {yaw, pitch}
local saved = {}
local drive -- {model, pos, vel, sent, ground}
local coast = {} -- drones you've let go of that are still rolling or in the air: model -> drive
local idx = 1 -- where the current view is in the strip
local shown, parts, body = "", {}, {} -- what the strip shows; the parts of the drone you're driving; your own body's
local HIDE = {"GameHUD", "MechHUD", "TestGroundHUD", "GadgetHUD", "RappelHUD", "GunHUD", "Minimap", "ThrowCrosshair"}
local smoked = false
local function smokeHidden(on) -- bulletproof cameras see through smoke
	if on == smoked and not on then return end
	smoked = on
	for _, c in ipairs(CS:GetTagged("SmokeCloud")) do
		for _, e in ipairs(c:GetDescendants()) do if e:IsA("ParticleEmitter") then pcall(function() e.LocalTransparencyModifier = on and 1 or 0 end) end end
	end
end
local function strip2(force)
	local list = views()
	idx = table.find(list, cur) or idx
	local now = plr:GetAttribute("TestSide") or ""
	for i, m in ipairs(list) do now ..= i .. (m == cur and "*" or "") .. m:GetAttribute("Seen") .. ((m:GetAttribute("Dead") or m:GetAttribute("Disabled")) and "x" or "") .. "," end
	if now == shown and not force then return end
	shown = now
	for _, c in ipairs(strip:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for i, m in ipairs(list) do icon(m, m == cur) end
	count.Text = idx .. " / " .. #list
end
local function bodyParts()
	body = {}
	for _, p in ipairs(plr.Character and plr.Character:GetDescendants() or {}) do if p:IsA("BasePart") and not p:FindFirstAncestorOfClass("Tool") then table.insert(body, p) end end
end
local function helpText()
	local l = Binds.label
	local mine = cur and cur:GetAttribute("Gadget") == "Drone" and cur:GetAttribute("Owner") == plr.UserId
	help.Text = (mine and ("WASD drive   ·   hold " .. l("Sprint") .. " boost   ·   " .. l("Vault") .. " hop   ·   ") or "") .. l("LeanLeft") .. " / " .. l("LeanRight") .. " change view   ·   " .. "hold " .. l("Grenade") .. " scan   ·   " .. l("Ping") .. " ping   ·   " .. l("Drone") .. " leave"
	jumpBar.Visible = mine == true
end
local function watch(m)
	if cur and cur ~= m then Sfx.Play("CamSwitch") end
	if drive and drive.model.Parent then coast[drive.model] = drive; drive.t0 = os.clock() end
	for _, p in ipairs(parts) do p.LocalTransparencyModifier = 0 end
	parts = {}
	cur, drive = m, nil
	if not m then return end
	name.Text = m:GetAttribute("Label") or "CAMERA"
	if m:GetAttribute("Gadget") == "Drone" then
		local _, yaw = m.PrimaryPart.CFrame:ToOrientation()
		look[m] = look[m] or {yaw, 0}
		if m:GetAttribute("Owner") == plr.UserId then drive = coast[m] or {model = m, pos = m.PrimaryPart.Position, vel = Vector3.zero, sent = 0, back = m:GetAttribute("SnapBack")}; coast[m] = nil end
	else look[m] = look[m] or {0, 0} end
	if drive then -- you look out from inside it
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then table.insert(parts, p); p.LocalTransparencyModifier = 1 end end
	end
	smokeHidden(m:GetAttribute("Gadget") == "BPCam")
	strip2(); helpText()
end
local function leave()
	if not open then return end
	open = false; _G.CamsOpen = nil; _G.MechMenuOpen = _G.TestMenuOpen == true
	saved.last = cur
	watch(nil); smokeHidden(false)
	gui.Enabled = false; 
	for m in pairs(look) do if not m.Parent then look[m] = nil end end
	for g, on in pairs(saved.guis) do
		if g.Name == "TestGroundHUD" then on = MS:GetAttribute("Mode") ~= "Match" and not plr:GetAttribute("InMenu") and MS:GetAttribute("HouseFloor") ~= nil end -- (may have changed since)
		if g.Parent then g.Enabled = on end
	end
	cam.CFrame = saved.cf; cam.FieldOfView = saved.fov; cam.CameraType = Enum.CameraType.Custom
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		cam.CameraSubject = hum
		if hum == saved.hum then
			hum.AutoRotate = saved.turn
			if hum.Health > 0 then for _, p in ipairs(body) do p.LocalTransparencyModifier = 1 end end -- first person again
		end
	end
	body = {}
	Sfx.Play("CamClose")
	local tool = saved.tool
	if hum and hum.Health > 0 and tool and tool.Parent == plr.Backpack and not char:FindFirstChildOfClass("Tool") then hum:EquipTool(tool) end
end
local function enter()
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or _G.MechMenuOpen or _G.GadgetBusy or _G.GunFlipping or plr:GetAttribute("Vaulting") or plr:GetAttribute("MatchBusy") then return end
	if not plr:GetAttribute("TestSide") then return end
	if plr:GetAttribute("ThrowAim") or Melee.State() or cam:FindFirstChild("GrenadeHands") or cam:FindFirstChild("DroneHands") then return end -- hands full
	local list = views()
	if #list == 0 then
		local why = "NO CAMERAS LEFT"
		if plr:GetAttribute("TestSide") == "Attack" then
			why = (plr:GetAttribute("HUD_Drones") or I.keep) > 0 and "NO DRONES OUT: " .. Binds.label("DroneThrow") .. " THROWS ONE" or "NO DRONES LEFT"
			for _, m in ipairs(workspace.Gadgets:GetChildren()) do
				if m:GetAttribute("Gadget") == "Drone" and m:GetAttribute("Owner") == plr.UserId then why = "YOUR DRONE IS STILL LANDING" end
			end
		end
		if _G.GadgetNote then _G.GadgetNote(why, 2.5) end
		return
	end
	open = true
	local last = saved.last
	saved = {cf = cam.CFrame, fov = cam.FieldOfView, hum = hum, turn = hum.AutoRotate, tool = char:FindFirstChildOfClass("Tool") or _G.GadgetStow and _G.GadgetStow() or nil, guis = {}}
	hum:UnequipTools(); hum.AutoRotate = false -- or the body turns with the camera you're watching
	bodyParts()
	for _, n in ipairs(HIDE) do local g = plr.PlayerGui:FindFirstChild(n); if g and g:IsA("ScreenGui") then saved.guis[g] = g.Enabled; g.Enabled = false end end
	_G.CamsOpen = true; _G.MechMenuOpen = true -- the game's keys rest; FPControls keeps the mouse locked
	cam.CameraType = Enum.CameraType.Scriptable
	gui.Enabled = true
	Sfx.Play("CamOpen")
	if not table.find(list, last) or last:GetAttribute("Dead") then
		last = list[1]
		for _, m in ipairs(list) do if not m:GetAttribute("Dead") then last = m; break end end
	end
	watch(last)
end
local function cycle(d)
	local list = views()
	if #list == 0 then leave(); return end
	local i = table.find(list, cur)
	i = i and (i - 1 + d) % #list + 1 or math.min(idx, #list) -- it's gone: whatever took its place
	if list[i] ~= cur then watch(list[i]) end
end

UIS.InputBegan:Connect(function(i, gp)
	if gp then return end
	if Binds.is(i, "Drone") then if open then leave() else enter() end; return end
	if not open then return end
	if Binds.is(i, "LeanLeft") then cycle(-1) elseif Binds.is(i, "LeanRight") then cycle(1) elseif Binds.is(i, "Grenade") then scan() end
end)
_G.DroneHop = function() -- FPControls owns the Vault key and passes it on
	local l = drive and look[drive.model]
	if l and drive.ground and not cur:GetAttribute("Disabled") and os.clock() - (l.hop or -9) > I.JumpWait then l.hop = os.clock(); drive.jump = true; Sfx.Play("DroneHop", drive.model.PrimaryPart) end
end
UIS.InputChanged:Connect(function(i)
	if not open or not cur or not look[cur] or i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	local l = look[cur]
	l[1] -= i.Delta.X * 0.0042 * (plr:GetAttribute("SensX") or 1); l[2] -= i.Delta.Y * 0.0042 * (plr:GetAttribute("SensY") or 1)
	if cur:GetAttribute("Gadget") == "Drone" then l[2] = math.clamp(l[2], rad(-45), rad(60))
	else local t = rad(cur:GetAttribute("Turn") or 45); l[1] = math.clamp(l[1], -t, t); l[2] = math.clamp(l[2], -t * 0.7, t * 0.7) end
end)
local function hook(char)
	local hum = char:WaitForChild("Humanoid")
	local hp = hum.Health
	hum.Died:Connect(leave)
	hum.HealthChanged:Connect(function(h) if h < hp then hurtAt = os.clock() end; hp = h end)
end
plr.CharacterAdded:Connect(function(c) leave(); hook(c) end)
if plr.Character then task.spawn(hook, plr.Character) end
plr:GetAttributeChangedSignal("InMenu"):Connect(function() if plr:GetAttribute("InMenu") then leave() end end)
MS:GetAttributeChangedSignal("Mode"):Connect(leave)
plr:GetAttributeChangedSignal("Downed"):Connect(function() if plr:GetAttribute("Downed") then leave() end end)
plr:GetAttributeChangedSignal("MatchFrozen"):Connect(function() if not plr:GetAttribute("MatchFrozen") then leave() end end) -- prep is over: back to yourself, as in Siege

-- ===== driving: a small ball that slides along whatever it touches =====
local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.RespectCanCollide = true; params.CollisionGroup = Grenade.GROUP
local GRAV, R = 60, I.Size
local SIDES = {V(0, 1, 0), V(0, -1, 0), V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1)}
local function slowed(pos)
	for _, m in ipairs(CS:GetTagged("BarbedWire")) do
		if m:IsDescendantOf(workspace) and m:GetAttribute("Side") ~= "Attack" and (m:GetPivot().Position - pos).Magnitude < Gd.INFO.Wire.Radius then return Gd.INFO.Wire.DroneSlow end
	end
	return 1
end
local function boosting(d) return Binds.down("Sprint") and not d.model:GetAttribute("Disabled") end
-- the floor under a drone, and the ramp it makes of a stair: each step's edge joined to the next
local CLIMB = 1.2 -- the tallest step it takes
local LONG, GAP = 1.2, 0.15 -- half the straight edge's length, and how often the floor is felt along it
local function drop(p, from) -- how high the floor is under p, looking down from that height, or nil (a wall, or nothing)
	local hit = workspace:Raycast(V(p.X, from, p.Z), V(0, -2 * CLIMB, 0), params)
	return hit and hit.Normal.Y > 0.6 and hit.Position.Y or nil
end
local function floorAt(p, dir, g) -- g = the floor right under p
	local best = g
	local behind, front = {}, {}
	for side, list in pairs({[-1] = behind, [1] = front}) do
		local last = g
		for i = 1, LONG / GAP do
			local at = p + dir * side * i * GAP
			local h = drop(at, last + CLIMB)
			if h and h > last + 0.08 then -- a step up has a front to it; if you can see under, it's a shelf or a slat to drive beneath
				local before = at - dir * side * GAP
				if not workspace:Raycast(V(before.X, last + R, before.Z), dir * side * (GAP + 0.1), params) and not workspace:Raycast(V(before.X, last + 0.06, before.Z), dir * side * (GAP + 0.1), params) then h = drop(at, last + R) end
			end
			if not h or math.abs(h - last) > CLIMB then break end
			if math.abs(h - last) > 0.04 then -- a step: where exactly its edge is
				local up = h > last
				local from = up and at - dir * side * GAP or at
				local face = workspace:Raycast(V(from.X, (h + last) / 2, from.Z), dir * (up and side or -side) * (GAP + 0.05), params)
				if face then table.insert(list, {math.max((i - 1) * GAP + 0.001, up and (i - 1) * GAP + face.Distance or i * GAP - face.Distance), math.max(h, last)}) end
			end
			last = h
			table.insert(list, {i * GAP, h})
		end
	end
	for _, a in ipairs(behind) do
		for _, b in ipairs(front) do best = math.max(best, a[2] + (b[2] - a[2]) * a[1] / (a[1] + b[1])) end
	end
	return best
end
local function smash(d, hit, vel) -- fast enough at a window: straight through it
	if not Grenade.Smashes(hit.Instance, vel, hit.Normal) then return false end
	d.broke = d.broke or {}; table.insert(d.broke, hit.Instance); params:AddToFilter(hit.Instance)
	droneRemote:FireServer("Smash", d.model, hit.Instance)
	return true
end
local function step(d, dt, live) -- live = you're at the controls
	local from = d.pos
	local l = look[d.model]
	local face = ANG(0, l[1], 0)
	local want = not live and Vector3.zero or V((UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0), 0, (UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0))
	if want.Magnitude > 0 then want = face:VectorToWorldSpace(want.Unit) * (boosting(d) and I.Boost or I.Speed) * slowed(d.pos) end
	local flat = V(d.vel.X, 0, d.vel.Z)
	flat += (want - flat) * math.min(1, dt * (d.ground and 9 or 2.5))
	local vy = d.vel.Y - GRAV * dt
	if d.jump then vy = math.sqrt(2 * GRAV * I.Jump); d.jump = nil end
	-- parked: nothing moves at all, as long as the floor's still there
	local here = d.ground and not d.jump and vy <= 0 and drop(d.pos, d.pos.Y) or nil
	d.still = here and want.Magnitude == 0 and flat.Magnitude < 0.3 and (d.still or 0) + dt or 0
	if d.still > 0.3 then
		d.parked = d.parked or here
		if math.abs(here - d.parked) < 0.02 then d.vel = Vector3.zero; return end
	end
	d.parked = nil
	-- rolling: stairs and kerbs are ramps. A straight edge laid along the floor under it is what the wheels follow
	local vel = V(flat.X, vy, flat.Z)
	if here then
		local dir = flat.Magnitude > 0.2 and flat.Unit or face.LookVector
		local n = flat * dt
		local ahead = d.pos + n
		if n.Magnitude > 1e-5 then
			local g = drop(ahead, d.pos.Y + 0.15)
			local lift = g and math.max(0, floorAt(ahead, dir, g) + R + 0.02 - d.pos.Y) or 0 -- at the height the ramp will have it
			if lift > 0 and workspace:Raycast(d.pos, V(0, lift + R, 0), params) then lift = 0 end
			local up = V(0, lift + R * 0.5, 0) -- (the chassis: the wheels take the step's edge)
			local hit = workspace:Spherecast(d.pos + up, R * 0.9, n, params)
			if hit and smash(d, hit, flat) then hit = nil end
			if hit then
				local out = V(hit.Normal.X, 0, hit.Normal.Z)
				out = out.Magnitude > 0.01 and out.Unit or -dir
				ahead = d.pos + n.Unit * math.max(0, hit.Distance - 0.01)
				local slide = (n - n.Unit * hit.Distance); slide -= out * math.min(0, slide:Dot(out))
				if slide.Magnitude > 1e-4 and not workspace:Spherecast(ahead + up, R * 0.9, slide, params) then ahead += slide end
				vel -= out * math.min(0, vel:Dot(out))
			end
		end
		local g = drop(ahead, d.pos.Y + 0.15)
		if g and math.abs(g - here) < CLIMB then
			local y = floorAt(ahead, dir, g)
			local now = d.floor or d.pos.Y - R - 0.02
			y = now + (y - now) * (1 - math.exp(-110 * dt)) -- soft wheels
			local up = y + R + 0.02 - d.pos.Y
			if up <= 0 or not workspace:Raycast(d.pos, V(0, up + R, 0), params) then
				d.floor = y
local f, r = drop(ahead + dir * 0.3, d.pos.Y + 0.3), drop(ahead - dir * 0.3, d.pos.Y + 0.3)
				d.pitch = f and r and math.atan2(floorAt(ahead + dir * 0.3, dir, f) - floorAt(ahead - dir * 0.3, dir, r), 0.6) * dir:Dot(face.LookVector) or 0
				d.pos = V(ahead.X, y + R + 0.02, ahead.Z); d.vel = V(vel.X, 0, vel.Z)
				if d.pos.Y > -60 then d.safe = d.pos end
				if not workspace:Raycast(from, d.pos - from, params) then return end
				d.pos = from
			end
		end
	end
	-- in the air (or somewhere awkward): a ball that slides along whatever it touches
	d.floor = nil; d.pitch = 0
	local left = vel * dt
	local wasUp, fell = not d.ground, vel.Y
	d.ground = false
	for _ = 1, 4 do
		if left.Magnitude < 1e-4 then break end
		local hit = workspace:Spherecast(d.pos, R, left, params)
		if hit and smash(d, hit, vel) then hit = workspace:Spherecast(d.pos, R, left, params) end
		if not hit then d.pos += left; break end
		local go = left.Unit * math.max(0, hit.Distance - 0.01)
		d.pos += go; left -= go
		local n = hit.Normal
		if n.Y > 0.6 then d.ground = true end
		left -= n * math.min(0, left:Dot(n)); vel -= n * math.min(0, vel:Dot(n))
		d.pos += n * 0.004
	end
	if not d.ground and vel.Y <= 0 and workspace:Spherecast(d.pos, R * 0.9, V(0, -0.09, 0), params) then d.ground = true end
	if d.ground and wasUp and fell < -5 then Sfx.Play("DroneLand", d.model.PrimaryPart, math.clamp(-fell / 18, 0.35, 1)) end
	if workspace:Raycast(from, d.pos - from, params) then -- something went up right where it was: never through it
		d.pos = from; vel = Vector3.zero
		for _, n in ipairs(SIDES) do
			local hit = workspace:Raycast(from, n * -R, params)
			if hit then d.pos += n * (R + 0.01 - hit.Distance) end
		end
	end
	d.vel = vel
	if d.pos.Y < -60 then d.pos = d.safe or d.pos; d.vel = Vector3.zero elseif d.ground then d.safe = d.pos end
end

local function move(d, dt, live)
	local ignore = {d.model, cam}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ignore, p.Character) end end
	for _, p in ipairs(d.broke or {}) do table.insert(ignore, p) end -- (glass it has just gone through)
	params.FilterDescendantsInstances = ignore
	local back = d.model:GetAttribute("SnapBack") -- the server didn't take the last move: carry on from where it has it
	if back ~= d.back then d.back = back; d.pos = back.Position; d.vel = Vector3.zero; d.last = nil end
	dt = math.min(dt, 0.1)
	local n = math.max(1, math.ceil(dt * 60 - 0.01))
	for _ = 1, n do step(d, dt / n, live) end
	d.tip = (d.tip or 0) + ((d.pitch or 0) - (d.tip or 0)) * (1 - math.exp(-14 * dt))
	local cf = CF(d.pos) * ANG(0, look[d.model][1], 0) * ANG(d.tip, 0, 0)
	d.model.PrimaryPart.CFrame = cf
	if os.clock() - d.sent > 0.05 and (not d.last or (d.last.Position - cf.Position).Magnitude > 0.005 or d.last.LookVector:Dot(cf.LookVector) < 0.99999) then
		d.sent = os.clock(); d.last = cf; droneRemote:FireServer("Drive", d.model, cf)
	end
	return cf
end

-- ===== scanning =====
local scanned, scanNote = -9, ""
local function enemies()
	local t, side = {}, plr:GetAttribute("TestSide")
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr and p.Character and p:GetAttribute("TestSide") and p:GetAttribute("TestSide") ~= side and not p:GetAttribute("InMenu") then table.insert(t, p.Character) end
	end
	for _, m in ipairs(workspace:GetChildren()) do if m:IsA("Model") and (m.Name == "Target" or m.Name == "TestDummy") then table.insert(t, m) end end
	for _, m in ipairs(CS:GetTagged("MatchBot")) do if m:IsDescendantOf(workspace) and m:GetAttribute("Side") ~= side then table.insert(t, m) end end
	return t
end
local sight = RaycastParams.new(); sight.FilterType = Enum.RaycastFilterType.Exclude; sight.RespectCanCollide = true
local function clear(m, at) -- nothing but glass between the camera and there
	local from, skip = cam.CFrame.Position, {m, cur, cam, plr.Character}
	for _ = 1, 4 do
		sight.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(from, at - from, sight)
		if not hit then return true end
		if not hit.Instance:GetAttribute("Glass") then return false end
		table.insert(skip, hit.Instance)
	end
	return false
end
local function inView(p) -- inside the picture
	local at = cam.CFrame:PointToObjectSpace(p)
	local tall = math.tan(rad(cam.FieldOfView) / 2) * -at.Z
	return at.Z < 0 and math.abs(at.Y) < tall and math.abs(at.X) < tall * cam.ViewportSize.X / cam.ViewportSize.Y
end
local SCAN_TIME = 1 -- held this long, as in Siege; letting go or changing view stops it
local scanning -- {t0, view}
scan = function()
	if not cur or cur:GetAttribute("Dead") or cur:GetAttribute("Disabled") or scanning then return end
	scanning = {t0 = os.clock(), view = cur}; scanned = -9
end
local function scanDone()
	scanned = os.clock()
	local t = {}
	for _, m in ipairs(enemies()) do
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			for _, n in ipairs({"HumanoidRootPart", "Head"}) do
				local p = m:FindFirstChild(n)
				if p and inView(p.Position) and clear(m, p.Position) then table.insert(t, m); break end
			end
		end
	end
	scanNote = #t == 0 and "NO ONE IN VIEW" or #t == 1 and "1 OPPONENT SPOTTED" or #t .. " OPPONENTS SPOTTED"
	if #t > 0 then scanRemote:FireServer(t) end
end
local pings = {} -- one for each opponent: scanning them again moves it
scanRemote.OnClientEvent:Connect(function(target, secs) -- a marker where they were standing
	local root = target and (target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart)
	if not root then return end
	if pings[target] then pings[target]() end
	local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1; a.Size = V(0.2, 0.2, 0.2); a.Position = root.Position; a.Parent = cam
	local bb = Instance.new("BillboardGui"); bb.AlwaysOnTop = true; bb.Size = UDim2.fromOffset(40, 40); bb.Adornee = a; bb.ResetOnSpawn = false; bb.Parent = plr.PlayerGui
	local d = box(bb, UDim2.fromOffset(20, 20), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(235, 40, 34), 0, Vector2.new(0.5, 0.5)); d.Rotation = 45
	local s = Instance.new("UIStroke"); s.Color = Color3.new(0, 0, 0); s.Transparency = 0.4; s.Thickness = 2; s.Parent = d
	box(bb, UDim2.fromOffset(3, 8), UDim2.fromScale(0.5, 0.45), Color3.new(0, 0, 0), 0, Vector2.new(0.5, 0.5)); box(bb, UDim2.fromOffset(3, 3), UDim2.fromScale(0.5, 0.64), Color3.new(0, 0, 0), 0, Vector2.new(0.5, 0.5))
	local gone
	gone = function() if pings[target] == gone then pings[target] = nil end; bb:Destroy(); a:Destroy() end
	pings[target] = gone
	task.delay(secs or 5, gone)
end)

local lastList = 0
RunService:BindToRenderStep("CameraView", Enum.RenderPriority.Last.Value, function(dt)
	for m, d in pairs(coast) do
		if not m.Parent then coast[m] = nil
		else
			move(d, dt, false)
			if d.ground and d.vel.Magnitude < 0.3 and d.last and (d.last.Position - d.pos).Magnitude < 0.01 or os.clock() - d.t0 > 6 then coast[m] = nil end
		end
	end
	if not open then return end
	if not cur or not cur.Parent then cycle(0); if not open or not cur then return end end
	local kind, l = cur:GetAttribute("Gadget"), look[cur]
	local bad = cur:GetAttribute("Dead") or cur:GetAttribute("Disabled")
	if drive then
		local cf = move(drive, dt, not bad) -- an EMP cuts the controls, it still falls
		cam.CFrame = cf * CF(0, 0.1, 0) * ANG(l[2] - (drive.tip or 0) * 0.6, 0, 0) -- (the lens takes out most of the slope)
		jumpFill.Size = UDim2.fromScale(math.clamp((os.clock() - (l.hop or -9)) / I.JumpWait, 0, 1), 1)
	elseif kind == "Drone" then cam.CFrame = cur.PrimaryPart.CFrame * CF(0, 0.1, -0.22)
	else
		local eye = cur:GetAttribute("Eye")
		local x, y = eye:ToOrientation()
		if math.abs(x) > 1.2 then cam.CFrame = eye * ANG(0, l[1], 0) * ANG(l[2], 0, 0) -- on a ceiling, looking down
		else cam.CFrame = CF(eye.Position) * ANG(0, y + l[1], 0) * ANG(math.clamp(x + l[2], -1.45, 1.45), 0, 0) end -- keeps the horizon level
	end
	cam.FieldOfView = kind == "Drone" and 80 or 72 -- (the same however fast it goes: Mark)
	for _, p in ipairs(body) do p.LocalTransparencyModifier = 0 end -- from out here you can see yourself
	local tool = plr.Character and plr.Character:FindFirstChildOfClass("Tool") -- one handed to you while you watch waits too
	if tool then saved.tool = tool; saved.hum:UnequipTools() end
	for g in pairs(saved.guis) do if g.Enabled then g.Enabled = false; saved.guis[g] = true end end
	local red = math.clamp(1 - (os.clock() - hurtAt) / 0.7, 0, 1)
	for _, f in ipairs(edges) do f.Visible = red > 0; f.BackgroundColor3 = Color3.new(0.8, 0, 0); f.BackgroundTransparency = 1 - red end
	-- static
	local snow = bad -- (the picture itself is as clear as your own eyes: no tint, no static, no dark edges)
	static.Visible = snow == true
	static.BackgroundTransparency = 0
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
	local secs = MS:GetAttribute("Mode") == "Match" and MS:GetAttribute("TimeLeft")
	left.Text = secs and string.format("%s%d:%02d", MS:GetAttribute("Phase") == "Prep" and "PREP  " or "", math.ceil(secs) // 60, math.ceil(secs) % 60) or ""
	-- scan
	if scanning and (scanning.view ~= cur or bad or not Binds.down("Grenade")) then scanning = nil end
	local k = scanning and (os.clock() - scanning.t0) / SCAN_TIME or 0
	scanBar.Visible = scanning ~= nil; scanFill.Size = UDim2.fromScale(math.min(k, 1), 1)
	if k >= 1 then scanning = nil; scanDone() end
	local since = os.clock() - scanned
	scanText.Text = since < 1.2 and not bad and scanNote or ""
	if os.clock() - lastList > 0.5 then lastList = os.clock(); strip2(); bodyParts(); if smoked then smokeHidden(true) end end
end)
task.spawn(function() -- how many views there are, for the HUD
	while true do plr:SetAttribute("HUD_Cams", #views()); task.wait(0.5) end
end)

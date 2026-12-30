-- Bomb mode on the player's side: which prompts you can use, banners, the plant / disable bar, the
-- "you have the defuser" tag, watching teammates when you're out, and the bomb going off.
-- The match itself runs in MatchServer; the top bar, objective markers and prompts' look are in GameHUD.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local PPS = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local event = RS:WaitForChild("MechRemotes"):WaitForChild("Match")
local Binds = require(RS:WaitForChild("Binds"))
local Hitbox = require(RS:WaitForChild("Guns"):WaitForChild("Hitbox"))

local WHITE, DARK = Color3.fromRGB(245, 245, 240), Color3.fromRGB(16, 16, 16)
local FAM = "rbxasset://fonts/families/BuilderSans.json"
local FB, FX = Font.new(FAM, Enum.FontWeight.Bold), Font.new(FAM, Enum.FontWeight.ExtraBold)

-- ===== UI (designed at 1080p, scaled to the screen height like GameHUD) =====
local gui = Instance.new("ScreenGui")
gui.Name = "MatchHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 3
gui.Parent = plr:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0.5); root.Position = UDim2.fromScale(0.5, 0.5); root.Parent = gui
local scale = Instance.new("UIScale"); scale.Parent = root
local function resize()
	local v = cam.ViewportSize
	local s = math.max(v.Y, 1) / 1080
	scale.Scale = s; root.Size = UDim2.fromOffset(v.X / s, v.Y / s)
end
resize(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
local function frame(parent, pos, size, color, tr)
	local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = pos; f.Size = size; f.BackgroundColor3 = color; f.BackgroundTransparency = tr; f.Parent = parent
	return f
end
local function label(parent, y, h, size, font)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Position = UDim2.fromOffset(0, y)
	t.Size = UDim2.new(1, 0, 0, h); t.TextSize = size; t.FontFace = font; t.TextColor3 = WHITE; t.Text = ""; t.Parent = parent
	return t
end
-- banner under the top bar
local banner = frame(root, UDim2.new(0.5, 0, 0, 130), UDim2.fromOffset(560, 92), DARK, 0.35)
local title, sub = label(banner, 12, 40, 38, FX), label(banner, 54, 24, 20, FB)
banner.Visible = false
local bannerN = 0
local function say(head, line, seconds)
	bannerN += 1
	local n = bannerN
	title.Text = head; sub.Text = line or ""; banner.Visible = true
	task.delay(seconds or 4, function() if bannerN == n then banner.Visible = false end end)
end
-- plant / disable progress, under the crosshair
local work = frame(root, UDim2.new(0.5, 0, 0.5, 110), UDim2.fromOffset(300, 34), DARK, 1)
local workText = label(work, 0, 22, 18, FB); workText.TextStrokeTransparency = 0.6
local track = frame(work, UDim2.new(0.5, 0, 0, 26), UDim2.fromOffset(300, 6), DARK, 0.4)
local fill = frame(track, UDim2.new(), UDim2.fromScale(0, 1), WHITE, 0); fill.AnchorPoint = Vector2.zero
work.Visible = false
-- carrying the defuser: above the room name
local carry = frame(root, UDim2.new(0.5, 0, 1, -222), UDim2.fromOffset(300, 28), DARK, 0.45)
local carryText = label(carry, 0, 28, 17, FB)
carry.Visible = false
-- who you're watching once you're out
local watch = label(root, 0, 26, 20, FB); watch.Position = UDim2.new(0, 0, 1, -262); watch.TextStrokeTransparency = 0.6

-- ===== prompts: shown only to players who can use them (the server checks again) =====
local function myRoot() return plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") end
local function usable(pr)
	local role, phase = plr:GetAttribute("MatchRole"), MS:GetAttribute("Phase")
	local tool = plr.Character and plr.Character:FindFirstChildOfClass("Tool")
	if tool and tool.Name == "Breach Charge" then return false end -- Interact places the charge while it's out
	if pr.Name == "RevivePrompt" then -- a teammate on the floor, not through a wall or a ceiling
		local char, r = pr:FindFirstAncestorOfClass("Model"), myRoot()
		local at = char and char:FindFirstChild("HumanoidRootPart")
		if not r or not at or char == plr.Character or plr:GetAttribute("Downed") or not char:GetAttribute("Downed") then return false end
		local mate = Players:GetPlayerFromCharacter(char) or char
		if not role or mate:GetAttribute("HUDTeam") ~= plr:GetAttribute("HUDTeam") then return false end
		if plr.Character:GetAttribute("Reviving") then return true end
		return not char:GetAttribute("Treated") and (at.Position - r.Position).Magnitude < 9 and Hitbox.Reach(plr.Character, char)
	end
	if pr.Name == "DefuserPickup" then return role == "Attack" and phase == "Action" end
	if pr.Name == "DefuserDisable" then return role == "Defense" and phase == "Planted" end
	if pr.Name == "DefuserPlant" then
		if not plr:GetAttribute("HasDefuser") or phase ~= "Action" or not myRoot() then return false end
		local core = pr:FindFirstAncestorWhichIsA("BasePart")
		return core ~= nil and core:GetAttribute("Label") == plr:GetAttribute("PlantAt") -- anywhere in that bomb's room (MatchServer)
	end
	return false
end
local function gate(pr)
	local ok = usable(pr)
	if pr.Enabled ~= ok then pr.Enabled = ok end
end
CS:GetInstanceAddedSignal("MatchPrompt"):Connect(gate)
-- You plant where you stand, not at the bomb, so that prompt comes along in front of you (only on your own screen)
RunService:BindToRenderStep("PlantPrompt", Enum.RenderPriority.Camera.Value + 10, function()
	if not plr:GetAttribute("PlantAt") then return end
	for _, pr in ipairs(CS:GetTagged("MatchPrompt")) do
		if pr.Name == "DefuserPlant" and pr.Enabled and pr.Parent then pr.Parent.WorldPosition = cam.CFrame * Vector3.new(0, -0.5, -1.5) end
	end
end)
task.spawn(function()
	while true do
		for _, pr in ipairs(CS:GetTagged("MatchPrompt")) do gate(pr) end
		task.wait(0.15)
	end
end)

-- ===== progress bar =====
local WORK = {DefuserPlant = "PLANTING DEFUSER", DefuserDisable = "DISABLING DEFUSER", RevivePrompt = "REVIVING"}
local workT0, workDur
PPS.PromptButtonHoldBegan:Connect(function(pr)
	if not WORK[pr.Name] then return end
	workT0, workDur = os.clock(), pr.HoldDuration
	workText.Text = WORK[pr.Name]; work.Visible = true
end)
local function workDone() workT0 = nil; work.Visible = false end
PPS.PromptButtonHoldEnded:Connect(function(pr) if WORK[pr.Name] then workDone() end end)
PPS.PromptTriggered:Connect(function(pr) if WORK[pr.Name] then workDone() end end)

-- ===== watching a teammate once you're out =====
-- First person, through their eyes. A spectator can watch anybody, a player who's out only their own team (bots once nobody else is up).
-- Fire: the next one, Aim: the one before. With nobody to watch: the map from above.
local watching -- a character
local function alive(p)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0, h
end
local function candidates()
	local mine, players, bots = plr:GetAttribute("HUDTeam"), {}, {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr and p:GetAttribute("MatchRole") and (not mine or p:GetAttribute("HUDTeam") == mine) and alive(p) then table.insert(players, p.Character) end
	end
	for _, b in ipairs(CS:GetTagged("MatchBot")) do
		local h = b:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 and b:IsDescendantOf(workspace) and (not mine or b:GetAttribute("HUDTeam") == mine) then table.insert(bots, b) end
	end
	if #players > 0 and mine then return players end
	table.move(bots, 1, #bots, #players + 1, players)
	return players
end
local faced, facedAt = nil, -10 -- the way the server last turned you, and when
local out, diedAt = false, 0 -- out of this round (or never in it)
local function nextOne(by)
	local list = candidates()
	watching = list[((table.find(list, watching) or 0) - 1 + by) % math.max(#list, 1) + 1]
end
local function spectate() -- a few times a second: who
	local up = alive(plr)
	local now = MS:GetAttribute("Mode") == "Match" and not up and not _G.MainMenuOpen and not _G.TestMenuOpen
	if now ~= out then
		out = now; watching = nil; diedAt = os.clock()
		if not out then
			watch.Text = ""
			if cam.CameraType == Enum.CameraType.Scriptable and not _G.CamsOpen then cam.CameraType = Enum.CameraType.Custom end
			local _, h = alive(plr)
			if h then cam.CameraSubject = h end
		end
	end
	if not out or plr.Character and os.clock() - diedAt < 2.5 then return end -- (a moment to see how you went)
	local h = watching and watching:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or not watching:IsDescendantOf(workspace) then nextOne(1) end
	local role = plr:GetAttribute("MatchRole")
	local p = watching and Players:GetPlayerFromCharacter(watching)
	watch.Text = watching and "WATCHING " .. string.upper(p and p.DisplayName or "a bot") .. "  \u{00B7}  CLICK FOR THE NEXT" or role and "YOU'RE OUT UNTIL THE NEXT ROUND" or "SPECTATING"
	cam.CameraType = Enum.CameraType.Scriptable
end
local lookAt = {} -- character -> smoothed direction
RunService:BindToRenderStep("MatchSpectate", Enum.RenderPriority.Camera.Value + 20, function(dt)
	if not out or cam.CameraType ~= Enum.CameraType.Scriptable or _G.CamsOpen then return end
	local head, root = watching and watching:FindFirstChild("Head"), watching and watching:FindFirstChild("HumanoidRootPart")
	if head and root then
		local p = Players:GetPlayerFromCharacter(watching)
		local want = CFrame.lookAlong(Vector3.zero, root.CFrame.LookVector) * CFrame.Angles(math.rad(p and p:GetAttribute("LookPitch") or 0), 0, 0)
		local at = lookAt[watching]
		at = at and at:Lerp(want, 1 - math.exp(-14 * dt)) or want
		table.clear(lookAt); lookAt[watching] = at
		local eye = head.Position + at.LookVector * 0.9 -- just past the face, so their own head isn't in the picture
		local rp = RaycastParams.new(); rp.FilterDescendantsInstances = {watching, cam}; rp.FilterType = Enum.RaycastFilterType.Exclude
		local hit = workspace:Raycast(head.Position, at.LookVector * 1.1, rp)
		if hit then eye = head.Position + at.LookVector * math.max(0, hit.Distance - 0.25) end
		cam.CFrame = CFrame.new(eye) * at; cam.FieldOfView = plr:GetAttribute("FOV") or 70
	else
		local range = workspace:FindFirstChild("MapFocus")
		local c = range and range.Position or Vector3.new(0, 5, -30)
		cam.CFrame = CFrame.lookAt(c + Vector3.new(70, 60, 95), c)
	end
end)
UIS.InputBegan:Connect(function(i, gp)
	if gp or not out or _G.MechMenuOpen then return end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or Binds.is(i, "NextView") then nextOne(1) elseif i.UserInputType == Enum.UserInputType.MouseButton2 or Binds.is(i, "PreviousView") then nextOne(-1) end
end)
plr.CharacterAdded:Connect(function(char)
	workDone()
	local h = char:WaitForChild("Humanoid", 5)
	if not h or plr.Character ~= char then return end
	out = false; watching = nil; watch.Text = ""
	cam.CameraType = Enum.CameraType.Custom; cam.CameraSubject = h
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if root and plr.Character == char then cam.CFrame = CFrame.lookAlong(cam.CFrame.Position, os.clock() - facedAt < 3 and faced or root.CFrame.LookVector * Vector3.new(1, 0, 1)) end -- not still looking down at the map
end)
-- everybody else's screen gets how far up or down you look (the body only shows which way)
do
	local look, sent, at = RS.MechRemotes:WaitForChild("Look"), 0, 0
	RunService.Heartbeat:Connect(function()
		if os.clock() - at < 0.1 or MS:GetAttribute("Mode") ~= "Match" or not alive(plr) then return end
		at = os.clock()
		local pitch = math.deg(math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1)))
		if math.abs(pitch - sent) > 1 then sent = pitch; look:FireServer(pitch) end
	end)
end

-- ===== the scoreboard: hold Tab =====
do
	local board = frame(root, UDim2.new(0.5, 0, 0, 236), UDim2.fromOffset(900, 0), DARK, 0.12); board.Visible = false
	local function cell(str, x, y, w, size, color, align)
		local t = label(board, y, 34, size, FB); t.Position = UDim2.fromOffset(x, y); t.Size = UDim2.fromOffset(w, 34)
		t.Text = str; t.TextColor3 = color or WHITE; t.TextXAlignment = align or Enum.TextXAlignment.Left; t.TextTruncate = Enum.TextTruncate.AtEnd
	end
	local GREY, C = Color3.fromRGB(165, 170, 178), Enum.TextXAlignment.Center
	local function draw()
		board:ClearAllChildren()
		local y, mine = 14, plr:GetAttribute("HUDTeam")
		for _, team in ipairs(mine == "Orange" and {"Orange", "Blue"} or {"Blue", "Orange"}) do
			local col = team == "Blue" and Color3.fromRGB(90, 160, 235) or Color3.fromRGB(240, 140, 60)
			local bar = frame(board, UDim2.new(), UDim2.fromOffset(6, 34), col, 0); bar.AnchorPoint = Vector2.zero; bar.Position = UDim2.fromOffset(18, y)
			cell((mine and (team == mine and "YOUR TEAM" or "ENEMY TEAM") or string.upper(team)) .. "   " .. (MS:GetAttribute(team .. "Score") or 0), 36, y, 400, 24, col)
			cell("KILLS", 560, y, 100, 17, GREY, C); cell("DEATHS", 670, y, 100, 17, GREY, C); cell("PING", 780, y, 100, 17, GREY, C)
			y += 40
			local list = {}
			for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("HUDTeam") == team then table.insert(list, p) end end
			table.sort(list, function(a, b) return (a:GetAttribute("MatchKills") or 0) > (b:GetAttribute("MatchKills") or 0) end)
			for _, p in ipairs(list) do
				local up = alive(p)
				local c = p == plr and Color3.fromRGB(255, 214, 120) or up and WHITE or GREY
				cell(p.DisplayName, 36, y, 400, 21, c); cell(up and "" or "OUT", 440, y, 100, 16, GREY, C)
				cell(tostring(p:GetAttribute("MatchKills") or 0), 560, y, 100, 21, c, C); cell(tostring(p:GetAttribute("MatchDeaths") or 0), 670, y, 100, 21, c, C)
				cell(tostring(p:GetAttribute("Ping") or "-"), 780, y, 100, 18, GREY, C)
				y += 36
			end
			local bots = 0
			for _, b in ipairs(CS:GetTagged("MatchBot")) do if b:GetAttribute("HUDTeam") == team and b:IsDescendantOf(workspace) then bots += 1 end end
			if bots > 0 then cell(bots .. (bots == 1 and " bot" or " bots"), 36, y, 400, 19, GREY); y += 36
			elseif #list == 0 then cell("Nobody", 36, y, 400, 19, GREY); y += 36 end
			y += 14
		end
		local watchers = {}
		for _, p in ipairs(Players:GetPlayers()) do if not p:GetAttribute("HUDTeam") then table.insert(watchers, p.DisplayName) end end
		if #watchers > 0 then cell("Watching: " .. table.concat(watchers, ", "), 36, y, 830, 17, GREY); y += 36 end
		board.Size = UDim2.fromOffset(900, y + 6)
	end
	local function matchOn() return MS:GetAttribute("Mode") == "Match" end
	Binds.Board.Event:Connect(function(held)
		board.Visible = held and matchOn() and not _G.MainMenuOpen
		if board.Visible then draw() end
	end)
	UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.Tab and matchOn() and not _G.MainMenuOpen then draw(); board.Visible = true end end)
	UIS.InputEnded:Connect(function(i) if i.KeyCode == Enum.KeyCode.Tab then board.Visible = false end end)
	task.spawn(function() while true do task.wait(0.5); if board.Visible then if matchOn() then draw() else board.Visible = false end end end end)
end

local lastCheck = 0
RunService.RenderStepped:Connect(function()
	if workT0 then fill.Size = UDim2.fromScale(math.clamp((os.clock() - workT0) / workDur, 0, 1), 1) end
	local now = os.clock()
	if now - lastCheck < 0.2 then return end
	lastCheck = now
	local planting = false -- (the plant prompt says it already)
	for _, pr in ipairs(CS:GetTagged("MatchPrompt")) do if pr.Name == "DefuserPlant" and pr.Enabled and usable(pr) then planting = true end end
	carry.Visible = plr:GetAttribute("HasDefuser") == true and not planting
	if carry.Visible then carryText.Text = "DEFUSER  \u{00B7}  HOLD " .. Binds.label("Interact") .. " AT A BOMB" end
	spectate()
end)

-- ===== match bots' legs, as far as bullets go (OperatorClient draws the walk you see) =====
RunService.RenderStepped:Connect(function()
	for _, bot in ipairs(CS:GetTagged("MatchBot")) do
		local root = bot:FindFirstChild("HumanoidRootPart")
		local hum = bot:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			local v = root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			for _, n in ipairs({"Left Leg", "Right Leg"}) do
				local leg = bot:FindFirstChild(n)
				local w = leg and leg:FindFirstChild("Joint")
				if w then
					local rest = w:GetAttribute("Rest")
					if not rest then rest = w.C0; w:SetAttribute("Rest", rest) end
					local a = math.sin(os.clock() * 9) * math.clamp(speed / 10, 0, 1) * 0.6 * (n == "Left Leg" and 1 or -1)
					w.C0 = rest * CFrame.new(0, 1.2, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, -1.2, 0)
				end
			end
		end
	end
end)

-- ===== the bomb going off (looks only) =====
local function explode(at)
	local e = Instance.new("Explosion")
	e.Position = at; e.BlastRadius = 14; e.BlastPressure = 0; e.DestroyJointRadiusPercent = 0
	e.ExplosionType = Enum.ExplosionType.NoCraters; e.Parent = workspace
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball; ball.Anchored = true; ball.CanCollide = false; ball.CanQuery = false; ball.CanTouch = false
	ball.CastShadow = false; ball.Material = Enum.Material.Neon; ball.Color = Color3.fromRGB(255, 190, 110)
	ball.Size = Vector3.one; ball.Position = at; ball.Parent = workspace
	local light = Instance.new("PointLight"); light.Color = ball.Color; light.Range = 50; light.Brightness = 8; light.Parent = ball
	TweenService:Create(ball, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Vector3.one * 24, Transparency = 1}):Play()
	TweenService:Create(light, TweenInfo.new(1.2), {Brightness = 0}):Play()
	task.delay(1.3, function() ball:Destroy() end)
end

-- ===== events from the server =====
local on = {}
function on.RoundStart(n)
	if not plr:GetAttribute("MatchRole") then say("ROUND " .. n, "You're watching. Click for the next player.", 5); return end
	local attack = plr:GetAttribute("MatchRole") == "Attack"
	say("ROUND " .. n .. "  \u{00B7}  " .. (attack and "ATTACK" or "DEFEND"),
		attack and "Press " .. Binds.label("DroneThrow") .. " to throw a drone, then " .. Binds.label("Drone") .. " to drive it and find the bombs." or "Reinforce, barricade and set up your gadgets.", 6)
end
function on.Face(dir) faced, facedAt = dir, os.clock(); cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + dir) end
function on.ActionStart()
	if not plr:GetAttribute("MatchRole") then return end
	if plr:GetAttribute("MatchRole") == "Attack" then say("GO", "Plant the defuser at A or B, or take out the defenders.")
	else say("ATTACKERS INCOMING", "Don't let them plant the defuser.") end
end
function on.GotDefuser() say("YOU HAVE THE DEFUSER", "Take it to bomb A or B.", 3) end
function on.DefuserDropped() say("DEFUSER DROPPED", "Pick it up at the D marker.", 3) end
function on.BotPlanting(bomb) say("DEFUSER GOING DOWN AT " .. bomb, "Stop them.", 4) end
function on.Planted(bomb)
	if plr:GetAttribute("MatchRole") == "Attack" then say("DEFUSER PLANTED AT " .. bomb, "Protect it until the timer runs out.")
	else say("DEFUSER PLANTED AT " .. bomb, "Disable it before the timer runs out.") end
end
function on.Disabling() if plr:GetAttribute("MatchRole") == "Attack" then say("DEFUSER BEING DISABLED", "Stop them.", 3) end end
function on.BombExploded(at) explode(at) end
function on.RoundEnd(team, reason)
	local mine = plr:GetAttribute("HUDTeam")
	say(not mine and string.upper(team) .. " WINS THE ROUND" or team == mine and "ROUND WON" or "ROUND LOST", reason, 6)
end
function on.MatchEnd(team, blue, orange, forfeit)
	local my, mine, theirs = plr:GetAttribute("HUDTeam"), blue, orange
	if my == "Orange" then mine, theirs = orange, blue end
	say(team == "Draw" and "DRAW" or not my and string.upper(team) .. " WINS" or team == my and "VICTORY" or "DEFEAT", mine .. " - " .. theirs .. (forfeit and "  \u{00B7}  THE OTHER TEAM LEFT" or ""), 7)
end
function on.Training() banner.Visible = false; workDone() end
event.OnClientEvent:Connect(function(name, ...) if on[name] then on[name](...) end end)

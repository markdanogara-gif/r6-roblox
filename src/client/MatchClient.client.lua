-- Bomb mode on the player's side: which prompts you can use, banners, the plant / disable bar, the
-- "you have the defuser" tag, watching teammates when you're out, and the bomb going off.
-- The match itself runs in MatchServer; the top bar, objective markers and prompts' look are in GameHUD.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local PPS = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local event = RS:WaitForChild("MechRemotes"):WaitForChild("Match")
local Binds = require(RS:WaitForChild("Binds"))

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
	if pr.Name == "DefuserPickup" then return role == "Attack" and phase == "Action" end
	if pr.Name == "DefuserDisable" then return role == "Defense" and phase == "Planted" end
	if pr.Name == "DefuserPlant" then
		if not plr:GetAttribute("HasDefuser") or phase ~= "Action" then return false end
		local core, r = pr:FindFirstAncestorWhichIsA("BasePart"), myRoot()
		local zp, zs = core and core:GetAttribute("ZonePos"), core and core:GetAttribute("ZoneSize")
		if not r or not zp or not zs then return false end
		local d = r.Position - zp
		return math.abs(d.X) <= zs.X / 2 and math.abs(d.Y) <= zs.Y / 2 and math.abs(d.Z) <= zs.Z / 2
	end
	return false
end
local function gate(pr)
	local ok = usable(pr)
	if pr.Enabled ~= ok then pr.Enabled = ok end
end
CS:GetInstanceAddedSignal("MatchPrompt"):Connect(gate)
task.spawn(function()
	while true do
		for _, pr in ipairs(CS:GetTagged("MatchPrompt")) do gate(pr) end
		task.wait(0.15)
	end
end)

-- ===== progress bar =====
local WORK = {DefuserPlant = "PLANTING DEFUSER", DefuserDisable = "DISABLING DEFUSER"}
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
local watching
local function alive(p)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0, h
end
local function spectate()
	local up, mine = alive(plr)
	if up or MS:GetAttribute("Mode") ~= "Match" then
		if watching then watching = nil; if mine then cam.CameraSubject = mine end end
		watch.Text = ""
		return
	end
	local ok, hum = false, nil
	if watching and watching.Parent and watching:GetAttribute("HUDTeam") == plr:GetAttribute("HUDTeam") then ok, hum = alive(watching) end
	if not ok then
		watching = nil
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= plr and p:GetAttribute("HUDTeam") == plr:GetAttribute("HUDTeam") then
				ok, hum = alive(p)
				if ok then watching = p; break end
			end
		end
	end
	if watching then
		if cam.CameraSubject ~= hum then cam.CameraSubject = hum end
		watch.Text = "WATCHING " .. string.upper(watching.DisplayName)
	else
		watch.Text = "YOU'RE OUT UNTIL THE NEXT ROUND"
	end
end
plr.CharacterAdded:Connect(function(char)
	workDone()
	local h = char:WaitForChild("Humanoid", 5)
	if h then watching = nil; cam.CameraSubject = h end
end)

local lastCheck = 0
RunService.RenderStepped:Connect(function()
	if workT0 then fill.Size = UDim2.fromScale(math.clamp((os.clock() - workT0) / workDur, 0, 1), 1) end
	local now = os.clock()
	if now - lastCheck < 0.2 then return end
	lastCheck = now
	carry.Visible = plr:GetAttribute("HasDefuser") == true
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
	local attack = plr:GetAttribute("MatchRole") == "Attack"
	say("ROUND " .. n .. "  \u{00B7}  " .. (attack and "ATTACK" or "DEFEND"),
		attack and "Press " .. Binds.label("DroneThrow") .. " to throw a drone, then " .. Binds.label("Drone") .. " to drive it and find the bombs." or "Reinforce, barricade and set up your gadgets.", 6)
end
function on.Face(dir) cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + dir) end
function on.ActionStart()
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
function on.RoundEnd(team, reason) say(team == plr:GetAttribute("HUDTeam") and "ROUND WON" or "ROUND LOST", reason, 6) end
function on.MatchEnd(team, blue, orange)
	local mine, theirs = blue, orange
	if plr:GetAttribute("HUDTeam") == "Orange" then mine, theirs = orange, blue end
	say(team == plr:GetAttribute("HUDTeam") and "VICTORY" or "DEFEAT", mine .. " - " .. theirs, 7)
end
function on.Training() banner.Visible = false; workDone() end
event.OnClientEvent:Connect(function(name, ...) if on[name] then on[name](...) end end)

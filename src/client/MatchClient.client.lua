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
local Figures = require(RS:WaitForChild("RecruitFigure"))
local spectator = frame(root,UDim2.new(0,52,.5,-218),UDim2.fromOffset(228,460),DARK,1)
spectator.AnchorPoint = Vector2.zero
spectator.Visible = false
local portraitFor
local function portrait(char,p)
	spectator.Visible = char~=nil
	if portraitFor==char then return end
	portraitFor = char
	spectator:ClearAllChildren()
	if not char then return end
	local side = p and p:GetAttribute("MatchRole") or char:GetAttribute("Side")
	local color = Color3.fromRGB(12,145,222)
	local card = Figures.Banner(spectator,side,p and p:GetAttribute("Operator") or "Bot",
		p and p.DisplayName or char.Name,color,"WATCHING")
	Instance.new("UIScale",card).Scale = .75
	local health = frame(spectator,UDim2.fromOffset(114,417),UDim2.fromOffset(228,6),DARK,0)
	local hp = frame(health,UDim2.new(),UDim2.fromScale(1,1),color,0)
	hp.AnchorPoint = Vector2.zero
	local h = char:FindFirstChildOfClass("Humanoid")
	if h then
		local function refresh() hp.Size = UDim2.fromScale(math.clamp(h.Health/math.max(h.MaxHealth,1),0,1),1) end
		local con = h.HealthChanged:Connect(refresh)
		health.Destroying:Connect(function() con:Disconnect() end)
		refresh()
	end
	local hint = label(spectator,429,28,15,FB)
	hint.Text = Binds.usingPad() and (Binds.label("PreviousView").."   PREV     NEXT   "..Binds.label("NextView")) or "RMB   PREV     NEXT   LMB"
	hint.TextStrokeTransparency = .4
end
local replayTitle = label(root,0,48,22,FX)
replayTitle.Position = UDim2.new(.5,-230,1,-148)
replayTitle.Size = UDim2.fromOffset(460,48)
replayTitle.BackgroundTransparency = .15
replayTitle.BackgroundColor3 = DARK
replayTitle.Visible = false
local track = frame(replayTitle,UDim2.fromScale(.5,1),UDim2.fromOffset(460,5),DARK,0)
local progress = frame(track,UDim2.new(),UDim2.fromScale(0,1),Color3.fromRGB(241,81,50),0)
progress.AnchorPoint = Vector2.zero
frame(track,UDim2.new(.6,0,0,-3),UDim2.fromOffset(3,11),WHITE,0)
local mark = label(replayTitle,-52,42,24,FX)
mark.Text = "ELIMINATION"
mark.TextStrokeTransparency = .25
local replaying
do
	-- A short local pose history. Camera data leaves the client only for a confirmed elimination.
	local Run, me = RunService, plr
	local Operator = require(RS.Guns.Operator)
	local Models = require(RS.Guns.Models)
	local history, views = {}, {}
	local clip
	local function clock() return workspace:GetServerTimeNow() end
	local function stop()
		local c = clip
		if not c then return end
		clip = nil
		if c.added then c.added:Disconnect() end
		for part,old in pairs(c.hidden) do
			if part.Parent then part.LocalTransparencyModifier = old end
		end
		c.scene:Destroy()
		c.title.Visible = false
		cam.FieldOfView = me:GetAttribute("FOV") or 70
		cam.CameraType = Enum.CameraType.Custom
	end

	local function record(now)
		if history[#history] and now-history[#history][1] < .04 then return end
		local poses = _G.ReplayActors and _G.ReplayActors() or {}
		table.insert(history,{now,poses})
		while history[1] and history[1][1]<now-6 do table.remove(history,1) end
		local char = me.Character
		local h = char and char:FindFirstChildOfClass("Humanoid")
		if not h or h.Health<=0 or _G.CamsOpen or _G.TestMenuOpen then return end
		local sample = {now,cam.CFrame,cam.FieldOfView}
		if _G.ReplayWeapon then
			local id,cf = _G.ReplayWeapon()
			if id and cf then sample[4],sample[5] = id,cam.CFrame:ToObjectSpace(cf) end
		end
		table.insert(views,sample)
		while views[1] and views[1][1]<now-6 do table.remove(views,1) end
	end

	local function pair(list,t)
		for i=#list,1,-1 do
			local a,b = list[i],list[i+1]
			if a[1]<=t then
				if not b then return a,a,0 end
				return a,b,(t-a[1])/(b[1]-a[1])
			end
		end
		return list[1],list[1],0
	end

	local function begin(c)
		c.scene.Parent = cam
		c.title.Visible = true
		local live = workspace:FindFirstChild("Operators")
		if live then
			local function hide(p)
				if p:IsA("BasePart") and c.hidden[p]==nil then
					c.hidden[p] = p.LocalTransparencyModifier
					p.LocalTransparencyModifier = 1
				end
			end
			c.added = live.DescendantAdded:Connect(hide)
			for _,p in ipairs(live:GetDescendants()) do hide(p) end
		end
		c.params = RaycastParams.new()
		c.params.FilterType = Enum.RaycastFilterType.Exclude
		c.params.FilterDescendantsInstances = {cam,live}
		c.params.RespectCanCollide = true
	end

	local function render(c,dt)
		local elapsed = clock()-c.start
		if elapsed<0 then return end
		local t = c.at-3+elapsed
		if t>=c.at+2 then stop(); return end
		if not c.scene.Parent then begin(c) end
		local first,second,k = pair(history,t)
		if not first then return end
		local poses = first[2]
		local a,b,f = pair(c.frames,t)
		local killer = poses[c.actor]
		local victim = poses[c.victim]
		cam.CameraType = Enum.CameraType.Scriptable
		if a then
			cam.CFrame = a[2]:Lerp(b[2],f)
			cam.FieldOfView = a[3]+(b[3]-a[3])*f
			local gun = a[4]
			if gun~=c.gun then
				if c.model then c.model:Destroy() end
				c.gun,c.model,c.parts = gun,nil,nil
				if gun and Models.Specs[gun] then
					c.model,c.parts = Models.Build(gun,true,true,Models.Attach.Kit(c.killer,gun))
					c.model.Parent = c.scene
				end
			end
			if c.parts then
				local at = cam.CFrame * (gun==b[4] and a[5]:Lerp(b[5],f) or a[5])
				for _,e in ipairs(c.parts) do e[1].CFrame = at*e[2] end
			end
		elseif killer then
			local nextPose = second[2][c.actor] or killer
			local eye = killer.ground:Lerp(nextPose.ground,k)*CFrame.new(0,4.7-(killer.crouch or 0)*1.5-(killer.prone or 0)*3.5,0)
			if victim then c.target = victim.ground.Position+Vector3.new(0,3.4,0) end
			cam.CFrame = c.target and CFrame.lookAt(eye.Position,c.target) or eye
		else
			stop()
			return
		end
		for char,s in pairs(poses) do
			if char==c.actor then continue end
			local o = c.actors[char]
			if not o then
				o = Operator.New(s.who,c.scene,s.gun)
				c.actors[char] = o
			end
			if o and not o.fall then
				local nextPose = second[2][char] or s
				Operator.Pose(o,s.ground:Lerp(nextPose.ground,k),s)
			end
		end
		for char,o in pairs(c.actors) do
			if (char==c.victim and t>=c.at or not poses[char]) and not o.fall then
				Operator.Fall(o,Vector3.zero,cam.CFrame.LookVector*4,false,false)
			end
			if o.fall then Operator.FallStep(o,dt,c.params) end
		end
		local progress = math.clamp(elapsed/5,0,1)
		c.bar.Size = UDim2.fromScale(progress,1)
		c.mark.Visible = math.abs(t-c.at)<.15
	end

	local function install(title,bar,mark)
		local remote = RS.HUD:WaitForChild("Killcam",10)
		if not remote then return function() return false end end
		remote.OnClientEvent:Connect(function(action,id,at,killer,bot)
			if action=="Record" then
				local function send(part,from,to)
					local frames = {}
					for _,sample in ipairs(views) do
						if sample[1]>from and sample[1]<=to then table.insert(frames,sample) end
					end
					remote:FireServer(id,part,frames)
				end
				send(1,at-3.05,at)
				task.delay(2.05,function() send(2,at,at+2) end)
			elseif action=="Frames" then
				if clip and clip.id==id then
					for _,sample in ipairs(at) do table.insert(clip.frames,sample) end
				end
			elseif action=="Start" and me.Character and MS:GetAttribute("Mode")=="Match" then
				stop()
				local actor = killer and killer.Character
				if bot then
					for _,m in ipairs(game:GetService("CollectionService"):GetTagged("MatchBot")) do
						if m.Name==bot then actor=m; break end
					end
				end
				title.Text = "KILLCAM    /    "..(killer and killer.DisplayName or bot or "ENEMY")
				clip = {id=id,at=at,start=clock()+.65,killer=killer,actor=actor,victim=me.Character,frames={},actors={},hidden={},
					scene=Instance.new("Folder"),title=title,bar=bar,mark=mark}
			end
		end)
		local function reset()
			stop()
			table.clear(history)
			table.clear(views)
		end
		me.CharacterAdded:Connect(reset)
		MS:GetAttributeChangedSignal("Mode"):Connect(reset)
		MS:GetAttributeChangedSignal("Phase"):Connect(function()
			if MS:GetAttribute("Phase")=="Pick" then reset() end
		end)
		Run:BindToRenderStep("Killcam",Enum.RenderPriority.Last.Value+3,function(dt)
			if MS:GetAttribute("Mode")~="Match" or MS:GetAttribute("Phase")=="Pick" then return end
			if clip and (_G.MainMenuOpen or _G.CamsOpen or clip.victim~=me.Character) then stop() end
			if not clip or clock()<clip.at+2.15 then record(clock()) end
			if clip then
				local ok,err = pcall(render,clip,dt)
				if not ok then stop(); warn("Killcam",err) end
			end
		end)
		return function() return clip~=nil end
	end
	replaying = install(replayTitle,progress,mark)
end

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
local WORK = {DefuserPlant = "PLANTING DEFUSER", DefuserDisable = "DESTROYING DEFUSER", RevivePrompt = "REVIVING"}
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
	if not out or replaying() or _G.CamsOpen or plr.Character and os.clock()-diedAt<2.5 then
		portrait(nil)
		watch.Text = ""
		return
	end
	local h = watching and watching:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or not watching:IsDescendantOf(workspace) then nextOne(1) end
	local role = plr:GetAttribute("MatchRole")
	local p = watching and Players:GetPlayerFromCharacter(watching)
	portrait(watching,p)
	watch.Text = watching and "" or role and "YOU'RE OUT UNTIL THE NEXT ROUND" or "SPECTATING"
	cam.CameraType = Enum.CameraType.Scriptable
end
local lookAt = {} -- character -> smoothed direction
RunService:BindToRenderStep("MatchSpectate", Enum.RenderPriority.Camera.Value + 20, function(dt)
	if not out or replaying() or cam.CameraType ~= Enum.CameraType.Scriptable or _G.CamsOpen then return end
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
	if gp or not out or replaying() or _G.MechMenuOpen then return end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or Binds.is(i, "NextView") then nextOne(1) elseif i.UserInputType == Enum.UserInputType.MouseButton2 or Binds.is(i, "PreviousView") then nextOne(-1) end
end)
plr.CharacterAdded:Connect(function(char)
	workDone()
	local h = char:WaitForChild("Humanoid", 5)
	if not h or plr.Character ~= char then return end
	out = false; watching = nil; watch.Text = ""
	portrait(nil)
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

-- Hold Tab or the controller scoreboard binding during a bomb match.
do
	local rgb = Color3.fromRGB
	local ink, slate, pale = rgb(13,20,29), rgb(32,42,54), rgb(222,233,239)
	local blue, red, cyan, gold = rgb(0,126,235), rgb(227,48,42), rgb(24,218,244), rgb(255,215,49)
	local board = frame(root, UDim2.fromScale(.5,.5), UDim2.fromOffset(1120,780), ink, 1)
	board.Name = "Scoreboard"
	board.AnchorPoint = Vector2.new(.5,.5)
	board.Visible = false
	local fit = Instance.new("UIScale", board)
	local pool, count = {}, 0
	local function cell(x,y,w,h,bg,str,size,color,left)
		count += 1
		local t = pool[count]
		if not t then
			t = label(board,0,0,20,FB)
			t.BorderSizePixel = 0
			t.TextTruncate = Enum.TextTruncate.AtEnd
			pool[count] = t
		end
		t.Visible = true
		t.Position = UDim2.fromOffset(x,y)
		t.Size = UDim2.fromOffset(w,h)
		t.BackgroundColor3 = bg or ink
		t.BackgroundTransparency = bg and 0 or 1
		t.Text = tostring(str or "")
		t.TextSize = size or 20
		t.TextColor3 = color or WHITE
		t.TextXAlignment = left and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
	end
	local function draw()
		count = 0
		fit.Scale = math.min(1,root.AbsoluteSize.X / scale.Scale / 1180)
		local mine = plr:GetAttribute("HUDTeam")
		local top = mine == "Orange" and "Orange" or "Blue"
		local bottom = top == "Blue" and "Orange" or "Blue"
		local sides = MS:GetAttribute("RoundSides") or ""
		local wins = MS:GetAttribute("RoundWinners") or ""
		local round = MS:GetAttribute("Round") or 1
		local watchers = {}
		local teams = {Blue={}, Orange={}}
		for _,p in ipairs(Players:GetPlayers()) do
			local list = teams[p:GetAttribute("HUDTeam")]
			if list then table.insert(list,p) else table.insert(watchers,p.DisplayName) end
		end
		for _,list in pairs(teams) do
			table.sort(list,function(a,b)
				local x,y = a:GetAttribute("MatchPoints") or 0,b:GetAttribute("MatchPoints") or 0
				if x ~= y then return x > y end
				return a.UserId < b.UserId
			end)
		end
		for _,bot in ipairs(CS:GetTagged("MatchBot")) do
			local list = teams[bot:GetAttribute("HUDTeam")]
			if list and bot:IsDescendantOf(workspace) then table.insert(list,bot) end
		end
		cell(0,0,1120,68,ink)
		cell(18,3,510,24,nil,"BOMB   /   "..MS:GetAttribute("BoardMode"),16,pale,true)
		cell(18,25,530,40,nil,string.upper(workspace:GetAttribute("Map") or "BOMB SITE"),32,WHITE,true)
		for i,title in ipairs({"SCORE","KILLS","DEATHS","ASSISTS","PING"}) do
			cell(600+(i-1)*104,22,104,44,nil,title,16,pale)
		end
		for n,team in ipairs({top,bottom}) do
			local y = n == 1 and 68 or 482
			local accent = n == 1 and blue or red
			local attack = (MS:GetAttribute("BlueRole") == "Attack") == (team == "Blue")
			cell(0,y,100,268,accent,MS:GetAttribute(team.."Score") or 0,76)
			cell(0,y+18,100,32,nil,attack and "ATK" or "DEF",19)
			for i=1,5 do
				local row = y+(i-1)*54
				local p = teams[team][i]
				local bot = p and not p:IsA("Player")
				local up = p and (bot and p:FindFirstChildOfClass("Humanoid") and p:FindFirstChildOfClass("Humanoid").Health>0 or not bot and alive(p))
				local me = p == plr
				local bg = me and cyan or not p and slate or up and pale or rgb(147,161,173)
				cell(102,row,496,52,bg)
				cell(600,row,520,52,me and blue or i%2==0 and slate or ink)
				if p then
					local op = (team == mine or not mine) and p:GetAttribute("Operator")
					cell(110,row+5,42,42,accent,op and string.upper(op:sub(1,2)) or "?",18)
					cell(166,row,326,52,nil,bot and p.Name or p.DisplayName,23,ink,true)
					local tag = not up and "OUT" or bot and "BOT" or team == mine and p:GetAttribute("HasDefuser") and "CASE" or me and "YOU" or ""
					cell(498,row+10,88,32,tag=="CASE" and gold or nil,tag,16,ink)
					for j,key in ipairs({"MatchPoints","MatchKills","MatchDeaths","MatchAssists","Ping"}) do
						cell(600+(j-1)*104,row,104,52,nil,p:GetAttribute(key) or ((bot or j==5) and "-" or 0),22,up and WHITE or pale)
					end
				else
					cell(115,row,40,52,nil,string.format("%02d",i),16,rgb(102,119,135))
				end
			end
		end
		cell(0,338,1120,142,slate)
		cell(0,338,100,142,ink,"RND",18,pale)
		local width = 1020/math.max(#sides,1)
		for i=1,#sides do
			local x = 100+(i-1)*width
			local current = i==round
			local atk = (sides:sub(i,i)=="A") == (top=="Blue")
			local winner = wins:sub(i,i)
			cell(x+1,340,width-2,138,current and rgb(0,104,113) or ink)
			cell(x,389,width,40,nil,string.format("%02d",i),17,current and gold or pale)
			for n,team in ipairs({top,bottom}) do
				local y = n==1 and 345 or 431
				local won = winner == team:sub(1,1)
				local color = n==1 and blue or red
				cell(x+3,y,width-6,40,won and color or nil,(n==1)==atk and "ATK" or "DEF",15,won and WHITE or rgb(150,171,188))
			end
		end
		cell(0,752,1120,28,ink)
		cell(14,752,1090,28,nil,#watchers>0 and "WATCHING   "..table.concat(watchers,", ") or "ROUND  "..round,15,pale,true)
		for i=count+1,#pool do pool[i].Visible=false end
	end
	local function matchOn()
		local mode = MS:GetAttribute("BoardMode")
		return MS:GetAttribute("Mode") == "Match" and (mode=="CUSTOM" or mode=="RANKED") and not _G.MainMenuOpen
	end
	local function show(held)
		board.Visible = held and matchOn()
		if board.Visible then draw() end
	end
	Binds.Board.Event:Connect(show)
	UIS.InputBegan:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.Tab and not UIS:GetFocusedTextBox() then show(true) end
	end)
	UIS.InputEnded:Connect(function(i) if i.KeyCode == Enum.KeyCode.Tab then show(false) end end)
	UIS.WindowFocusReleased:Connect(function() show(false) end)
	MS:GetAttributeChangedSignal("Mode"):Connect(function() show(false) end)
	task.spawn(function()
		while true do
			task.wait(.5)
			if board.Visible then show(true) end
		end
	end)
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
		attack and "Scout for the bombs. Press " .. Binds.label("Drone") .. " to switch between your drone and your operator." or "Reinforce, barricade and set up your gadgets.", 6)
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
	else say("DEFUSER PLANTED AT " .. bomb, "Destroy it before the timer runs out.") end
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

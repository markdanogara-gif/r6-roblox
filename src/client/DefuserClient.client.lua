-- The defuser on everyone's screen: planting it and smashing it with a gun's stock from your own eyes and on others, the armed one on the floor, and
-- the pack when it's dropped. MatchServer decides everything and says so with
-- attributes on the character: DefuserWork = "Plant" / "Disable", DefuserAt = the case's place, DefuserTime = how long it takes.
-- Its models are tagged DefuserCase, with Base (their place) and State ("Dropped", "Armed", "Dead").
-- _G.DefuserHands[character] = {[-1], [1]} (CFrames), for whoever draws his arms.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Models = require(Guns:WaitForChild("Models"))
local Kit = require(Guns:WaitForChild("DefuserKit"))
local Arms = require(Guns:WaitForChild("Arms"))
local Sfx = require(RS:WaitForChild("Sfx"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local FAR = 200
local folder = Instance.new("Folder"); folder.Name = "DefuserLooks"; folder.Parent = workspace
local hands = {}
_G.DefuserHands = hands
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

-- ===== the ones on the floor =====
local looks = {} -- model -> its kit
local function armedAt(at) -- the planted one, if it's there
	for _, m in ipairs(CS:GetTagged("DefuserCase")) do
		local base = m:GetAttribute("Base")
		if m:IsDescendantOf(workspace) and base and m:GetAttribute("State") ~= "Dropped" and (base.Position - at.Position).Magnitude < 0.5 then return m end
	end
end
local wrecked = {} -- device model -> {done = how far gone it is (0 to 1), t0 = when it was last hit}, on this screen
-- the armed one sounds its alarm without a break until it's destroyed or the round is over
local PULSE = 0.23 -- between single beeps, when the loop isn't there (tools/make_weapon_audio.py has the same)
local alarms = {} -- device model -> {sound, next}
local function silence(m) local a = alarms[m]; if a then alarms[m] = nil; if a.sound then a.sound:Stop(); a.sound:Destroy() end end end
local function alarm(m)
	if m:GetAttribute("State") ~= "Armed" or MS:GetAttribute("Phase") ~= "Planted" then silence(m); return end
	local a, base = alarms[m], m.PrimaryPart
	if not base then return end
	if not a then a = {next = 0}; alarms[m] = a end
	local id, own = Sfx.idsOf("DefuserAlarm")
	if own and id[1] then
		if not a.sound then
			local c = Sfx.CUES.DefuserAlarm
			local s = Instance.new("Sound"); s.Name = "DefuserAlarm"; s.SoundId = Sfx.url(id[1]); s.Looped = true; s.Volume = c.vol; s.SoundGroup = Sfx.World
			s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = c.roll[1]; s.RollOffMaxDistance = c.roll[2]
			s:SetAttribute("SfxOwn", true); s.Parent = base; s:Play(); a.sound = s
		end
	elseif os.clock() >= a.next then
		a.next = math.max(a.next + PULSE, os.clock() + PULSE * 0.5)
		Sfx.Play("DefuserBeep", base)
	end
end
local function device(m)
	local base, state = m:GetAttribute("Base"), m:GetAttribute("State")
	local k = looks[m]
	if not k then
		k = base and Kit.New(state == "Dropped" and "Pack" or "Case", folder)
		if not k then return end
		looks[m] = k
		local function hide(p) if p:IsA("BasePart") then p.LocalTransparencyModifier = 1; p.CastShadow = false end end
		for _, p in ipairs(m:GetChildren()) do hide(p) end
		m.ChildAdded:Connect(hide)
	end
	if state == "Dropped" then Kit.Place(k, base * CF(0, 0.62, 0) * ANG(rad(80), 0, 0)) return end -- lying on its straps
	local w = wrecked[m]
	if state == "Dead" and not (w and w.done >= 1) then w = {done = 1, t0 = w and w.t0 or 0}; wrecked[m] = w end
	if w then Kit.Place(k, base, Kit.Damage(w.done, os.clock() - w.t0)) else Kit.Place(k, base, 1, 1) end
	if (base.Position - cam.CFrame.Position).Magnitude > 70 then return end
	if state == "Dead" then Kit.Screen(k, "Off")
	elseif w then Kit.Screen(k, "Broken", w.done)
	else Kit.Screen(k, "Armed", math.clamp((MS:GetAttribute("TimeLeft") or 0) / (m:GetAttribute("Time") or 45), 0, 1)) end
end

-- ===== somebody working at it =====
-- one blow landing: the noise, sparks off the case and bits of it flying
local burst
local function struck(at, hits, of)
	local m = armedAt(at)
	if m then local w = wrecked[m]; wrecked[m] = {done = math.max(w and w.done or 0, hits / of), t0 = os.clock()} end
	local last = hits >= of
	local where = at.Position + V(0, 0.45, 0)
	Sfx.Play("DefuserHit", where); Sfx.Play(last and "DefuserBreak" or "DefuserCrack", where)
	if last or hits % 2 == 0 then Sfx.Play("DefuserSpark", where) end
	if not burst then
		burst = Instance.new("Part"); burst.Name = "DefuserBurst"; burst.Size = V(0.9, 0.1, 0.7); burst.Transparency = 1
		burst.Anchored = true; burst.CanCollide = false; burst.CanQuery = false; burst.CanTouch = false; burst.Parent = folder
		local function emitter(name, texture, color, size, life, speed, drop, glow)
			local e = Instance.new("ParticleEmitter"); e.Name = name; e.Texture = texture; e.Color = ColorSequence.new(color); e.Enabled = false
			e.Size = NumberSequence.new(size, 0); e.Lifetime = NumberRange.new(life * 0.5, life); e.Speed = NumberRange.new(speed * 0.4, speed)
			e.SpreadAngle = Vector2.new(65, 65); e.Acceleration = V(0, -drop, 0); e.LightEmission = glow; e.LightInfluence = 1 - glow
			e.Rotation = NumberRange.new(0, 360); e.Parent = burst
		end
		emitter("Sparks", "rbxasset://textures/particles/sparkles_main.dds", Color3.fromRGB(255, 196, 110), 0.16, 0.45, 13, 30, 1)
		emitter("Bits", "rbxasset://textures/particles/smoke_main.dds", Color3.fromRGB(22, 22, 23), 0.13, 0.6, 9, 40, 0)
	end
	burst.CFrame = CF(where)
	burst.Sparks:Emit(last and 34 or 9); burst.Bits:Emit(last and 26 or 12)
end
local jobs = {} -- character -> {kind, at, T, t0, kit, weapon, sounds, last}
local shutting = {} -- cases being packed away again: {kit, t0, frame, lid, up}
local function hush(j) if j.typing then j.typing:Stop(); j.typing = nil end end
local function finish(char)
	local j = jobs[char]
	if not j then return end
	jobs[char] = nil; hands[char] = nil; hush(j)
	if j.weapon then
		j.weapon:Destroy()
		if j.hits < j.state.of and os.clock() - j.t0 > j.T - 0.3 then struck(j.at, j.state.of, j.state.of) end -- done, a hair before the last blow showed
	end
	if j.kit then
		if armedAt(j.at) or not j.state then Kit.Remove(j.kit) -- the planted one has taken its place
		else
			if j.state.lid > 0.2 then Sfx.Play("DefuserShut", j.at.Position) end
			table.insert(shutting, {kit = j.kit, t0 = os.clock(), frame = j.state.frame, lid = j.state.lid, up = j.state.aerial})
		end
	end
	return j
end
local function work(char, carried) -- one frame of it; back: the job, or nil when there's none
	local kind, at = char:GetAttribute("DefuserWork"), char:GetAttribute("DefuserAt")
	local j = jobs[char]
	if j and (j.kind ~= kind or j.at ~= at) then finish(char); j = nil end
	if not kind or not at then return end
	if not j then j = {kind = kind, at = at, T = char:GetAttribute("DefuserTime") or 7, t0 = os.clock(), sound = 1}; jobs[char] = j end
	local t = os.clock() - j.t0
	if kind == "Plant" then
		j.kit = j.kit or Kit.New("Case", folder)
		j.state = Kit.Plant(at, carried, t, j.T)
		if j.kit then Kit.Place(j.kit, j.state.frame, j.state.lid, j.state.aerial); Kit.Screen(j.kit, j.state.screen, j.state.amount) end
	else
		if not j.weapon then
			local owner = Players:GetPlayerFromCharacter(char)
			local id = owner and owner:GetAttribute("TestPrimary") or char:GetAttribute("BotGun")
			if not id or not Models.Specs[id] then id = "M4" end
			local kit = owner and Models.Attach.Kit(owner, id) or nil
			j.weapon, j.parts = Models.Build(id, true, false, kit)
			for _, p in ipairs(j.weapon:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false; p.CanQuery = false; p.CanTouch = false end end
			j.weapon.Parent = folder
			local back = 0
			for _, e in ipairs(j.parts) do back = math.max(back, e[2].Z + e[1].Size.Z / 2) end
			j.butt = V(0, 0.12, back)
			local spec = Models.Attach.SpecOf(id, kit) or Models.Specs[id]
			j.grip = {[-1] = {spec.LeftPose or "Hold", spec.LeftHand}, [1] = {"Grip", spec.RightHand}}
			j.hits = 0
		end
		j.state = Kit.Smash(at, carried * CF(0.25, 0.5, 0.2) * ANG(rad(35), rad(20), 0), t, j.T, j.butt, j.grip)
		for _, e in ipairs(j.parts) do e[1].CFrame = j.state.gun * e[2] end
		if j.state.hits > j.hits then
			j.hits = j.state.hits; j.hitAt = os.clock()
			struck(at, j.hits, j.state.of)
		end
	end
	local list = kind == "Plant" and Kit.PLANT_SOUNDS or {}
	while list[j.sound] and t >= list[j.sound][2] do
		local s = Sfx.Play(list[j.sound][1], at.Position + V(0, 0.4, 0))
		if list[j.sound][1] == "DefuserWork" then j.typing = s end
		j.sound += 1
	end
	return j
end

-- ===== your own view: down on a knee, bent over it, looking at the keys =====
local EYE = {Plant = CF(0, 1.95, 1.12), Disable = CF(-0.10, 2.80, 2.12)}
local LOOK = {Plant = V(0, 0.62, -0.10), Disable = V(-0.10, 0.95, 0.00)}
local view -- {k, from = your look before it, to = the view at the case}
local rig, model
local let -- hands going back down: {t0, [side] = {pose, CFrame in view}}
local prompt -- the one being held, and where its attachment belongs
local PPS = game:GetService("ProximityPromptService")
PPS.PromptButtonHoldBegan:Connect(function(pr)
	if (pr.Name == "DefuserPlant" or pr.Name == "DefuserDisable" or pr.Name == "RevivePrompt") and pr.Parent:IsA("Attachment") then prompt = {pr = pr, att = pr.Parent, at = pr.Parent.Position} end
end)
PPS.PromptButtonHoldEnded:Connect(function(pr) if prompt and prompt.pr == pr then prompt.att.Position = prompt.at; prompt = nil end end)
local function myHum() local c = plr.Character; local h = c and c:FindFirstChildOfClass("Humanoid"); return h and h.Health > 0 and h or nil end
-- the prompt works from further off than a stock reaches: a step up to the case, if nothing is in the way
local function stepUp(char, at)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local to = V(at.Position.X, root.Position.Y, at.Position.Z) + at.ZVector * V(1, 0, 1) * 2.0
	local way = to - root.Position
	if (V(at.Position.X, root.Position.Y, at.Position.Z) - root.Position).Magnitude <= 2.6 or way.Magnitude < 0.1 then return end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {char, folder}; rp.RespectCanCollide = true
	for _, y in ipairs({0, -1.8}) do if workspace:Raycast(root.Position + V(0, y, 0), way * (1 + 1 / way.Magnitude), rp) then return end end
	local from, t0 = root.Position, os.clock()
	local c; c = RunService.Heartbeat:Connect(function()
		local x = math.min((os.clock() - t0) / 0.3, 1)
		if not root.Parent or root.Anchored or not char:GetAttribute("DefuserWork") then c:Disconnect(); return end
		local p = from + way * ease(x)
		root.CFrame = CF(p.X, root.Position.Y, p.Z) * root.CFrame.Rotation
		if x >= 1 then c:Disconnect() end
	end)
end
RunService:BindToRenderStep("DefuserView", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local char = plr.Character
	local kind, at = char and char:GetAttribute("DefuserWork"), char and char:GetAttribute("DefuserAt")
	local busy = kind and at and myHum() and not _G.CamsOpen
	if busy and not (view and view.at == at and view.kind == kind) then
		view = {k = 0, from = cam.CFrame.Rotation, look = cam.CFrame.LookVector, at = at, kind = kind, to = CFrame.lookAt((at * EYE[kind]).Position, at * LOOK[kind])}
		if _G.MechStance and _G.MechStance() == "Prone" and _G.StandUp then _G.StandUp() end
		if kind == "Disable" then stepUp(char, at) end
	end
	if view and (not myHum() or _G.CamsOpen) then view = nil end
	if view then
		view.k = math.clamp(view.k + (busy and dt / 0.55 or -dt / 0.4), 0, 1)
		if view.k >= 1 then view.from = CFrame.lookAt(Vector3.zero, view.look) end -- (you get up straight, whatever way you leant before it)
		local to = view.to
		local j = view.kind == "Disable" and jobs[char]
		if j and j.state and j.state.lift then -- the view goes up with the gun, and jolts as it lands
			local s = os.clock() - (j.hitAt or -9)
			local k = math.min(s / 0.03, 1) * math.exp(-math.max(s - 0.03, 0) * 11)
			to = to * CF(0, 0.10 * j.state.lift - 0.09 * k, 0) * ANG(rad(1.8 * j.state.lift - 3 * k), 0, rad((j.hits % 2 == 0 and 1.3 or -1.3) * k))
		end
		cam.CFrame = (CF(cam.CFrame.Position) * view.from):Lerp(to, ease(view.k)) -- (the camera script carries on from the look we leave)
		if view.k <= 0 then view = nil end
	end
	-- a prompt that leaves the screen ends the hold, and the view goes down to the case: keep it in front of you (only here).
	-- Last, from where the view ended up: measured before it moved, the prompt was left up above the screen
	if prompt then prompt.att.WorldPosition = cam.CFrame * V(0, -0.5, -1.5) end
end)
RunService:BindToRenderStep("DefuserHands", Enum.RenderPriority.Camera.Value + 6, function()
	local char = plr.Character
	local j = char and (jobs[char] or char:GetAttribute("DefuserWork")) and work(char, cam.CFrame * CF(0, -0.95, -1.75) * ANG(rad(12), 0, 0))
	if j and not myHum() then j = nil end
	if not j and not let then
		if model then model:Destroy(); model, rig = nil, nil end
		return
	end
	if not model then model = Instance.new("Model"); model.Name = "DefuserArms"; model.Parent = cam; rig = Arms.New(model) end
	if j then
		let = {t0 = os.clock()}
		for _, s in ipairs({-1, 1}) do
			local h = j.state.hands[s]
			let[s] = {h[1], cam.CFrame:ToObjectSpace(h[2])}
			Arms.Pose(rig, s, h[1], h[2], j.kind == "Disable" and cam.CFrame * V(s * 1.75, -1.0, 0.1) or Arms.Shoulder(cam.CFrame, s)) -- (elbows out over the gun: from below they'd hide the case)
		end
	else -- off it and down out of sight
		local t = os.clock() - let.t0
		if t > 0.3 or not myHum() then let = nil; return end
		for _, s in ipairs({-1, 1}) do Arms.Pose(rig, s, let[s][1], cam.CFrame * CF(0, -2.4 * ease(t / 0.3), 0.4 * ease(t / 0.3)) * let[s][2], Arms.Shoulder(cam.CFrame, s)) end
	end
end)

-- ===== everybody else, bots too =====
local function other(char)
	local root, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or (root.Position - cam.CFrame.Position).Magnitude > FAR then finish(char); return end
	local _, yaw = root.CFrame:ToOrientation()
	local legs = hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0
	local floor = root.Position.Y - root.Size.Y / 2 - hum.HipHeight - legs
	local j = work(char, CF(root.Position.X, floor + 2.1, root.Position.Z) * ANG(0, yaw, 0) * CF(0, 0, -1.15))
	if not j then return end
	local mine = hands[char] or {}; hands[char] = mine
	for _, s in ipairs({-1, 1}) do -- (his hands are fists around a grip: from the wrist to where that fist sits)
		mine[s] = j.state.hands[s][2] * CF(0, 0.06, j.state.hands[s][1] == "Open" and -0.35 or 0)
	end
end
RunService:BindToRenderStep("DefuserLooks", Enum.RenderPriority.Last.Value, function()
	local seen = {}
	local function each(char) if char and char ~= plr.Character and (jobs[char] or char:GetAttribute("DefuserWork")) then seen[char] = true; other(char) end end
	for _, p in ipairs(Players:GetPlayers()) do each(p.Character) end
	for _, m in ipairs(CS:GetTagged("MatchBot")) do each(m) end
	for char in pairs(jobs) do if char ~= plr.Character and not seen[char] or not char.Parent then finish(char) end end
	for m, k in pairs(looks) do if not m:IsDescendantOf(workspace) then Kit.Remove(k); looks[m] = nil; wrecked[m] = nil end end
	for m in pairs(alarms) do if not m:IsDescendantOf(workspace) then silence(m) end end
	for _, m in ipairs(CS:GetTagged("DefuserCase")) do if m:IsDescendantOf(workspace) then device(m); alarm(m) end end
	for i = #shutting, 1, -1 do
		local s = shutting[i]; local x = (os.clock() - s.t0) / 0.35
		if x >= 1 then Kit.Remove(s.kit); table.remove(shutting, i)
		else Kit.Screen(s.kit, "Off"); Kit.Place(s.kit, s.frame * CF(0, 0, 0.4 * ease(x * 1.4 - 0.4)), s.lid * (1 - ease(x * 1.6)), s.up * (1 - ease(x * 2))) end
	end
end)

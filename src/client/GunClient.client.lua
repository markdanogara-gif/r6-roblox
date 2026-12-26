-- Client side of the gun system: first-person viewmodel, aiming, recoil, spread, sounds, reload.
-- LMB fire · RMB aim (hold) · R reload · B fire mode · 1/2/3 weapons
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local C = require(RS:WaitForChild("Guns"):WaitForChild("Config"))
local M = require(RS.Guns:WaitForChild("Models"))
local Skin = require(RS.Guns:WaitForChild("Skin"))
local Arms = require(RS.Guns:WaitForChild("Arms"))
local Melee = require(RS.Guns:WaitForChild("Melee"))
local shotReticle = require(RS.Guns:WaitForChild("ShotReticle")) -- shotguns' crosshair
local Binds = require(RS:WaitForChild("Binds"))
local R = RS.Guns:WaitForChild("Remotes")
local mech = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

-- ===== state =====
local ammo = {}  -- ammo[id] = {mag, reserve}
for id in pairs(C.Guns) do
	local g = C.Guns[id]; ammo[id] = {g.Mag + (g.Chamber and 1 or 0), g.Reserve}
end
local modeIdx = {}
local cur, curTool, g, spec           -- equipped gun id, tool, config, model spec
local vm, vmParts, arms, magAt         -- viewmodel, its arms, where its magazine sits
local equipT, reloading, reloadT0, reloadDur, reloadEmpty = 0, false, 0, 0, false
local trigger, aiming, adsK = false, false, 0
local nextShot, lastShot, shotIdx = 0, 0, 0
local pendP, pendY, recoverPool = 0, 0, 0
local kick, swayX, swayY, bobT = 0, 0, 0, 0
local vmAt -- where the gun was drawn last frame
local pumpT = 0 -- when the pump last started moving
local shells, ejected = 0, true -- shells to load in this reload; whether the last case has been thrown out
local inspectT = nil -- I: weapon inspect start time
-- declared up here because vmRoot / unequip use them (declaring them further down made them nil globals
-- there, which errored every frame and broke ADS and firing)
local sprintK = 0
local walkK = 0  -- smoothed "how much we're walking" (0..1), so the walk sway fades in and out instead of freezing
-- Pose tuning (studs / radians, in camera space). Idle = from the idle reference: gun low right, muzzle angled
-- a little in toward the crosshair, slight roll. Sprint = gun swung across the chest, muzzle to the left and
-- tipped down (Mark), rolled over, pulled in close to the body.
local POSE = {
	IdleYaw = 0.06, IdleRoll = -0.05, IdlePitch = 0.0,
	WalkDip = 0.025, WalkIn = 0.03, WalkSwayX = 0.014, WalkSwayY = 0.011,
	-- sprint: muzzle tipped steeply down-left and dropped low so only the top of the sight shows at the bottom
	SprintPos = Vector3.new(-0.3, -0.34, 0.38), SprintRot = Vector3.new(-0.95, 1.0, 0.75), -- pitch (negative = barrel down), yaw, roll
	SprintBob = 0.02, SprintBobRate = 2.5, -- vertical bob: size, speed (x walk cadence)
}
local lastSprintT = 0 -- when we were last sprinting (ADS is slower right after a sprint)
local function hipFov() return plr:GetAttribute("FOV") or C.Shared.HipFov end
local stowed, stowing = nil, false     -- gun put away while reinforcing

-- ===== sounds =====
-- Every sound is created and loaded once at start, then cloned per play (no load wait on the first shot).
-- start = seconds of silence at the head of the file to skip, so the bang lines up with the muzzle flash.
local templates = {}
local function template(id)
	local t = templates[id]
	if not t then
		t = Instance.new("Sound"); t.SoundId = id; t.Parent = SoundService
		templates[id] = t
	end
	return t
end
local function sound(id, vol, pitch, parent, start)
	local s = template(id):Clone()
	s.Volume = vol or 0.6; s.PlaybackSpeed = pitch or 1
	if parent then s.RollOffMaxDistance = 400; s.RollOffMinDistance = 12 end
	s.Parent = parent or SoundService
	s.TimePosition = start or 0
	s:Play()
	Debris:AddItem(s, 4)
	return s
end
do
	local all = {}
	for _, gg in pairs(C.Guns) do table.insert(all, template(gg.Sounds.Fire)) end
	for _, id in pairs(C.Sounds) do table.insert(all, template(id)) end
	task.spawn(function() game:GetService("ContentProvider"):PreloadAsync(all) end)
end
local function named(key, vol, pitch) return sound(C.Sounds[key], vol, pitch, nil, C.SoundStart[key]) end

-- ===== HUD =====
local gui = Instance.new("ScreenGui"); gui.Name = "GunHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.Parent = plr:WaitForChild("PlayerGui")
local cross = {}
for i = 1, 4 do
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1); f.Size = (i <= 2) and UDim2.fromOffset(2, 8) or UDim2.fromOffset(8, 2)
	f.Parent = gui; cross[i] = f
end
local dot = Instance.new("Frame"); dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Size = UDim2.fromOffset(2, 2)
dot.Position = UDim2.fromScale(0.5, 0.5); dot.BorderSizePixel = 0; dot.Parent = gui
shotReticle = shotReticle.New(gui)
-- gun name / fire mode / key hints are shown by GameHUD (it reads AmmoText and the FireMode attribute)

-- hide the old fixed crosshair from FPControls (ours spreads with accuracy)
task.spawn(function()
	local hud = plr.PlayerGui:WaitForChild("MechHUD", 15)
	if not hud then return end
	for _, f in ipairs(hud:GetChildren()) do
		if f:IsA("Frame") and f.Rotation == 0 and f.Position.X.Scale == 0.5 and f.Position.Y.Scale == 0.5
			and f.Size.X.Offset <= 8 and f.Size.Y.Offset <= 8 then
			f.BackgroundTransparency = 1
		end
	end
end)

local function mode() return g and g.Modes[modeIdx[cur] or 1] or "" end
local function shellByShell() return g ~= nil and g.ReloadShell ~= nil end
local function showAmmo()
	if not cur then plr:SetAttribute("AmmoText", ""); plr:SetAttribute("FireMode", ""); return end
	local a = ammo[cur]
	plr:SetAttribute("AmmoText", reloading and not shellByShell() and "RELOADING" or (a[1] .. " / " .. a[2]))
	plr:SetAttribute("FireMode", mode())
end

R.State.OnClientEvent:Connect(function(id, mag, reserve)
	ammo[id] = {mag, reserve}
	if id == cur and (not reloading or shellByShell()) then showAmmo() end
end)

mech.Hit.OnClientEvent:Connect(function(head)
	named("Hit", head and 0.9 or 0.6, head and 1.25 or 1)
end)

-- ===== viewmodel =====
local function buildViewmodel(id)
	if vm then vm:Destroy() end
	vm, vmParts = M.Build(id, true, true)
	vm.Name = "GunViewmodel"
	arms = Arms.New(vm)
	magAt = CFrame.new(0, -0.4, -0.55)
	for _, e in ipairs(vmParts) do if e[1].Name == spec.Mag then magAt = CFrame.new(e[2].Position) end end
	vm.Parent = cam
end

local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

-- ===== moving parts (spec.Moves in Guns/Models) =====
-- how far back the bolt is, 0 to 1: it cycles with every shot and stays back on an empty magazine
local function boltBack(now)
	local u = (now - lastShot) / math.min(g.Rate * 0.9, 0.1)
	local back = u < 0.35 and u / 0.35 or math.max(0, 1 - (u - 0.35) / 0.65)
	local f = spec.Finish
	if reloading and reloadEmpty and f then
		local k = (now - reloadT0) / reloadDur
		if f.how == "Catch" then return k < 0.8 and 1 or math.max(0, 1 - (k - 0.8) / 0.02) end
		return ease((k - 0.75) / 0.08) * (1 - math.clamp((k - 0.845) / 0.025, 0, 1))
	end
	if spec.Moves.Bolt and spec.Moves.Bolt.lock and ammo[cur][1] <= 0 and u > 0.35 then return 1 end
	return back
end
local function pumpBack(now) local u = now - pumpT; return ease(u / 0.15) * (1 - ease((u - 0.2) / 0.17)) end
-- loading shells: seconds into the reload -> which part of the current shell's trip we're in (0 to 1), or nil
local function shellTrip(now)
	if not (reloading and g.ReloadShell) then return nil end
	local t = now - reloadT0 - g.ReloadStart
	if t < 0 or t >= shells * g.ReloadShell then return nil end
	return (t % g.ReloadShell) / g.ReloadShell
end
-- where a named part is: its place in the gun, then whatever moves it
local function partAt(name, o, now)
	local m = spec.Moves and spec.Moves[name]
	if not m then return o end
	local k = name == "Trigger" and ((trigger or now - lastShot < 0.08) and 1 or 0) or (name == "Pump" or spec.Moves.Pump) and pumpBack(now) or name == "Charge" and 0 or boltBack(now)
	if name == "Charge" and reloading and reloadEmpty and spec.Finish and spec.Finish.part == "Charge" then k = boltBack(now) end
	if m.turn then return CFrame.new(m.pivot) * CFrame.Angles(math.rad(m.turn) * k, 0, 0) * CFrame.new(-m.pivot) * o end
	return CFrame.new(m.d * k) * o
end
-- the magazine on its way out and in: straight down, or rocked about its front edge first (spec.MagTurn = {pivot, degrees})
local function magMove()
	local k = (os.clock() - reloadT0) / reloadDur
	local out = ease((k - 0.15) / 0.15) * (1 - ease((k - 0.5) / 0.15))
	local cf = CFrame.new(0, -1.2 * out, 0.2 * out)
	local t = spec.MagTurn
	if t then
		local turn = math.rad(t.deg) * math.min(1, out * 2.5)
		cf = CFrame.new(0, -1.2 * math.max(0, out - 0.15), 0.1 * out) * CFrame.new(t.pivot) * CFrame.Angles(turn, 0, 0) * CFrame.new(-t.pivot)
	end
	return cf, k, out
end
local function eject() -- a spent case out of the port
	if not spec.Port or not vm or not vmAt then return end
	ejected = true
	local shot = g.Class:find("hotgun") ~= nil
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder; p.Size = shot and Vector3.new(0.26, 0.085, 0.085) or Vector3.new(0.17, 0.04, 0.04)
	p.Color = shot and Color3.fromRGB(150, 32, 26) or Color3.fromRGB(196, 158, 84)
	p.Material = shot and Enum.Material.SmoothPlastic or Enum.Material.Metal
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	local at = vmAt * CFrame.new(spec.Port)
	p.CFrame = at * CFrame.Angles(0, math.rad(90), 0)
	p.Parent = workspace
	local me = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	p.AssemblyLinearVelocity = at.RightVector * (7 + math.random() * 3) + at.UpVector * (4 + math.random() * 2) + at.LookVector * -1.5 + (me and me.AssemblyLinearVelocity or Vector3.zero)
	p.AssemblyAngularVelocity = Vector3.new(math.random() * 30 - 15, math.random() * 30 - 15, math.random() * 20)
	Debris:AddItem(p, 0.7)
end

local function vmRoot()
	if not vm then return end
	local ho = g.HipOffset
	local hip = CFrame.new(ho[1], ho[2], ho[3])
	local s = spec.Sight
	local ads = CFrame.new(-s.X, -s.Y, -g.EyeDist - s.Z)
	local off = hip:Lerp(ads, ease(adsK))
	-- equip: swing up from below
	local e = 1 - ease((os.clock() - equipT) / g.Equip)
	if e > 0 then off = off * CFrame.new(0, -1.1 * e, 0.3 * e) * CFrame.Angles(-0.9 * e, 0, 0) end
	-- inspect (I): turn the gun to show its left side, then tip it up to look over the right side, then back.
	-- Firing, aiming, reloading or sprinting cancels it.
	if inspectT then
		local t = os.clock() - inspectT
		if t > 3.0 or trigger or aiming or reloading or (_G.MechSprinting and _G.MechSprinting()) then inspectT = nil
		else
			local a1 = ease(t / 0.5) * (1 - ease((t - 1.3) / 0.5))
			local a2 = ease((t - 1.3) / 0.5) * (1 - ease((t - 2.4) / 0.55))
			off = off * CFrame.new(-0.22 * a1 + 0.08 * a2, 0.12 * a1 + 0.16 * a2, 0.3 * a1 + 0.2 * a2)
				* CFrame.Angles(math.rad(-8 * a1 + 28 * a2), math.rad(55 * a1 - 25 * a2), math.rad(35 * a1 - 20 * a2))
		end
	end
	-- reload: tilt the gun over
	if reloading then
		local k = (os.clock() - reloadT0) / reloadDur
		local t = ease(k / 0.18) * (1 - ease((k - 0.82) / 0.18))
		if g.ReloadShell then -- muzzle up and rolled away, so the loading port underneath faces you
			local now = os.clock() - reloadT0
			t = ease(now / 0.35) * (1 - ease((now - g.ReloadStart - shells * g.ReloadShell) / 0.3))
			off = off * CFrame.new(-0.12 * t, 0.08 * t, 0.1 * t) * CFrame.Angles(math.rad(20) * t, math.rad(8) * t, math.rad(-38) * t)
		elseif spec.Present then -- muzzle up and the underside turned towards you, to see the magazine change
			off = off:Lerp(off * spec.Present, t)
		else
			off = off * CFrame.new(-0.15 * t, -0.15 * t, 0.1 * t) * CFrame.Angles(math.rad(12) * t, 0, math.rad(28) * t)
		end
	end
	if spec.Moves and spec.Moves.Pump then -- racking tugs the gun about
		local p = pumpBack(os.clock())
		off = off * CFrame.new(0, -0.03 * p, 0.07 * p) * CFrame.Angles(math.rad(-2.5) * p, 0, math.rad(4) * p)
	end
	-- idle pose: muzzle angled slightly in toward the crosshair, slight roll (gone when aiming)
	local hipK = 1 - ease(adsK)
	off = off * CFrame.Angles(POSE.IdlePitch * hipK, POSE.IdleYaw * hipK, POSE.IdleRoll * hipK)
	-- movement: walking = the gun dips a touch and sways slowly; sprinting = tucked across the chest.
	-- Everything blends by smoothed weights (walkK / sprintK), so there are no snaps between states.
	-- Fades out completely while aiming. GunBob (Settings -> Dev tuning) scales the sway, 1 = default.
	local a = (1 - adsK) ^ 2
	local amt = (plr:GetAttribute("GunBob") or 1) * a
	local sk = ease(sprintK)
	local wk = walkK * (1 - sk)
	off = off * CFrame.new(math.sin(bobT) * POSE.WalkSwayX * amt * wk,
		-math.abs(math.cos(bobT)) * POSE.WalkSwayY * amt * wk - POSE.WalkDip * wk * a, POSE.WalkIn * wk * a)
	if sk > 0.001 then
		local tk = sk * a
		local bk = sk * amt
		local P, Rr = POSE.SprintPos, POSE.SprintRot
		off = off * CFrame.new(P.X * tk, P.Y * tk + math.sin(bobT * POSE.SprintBobRate) * POSE.SprintBob * bk, P.Z * tk)
			* CFrame.Angles(Rr.X * tk, Rr.Y * tk, Rr.Z * tk + math.sin(bobT) * 0.015 * bk)
	end
	a = 1 - 0.85 * adsK -- mouse sway below keeps its old strength
	off = off * CFrame.Angles(swayY * a, swayX * a, swayX * 0.6 * a)
	off = off * CFrame.new(0, 0, kick * g.KickBack) * CFrame.Angles(math.rad(kick * g.KickRot * (1 - 0.6 * adsK)), 0, 0)
	-- melee: swung about where the hand is
	local swing = Melee.Gun()
	off = CFrame.new(swing.Position) * CFrame.new(off.Position) * swing.Rotation * off.Rotation
	local body = (_G.MechBodySway or CFrame.identity):Lerp(CFrame.identity, adsK * 0.8) -- crouching and going prone (FPControls)
	return cam.CFrame * CFrame.Angles(0, 0, _G.MechLeanRoll or 0) * body * off
end

local function poseViewmodel(root)
	local now = os.clock()
	vmAt = root
	local magCf, k, out = magMove()
	local swap = reloading and not g.ReloadShell
	-- the left hand first: a shell in its fingers moves with it
	local pose, lHand = spec.LeftPose, spec.LeftHand
	if spec.Moves and spec.Moves.Pump then lHand = CFrame.new(spec.Moves.Pump.d * pumpBack(now)) * lHand end
	local shellCf
	if swap then
		local onMag = magCf * magAt * CFrame.new(0, -0.04, -0.08)
		local f = reloadEmpty and spec.Finish
		local reach = ease(k / 0.14) * (1 - ease((k - (f and 0.66 or 0.68)) / (f and 0.08 or 0.16)))
		if reach > 0.5 then pose = "Hold" end
		lHand = lHand:Lerp(onMag, reach)
		if f and k > 0.66 then -- then the bolt: pull it back and let go, or hit its catch
			local onBolt = f.hand
			if f.how == "Pull" then onBolt = CFrame.new(spec.Moves[f.part].d * boltBack(now)) * onBolt
			else onBolt = CFrame.new(-0.12 * (1 - ease((k - 0.76) / 0.04)), 0, 0) * onBolt end
			local on = ease((k - 0.67) / 0.07) * (1 - ease((k - 0.87) / 0.12))
			lHand = (k < 0.74 and onMag or spec.LeftHand):Lerp(onBolt, on)
			pose = on > 0.45 and f.pose or (k < 0.74 and "Hold" or spec.LeftPose)
		end
	elseif reloading then
		local p = shellTrip(now)
		local t = now - reloadT0
		local feed = spec.Feed -- where a shell goes in; from below and behind, then pushed forward
		local low = feed * CFrame.new(-0.25, -0.95, 0.35)
		if p then
			local up, push = ease((p - 0.1) / 0.42), ease((p - 0.52) / 0.2)
			local back = ease((p - 0.8) / 0.2)
			shellCf = low:Lerp(feed, up) * CFrame.new(0, 0, -spec.FeedPush * push)
			if p > 0.76 then shellCf = nil end
			lHand = low:Lerp(feed, up * (1 - back)) * CFrame.new(0, 0, -spec.FeedPush * 0.6 * push * (1 - back)) * spec.FeedHand
			if t < g.ReloadStart + 0.12 then lHand = spec.LeftHand:Lerp(lHand, ease((t - g.ReloadStart) / 0.12 + 0.5)) end
			pose = "Hold"
		elseif t < g.ReloadStart then
			lHand = lHand:Lerp(low * spec.FeedHand, ease(t / g.ReloadStart) * 0.5)
		else
			local e = ease((t - g.ReloadStart - shells * g.ReloadShell) / math.max(0.05, g.ReloadEnd * 0.8))
			lHand = (low * spec.FeedHand):Lerp(lHand, e)
		end
	end
	for _, e in ipairs(vmParts) do
		local p, o = e[1], e[2]
		if p.Name == spec.Mag then
			p.Transparency = (swap and k > 0.3 and k < 0.5) and 1 or 0
			if swap then o = magCf * o end
		elseif p.Name == "Shell" then
			p.Transparency = shellCf and 0 or 1
			if shellCf then o = shellCf end
		else o = partAt(p.Name, o, now) end
		p.CFrame = root * o
	end
	if not ejected and now - pumpT > 0.12 then eject() end
	-- arms: right hand on the grip, left on the handguard (or busy with the reload)
	local view = cam.CFrame * CFrame.Angles(0, 0, _G.MechLeanRoll or 0)
	Arms.Pose(arms, 1, "Grip", root * spec.RightHand, Arms.Shoulder(view, 1))
	if Melee.Knife() then Arms.Hide(arms, -1); return end -- that arm is stabbing (MeleeClient)
	Arms.Pose(arms, -1, pose, root * lHand, Arms.Shoulder(view, -1))
end

-- ===== equip / unequip =====
local function unequip()
	cur, curTool, g, spec = nil, nil, nil, nil
	trigger, aiming, reloading = false, false, false
	if vm then vm:Destroy(); vm = nil end
	cam.FieldOfView = hipFov()
	showAmmo()
end
local function equip(tool)
	local id = tool:GetAttribute("GunId")
	if not C.Guns[id] then return end
	cur, curTool, g, spec = id, tool, C.Guns[id], M.Specs[id]
	equipT = os.clock(); reloading = false; adsK = 0; shotIdx = 0
	lastShot, pumpT, ejected = 0, 0, true
	nextShot = os.clock() + g.Equip
	buildViewmodel(id)
	if not vm:GetAttribute("Skinned") then Skin.OnReady(id, function() if cur == id then buildViewmodel(id) end end) end
	if not vm:GetAttribute("Polished") then Skin.OnReady(id, function() if cur == id then buildViewmodel(id) end end, true) end
	showAmmo()
end
local function hookChar(char)
	char.ChildAdded:Connect(function(c)
		if not c:IsA("Tool") then return end
		if stowing then  -- no pulling a weapon out mid-reinforce
			local hum = char:FindFirstChildOfClass("Humanoid")
			task.defer(function() if hum and c.Parent == char then hum:UnequipTools() end end)
			return
		end
		if c:GetAttribute("GunId") then equip(c) end
	end)
	char.ChildRemoved:Connect(function(c) if c == curTool then unequip() end end)
	local hum = char:WaitForChild("Humanoid")
	hum.Died:Connect(unequip)
end
-- have what was picked ready, polish and all, before it's drawn
local function warm()
	for _, a in ipairs({"TestSecondary", "TestPrimary"}) do
		local id = plr:GetAttribute(a)
		if id and C.Guns[id] then Skin.Get(id, true) end
	end
end
for _, a in ipairs({"TestPrimary", "TestSecondary"}) do plr:GetAttributeChangedSignal(a):Connect(warm) end
warm()
-- ===== put the gun away while reinforcing =====
-- FPControls shows gloved hands pushing the plate; the held tool is unequipped for the hold
-- (so no second pair of arms, and other players see it put away), then re-equipped after.
local PPS = game:GetService("ProximityPromptService")
local STOW = {ReinforcePrompt = true, BarricadePrompt = true, BarricadeRemovePrompt = true, DefuserPlant = true, DefuserDisable = true}
local function stowPrompt(pr) return STOW[pr.Name] == true end
local function myHum() local c = plr.Character; return c and c:FindFirstChildOfClass("Humanoid") end
PPS.PromptButtonHoldBegan:Connect(function(pr)
	-- same conditions FPControls uses to show the reinforce hands
	local other = stowPrompt(pr) and pr.Name ~= "ReinforcePrompt"
	if not other and (pr.Name ~= "ReinforcePrompt" or (plr:GetAttribute("ReinforcementsLeft") or 0) == 0) then return end
	local char, hum = plr.Character, myHum()
	local tool = char and char:FindFirstChildOfClass("Tool")
	stowing = true
	if hum and tool then stowed = tool; hum:UnequipTools() end
end)
local function restore()
	if not stowing then return end
	stowing = false
	local t = stowed; stowed = nil
	if not t then return end
	task.delay(0.25, function()  -- FPControls drops the hands after 0.25 s
		local hum, char = myHum(), plr.Character
		if stowing or _G.GadgetOut or not hum or hum.Health <= 0 or t.Parent ~= plr.Backpack or char:FindFirstChildOfClass("Tool") then return end
		hum:EquipTool(t)
	end)
end
PPS.PromptButtonHoldEnded:Connect(function(pr) if stowPrompt(pr) then restore() end end)
PPS.PromptTriggered:Connect(function(pr) if stowPrompt(pr) then restore() end end)

plr.CharacterAdded:Connect(function(char)
	unequip(); stowing = false; stowed = nil
	for id in pairs(C.Guns) do local gg = C.Guns[id]; ammo[id] = {gg.Mag + (gg.Chamber and 1 or 0), gg.Reserve} end
	hookChar(char)
end)
if plr.Character then hookChar(plr.Character) end

-- ===== reload =====
local function rack(case) -- work the pump; case = there's a spent one to throw out
	pumpT = os.clock()
	ejected = not case
	named("Chamber", 0.7, 0.9)
end
local function reload()
	if not cur or reloading or os.clock() - pumpT < 0.4 then return end
	local a = ammo[cur]
	local full = g.Mag + (g.Chamber and 1 or 0)
	if a[1] >= full or a[2] <= 0 then return end
	local id, gg = cur, g
	reloadEmpty = a[1] <= 0
	reloading, reloadT0 = true, os.clock()
	if gg.ReloadShell then
		shells = math.min((reloadEmpty and gg.Mag or full) - a[1], a[2])
		reloadDur = gg.ReloadStart + shells * gg.ReloadShell + gg.ReloadEnd + (reloadEmpty and gg.ReloadRack or 0)
	else reloadDur = reloadEmpty and gg.ReloadEmpty or gg.ReloadTac end
	trigger = false
	R.Reload:FireServer(id)
	showAmmo()
	local myT0 = reloadT0
	local function still() return reloading and reloadT0 == myT0 and cur == id end
	if gg.ReloadShell then -- the count comes from the server as each one goes in
		for i = 1, shells do
			task.delay(gg.ReloadStart + gg.ReloadShell * (i - 0.4), function() if still() then named("MagIn", 0.45, 1.5) end end)
		end
		if reloadEmpty then task.delay(reloadDur - gg.ReloadRack, function() if still() then rack(false) end end) end
		task.delay(reloadDur, function() if still() then reloading = false; showAmmo() end end)
		return
	end
	task.delay(reloadDur * 0.2, function() if still() then named("MagOut", 0.5) end end)
	task.delay(reloadDur * 0.55, function() if still() then named("MagIn", 0.6) end end)
	if reloadEmpty then task.delay(reloadDur * 0.82, function() if still() then named("Chamber", 0.6) end end) end
	task.delay(reloadDur, function()
		if not still() then return end
		local want = (reloadEmpty or not gg.Chamber) and gg.Mag or full
		local take = math.min(want - a[1], a[2])
		if ammo[id] == a then a[1] += take; a[2] -= take end
		reloading = false
		showAmmo()
	end)
end

-- a melee drops the reload where it is: no rounds go in, start again with R (MeleeClient calls this)
_G.GunMelee = function()
	inspectT = nil
	if not reloading then return end
	reloading = false
	showAmmo()
end

-- ===== shooting =====
local function cursorFree()
	return (_G.MechCursorFree and _G.MechCursorFree()) or UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter
end
-- player's chosen hip-fire FOV (Settings menu -> FOV attribute); ADS zoom scales with it
local function moveFrac()
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root then return 0 end
	local v = root.AssemblyLinearVelocity
	return math.clamp(Vector3.new(v.X, 0, v.Z).Magnitude / 16, 0, 1)
end
local function spreadDeg()
	if not g then return 0 end
	local k = ease(adsK)
	return g.HipSpread + (g.AdsSpread - g.HipSpread) * k + (g.MoveSpread or C.Shared.MoveSpread) * moveFrac() * (1 - k)
end
local function coneDeg() return g.Pellets and C.Cone(g, ease(adsK), moveFrac()) or nil end -- a shotgun's pattern

local function tracer(from, to, width, life)
	local len = (to - from).Magnitude
	if len < 0.5 then return end
	local t = Instance.new("Part")
	t.Anchored = true; t.CanCollide = false; t.CanQuery = false; t.CanTouch = false; t.CastShadow = false
	t.Material = Enum.Material.Neon; t.Color = Color3.fromRGB(255, 205, 140); t.Transparency = 0.2
	t.Size = Vector3.new(width, width, len)
	t.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
	t.Parent = workspace
	Debris:AddItem(t, life)
end

local function flash(cf)
	local f = Instance.new("Part")
	f.Anchored = true; f.CanCollide = false; f.CanQuery = false; f.CanTouch = false; f.CastShadow = false
	f.Material = Enum.Material.Neon; f.Color = Color3.fromRGB(255, 190, 110); f.Transparency = 0.25
	f.Size = Vector3.new(0.22, 0.22, 0.35)
	f.CFrame = cf * CFrame.new(0, 0, -0.18) * CFrame.Angles(0, 0, math.random() * 6.28)
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 180, 100); l.Range = 9; l.Brightness = 1.4; l.Parent = f
	f.Parent = workspace
	Debris:AddItem(f, 0.035)
end

local function shoot()
	local a = ammo[cur]
	if a[1] <= 0 then
		named("Dry", 0.6)
		trigger = false
		if a[2] > 0 then task.delay(0.2, reload) end
		return
	end
	a[1] -= 1
	local now = os.clock()
	if now - lastShot > g.Rate * 2.5 then shotIdx = 0 end
	shotIdx += 1; lastShot = now
	local cf = cam.CFrame
	local r = math.rad(spreadDeg()) * math.sqrt(math.random())
	local ang = math.random() * math.pi * 2
	local dir = (cf * CFrame.Angles(math.sin(ang) * r, math.cos(ang) * r, 0)).LookVector
	local seed = math.random(1, 2 ^ 30)
	local cone = coneDeg()
	R.Fire:FireServer(cur, cf.Position, dir, seed, cone)
	-- local effects
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {plr.Character, cam}
	local root = vmRoot()
	local muzzle = root and root * CFrame.new(spec.Muzzle)
	for i, d in ipairs(g.Pellets and C.Pellets(g, dir, seed, cone) or {dir}) do
		local res = workspace:Raycast(cf.Position, d * C.Shared.MaxRange, params)
		-- a shotgun close to a soft wall opens it, so the marks there are left to the server
		local opens = res and g.Blast and res.Distance < g.Blast.Range and (res.Instance.Name == "Wallskin" or res.Instance:GetAttribute("SoftPanel")) and not res.Instance:GetAttribute("Reinforced")
		if res and not opens and _G.BulletHole then _G.BulletHole(res, d, g.Pellets and seed + i or seed) end -- shown at once, before the server answers
		if muzzle and math.random() < 0.6 then tracer(muzzle.Position, res and res.Position or cf.Position + d * C.Shared.MaxRange, 0.035, 0.03) end
	end
	if muzzle then flash(muzzle) end
	if spec.Moves and spec.Moves.Pump then
		local id = cur
		task.delay(0.12, function() if cur == id and lastShot == now then rack(true) end end)
	else eject() end
	sound(g.Sounds.Fire, g.Sounds.FireVol, g.Sounds.FirePitch * (0.97 + math.random() * 0.06), nil, g.Sounds.FireStart)
	-- recoil: learnable pattern + a little jitter
	local p = C.Recoil(g, shotIdx)
	local j = g.RecoilJitter
	pendP += math.rad(p[1] + (math.random() - 0.5) * j)
	pendY -= math.rad(p[2] + (math.random() - 0.5) * j * 2)
	kick = 1
	showAmmo()
end

-- ===== other players' shots: 3D sound at their gun + tracer =====
R.Shot.OnClientEvent:Connect(function(char, id, endPos)
	local gg, sp = C.Guns[id], M.Specs[id]
	if not gg or not char or not char.Parent then return end
	local tool = char:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local head = char:FindFirstChild("Head")
	local root = char:FindFirstChild("HumanoidRootPart")
	local tip = root and root:FindFirstChild("Muzzle") -- match bots: the rifle is part of the body
	local muzzle = _G.OperatorMuzzle and _G.OperatorMuzzle(char) -- the barrel you actually see (OperatorClient)
		or tip and tip.WorldCFrame or handle and (handle.CFrame * CFrame.new(sp.Muzzle)) or (head and head.CFrame)
	if not muzzle then return end
	sound(gg.Sounds.Fire, gg.Sounds.FireVol, gg.Sounds.FirePitch, handle or head, gg.Sounds.FireStart)
	flash(CFrame.lookAt(muzzle.Position, endPos))
	if math.random() < 0.6 then tracer(muzzle.Position, endPos, 0.05, 0.04) end
end)

-- ===== input =====
UIS.InputBegan:Connect(function(i, gp)
	if not cur then return end
	if gp then return end
	if Binds.is(i, "Fire") then trigger = true
	elseif Binds.is(i, "Aim") then aiming = true; inspectT = nil
	elseif Binds.is(i, "Inspect") then if not reloading and not aiming then inspectT = os.clock() end
	elseif Binds.is(i, "Reload") then reload()
	elseif Binds.is(i, "FireMode") and #g.Modes > 1 then
		modeIdx[cur] = ((modeIdx[cur] or 1) % #g.Modes) + 1
		named("Dry", 0.4, 1.4)
		showAmmo()
	end
end)
UIS.InputEnded:Connect(function(i)
	if Binds.is(i, "Fire") then trigger = false
	elseif Binds.is(i, "Aim") then aiming = false end
end)
plr:GetAttributeChangedSignal("Stance"):Connect(function() -- going prone takes you out of your sights; aim again once you're down
	if plr:GetAttribute("Stance") == "Prone" then aiming = false end
end)

-- ===== per frame =====
-- shooting + camera recoil run after FPControls' lean (Camera+1)
-- ===== mouse sensitivity (Settings > Controls) =====
-- Roblox's camera turns the view from raw mouse input (MouseDeltaSensitivity doesn't reach it), so we
-- take the turn it just made this frame and rescale it: yaw x SensX, pitch x SensY, both x AdsSens while
-- aiming (blended with the sights). lastYaw/lastPitch are the view at the very end of the previous frame.
local lastYaw, lastPitch
local function yawPitch(c) local x, y = c:ToEulerAnglesYXZ(); return y, x end
RunService:BindToRenderStep("GunSensitivity", Enum.RenderPriority.Camera.Value + 1, function()
	if not lastYaw or cursorFree() or _G.MechMenuOpen then return end
	local c = cam.CFrame
	local yaw, pitch = yawPitch(c)
	local dy = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
	local dp = pitch - lastPitch
	if math.abs(dy) > 0.6 or math.abs(dp) > 0.6 then return end -- teleport / respawn, not the mouse
	local ads = plr:GetAttribute("AdsSens") or C.Shared.AdsSensitivity
	local m = 1 + (ads - 1) * ease(adsK)
	local sx, sy = (plr:GetAttribute("SensX") or 1) * m, (plr:GetAttribute("SensY") or 1) * m
	if math.abs(sx - 1) < 1e-3 and math.abs(sy - 1) < 1e-3 then return end
	cam.CFrame = CFrame.new(c.Position) * CFrame.fromEulerAnglesYXZ(math.clamp(lastPitch + dp * sy, -1.39, 1.39), lastYaw + dy * sx, 0)
end)
RunService:BindToRenderStep("GunSensitivityEnd", Enum.RenderPriority.Last.Value, function()
	if _G.CamsOpen then lastYaw = nil; return end
	lastYaw, lastPitch = yawPitch(cam.CFrame)
end)

RunService:BindToRenderStep("GunCamera", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if cur then
		local now = os.clock()
		local free = cursorFree()
		if trigger and reloading and g.ReloadShell and ammo[cur][1] > 0 and not free then -- a shot stops the loading
			reloading = false
			if reloadEmpty then rack(false) end
			nextShot = now + (reloadEmpty and 0.5 or 0.2)
		end
		if trigger and not free and not reloading and not Melee.State() and now >= nextShot then
			shoot()
			nextShot = (now - nextShot > g.Rate) and (now + g.Rate) or (nextShot + g.Rate)
			if mode() ~= "Auto" then trigger = false end
		end
		local want = (aiming and not reloading and not Melee.State() and not free) and 1 or 0
		-- coming straight out of a sprint (or right-clicking during one) the sights come up ~1.8x slower
		local slow = (want == 1 and (sprintK > 0.15 or os.clock() - lastSprintT < 0.35)) and 1.8 or 1
		adsK = math.clamp(adsK + (want == 1 and 1 or -1) * dt / (g.AdsTime * slow), 0, 1)
		local k = ease(adsK)
		local hf = hipFov()
		cam.FieldOfView = hf + (g.AdsFov * hf / C.Shared.HipFov - hf) * k
	end
	-- apply recoil to the camera smoothly
	local step = math.min(1, dt * 28)
	local dp, dy = pendP * step, pendY * step
	pendP -= dp; pendY -= dy
	if g then recoverPool += dp * g.Recover end
	if os.clock() - lastShot > 0.14 and recoverPool > 1e-4 then
		local r = recoverPool * math.min(1, dt * 7)
		recoverPool -= r; dp -= r
	end
	if not cur then recoverPool = 0; cam.FieldOfView = hipFov() end
	if math.abs(dp) > 1e-6 or math.abs(dy) > 1e-6 then
		local c = cam.CFrame
		local pos = c.Position
		local rot = CFrame.Angles(0, dy, 0) * (c - pos) * CFrame.Angles(dp, 0, 0)
		if rot.LookVector.Y < 0.98 then cam.CFrame = CFrame.new(pos) * rot end
	end
end)

RunService:BindToRenderStep("GunViewmodel", Enum.RenderPriority.Camera.Value + 5, function(dt)
	-- crosshair
	local throwing = plr:GetAttribute("ThrowAim") == true -- GrenadeClient draws its own throw crosshair
	local show = cur ~= nil and not cursorFree() and adsK < 0.5 and not throwing
	local noGun = cur == nil and not cursorFree() and not throwing
	local gap = 6
	if cur then
		local half = math.rad(cam.FieldOfView / 2)
		gap = math.max(4, math.tan(math.rad(coneDeg() or spreadDeg())) / math.tan(half) * cam.ViewportSize.Y / 2)
	end
	local ring = show and g.Blast ~= nil
	local pos = {{0, -gap - 4}, {0, gap + 4}, {-gap - 4, 0}, {gap + 4, 0}}
	for i, f in ipairs(cross) do
		f.Visible = show and not ring or noGun
		f.Position = UDim2.new(0.5, pos[i][1], 0.5, pos[i][2])
	end
	dot.Visible = show and not ring or noGun
	-- cooking a grenade: the crosshair blinks red/white, faster as the fuse runs down
	local cook = plr:GetAttribute("CookStart")
	local col = Color3.new(1, 1, 1)
	if type(cook) == "number" then
		local t = os.clock() - cook
		if (t * (3 + t * 2.5)) % 1 < 0.5 then col = Color3.fromRGB(255, 70, 50) end
	end
	for _, f in ipairs(cross) do f.BackgroundColor3 = col end
	dot.BackgroundColor3 = col
	shotReticle(ring, gap, col)
	if not vm or not cur then return end
	-- hide the third-person gun in first person
	for _, d in ipairs(curTool:GetChildren()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end end
	-- sway, bob, kick
	local md = UIS:GetMouseDelta()
	swayX += (math.clamp(-md.X * 0.0016, -0.08, 0.08) - swayX) * math.min(1, dt * 10)
	swayY += (math.clamp(-md.Y * 0.0016, -0.08, 0.08) - swayY) * math.min(1, dt * 10)
	local mv = moveFrac()
	local sprinting = _G.MechSprinting and _G.MechSprinting() and mv > 0.3
	sprintK += ((sprinting and 1 or 0) - sprintK) * math.min(1, dt * 5)
	if sprinting then lastSprintT = os.clock() end
	walkK += (math.clamp(mv, 0, 1) - walkK) * math.min(1, dt * 6)
	bobT += dt * (5 + 1 * sprintK) * math.max(mv, walkK)
	kick += (0 - kick) * math.min(1, dt * 18)
	poseViewmodel(vmRoot())
end)

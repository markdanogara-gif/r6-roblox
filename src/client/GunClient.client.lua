-- Client side of the gun system: first-person viewmodel, aiming, recoil, spread, sounds, reload.
-- LMB fire · RMB aim (hold) · R reload · B fire mode · 1/2/3 weapons
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local C = require(RS:WaitForChild("Guns"):WaitForChild("Config"))
local M = require(RS.Guns:WaitForChild("Models"))
local Skin = require(RS.Guns:WaitForChild("Skin"))
local Arms = require(RS.Guns:WaitForChild("Arms"))
local Melee = require(RS.Guns:WaitForChild("Melee"))
local shotReticle = require(RS.Guns:WaitForChild("ShotReticle")) -- shotguns' crosshair
local Gait = require(RS.Guns:WaitForChild("Gait")) -- how the gun goes along with your steps
local Near = require(RS.Guns:WaitForChild("Near")) -- keeps the gun out of walls
local Reload = require(RS.Guns:WaitForChild("Reload")) -- what a reload looks like
local Fx = require(RS.Guns:WaitForChild("ShotFx")) -- tracers, flashes, cases, dust
local Binds = require(RS:WaitForChild("Binds"))
local GunSound = require(RS.Guns:WaitForChild("GunSound"))
local Sfx = require(RS:WaitForChild("Sfx"))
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
local vm, vmParts, arms, magAt, magSize -- viewmodel, its arms, where its magazine sits and how big it is
local rl                               -- the reload's pose this frame (Guns/Reload), nil when not reloading
local equipT, reloading, reloadT0, reloadDur, reloadEmpty = 0, false, 0, 0, false
local trigger, aiming, adsK = false, false, 0
local raised, raisedT = 0, 0 -- the sights as the others last heard them move
local tapped = false -- fire was tapped while the gun was still coming up from a sprint: that shot still goes off
local nextShot, lastShot, shotIdx = 0, 0, 0
local pendP, pendY, recoverPool = 0, 0, 0
local kick, swayX, swayY, swayR, lagged = 0, 0, 0, 0, Vector3.zero
local vmAt -- where the gun was drawn last frame
_G.ReplayWeapon = function()
	if vm and vm.Parent and vmAt then return cur, vmAt end
end
local pumpT = 0 -- when the pump last started moving
local shells, ejected = 0, true -- shells to load in this reload; whether the last case has been thrown out
local inspectT = nil -- I: weapon inspect start time
-- the F2's trial (Flip in Guns/Config): how far it has climbed away from where the burst began, and when it went right round
local climb = {t = -9, from = 0, k = 0, show = 0} -- k: 0 to 1, how close it is to going over; show: the same, smoothed
local flipT
-- declared up here because vmRoot / unequip use them (declaring them further down made them nil globals
-- there, which errored every frame and broke ADS and firing)
local sprintK = 0
local walkK = 0  -- smoothed "how much we're walking" (0..1), so the walk sway fades in and out instead of freezing
-- Pose tuning (studs / radians, in camera space). Idle = from the idle reference: gun low right, muzzle angled
-- a little in toward the crosshair, slight roll. Sprint = gun swung across the chest, muzzle to the left and
-- nearly flat, swinging from side to side with your steps (Guns/Gait, measured in Siege footage).
local POSE = {
	IdleYaw = 0.06, IdleRoll = -0.05, IdlePitch = 0.0,
	WalkDip = 0.025, WalkIn = 0.03, -- (the swing of a run and the sway of a walk are in Guns/Gait)
}
local RAISED = 0.12 -- how much of the sprint pose may be left before the gun can fire
local lastSprintT = 0 -- when we were last sprinting (ADS is slower right after a sprint)
local function hipFov() return plr:GetAttribute("FOV") or C.Shared.HipFov end
local stowed, stowing = nil, false     -- gun put away while reinforcing

-- ===== sounds =====
-- (Guns/GunSound: layers, distance, walls, suppressors, and the keys of the handling sounds)
local function named(key, vol, pitch) GunSound.Foley(key, vol, pitch, cur) end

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


-- ===== viewmodel =====
local function buildViewmodel(id)
	if vm then vm:Destroy() end
	vm, vmParts = M.Build(id, true, true, M.Attach.Kit(plr, id))
	vm.Name = "GunViewmodel"
	arms = Arms.New(vm)
	magAt, magSize = Vector3.new(0, -0.4, -0.55), Vector3.new(0.13, 0.6, 0.3)
	for _, e in ipairs(vmParts) do if e[1].Name == spec.Mag then magAt, magSize = e[2].Position, e[1].Size end end
	vm.Parent = cam
end

local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

-- ===== moving parts (spec.Moves in Guns/Models) =====
-- how far back the bolt is, 0 to 1: it cycles with every shot and stays back on an empty magazine
local function boltBack(now, m)
	if rl and rl.bolt then return m and m.lock and rl.held or rl.bolt end
	local u = (now - lastShot) / math.min(g.Rate * 0.9, 0.1)
	if m and m.lock and ammo[cur][1] <= 0 and u > 0.35 then return 1 end
	return u < 0.35 and u / 0.35 or math.max(0, 1 - (u - 0.35) / 0.65)
end
local function pumpBack(now) if rl and rl.pump then return rl.pump end; local u = now - pumpT; return ease(u / 0.15) * (1 - ease((u - 0.2) / 0.17)) end
-- where a named part is: its place in the gun, then whatever moves it
local function partAt(name, o, now)
	local m = spec.Moves and spec.Moves[name]
	if not m then return o end
	local k = name == "Trigger" and ((trigger or now - lastShot < 0.08) and 1 or 0) or (name == "Pump" or spec.Moves.Pump) and pumpBack(now)
		or name == "Charge" and (rl and spec.Finish and spec.Finish.part == "Charge" and rl.bolt or 0) or boltBack(now, m)
	if m.turn then return CFrame.new(m.pivot) * CFrame.Angles(math.rad(m.turn) * k, 0, 0) * CFrame.new(-m.pivot) * o end
	return CFrame.new(m.d * k) * o
end
local function eject() -- a spent case out of the port
	if not spec.Port or not vm or not vmAt then return end
	ejected = true
	local at = vmAt * CFrame.new(spec.Port)
	local me = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	Fx.Case(Near.Pressed() > 0 and at.Rotation + Near.Point(at.Position) or at, at.RightVector * (7 + math.random() * 3) + at.UpVector * (4 + math.random() * 2) + at.LookVector * -1.5
		+ (me and me.AssemblyLinearVelocity or Vector3.zero), g.Class:find("hotgun") ~= nil)
	task.delay(0.42, named, g.Class:find("hotgun") and "CasingShell" or "Casing", 0.22)
end

local function vmRoot()
	if not vm then return end
	local ho = g.HipOffset
	local hip = CFrame.new(ho[1], ho[2], ho[3])
	local s = spec.Sight
	local ads = CFrame.new(-s.X, -s.Y, -g.EyeDist - s.Z)
	local off = hip:Lerp(ads, ease(adsK)) * Near.Back(ease(adsK), g.EyeDist) -- drawn in when there's a wall in the way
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
	rl = nil
	if reloading then
		local t = os.clock() - reloadT0
		if g.ReloadShell then rl = Reload.Shells(g, spec, t, shells, reloadEmpty)
		else rl = Reload.Pose(cur, g, spec, magAt, magSize, t, reloadDur, reloadEmpty) end
		off = off * rl.gun
	end
	if spec.Moves and spec.Moves.Pump and not rl then -- racking tugs the gun about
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
	local sk = ease(sprintK) * a
	off = off * CFrame.new(0, -POSE.WalkDip * walkK * a * (1 - sk), POSE.WalkIn * walkK * a * (1 - sk)) * Gait.Stroll(walkK * amt * (1 - sk))
	if sk > 0.001 then off = off:Lerp(Gait.Run(spec.Sight, g.Class == "Pistol" or g.Class == "Machine pistol", plr:GetAttribute("GunBob") or 1), sk) end
	a = 1 - 0.85 * adsK -- the gun's own weight (Guns/Gait): turning keeps its old strength
	off = CFrame.new(lagged * a) * off * CFrame.Angles(swayY * a, swayX * a, swayX * 0.6 * a + swayR * a)
	off = off * CFrame.new(0, 0, kick * g.KickBack) * CFrame.Angles(math.rad(kick * g.KickRot * (1 - 0.6 * adsK)), 0, 0)
	-- melee: swung about where the hand is
	local swing = Melee.Gun()
	off = CFrame.new(swing.Position) * CFrame.new(off.Position) * swing.Rotation * off.Rotation
	-- the F2 getting away from you: it tips back about the hand on the grip, then goes right over until you're looking down the barrel
	local neutral = off
	if climb.show > 0.01 or flipT then
		local grip = CFrame.new(spec.RightHand.Position)
		local k = flipT and C.FlipPhase(g,workspace:GetServerTimeNow()-flipT) or 0
		local rise = flipT and 1 or climb.show
		local turn = math.rad(38*rise^2 + 142*k)
		local hand = off * grip
		local reverse = CFrame.Angles(math.pi,0,0)
		local target = Vector3.new(0,0,-0.68) - reverse * (spec.Muzzle - spec.RightHand.Position)
		-- The wrist kicks up and sideways as the support hand loses its grip.
		local snap = math.sin(k*math.pi)
		local anchor = hand.Position:Lerp(target,k) + Vector3.new(0.16,0.24,-0.08)*snap
		off = CFrame.new(anchor) * hand.Rotation:Lerp(CFrame.identity,k) * CFrame.Angles(0,0,-0.31*snap) * CFrame.Angles(turn,0,0) * grip:Inverse()
	end
	local body = (_G.MechBodySway or CFrame.identity):Lerp(CFrame.identity, adsK * 0.8) -- crouching and going prone (FPControls)
	local base = cam.CFrame * CFrame.Angles(0, 0, _G.MechLeanRoll or 0) * body * (_G.VaultPose or CFrame.identity) * (_G.RopePose or CFrame.identity)
	climb.rest = g.Flip and base * neutral or nil
	return base * off
end

local function poseViewmodel(root)
	if vm then
		if _G.AbilityHeld then vm.Parent=nil; return end
		if not vm.Parent then vm.Parent=cam end
	end
	if _G.HoldGun then return end -- (MapLook's F7, measuring)
	local now = os.clock()
	vmAt = root
	-- the left hand first: a shell in its fingers moves with it
	local pose, lHand = spec.LeftPose, spec.LeftHand
	if rl then pose, lHand = rl.pose, rl.left end
	if spec.Moves and spec.Moves.Pump and pose == spec.LeftPose then lHand = CFrame.new(spec.Moves.Pump.d * pumpBack(now)) * lHand end
	for _, e in ipairs(vmParts) do
		local p, o = e[1], e[2]
		if p.Name == spec.Mag then
			p.Transparency = rl and rl.hidden and 1 or 0 -- only while it's off the screen
			if rl and rl.mag then o = rl.mag * o end
		elseif p.Name == "Shell" then
			p.Transparency = rl and rl.shell and 0 or 1
			if rl and rl.shell then o = rl.shell end
		else o = partAt(p.Name, o, now) end
		p.CFrame = root * o
	end
	if not ejected and now - pumpT > 0.12 then eject() end
	-- arms: right hand on the grip, left on the handguard (or busy with the reload)
	local view = cam.CFrame * CFrame.Angles(0, 0, _G.MechLeanRoll or 0)
	Arms.Pose(arms, 1, rl and rl.rightPose or "Grip", root * (rl and rl.right or spec.RightHand), Arms.Shoulder(view, 1))
	if Melee.Knife() or _G.VaultHand then Arms.Hide(arms, -1) -- that arm is stabbing (MeleeClient) or on a ledge (FPControls)
	else
		local left = root * lHand
		if climb.rest and not rl and (flipT or climb.show > .24) then
			local phase = flipT and C.FlipPhase(g,workspace:GetServerTimeNow()-flipT) or 0
			local opened
			left,opened = C.SupportSlip(left,climb.rest*lHand,flipT and 1 or climb.show,phase,1)
			if opened then pose = "Open" end
		end
		Arms.Pose(arms, -1, pose, left, Arms.Shoulder(view, -1))
	end
	Near.Shrink(vm, (view.Position - (root * CFrame.new(spec.Muzzle)).Position).Magnitude + 0.25) -- last: the same picture, drawn too close to you for a wall to cut into it
end

-- ===== equip / unequip =====
local function releaseF2()
	if not g or not g.Flip then return end
	R.Fire:FireServer("ReleaseF2")
	climb.t, climb.k, flipT, _G.GunFlipping = -9, 0, nil, nil
end
local function unequip()
	releaseF2()
	cur, curTool, g, spec = nil, nil, nil, nil
	trigger, aiming, reloading, tapped = false, false, false, false
	flipT, climb.k, climb.show = nil, 0, 0
	if vm then vm:Destroy(); vm = nil end
	cam.FieldOfView = hipFov()
	showAmmo()
end
local function equip(tool)
	local id = tool:GetAttribute("GunId")
	if not C.Guns[id] then return end
	cur, curTool, g, spec = id, tool, M.Attach.Config(plr, id), M.Attach.Spec(plr, id)
	equipT = os.clock(); reloading = false; rl = nil; adsK = 0; shotIdx = 0
	lastShot, pumpT, ejected = 0, 0, true
	nextShot = os.clock() + g.Equip
	GunSound.Warm(id)
	buildViewmodel(id)
	local look = vm:GetAttribute("Look") or id -- the gun with its skin on (Guns/Skin)
	if not vm:GetAttribute("Skinned") then Skin.OnReady(look, function() if cur == id then buildViewmodel(id) end end) end
	if not vm:GetAttribute("Polished") then Skin.OnReady(look, function() if cur == id then buildViewmodel(id) end end, true) end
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
		local kit = id and C.Guns[id] and M.Attach.Kit(plr, id)
		if id and C.Guns[id] then Skin.Get(Skin.Name(id, kit and kit.Skin), true) end
	end
end
for _, a in ipairs({"TestPrimary", "TestSecondary"}) do plr:GetAttributeChangedSignal(a):Connect(warm) end
warm()
-- ===== put the gun away while reinforcing =====
-- FPControls shows gloved hands pushing the plate; the held tool is unequipped for the hold
-- (so no second pair of arms, and other players see it put away), then re-equipped after.
local PPS = game:GetService("ProximityPromptService")
local STOW = {ReinforcePrompt = true, BarricadePrompt = true, BarricadeRemovePrompt = true, DefuserPlant = true, DefuserDisable = true, RevivePrompt = true}
local function stowPrompt(pr) return STOW[pr.Name] == true end
local function myHum() local c = plr.Character; return c and c:FindFirstChildOfClass("Humanoid") end
PPS.PromptButtonHoldBegan:Connect(function(pr)
	-- same conditions FPControls uses to show the reinforce hands
	local other = stowPrompt(pr) and pr.Name ~= "ReinforcePrompt"
	if not other and (pr.Name ~= "ReinforcePrompt" or (plr:GetAttribute("MatchRole") or plr:GetAttribute("TestSide")) ~= "Defense" or (plr:GetAttribute("ReinforcementsLeft") or 0) == 0) then return end
	local char, hum = plr.Character, myHum()
	local tool = char and char:FindFirstChildOfClass("Tool")
	stowing = pr
	if hum and tool then stowed = tool; hum:UnequipTools() end
end)
local function restore(pr)
	if stowing ~= pr then return end
	stowing = false
	local t = stowed
	if not t then return end
	task.delay(0.25, function()  -- FPControls drops the hands after 0.25 s
		local hum, char = myHum(), plr.Character
		if stowing or stowed ~= t then return end
		stowed = nil
		if _G.GadgetOut or not hum or hum.Health <= 0 or t.Parent ~= plr.Backpack or char:FindFirstChildOfClass("Tool") then return end
		hum:EquipTool(t)
	end)
end
PPS.PromptButtonHoldEnded:Connect(restore)
PPS.PromptTriggered:Connect(restore)
PPS.PromptHidden:Connect(restore)

plr.CharacterAdded:Connect(function(char)
	unequip(); stowing = false; stowed = nil
	for id in pairs(C.Guns) do local gg = C.Guns[id]; ammo[id] = {gg.Mag + (gg.Chamber and 1 or 0), gg.Reserve} end
	hookChar(char)
end)
if plr.Character then hookChar(plr.Character) end

-- ===== reload =====
-- the finer sounds are GunSound's; without it the old three stand in
local HEARD = {MagOut = "HeardMagOut", MagIn = "HeardMagIn", ShellIn = "HeardMagIn", Chamber = "HeardBolt", BoltBack = "HeardBolt", Slide = "HeardBolt", Pump = "HeardBolt", PumpBack = "HeardBolt"} -- what enemies nearby hear of it
local OLD = {BoltBack = "Chamber", Slide = "Chamber", PumpBack = "Chamber", ShellIn = "MagIn", BoltHome = false, PumpHome = false}
local function handle(key, vol)
	if OLD[key] ~= nil and not RS.Guns:FindFirstChild("GunSound") then key = OLD[key] end
	if key then named(key, vol) end
	if HEARD[key] then Sfx.Tell(HEARD[key], 1) end
end
local function rack(case) -- work the pump; case = there's a spent one to throw out
	pumpT = os.clock()
	ejected = not case
	named("Pump", 0.7, 0.9)
end
local function reload()
	if not cur or reloading or os.clock() - pumpT < 0.4 or plr:GetAttribute("Vaulting") then return end
	local a = ammo[cur]
	local full = g.Mag + (g.Chamber and 1 or 0)
	if a[1] >= full or a[2] <= 0 then return end
	local id, gg = cur, g
	reloadEmpty = a[1] <= 0
	reloading, reloadT0 = true, os.clock()
	if gg.ReloadShell then
		shells = math.min((reloadEmpty and gg.Mag or full) - a[1], a[2])
		reloadDur = gg.ReloadStart + shells * gg.ReloadShell + gg.ReloadEnd
	else reloadDur = reloadEmpty and gg.ReloadEmpty or gg.ReloadTac end
	trigger = false
	R.Reload:FireServer(id)
	showAmmo()
	local myT0 = reloadT0
	local function still() return reloading and reloadT0 == myT0 and cur == id end
	if gg.ReloadShell then -- the count comes from the server as each one goes in
		for i = 1, shells do
			task.delay(gg.ReloadStart + gg.ReloadShell * (i - 0.4), function() if still() then handle("ShellIn", 0.5) end end)
		end
		if reloadEmpty then -- pump back, first shell in the chamber, pump closed
			task.delay(0.12, function() if still() then handle("PumpBack", 0.6) end end)
			task.delay(gg.ReloadStart + gg.ReloadShell * 0.8, function() if still() then handle("PumpHome", 0.6) end end)
		end
		task.delay(reloadDur, function() if still() then reloading = false; showAmmo() end end)
		return
	end
	for _, c in ipairs(Reload.Cues(gg, spec, reloadDur, reloadEmpty)) do -- in time with the hands
		task.delay(c[1], function() if still() then handle(c[2], c[2] == "MagOut" and 0.5 or 0.6) end end)
	end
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

-- how big a gun's flash is; an attachment on the barrel can change it with a FlashScale attribute on the viewmodel or the tool
local function flashSize(gg, on)
	return (gg.Class:find("hotgun") and 1.15 or gg.Class == "Pistol" and 0.6 or gg.Class == "Machine pistol" and 0.65 or 0.85) * (on and on:GetAttribute("FlashScale") or 1)
end
-- a drone that this shot meets on your screen (GunServer checks it: to the server it's a little further on by then)
local droneParams = RaycastParams.new(); droneParams.FilterType = Enum.RaycastFilterType.Exclude
local function droneOn(from, dirs)
	local gadgets = workspace:FindFirstChild("Gadgets")
	if not gadgets or not gadgets:FindFirstChild("Drone") then return nil end
	droneParams.FilterDescendantsInstances = {plr.Character, cam}
	if _G.OperatorChars then droneParams:AddToFilter(_G.OperatorChars()) end
	for _, d in ipairs(dirs) do
		local res = workspace:Raycast(from, d * C.Shared.MaxRange, droneParams)
		local m = res and res.Instance:FindFirstAncestorOfClass("Model")
		if m and m.Name == "Drone" and m:IsDescendantOf(gadgets) and not (_G.OperatorHit and _G.OperatorHit(from, d, res.Distance, plr.Character)) then return m end
	end
	return nil
end
local function muzzleNow() return vm and vmAt and spec and vmAt * CFrame.new(spec.Muzzle) end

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
	R.Fire:FireServer(cur, cf.Position, dir, seed, cone, g.Flip and cf.LookVector, droneOn(cf.Position, g.Pellets and C.Pellets(g, dir, seed, cone) or {dir}))
	if g.Flip then
		climb.k = C.Loss(climb, g, cf.LookVector, now)
		if mode() ~= "Auto" then
			climb.t, climb.k = -9, 0
			R.Fire:FireServer("ReleaseF2")
		end
	end
	-- local effects
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {plr.Character, cam}
	if _G.OperatorChars then params:AddToFilter(_G.OperatorChars()) end
	local root = vmRoot()
	local muzzle = root and root * CFrame.new(spec.Muzzle)
	for i, d in ipairs(g.Pellets and C.Pellets(g, dir, seed, cone) or {dir}) do
		local res = workspace:Raycast(cf.Position, d * C.Shared.MaxRange, params)
		local flesh = _G.OperatorHit and _G.OperatorHit(cf.Position, d, res and res.Distance or C.Shared.MaxRange, plr.Character)
		if flesh then
			local at = cf.Position + d * flesh
			if muzzle and not g.Quiet then Fx.Tracer(cur, muzzle.Position, at, true) end
			continue
		end
		-- a shotgun close to a soft wall opens it, so the marks there are left to the server
		local opens = res and g.Blast and res.Distance < g.Blast.Range and (res.Instance.Name == "Wallskin" or res.Instance:GetAttribute("SoftPanel")) and not res.Instance:GetAttribute("Reinforced")
		if res and not opens and _G.BulletHole then _G.BulletHole(res, d, g.Pellets and seed + i or seed) end -- shown at once, before the server answers
		if res then Fx.Impact(res.Position, res.Normal, res.Instance) end
		if muzzle and not g.Quiet then Fx.Tracer(cur, muzzle.Position, res and res.Position or cf.Position + d * C.Shared.MaxRange, true) end
	end
	if muzzle and not g.Quiet then Fx.Flash(muzzle, flashSize(g, vm), true, muzzleNow) end
	if spec.Moves and spec.Moves.Pump then
		local id = cur
		task.delay(0.12, function() if cur == id and lastShot == now then rack(true) end end)
	else eject() end
	GunSound.Fire(cur, {char = plr.Character})
	-- recoil: learnable pattern + a little jitter
	local p = C.Recoil(g, shotIdx)
	local j = g.RecoilJitter
	pendP += math.rad(p[1] + (math.random() - 0.5) * j)
	pendY -= math.rad(p[2] + (math.random() - 0.5) * j * 2)
	kick = 1
	showAmmo()
end

-- the F2's trial: the gun got away from you (GunServer) and turns round on you. The shot comes from the server as well (R.Shot)
local function flipChar(char)
	flipT = nil; _G.GunFlipping = nil
	char:GetAttributeChangedSignal("GunFlip"):Connect(function()
		local on = char:GetAttribute("GunFlip") ~= nil and cur ~= nil and g.Flip ~= nil
		flipT = on and char:GetAttribute("GunFlip") or nil
		_G.GunFlipping = on or nil
		if not on then return end
		tapped, aiming, inspectT = false, false, nil
		pendP += math.rad(2.5); pendY += math.rad((math.random() - 0.5) * 5)
	end)
end
plr.CharacterAdded:Connect(flipChar)
if plr.Character then flipChar(plr.Character) end

-- ===== other players' shots: 3D sound at their gun + tracer =====
local shotParams = RaycastParams.new(); shotParams.FilterType = Enum.RaycastFilterType.Exclude
R.Shot.OnClientEvent:Connect(function(char, id, endPos)
	if not C.Guns[id] or not char or not char.Parent then return end
	local who = Players:GetPlayerFromCharacter(char)
	if who == plr then -- your own F2, in your face
		GunSound.Fire(id, {char = char})
		if vm and vmAt then Fx.Flash(muzzleNow(), flashSize(g, vm) * 0.8, true, muzzleNow) end
		return
	end
	local gg, sp = who and M.Attach.Config(who, id) or C.Guns[id], who and M.Attach.Spec(who, id) or M.Specs[id]
	local tool = char:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local head = char:FindFirstChild("Head")
	local root = char:FindFirstChild("HumanoidRootPart")
	local tip = root and root:FindFirstChild("Muzzle") -- match bots: the rifle is part of the body
	local muzzle = _G.OperatorMuzzle and _G.OperatorMuzzle(char) -- the barrel you actually see (OperatorClient)
		or tip and tip.WorldCFrame or handle and (handle.CFrame * CFrame.new(sp.Muzzle)) or (head and head.CFrame)
	if not muzzle then return end
	GunSound.Fire(id, {char = char, pos = muzzle.Position})
	if char:GetAttribute("GunFlip") then -- into their own head
		Fx.Flash(CFrame.lookAt(muzzle.Position, endPos), flashSize(gg, tool) * 0.6)
		return
	end
	if not gg.Quiet then Fx.Flash(CFrame.lookAt(muzzle.Position, endPos), flashSize(gg, tool)); Fx.Tracer(char, muzzle.Position, endPos) end
	local way = endPos - muzzle.Position
	if way.Magnitude > 1 then
		local dir = way.Unit
		local flesh = _G.OperatorHit and _G.OperatorHit(endPos - dir * 1.5, dir, 2.5, char)
		if flesh then return end
		shotParams.FilterDescendantsInstances = {char, cam}
		if _G.OperatorChars then shotParams:AddToFilter(_G.OperatorChars()) end
		local hit = workspace:Raycast(endPos - way.Unit * 0.6, way.Unit * 1.2, shotParams)
		if hit then Fx.Impact(hit.Position, hit.Normal, hit.Instance) end
	end
end)

-- ===== input =====
UIS.InputBegan:Connect(function(i, gp)
	if not cur then return end
	if _G.AbilityHeld or _G.CamsOpen or Binds.blocked(i, gp) then return end
	if flipT then return end
	if Binds.is(i, "Fire") then
		trigger, tapped = true, false
		if _G.MechStopSprint and not cursorFree() then _G.MechStopSprint() end -- the gun comes up first, then it fires
	elseif Binds.is(i, "Aim") then aiming = true; inspectT = nil
	elseif Binds.is(i, "Inspect") then if not reloading and not aiming then inspectT = os.clock() end
	elseif Binds.is(i, "Reload") then
		if Binds.gamepad(i) then
			local gun = cur
			Binds.tapHold(i, function() if cur == gun and not cursorFree() then reload() end end, function() end)
		else reload() end
	elseif Binds.is(i, "FireMode") and #g.Modes > 1 then
		local gun = cur
		local function switchMode()
			if cur ~= gun then return end
			modeIdx[cur] = ((modeIdx[cur] or 1) % #g.Modes) + 1
			named("Select", 0.4, 1.4)
			showAmmo()
		end
		if Binds.gamepad(i) then Binds.tapHold(i, switchMode, function() end) else switchMode() end
	end
end)
local function releaseControls()
	trigger, aiming, tapped = false, false, false
	releaseF2()
end
UIS.WindowFocusReleased:Connect(releaseControls)
UIS.GamepadDisconnected:Connect(releaseControls)
UIS.InputEnded:Connect(function(i)
	if Binds.is(i, "Fire") then
		releaseF2()
		tapped = trigger and sprintK > RAISED and not reloading
		trigger = false
	elseif Binds.is(i, "Aim") then aiming = false end
end)
plr:GetAttributeChangedSignal("Stance"):Connect(function() -- going prone takes you out of your sights; aim again once you're down
	if plr:GetAttribute("Stance") == "Prone" then aiming = false end
end)

-- ===== per frame =====
-- shooting + camera recoil run after FPControls' lean (Camera+1)
-- ===== mouse sensitivity (Settings > Controls) =====
-- Take the starting rotation before Roblox applies its turn. Mouse travel is already
-- per frame. Only stick velocity needs dt. Recoil and lean still run afterwards.
local startView
-- Estimated Gradual tuning. Small corrections stay immediate. Only speed
-- increases are limited, so releasing or changing direction never coasts.
local previousTurn = Vector2.zero
local function turnStick(stick, dt, gradual)
	if not gradual or stick.Magnitude == 0 then
		previousTurn = Vector2.zero
		return stick
	end
	local direction = stick.Unit
	local prior = math.max(0, previousTurn:Dot(direction))
	local limit = math.max(0.30, prior) + 0.70 * math.min(dt, 0.05) / 0.35
	previousTurn = direction * math.min(stick.Magnitude, limit)
	return previousTurn
end
-- Last thing before Roblox's camera: whatever turns the view for you (ReinforceView, Rappel) has to run earlier than this
RunService:BindToRenderStep("LookStart", Enum.RenderPriority.Camera.Value-1, function()
	startView = cam.CFrame
end)
RunService:BindToRenderStep("GunSensitivity", Enum.RenderPriority.Camera.Value+1, function(dt)
	if not startView or cursorFree() or _G.MechMenuOpen or _G.CamsOpen or cam.CameraType==Enum.CameraType.Scriptable
		or UIS.PreferredInput==Enum.PreferredInput.Touch then previousTurn = Vector2.zero; return end
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health<=0 then previousTurn = Vector2.zero; return end
	local kit = adsK>0 and cur and M.Attach.Kit(plr,cur)
	local sight = kit and kit.Sight
	local scope = sight=="Scope" and "25" or sight=="Scope15" and "15" or "1"
	local stick = turnStick(Binds.lookStick(),dt,Binds.look("PadCurve")==1)
	local dx,dy = Binds.lookDelta(UIS:GetMouseDelta(),stick,dt,ease(adsK),scope,g and g.AdsSens or 1)
	local pitch,yaw = startView:ToEulerAnglesYXZ()
	-- Roblox's camera sits half a stud behind the point it turns round, and has just gone round it by its own, far quicker, sensitivity:
	-- keeping that place while the view turns by ours slid the eye up to a stud sideways in a fast turn, so the room seemed to move
	local turned = CFrame.fromEulerAnglesYXZ(math.clamp(pitch-dy,-Binds.PitchLimit,Binds.PitchLimit),yaw-dx,0)
	local eye, round = cam.CFrame.Position, cam.Focus.Position
	local back = (round-eye).Magnitude
	if back < 1.5 then eye = round-turned.LookVector*back end
	cam.CFrame = CFrame.new(eye)*turned
end)

RunService:BindToRenderStep("GunCamera", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if cur then
		local now = os.clock()
		local free = cursorFree() or _G.AbilityHeld
		if _G.AbilityHeld then trigger,aiming,tapped=false,false,false end
		if trigger and reloading and g.ReloadShell and ammo[cur][1] > 0 and not free then -- a shot stops the loading
			reloading = false
			nextShot = now + 0.25 -- (time to close the pump on the first one)
		end
		local over = plr:GetAttribute("Vaulting") and not _G.VaultFree or _G.RopeSwing -- hands full: no shooting or aiming until you drop down the far side
		local up = sprintK <= RAISED and not (_G.MechSprinting and _G.MechSprinting()) and not _G.RopeRun -- no shooting with the gun down across your chest
		if (trigger or tapped) and up and not free and not over and not reloading and not Melee.State() and now >= nextShot and not flipT then
			tapped = false
			shoot()
			nextShot = (now - nextShot > g.Rate) and (now + g.Rate) or (nextShot + g.Rate)
			if mode() ~= "Auto" then trigger = false end
		end
		local want = (aiming and not reloading and not Melee.State() and not free and not over) and 1 or 0
		if want ~= raised then -- the gun coming up to the eye, or down again: the others hear it
			raised = want
			if os.clock() - raisedT > 0.2 then raisedT = os.clock(); Sfx.Tell("GearAim", want == 1 and 1 or 0.7) end
		end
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
		local r = recoverPool * math.min(1, dt * 7 * (g and g.Settle or 1))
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
	local show = not stowing and not stowed and cur ~= nil and not cursorFree() and adsK < 0.5 and not throwing
	local noGun = not stowing and not stowed and cur == nil and not cursorFree() and not throwing
	local gap = 6
	if cur then
		local half = math.rad(cam.FieldOfView / 2)
		gap = math.max(4, math.tan(math.rad(coneDeg() or spreadDeg())) / math.tan(half) * cam.ViewportSize.Y / 2)
	end
	local ring = show and g.Pellets ~= nil -- (a slug gun has a marksman rifle's cross: one round, where it points)
	local Look = require(RS.Interface) -- (this file is close to Luau's limit of locals)
	local kind = Look.Get("CrossShow") -- 1 all of it, 2 the dot, 3 nothing
	local len, thick, clear = 8 * Look.Get("CrossLength") / 100, 2 * Look.Get("CrossThick") / 100, 1 - Look.Get("CrossOpacity") / 100
	local out = gap + len / 2
	local pos = {{0, -out}, {0, out}, {-out, 0}, {out, 0}}
	for i, f in ipairs(cross) do
		f.Visible = (show and not ring or noGun) and kind == 1
		f.Position = UDim2.new(0.5, pos[i][1], 0.5, pos[i][2])
		f.Size = i <= 2 and UDim2.fromOffset(thick, len) or UDim2.fromOffset(len, thick); f.BackgroundTransparency = clear
	end
	dot.Visible = (show and not ring or noGun) and kind < 3
	dot.Size = UDim2.fromOffset(thick, thick); dot.BackgroundTransparency = clear
	-- cooking a grenade: the crosshair blinks red/white, faster as the fuse runs down
	local cook = plr:GetAttribute("CookStart")
	local col = (Binds.Crosshairs[plr:GetAttribute("Crosshair") or 1] or Binds.Crosshairs[1])[2]
	if type(cook) == "number" then
		local t = os.clock() - cook
		if (t * (3 + t * 2.5)) % 1 < 0.5 then col = Color3.fromRGB(255, 70, 50) end
	end
	for _, f in ipairs(cross) do f.BackgroundColor3 = col end
	dot.BackgroundColor3 = col
	shotReticle(ring and kind == 1, gap, col)
	if ring and kind == 2 then dot.Visible = true end
	if not vm or not cur then return end
	-- hide the third-person gun in first person
	for _, d in ipairs(curTool:GetChildren()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end end
	-- sway, bob, kick
	local md = UIS:GetMouseDelta() / math.max(dt * 60, 0.05) -- how fast, not how far this frame: the same at 60 and 240 FPS
	do
		local me, turn = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart"), nil
		lagged, turn = Gait.Weight(me and me.AssemblyLinearVelocity or Vector3.zero, cam.CFrame, md, dt)
		swayX, swayY, swayR = turn.X, turn.Y, turn.Z
	end
	local mv = _G.RopeRun and 1 or moveFrac()
	local sprinting = _G.RopeRun or _G.MechSprinting and _G.MechSprinting() and mv > 0.3
	sprintK += ((sprinting and 1 or 0) - sprintK) * math.min(1, dt * ((trigger or tapped) and not sprinting and 9 or 6)) -- (up quicker when you want to shoot: about a quarter of a second)
	if sprinting then lastSprintT = os.clock(); tapped = false end
	walkK += (math.clamp(mv, 0, 1) - walkK) * math.min(1, dt * 6)
	kick += (0 - kick) * math.min(1, dt * 18)
	if os.clock() - climb.t > 0.12 and not flipT then climb.k = 0 end -- let go of the trigger and it settles back in your hands
	climb.show += (climb.k - climb.show) * math.min(1, dt * 14)
	-- is there a wall where the barrel would be?
	local hipAt, k = Vector3.new(g.HipOffset[1], g.HipOffset[2], g.HipOffset[3]), ease(adsK)
	Near.Press(dt, cam.CFrame, (hipAt + spec.Muzzle):Lerp(spec.Muzzle - spec.Sight - Vector3.new(0, 0, g.EyeDist), k))
	poseViewmodel(vmRoot())
end)

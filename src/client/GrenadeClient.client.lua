-- Everything you throw: frags, flashbangs, smoke, EMP and impact grenades, nitro cells, proximity alarms. Which key
-- each one is on comes from Loadouts.Keys (Grenade = X, Flash = middle mouse, Breach = 3).
-- Hold the key to take it out, release to throw; Aim (right-click) while holding puts it away.
-- Frags cook (3.5 s from the pin pull). Smoke goes off 1 s after landing; EMP, impact, nitro cell and alarm act where
-- they first touch. Flashbangs go off 2 s after first touching a surface, or 3 s after the throw if they never do (Grenade.lua).
-- Nearby warning: an arrow round the crosshair points at any live grenade/flashbang within 5 m, with a
-- small icon of which one it is; a frag within 2 m turns it red.
-- While held, a solid flat white line (beams, no glow) runs from the grenade in your hand along the
-- flight path with its bounces, and a throw crosshair (dot, ring, 4 arcs) replaces the gun crosshair;
-- for a cooking frag the throw crosshair blinks red, faster as the fuse runs down.
-- The server (MechanicsServer) owns fuse, flight and explosion; both use the shared Grenade.Step.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local G = require(RS:WaitForChild("Guns"):WaitForChild("Grenade"))
local Arms = require(RS.Guns:WaitForChild("Arms"))
local Near = require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("Near"))
local Melee = require(RS.Guns:WaitForChild("Melee"))
local Binds = require(RS:WaitForChild("Binds"))
local Sfx = require(RS:WaitForChild("Sfx")) -- Equip/Throw cues here; Impact/Bounce/Roll/detonation come from the server
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local FUSE = G.FUSE
local L = require(RS:WaitForChild("Loadouts")) -- which key each gadget is on
local Gd = require(RS.Guns:WaitForChild("Gadgets"))
local KINDS = {}
for _, k in ipairs({"Frag", "Flash", "Smoke", "EMP", "Impact", "C4", "Alarm"}) do
	KINDS[k] = {attr = L.CountAttr(k), cook = k == "Frag" and G.FRAG_COOK, land = Gd.INFO[k] and (Gd.INFO[k].Fuse or 0)} -- land: goes off this long after the first thing it touches
end

local holding, kind, t0, stowed, throwT
local heldBind -- the action whose key is being held
local pulsePhase = 0
local hands, handRig, nade, nadeList
local preview = Instance.new("Folder"); preview.Name = "GrenadeArc"
local segs = {}
local function newPart(size, color, shape, parent)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Size = size; p.Color = color; p.Material = Enum.Material.Neon
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
-- trajectory: flat white beams between attachments on one invisible anchor part
local SEG_N = 120
local anchor = newPart(Vector3.new(0.1, 0.1, 0.1), Color3.new(1, 1, 1), nil, preview)
anchor.Transparency = 1; anchor.CFrame = CFrame.new()
local atts = {}
for i = 1, SEG_N + 1 do local a = Instance.new("Attachment"); a.Parent = anchor; atts[i] = a end
for i = 1, SEG_N do
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = atts[i], atts[i + 1]
	b.Color = ColorSequence.new(Color3.new(1, 1, 1)); b.LightEmission = 0; b.LightInfluence = 0
	b.Transparency = NumberSequence.new(0); b.FaceCamera = true; b.Segments = 1
	b.Width0, b.Width1 = 0.075, 0.075; b.Enabled = false; b.Parent = anchor
	segs[i] = b
end

-- throw crosshair (dot + ring + top/bottom arcs + left/right brackets), shown while holding
local xGui = Instance.new("ScreenGui"); xGui.Name = "ThrowCrosshair"; xGui.IgnoreGuiInset = true; xGui.ResetOnSpawn = false
xGui.DisplayOrder = 5; xGui.Enabled = false; xGui.Parent = plr:WaitForChild("PlayerGui")
local xParts = {}
local function circle(parent, d, cx, cy, filled)
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Size = UDim2.fromOffset(d, d)
	f.Position = UDim2.new(0, cx, 0, cy); f.BackgroundColor3 = Color3.new(1, 1, 1); f.BorderSizePixel = 0
	f.BackgroundTransparency = filled and 0 or 1; f.Parent = parent
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
	if not filled then
		local s = Instance.new("UIStroke"); s.Color = Color3.new(1, 1, 1); s.Thickness = 2; s.Parent = f
		table.insert(xParts, s)
	else table.insert(xParts, f) end
	return f
end
local xRoot = Instance.new("Frame"); xRoot.BackgroundTransparency = 1; xRoot.Size = UDim2.fromOffset(0, 0)
xRoot.Position = UDim2.fromScale(0.5, 0.5); xRoot.Parent = xGui
circle(xRoot, 4, 0, 0, true)
circle(xRoot, 18, 0, 0, false)
local ARC_R = 30
for _, d in ipairs({{0, -1, 26, 8}, {0, 1, 26, 8}, {-1, 0, 8, 22}, {1, 0, 8, 22}}) do -- clip a slice of a big ring
	local clip = Instance.new("Frame"); clip.BackgroundTransparency = 1; clip.ClipsDescendants = true
	clip.AnchorPoint = Vector2.new(0.5, 0.5); clip.Size = UDim2.fromOffset(d[3], d[4])
	clip.Position = UDim2.fromOffset(d[1] * (ARC_R - 2), d[2] * (ARC_R - 2)); clip.Parent = xRoot
	circle(clip, ARC_R * 2, d[3] / 2 - d[1] * (ARC_R - 2), d[4] / 2 - d[2] * (ARC_R - 2), false)
end
local function setCrossColor(col)
	for _, o in ipairs(xParts) do if o:IsA("UIStroke") then o.Color = col else o.BackgroundColor3 = col end end
end

local function myHum() local c = plr.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function busyHands() -- watching a camera, a placed gadget out, or throwing a drone
	return _G.CamsOpen or _G.GadgetOut or cam:FindFirstChild("DroneHands") ~= nil
end
local function reEquip()
	local t = stowed
	if not t then return end
	task.delay(0.3, function()
		while stowed == t and not holding and busyHands() do task.wait(0.1) end -- the gun waits until those are free
		if holding or stowed ~= t then return end -- (still remembered for after the next throw)
		stowed = nil
		local hum, char = myHum(), plr.Character
		if not hum or hum.Health <= 0 or t.Parent ~= plr.Backpack or char:FindFirstChildOfClass("Tool") then return end
		hum:EquipTool(t)
	end)
end
local function clear(keepHandsFor)
	holding = false
	plr:SetAttribute("CookStart", nil); plr:SetAttribute("ThrowAim", nil)
	preview.Parent = nil; xGui.Enabled = false
	if nade then nade:Destroy(); nade = nil end
	if hands then
		local h = hands
		if keepHandsFor then task.delay(keepHandsFor, function() h:Destroy(); if hands == h then hands = nil end end)
		else h:Destroy(); hands = nil end
	end
	reEquip()
end

local function start(k)
	local hum = myHum()
	if holding or not hum or hum.Health <= 0 or _G.MechMenuOpen or _G.GadgetBusy or _G.GunFlipping or cam:FindFirstChild("DroneHands") then return end
	if k == "C4" and plr:GetAttribute("C4Planted") then return end -- its key sets it off (Loadout)
	if plr:GetAttribute("MatchFrozen") or plr:GetAttribute("MatchBusy") then return end
	if plr:GetAttribute(KINDS[k].attr) == 0 then return end
	if throwT and os.clock() - throwT < 0.35 then return end
	heldBind = L.BindFor(plr, k)
	holding, kind, t0, throwT = true, k, os.clock(), nil; pulsePhase = 0
	remotes:WaitForChild("Grenade"):FireServer("Cook", k)
	Sfx.Play(k .. "Equip", plr.Character:FindFirstChild("Head"))
	if KINDS[k].cook then plr:SetAttribute("CookStart", t0) end
	local tool = plr.Character:FindFirstChildOfClass("Tool")
	stowed = tool or _G.GadgetStow and _G.GadgetStow() or stowed
	if tool then hum:UnequipTools() end
	if hands then hands:Destroy() end
	hands = Instance.new("Model"); hands.Name = "GrenadeHands"; hands.Parent = cam
	handRig = Arms.New(hands)
	nade, nadeList = G.Build(true, k); nade.Parent = hands
	preview.Parent = cam; xGui.Enabled = true; plr:SetAttribute("ThrowAim", true)
end

local function throw()
	if not holding then return end
	remotes.Grenade:FireServer("Throw", cam.CFrame.Position, cam.CFrame.LookVector, kind)
	Sfx.Play(kind .. "Throw", plr.Character and plr.Character:FindFirstChild("Head"))
	throwT = os.clock()
	if nade then nade:Destroy(); nade = nil end
	clear(0.3)
end

local function cancel()
	if not holding then return end
	remotes.Grenade:FireServer("Cancel")
	clear()
end

UIS.InputBegan:Connect(function(i, gp)
	if Binds.blocked(i, gp) then return end
	if holding and Binds.is(i, "Aim") then cancel(); return end
	for _, g in ipairs(L.Kit(plr)) do
		if KINDS[g] and Binds.is(i, L.BindFor(plr, g)) then start(g); return end
	end
end)
UIS.InputEnded:Connect(function(i)
	if holding and Binds.is(i, heldBind) then throw() end
end)
local function hookChar(char)
	char.ChildAdded:Connect(function(c)
		-- switching to a weapon while holding puts the grenade away
		if holding and c:IsA("Tool") then stowed = nil; cancel() end
	end)
end
plr.CharacterAdded:Connect(function(char)
	if holding then clear() end
	stowed = nil
	hookChar(char)
end)
if plr.Character then hookChar(plr.Character) end

-- ===== arc preview: the same steps the server flies the grenade with =====
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.CollisionGroup = G.GROUP
local function simulate(timeLeft, land)
	params.FilterDescendantsInstances = {plr.Character, cam}
	local p, v = G.Launch(cam.CFrame.Position, cam.CFrame.LookVector)
	local pts, t, step = {p}, 0, 0
	while t < timeLeft do
		local _, contact
		p, v, _, contact = G.Step(p, v, params)
		t += G.DT; step += 1
		if step % 2 == 0 and #pts <= #segs then table.insert(pts, p) end
		if land and contact then timeLeft, land = t + land, nil end
		if v == Vector3.zero then break end
	end
	table.insert(pts, p)
	return pts
end

RunService.RenderStepped:Connect(function(dt)
	if holding then -- hands needed for something else, or dead (a frag that's cooking still goes off): put it away
		local hum = myHum()
		if busyHands() or _G.TestMenuOpen or not KINDS[kind].cook and (not hum or hum.Health <= 0 or plr:GetAttribute("Downed")) then cancel() end
	end
	if not hands or not handRig then return end
	local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	local now = os.clock()
	local L, R
	if holding then
		local held = now - t0
		if KINDS[kind].cook and held >= FUSE then clear(); return end -- went off in the hand (server explodes it)
		local up = ease(held / 0.3)
		L = Vector3.new(-0.55, -2.0, -1.2):Lerp(Vector3.new(-0.45, -0.75, -1.6), up)  -- left hand points at the target
		R = Vector3.new(0.6, -2.0, -1.0):Lerp(Vector3.new(0.55, -0.45, -1.05), up)  -- right hand cocked back
		local pts = simulate(KINDS[kind].cook and (FUSE - held) or (G.AIR_FUSE + G.IMPACT_FUSE), KINDS[kind].land)
		-- start the drawn line at the grenade in your hand and blend into the true path over ~8 studs
		local handOff = (cam.CFrame * CFrame.new(R + Vector3.new(0.2, -0.05, -0.55))).Position - pts[1]
		local dist = 0
		for i = 1, SEG_N + 1 do
			local p = pts[i]
			if p then
				if i > 1 then dist += (p - pts[i - 1]).Magnitude end
				local k = 1 - ease(dist / 8)
				atts[i].WorldPosition = p + handOff * k
			end
		end
		for i, sg in ipairs(segs) do sg.Enabled = pts[i + 1] ~= nil and (pts[i + 1] - pts[i]).Magnitude > 1e-3 end
		-- cooking frag: the throw crosshair pulses white -> red, the pulse rate rising steadily from
		-- 1 per second at the pin pull to about 9 per second as it goes off
		local col = Color3.new(1, 1, 1)
		if KINDS[kind].cook then
			local hz = 1 + 8 * math.clamp(held / FUSE, 0, 1)
			pulsePhase += dt * hz
			local k = 0.5 - 0.5 * math.cos(pulsePhase * 2 * math.pi)
			col = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 60, 45), k)
		else pulsePhase = 0 end
		setCrossColor(col)
	else
		local k = ease(((now - (throwT or now)) / 0.25))
		L = Vector3.new(-0.45, -0.75, -1.6):Lerp(Vector3.new(-0.6, -1.6, -1.1), k)
		R = Vector3.new(0.55, -0.45, -1.05):Lerp(Vector3.new(0.2, -0.5, -2.0), k) -- follow-through
	end
	local view = cam.CFrame
	if Melee.Knife() then Arms.Hide(handRig, -1)
	else Arms.Pose(handRig, -1, "Open", view * CFrame.new(L) * CFrame.Angles(math.rad(12), math.rad(-14), math.rad(50)), Arms.Shoulder(view, -1)) end
	if holding then -- fist round the grenade
		Arms.Pose(handRig, 1, "Hold", view * CFrame.new(R + Vector3.new(0.24, -0.09, -0.5)) * CFrame.Angles(math.rad(8), math.rad(-6), math.rad(-6))
			* CFrame.new(0, 0.1, -0.08), Arms.Shoulder(view, 1))
	else -- let go: open hand following through
		Arms.Pose(handRig, 1, "Open", view * CFrame.new(R) * CFrame.Angles(math.rad(-12), math.rad(8), math.rad(-15)), Arms.Shoulder(view, 1))
	end
	if nade and nadeList then
		G.Place(nadeList, cam.CFrame * CFrame.new(R + Vector3.new(0.2, -0.05, -0.55)) * CFrame.Angles(0, math.rad(-20), 0))
		for _, e in ipairs(nadeList) do
			if e[1].Name:sub(1, 4) == "Ring" then e[1].Transparency = (now - t0 > 0.15) and 1 or 0 end -- pin pulled
		end
	end
	Near.Shrink(hands)
end)

-- ===== flashbang effects (ranges in Grenade.lua, measured from the detonation) =====
-- Worked out here at the moment it goes off, from where your camera is and which way it faces:
--   within FLASH_CLOSE (3 m): fully blind, whatever the facing or cover;
--   facing it (within FLASH_FACING_DEG of your view) with nothing solid in between: fully blind within
--   FLASH_FULL (11 m), partial and weaker with distance out to FLASH_VIS_MAX (15 m); facing away: nothing;
--   within FLASH_HEAR (8 m): hearing loss - every sound muffled and quieter, plus a ringing clip once
--   Grenade.TINNITUS_SOUND is set - whatever the facing or cover.
local Lighting = game:GetService("Lighting")
local Look = require(game:GetService("ReplicatedStorage"):WaitForChild("Interface"))
local SoundService = game:GetService("SoundService")
local M = G.METRE
local flashGui = Instance.new("ScreenGui"); flashGui.Name = "FlashEffect"; flashGui.IgnoreGuiInset = true
flashGui.DisplayOrder = 40; flashGui.ResetOnSpawn = false; flashGui.Parent = plr:WaitForChild("PlayerGui")
local white = Instance.new("Frame"); white.Size = UDim2.fromScale(1, 1); white.BackgroundColor3 = Color3.new(1, 1, 1)
white.BackgroundTransparency = 1; white.BorderSizePixel = 0; white.Parent = flashGui
local blur = Instance.new("BlurEffect"); blur.Name = "FlashBlur"; blur.Size = 0; blur.Parent = Lighting
local whiteTweens = {}
local function cancelTweens() for _, t in ipairs(whiteTweens) do t:Cancel() end; whiteTweens = {} end
local function blind(k)
	-- k = 1 full blindness: solid white, then fades; k < 1 a weaker, shorter flash
	cancelTweens()
	white.BackgroundColor3 = Look.On("FlashLook") and Color3.new(1, 1, 1) or Color3.fromRGB(14, 14, 16)
	local hold = k >= 1 and G.FLASH_BLIND_HOLD or 0.2 + 0.6 * k
	local fade = k >= 1 and G.FLASH_BLIND_FADE or 0.8 + 2.2 * k
	local start = 1 - math.min(1, k)
	if start > white.BackgroundTransparency then start = white.BackgroundTransparency end -- don't lighten a stronger flash
	white.BackgroundTransparency = start
	blur.Size = math.max(blur.Size, 28 * k)
	local a = TweenService:Create(white, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, hold), {BackgroundTransparency = 1})
	local b = TweenService:Create(blur, TweenInfo.new(fade + 1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, hold), {Size = 0})
	a:Play(); b:Play(); whiteTweens = {a, b}
end

-- hearing: every sound is routed through one SoundGroup whose EQ/volume we can duck
local hearing = Instance.new("SoundGroup"); hearing.Name = "Hearing"; hearing.Volume = 1; hearing.Parent = SoundService
local muffle = Instance.new("EqualizerSoundEffect"); muffle.LowGain, muffle.MidGain, muffle.HighGain = 0, 0, 0
muffle.Parent = hearing
-- (the explosions themselves stay out of it, so a flashbang's own bang isn't muffled by its deafening)
-- (preloading is done by Sfx for every cue; the explosion cues carry the NoMuffle attribute)
local function adopt(d) if d:IsA("Sound") and not d.SoundGroup and not d:GetAttribute("NoMuffle") then d.SoundGroup = hearing end end
for _, root in ipairs({workspace, SoundService, plr:WaitForChild("PlayerGui")}) do
	for _, d in ipairs(root:GetDescendants()) do adopt(d) end
	root.DescendantAdded:Connect(adopt)
end
local tinnitus
local function deafen(k)
	local dur = G.FLASH_DEAF_TIME * (0.5 + 0.5 * k)
	muffle.MidGain, muffle.HighGain = -18 * k, -40 * k
	hearing.Volume = 1 - 0.7 * k
	local ti = TweenInfo.new(dur * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, dur * 0.3)
	TweenService:Create(muffle, ti, {MidGain = 0, HighGain = 0}):Play()
	TweenService:Create(hearing, ti, {Volume = 1}):Play()
	if G.TINNITUS_SOUND ~= 0 and Look.On("Ringing") then
		if tinnitus then tinnitus:Destroy() end
		tinnitus = Instance.new("Sound"); tinnitus.SoundId = "rbxassetid://" .. G.TINNITUS_SOUND; tinnitus.SoundGroup = Sfx.Master
		tinnitus.Volume = G.TINNITUS_VOLUME * k; tinnitus.Parent = SoundService -- not in the muffled group
		tinnitus:Play()
		TweenService:Create(tinnitus, TweenInfo.new(dur * 0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.In, 0, false, dur * 0.4), {Volume = 0}):Play()
		local t = tinnitus; task.delay(dur + 0.1, function() t:Destroy() end)
	end
end

local function lineClear(from, to)
	-- solid things block the flash; invisible helper parts (barricade blockers etc.) don't
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	local ignore = {plr.Character, cam}
	for _ = 1, 8 do
		rp.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(from, to - from, rp)
		if not hit then return true end
		if hit.Instance.Transparency < 0.95 then return false end
		table.insert(ignore, hit.Instance)
	end
	return false
end

remotes:WaitForChild("FlashBang").OnClientEvent:Connect(function(pos)
	local hum = myHum()
	if not hum or hum.Health <= 0 then return end
	local from = cam.CFrame.Position
	local to = pos - from
	local d = to.Magnitude
	-- visual
	local k = 0
	if d <= G.FLASH_CLOSE * M then
		k = 1
	elseif d <= G.FLASH_VIS_MAX * M then
		local facing = cam.CFrame.LookVector:Dot(to.Unit) >= math.cos(math.rad(G.FLASH_FACING_DEG))
		if facing and lineClear(from, pos) then
			if d <= G.FLASH_FULL * M then k = 1
			else k = 0.85 * (1 - (d - G.FLASH_FULL * M) / ((G.FLASH_VIS_MAX - G.FLASH_FULL) * M)) + 0.15 end
		end
	end
	if k > 0 then blind(k) end
	-- hearing
	if d <= G.FLASH_HEAR * M then
		deafen(math.clamp(1.15 - d / (G.FLASH_HEAR * M), 0.35, 1))
	end
end)

-- ===== nearby grenade / flashbang warning =====
-- Each live projectile (tagged LiveProjectile by the server) within G.WARN_RANGE gets a red disc with a
-- white icon of the device. On screen it sits on the projectile itself with a white chevron above it
-- (as in Mark's reference); off screen it moves to a ring round the crosshair with an arrow pointing to it.
-- A frag within G.WARN_DANGER pulses. Fades in/out; removed once the projectile is gone or far away.
local CollectionService = game:GetService("CollectionService")
local warnGui = Instance.new("ScreenGui"); warnGui.Name = "ProjectileWarning"; warnGui.IgnoreGuiInset = true
warnGui.ResetOnSpawn = false; warnGui.DisplayOrder = 6; warnGui.Parent = plr:WaitForChild("PlayerGui")
local WHITE, RED, DARKBG = Color3.fromRGB(240, 240, 236), Color3.fromRGB(235, 50, 40), Color3.fromRGB(14, 15, 16)
local RING_R = 120 -- px from screen centre (scaled with screen height below)
local function fr(parent, size, pos, col, round)
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Size = size; f.Position = pos
	f.BackgroundColor3 = col; f.BorderSizePixel = 0; f.Parent = parent
	if round then local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(round, 0); c.Parent = f end
	return f
end
local function makeIcon(parent, kind)
	-- tiny device silhouettes drawn with frames (24 x 24 box)
	local tint = {}
	local function add(f) table.insert(tint, f); return f end
	if kind == "Flash" then
		add(fr(parent, UDim2.fromOffset(9, 15), UDim2.fromOffset(12, 13.5), WHITE, 0.25))       -- can
		local band = fr(parent, UDim2.fromOffset(9, 3), UDim2.fromOffset(12, 13.5), DARKBG)  -- band
		band.BackgroundTransparency = 0.3
		add(fr(parent, UDim2.fromOffset(5, 3), UDim2.fromOffset(12, 4.5), WHITE))               -- fuse
		add(fr(parent, UDim2.fromOffset(2, 9), UDim2.fromOffset(17.5, 10), WHITE))              -- spoon
	else
		add(fr(parent, UDim2.fromOffset(14, 14), UDim2.fromOffset(12, 14), WHITE, 0.5))         -- round body
		add(fr(parent, UDim2.fromOffset(6, 4), UDim2.fromOffset(12, 6), WHITE))                 -- fuse
		add(fr(parent, UDim2.fromOffset(2, 8), UDim2.fromOffset(16.5, 9), WHITE))               -- spoon
	end
	return tint
end
local warnings = {} -- model -> {root, arrow, tint, kind, a}
local function newWarning(kind)
	local root = Instance.new("Frame"); root.AnchorPoint = Vector2.new(0.5, 0.5); root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(34, 42); root.Parent = warnGui
	local scale = Instance.new("UIScale"); scale.Parent = root
	local canvas = Instance.new("CanvasGroup"); canvas.BackgroundTransparency = 1; canvas.Size = UDim2.fromScale(1, 1); canvas.Parent = root
	local disc = fr(canvas, UDim2.fromOffset(28, 28), UDim2.new(0.5, 0, 0.5, 4), RED, 0.5); disc.BackgroundTransparency = 0.05
	local stroke = Instance.new("UIStroke"); stroke.Thickness = 1.5; stroke.Color = WHITE; stroke.Transparency = 1; stroke.Parent = disc
	-- white chevron above the disc (on-screen mode)
	local chev = Instance.new("Frame"); chev.BackgroundTransparency = 1; chev.AnchorPoint = Vector2.new(0.5, 0.5)
	chev.Size = UDim2.fromOffset(14, 8); chev.Position = UDim2.new(0.5, 0, 0.5, -16); chev.Parent = canvas
	for i, rot in ipairs({-35, 35}) do
		local b = fr(chev, UDim2.fromOffset(9, 2.5), UDim2.fromOffset(i == 1 and 3.6 or 10.4, 4), WHITE)
		b.Rotation = rot
	end
	local iconBox = Instance.new("Frame"); iconBox.BackgroundTransparency = 1; iconBox.AnchorPoint = Vector2.new(0.5, 0.5)
	iconBox.Size = UDim2.fromOffset(24, 24); iconBox.Position = UDim2.fromScale(0.5, 0.5); iconBox.Parent = disc
	local tint = makeIcon(iconBox, kind)
	-- arrow: a triangle glyph just outside the disc, rotated to point away from the screen centre
	local arrow = Instance.new("TextLabel"); arrow.BackgroundTransparency = 1; arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(20, 16); arrow.Text = "\u{25B2}"; arrow.Font = Enum.Font.GothamBold; arrow.TextSize = 18
	arrow.TextColor3 = WHITE; arrow.TextStrokeTransparency = 0.4; arrow.Parent = warnGui
	return {root = root, canvas = canvas, arrow = arrow, stroke = stroke, tint = tint, kind = kind, a = 0, scale = scale, chev = chev, disc = disc}
end
local function dropWarning(m)
	local w = warnings[m]; if not w then return end
	warnings[m] = nil; w.root:Destroy(); w.arrow:Destroy()
end
RunService.RenderStepped:Connect(function(dt)
	local char = plr.Character
	local me = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
	local seen = {}
	if me then
		for _, m in ipairs(CollectionService:GetTagged("LiveProjectile")) do
			local body = m:IsA("Model") and m.PrimaryPart
			local kind = m:GetAttribute("Projectile")
			if body and kind and m:IsDescendantOf(workspace) then
				local d = (body.Position - me.Position).Magnitude
				if d <= G.WARN_RANGE then
					seen[m] = d
					if not warnings[m] then warnings[m] = newWarning(kind) end
				end
			end
		end
	end
	local vp = cam.ViewportSize
	local s = math.max(0.7, vp.Y / 1080)
	local cx, cy = vp.X / 2, vp.Y / 2
	for m, w in pairs(warnings) do
		local d = seen[m]
		w.a = math.clamp(w.a + (d and dt or -dt) * 8, 0, 1)
		if not d and w.a <= 0 then dropWarning(m)
		else
			local body = m.PrimaryPart
			if body then
				local sp = cam:WorldToViewportPoint(body.Position)
				local onScreen = sp.Z > 0 and sp.X > 20 and sp.X < vp.X - 20 and sp.Y > 30 and sp.Y < vp.Y - 20
				w.scale.Scale = s
				if onScreen then
					-- on the projectile itself, chevron above
					w.root.Position = UDim2.fromOffset(sp.X, sp.Y - 4 * s)
					w.arrow.Visible = false; w.chev.Visible = true; w.stroke.Transparency = 1
				else
					-- direction on screen: flattened into the camera's horizontal plane, so "ahead" is up
					local rel = cam.CFrame:PointToObjectSpace(body.Position)
					local ang = math.atan2(rel.X, -rel.Z) -- 0 = straight ahead
					local r = RING_R * s
					local px, py = cx + math.sin(ang) * r, cy - math.cos(ang) * r
					w.root.Position = UDim2.fromOffset(px, py)
					w.arrow.Position = UDim2.fromOffset(px + math.sin(ang) * 25 * s, py + 4 * s - math.cos(ang) * 25 * s)
					w.arrow.Rotation = math.deg(ang); w.arrow.TextSize = 18 * s; w.arrow.Size = UDim2.fromOffset(20 * s, 16 * s)
					w.arrow.Visible = true; w.chev.Visible = false; w.stroke.Transparency = 0
				end
				-- a frag close enough to kill pulses
				local danger = w.kind == "Frag" and d and d <= G.WARN_DANGER
				local pulse = danger and (0.5 + 0.5 * math.sin(os.clock() * 18)) or 0
				-- red only for frags (lethal); a flashbang isn't, so its marker stays dark with a white icon (Mark)
				local base = w.kind == "Frag" and RED or DARKBG
				w.disc.BackgroundColor3 = base:Lerp(Color3.fromRGB(255, 140, 120), pulse)
				w.disc.BackgroundTransparency = w.kind == "Frag" and 0.05 or 0.25
				w.arrow.TextColor3 = w.kind == "Frag" and RED or WHITE
			end
			w.canvas.GroupTransparency = 1 - w.a
			w.arrow.TextTransparency = 1 - w.a; w.arrow.TextStrokeTransparency = 1 - 0.6 * w.a
		end
	end
end)

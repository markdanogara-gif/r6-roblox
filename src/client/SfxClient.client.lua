-- Loads the Sfx module as soon as the player joins, so every sound cue is preloaded before it's first
-- needed and cues sent by the server (grenade bounces, explosions, wall hits) are played from the start.
-- Also keeps watch over what is left playing (below).
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Sfx = require(RS:WaitForChild("Sfx"))

-- ===== behind the menus the game is only just heard =====
local MENU_VOLUME = 0.12
RunService.Heartbeat:Connect(function(dt)
	local want = (_G.MainMenuOpen or _G.TestMenuOpen) and MENU_VOLUME or 1
	local v = Sfx.World.Volume
	if math.abs(v - want) > 0.002 then Sfx.World.Volume = v + (want - v) * math.min(1, dt * 6) elseif v ~= want then Sfx.World.Volume = want end
end)

-- ===== Roblox's own character sounds =====
-- Roblox's footstep, wind, climbing and swimming loops are only ever stopped by the humanoid changing to a state its script
-- knows. It doesn't know Physics (our vault, rappel) or a body held still by the server, so the last loop ran on for good.
local LOOPS = {"Running", "FreeFalling", "Climbing", "Swimming"}
local QUIET = {Physics = true, PlatformStanding = true, Dead = true, Ragdoll = true, FallingDown = true, Seated = true}
local hushed = {} -- the ones we stopped, with the volume to give back
RunService:BindToRenderStep("SoundWatch", Enum.RenderPriority.Last.Value, function()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = root and char:FindFirstChildOfClass("Humanoid")
		if hum and root then
			local still = hum.Health <= 0 or root.Anchored or QUIET[hum:GetState().Name] or p == Players.LocalPlayer and _G.Rappelling
			for _, n in ipairs(LOOPS) do
				local s = root:FindFirstChild(n)
				if s and s:IsA("Sound") then
					if still then
						if s.IsPlaying then if not hushed[s] then hushed[s] = s.Volume end; s:Stop() end
					elseif hushed[s] then s.Volume = hushed[s]; hushed[s] = nil end
				end
			end
		end
	end
	for s in pairs(hushed) do if not s.Parent then hushed[s] = nil end end
end)

-- ===== other people moving =====
-- Every other player and bot is heard by their boots, one step at a time, and by their clothes and gear when they turn, lean, crouch or
-- go prone on the spot. (Aiming and reloading they tell us about themselves: Sfx.Tell in GunClient.) How far each carries, in studs, and
-- how loud it is are estimates of Siege's: a sprint is heard rooms away, a slow or crouched walk only close by.
local CS = game:GetService("CollectionService")
local GAITS = { -- roll = {full volume inside, silent beyond}, stride = studs from one step to the next
	Sprint = {vol = 1.7, roll = {16, 120}, stride = 5, pitch = 0.95}, -- (strides: Guns/Gait's, so you hear them run as they'd hear you)
	Walk = {vol = 1.25, roll = {13, 90}, stride = 3.7, pitch = 1},
	Slow = {vol = 0.6, roll = {9, 50}, stride = 2.9, pitch = 1.08}, -- slow walk and crouched
	Crawl = {vol = 0.55, roll = {8, 42}, stride = 2.4}, -- cloth along the floor, no boots
	Land = {vol = 2, roll = {16, 120}, pitch = 0.82},
}
local SPRINT, WALK = 11, 6.2 -- studs/s from which it's that gait (Loadouts.SpeedTiers: walks are 8.9 to 10.8, sprints 13.5 to 16.3)
local TURN, TURN_GAP = math.rad(40), 0.45 -- turned this far on the spot; the least time between two rustles
local FLOORS = { -- what comes on top of the boot, by the floor's material
	Metal = "StepMetal", DiamondPlate = "StepMetal", CorrodedMetal = "StepMetal",
	Grass = "StepDirt", LeafyGrass = "StepDirt", Ground = "StepDirt", Mud = "StepDirt", Sand = "StepDirt", Snow = "StepDirt", Pebble = "StepDirt",
}
local SOFT = {Fabric = true, Carpet = true}

local floorRay = RaycastParams.new()
floorRay.FilterType = Enum.RaycastFilterType.Exclude; floorRay.RespectCanCollide = true
local walkers = setmetatable({}, {__mode = "k"}) -- character -> what we last knew of it
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local OWN = 0.35 -- your own boots, next to somebody else's: you have to hear them over yourself
local function tread(hit, gait, much)
	local at, walls = Sfx.Route(hit.Position + Vector3.new(0, 0.6, 0))
	local extra, vol = FLOORS[hit.Material.Name], gait.vol * much
	Sfx.At("Step", at, vol * (SOFT[hit.Material.Name] and 0.75 or 1), {roll = gait.roll, pitch = gait.pitch, walls = walls})
	if extra then Sfx.At(extra, at, vol, {roll = gait.roll, walls = walls}) end
end
_G.OwnStep = function(char, root, kind) -- one of your own boots lands (FPControls)
	floorRay.FilterDescendantsInstances = {char, workspace.CurrentCamera}
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -5.5, 0), floorRay)
	if hit then tread(hit, GAITS[kind], OWN) end
end
local function listen(char, root, hum, now, dt)
	local w = walkers[char]
	local pos, look = root.Position, flat(root.CFrame.LookVector)
	local yaw = math.atan2(look.X, look.Z)
	local stance, lean = char:GetAttribute("Stance") or "Stand", char:GetAttribute("Lean") or 0
	local ear = workspace.CurrentCamera.CFrame.Position
	if not w or (pos - w.pos).Magnitude > 12 then -- new, or put somewhere else
		walkers[char] = {pos = pos, yaw = yaw, stance = stance, lean = lean, gone = 0, turned = 0, nextGear = 0, air = 0}
		return
	end
	local moved = flat(pos - w.pos).Magnitude
	local turn = math.abs((yaw - w.yaw + math.pi) % (2 * math.pi) - math.pi)
	local was, leant = w.stance, w.lean
	w.pos, w.yaw, w.stance, w.lean = pos, yaw, stance, lean
	if hum.Health <= 0 or root.Anchored or root:FindFirstChild("RopeWaist") or QUIET[hum:GetState().Name] and Players:GetPlayerFromCharacter(char) then
		w.gone, w.turned, w.air = 0, 0, 0
		return -- on a rope the rope's own sounds do it
	end
	if (pos - ear).Magnitude > GAITS.Sprint.roll[2] then return end

	if stance ~= was then
		Sfx.At((stance == "Prone" or was == "Prone") and "GearProne" or "GearCrouch", root)
		w.nextGear = now + TURN_GAP
	elseif lean ~= leant and now >= w.nextGear then
		Sfx.At("GearTurn", root, 0.7); w.nextGear = now + TURN_GAP
	end

	-- off the ground, and down again
	floorRay.FilterDescendantsInstances = {char, workspace.CurrentCamera}
	local hit = workspace:Raycast(pos, Vector3.new(0, -5.5, 0), floorRay)
	if not hit then w.air += dt; w.gone = 0; return end
	local fell = w.air > 0.22
	w.air = 0
	local function step(gait) tread(hit, gait, flat(pos - ear).Magnitude < 2.5 and OWN or 1) end -- watching through their eyes: like your own
	if fell then step(GAITS.Land); w.gone = 0; return end

	w.speed = (w.speed or 0) + (moved / dt - (w.speed or 0)) * math.min(1, dt * 10) -- positions arrive in jumps
	if w.speed > 0.8 then
		w.turned = 0
		w.gone += moved
		local gait = stance == "Prone" and GAITS.Crawl or stance == "Stand" and w.speed >= SPRINT and GAITS.Sprint
			or stance == "Stand" and w.speed >= WALK and GAITS.Walk or GAITS.Slow
		if w.gone >= gait.stride then
			w.gone = math.min(w.gone - gait.stride, 1)
			if gait == GAITS.Crawl then Sfx.At("GearTurn", root, gait.vol, {roll = gait.roll, pitch = 0.85}) else step(gait) end
		end
	else
		w.gone = math.min(w.gone + moved, 1.5) -- the first step of a walk comes early
		w.turned = math.max(0, w.turned + turn - dt * 0.35) -- a slow look round makes no noise
		if w.turned >= TURN and now >= w.nextGear then
			w.turned = 0; w.nextGear = now + TURN_GAP
			Sfx.At("GearTurn", root)
		end
	end
end
local passed = 0
RunService.Heartbeat:Connect(function(dt)
	passed += dt
	if passed < 1 / 30 then return end
	local step = passed; passed = 0
	local now = os.clock()
	local function each(char)
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = root and char:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		local run = root:FindFirstChild("Running") -- Roblox's step loop for them: ours instead
		if run and run:IsA("Sound") and run.Volume ~= 0 then run.Volume = 0 end
		listen(char, root, hum, now, step)
	end
	for _, p in ipairs(Players:GetPlayers()) do if p ~= Players.LocalPlayer then each(p.Character) end end
	for _, bot in ipairs(CS:GetTagged("MatchBot")) do if bot:IsDescendantOf(workspace) then each(bot) end end
end)

-- ===== what is playing? =====
-- For hunting a sound nobody can place: set the attribute SoundReport on workspace (any value) in a playtest and the Output
-- lists everything playing. A looped sound that isn't ours is named once by itself, a few seconds after joining.
local function list(all)
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		local ok, line = pcall(function()
			if d:IsA("Sound") and d.IsPlaying and (all or d.Looped and not d:GetAttribute("SfxOwn")) then
				return string.format("%s  %s  volume %.2f  speed %.2f%s  %.1f of %.1f s", d:GetFullName(), d.SoundId, d.Volume, d.PlaybackSpeed, d.Looped and "  LOOPED" or "", d.TimePosition, d.TimeLength)
			elseif d:IsA("AudioPlayer") and d.IsPlaying and (all or d.Looping) then
				return string.format("%s  %s  volume %.2f  speed %.2f%s", d:GetFullName(), d.Asset, d.Volume, d.PlaybackSpeed, d.Looping and "  LOOPED" or "")
			end
		end)
		if ok and line then n += 1; print("[sound] " .. line) end
	end
	if all then print("[sound] " .. n .. " playing") end
end
workspace:GetAttributeChangedSignal("SoundReport"):Connect(function() list(true) end)
if RunService:IsStudio() then task.delay(8, list) end

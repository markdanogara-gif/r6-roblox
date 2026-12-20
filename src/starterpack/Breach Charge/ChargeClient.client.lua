-- Breach charge: Breach (3) takes it out - it's shown folded in your hands.
-- Hold Interact (F) for 2 s facing a wall/hatch within reach to place it: the charge folds out in your
-- hands (top half swings up, then the side wings) and you press it onto the surface. Let go early to cancel.
-- Then Breach (3) or Detonate (4) blows it (Loadout handles those keys, even after you've switched back to a gun).
-- While it's out, interaction prompts (reinforce, barricade) are switched off so F only places the charge.
-- Model, fold animation, timing and sound ids: ReplicatedStorage.Guns.BreachCharge.
local tool = script.Parent
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Binds = require(RS:WaitForChild("Binds"))
local BC = require(RS:WaitForChild("Guns"):WaitForChild("BreachCharge"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local PLACE_TIME = BC.PLACE_TIME
local REACH = 6
-- hold timeline (fractions of PLACE_TIME): unfold between UNFOLD_A and UNFOLD_B, then press onto the wall
local UNFOLD_A, UNFOLD_B = 0.1, 0.78

local equipped, holdT, vm, vmList, gloves = false, nil, nil, nil, nil
local shownK = 0
local placeSound, cuesPlayed = nil, 0
local function show()
	if not equipped then plr:SetAttribute("AmmoText", ""); return end
	plr:SetAttribute("AmmoText", plr:GetAttribute("ChargePlanted") and ("CHARGE SET: " .. Binds.label("Breach") .. " to blow")
		or ("BREACH CHARGE: hold " .. Binds.label("Interact") .. " on a wall"))
end
plr:GetAttributeChangedSignal("ChargePlanted"):Connect(show)

local function part(m, size, color, mat)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = false; p.Size = size; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic; p.Parent = m
	return p
end
local function buildVM()
	local m, list = BC.Build(true)
	m.Name = "ChargeViewmodel"
	for _, e in ipairs(list) do e[1].CastShadow = false end
	local g = {}
	for _, side in ipairs({-1, 1}) do
		g[side] = {
			glove = part(m, Vector3.new(0.3, 0.12, 0.36), Color3.fromRGB(28, 30, 32), Enum.Material.Fabric),
			sleeve = part(m, Vector3.new(0.24, 0.24, 1), Color3.fromRGB(52, 58, 64), Enum.Material.Fabric),
		}
	end
	m.Parent = cam
	return m, list, g
end

-- placement sound: Mark's clip when its id is set, else placeholder cues timed to the animation
local function stopPlaceSound()
	if placeSound then placeSound:Destroy(); placeSound = nil end
	cuesPlayed = math.huge
end
local function startPlaceSound()
	stopPlaceSound()
	cuesPlayed = 0
	if BC.PLACE_SOUND ~= 0 then
		placeSound = Instance.new("Sound"); placeSound.SoundId = "rbxassetid://" .. BC.PLACE_SOUND
		placeSound.Volume = BC.PLACE_VOLUME; placeSound.Parent = cam; placeSound:Play()
		local snd = placeSound; snd.Ended:Connect(function() snd:Destroy() end)
		cuesPlayed = math.huge
	end
end
local function playDueCues(held)
	while cuesPlayed < #BC.PLACE_FALLBACK and BC.PLACE_FALLBACK[cuesPlayed + 1].t <= held do
		cuesPlayed += 1
		local c = BC.PLACE_FALLBACK[cuesPlayed]
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. c.id; s.Volume = c.vol
		s.PlaybackSpeed = c.pitch; s.TimePosition = c.start; s.Parent = cam; s:Play()
		s.Ended:Connect(function() s:Destroy() end)
	end
end

local function surfaceAhead()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {plr.Character, cam}
	return workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * REACH, rp)
end
local function cancelHold()
	if holdT then holdT = nil; stopPlaceSound() end
end
local function setPrompts(on)
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then d.Enabled = on and (d:GetAttribute("WasEnabled") ~= false) or false end
	end
end
tool.Equipped:Connect(function()
	equipped = true; show()
	vm, vmList, gloves = buildVM()
	shownK = 0
	for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("ProximityPrompt") then d:SetAttribute("WasEnabled", d.Enabled) end end
	setPrompts(false)
end)
tool.Unequipped:Connect(function()
	equipped = false; cancelHold(); show()
	if vm then vm:Destroy(); vm = nil end
	setPrompts(true)
end)
UIS.InputBegan:Connect(function(i, gp)
	if gp or not equipped then return end
	if Binds.is(i, "Interact") and not plr:GetAttribute("ChargePlanted") and not holdT and surfaceAhead() then
		holdT = os.clock(); startPlaceSound()
	end
end)
UIS.InputEnded:Connect(function(i) if Binds.is(i, "Interact") then cancelHold() end end)

local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function lerpCF(a, b, t) return a:Lerp(b, t) end
RunService.RenderStepped:Connect(function(dt)
	if not equipped or not vm then return end
	for _, d in ipairs(tool:GetDescendants()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end end
	local hit = surfaceAhead()
	local k = 0
	if holdT then
		local held = os.clock() - holdT
		if not hit then cancelHold() -- looked away from the wall: cancel
		else
			k = math.clamp(held / PLACE_TIME, 0, 1)
			playDueCues(held)
		end
	end
	-- shown values follow the hold, easing back quickly when you let go
	if holdT then shownK = k else shownK = math.max(0, shownK - dt * 2.5) end
	local u = math.clamp((shownK - UNFOLD_A) / (UNFOLD_B - UNFOLD_A), 0, 1)
	local press = ease((shownK - UNFOLD_B) / (1 - UNFOLD_B))
	-- folded: low right, tilted, igniter side facing you; unfolding: comes up to the centre, upright;
	-- press: pushed forward onto the surface you're looking at
	local folded = CFrame.new(0.55, -0.75, -1.6) * CFrame.Angles(math.rad(-35), math.rad(-18), math.rad(8))
	local open = CFrame.new(0, -0.55, -2.2) * CFrame.Angles(math.rad(-8), 0, 0)
	local wallD = hit and math.clamp((hit.Position - cam.CFrame.Position).Magnitude - 0.05, 0.9, 3.2) or 3.2
	local pressed = CFrame.new(0, -0.45, -wallD)
	local rel = lerpCF(folded, open, ease(u * 1.6))
	if press > 0 then rel = lerpCF(rel, pressed, press) end
	local frame = cam.CFrame * rel
	-- once it's on the wall there's nothing left in your hands
	local hide = plr:GetAttribute("ChargePlanted") and 1 or 0
	for _, d in ipairs(vm:GetDescendants()) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = hide elseif d:IsA("SurfaceGui") then d.Enabled = hide == 0 end
	end
	BC.Pose(vmList, frame, u)
	-- gloves: hold the folded pad by its sides, then move onto the front to press it on
	for side, g in pairs(gloves) do
		local hold = frame * CFrame.new(side * 0.5, -0.65, 0.02) * CFrame.Angles(0, 0, math.rad(side * -80))
		local onFace = frame * CFrame.new(side * 0.22, side > 0 and 0.35 or -0.45, 0.12) * CFrame.Angles(math.rad(90), 0, 0)
		local gcf = lerpCF(hold, onFace, ease(u * 1.2 + press))
		g.glove.CFrame = gcf
		local shoulder = (cam.CFrame * CFrame.new(side * 0.75, -1.5, 0.4)).Position
		local wrist = gcf.Position
		local len = (shoulder - wrist).Magnitude
		g.sleeve.Size = Vector3.new(0.24, 0.24, len)
		g.sleeve.CFrame = CFrame.lookAt((shoulder + wrist) / 2, wrist)
	end
	if holdT and k >= 1 then
		holdT = nil; placeSound = nil -- let the clip finish
		remotes.Plant:FireServer(cam.CFrame.Position, cam.CFrame.LookVector)
		shownK = 0
	end
end)

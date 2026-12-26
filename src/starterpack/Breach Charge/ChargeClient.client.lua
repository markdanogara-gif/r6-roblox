-- Breach charge: Breach (3) takes it out - it's shown folded in your hands.
-- Hold Fire (left click) for 2 s facing a wall/hatch within reach to place it: the charge folds out in your
-- hands (top half swings up, then the side wings) and you press it onto the surface. Let go early to cancel.
-- Then Breach (3) or Detonate (4) blows it (Loadout handles those keys, even after you've switched back to a gun).
-- While it's out, interaction prompts (reinforce, barricade) are switched off (GadgetClient).
-- Model, fold animation, timing and sound ids: ReplicatedStorage.Guns.BreachCharge.
local tool = script.Parent
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Binds = require(RS:WaitForChild("Binds"))
local BC = require(RS:WaitForChild("Guns"):WaitForChild("BreachCharge"))
local Arms = require(RS.Guns:WaitForChild("Arms"))
local Near = require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("Near"))
local Melee = require(RS.Guns:WaitForChild("Melee"))
local Sfx = require(RS:WaitForChild("Sfx"))
local L = require(RS:WaitForChild("Loadouts"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local PLACE_TIME = BC.PLACE_TIME
local REACH = 6
-- hold timeline (fractions of PLACE_TIME): unfold between UNFOLD_A and UNFOLD_B, then press onto the wall
local UNFOLD_A, UNFOLD_B = 0.1, 0.78

local equipped, holdT, vm, vmList, rig = false, nil, nil, nil, nil
local shownK = 0
local placed -- it has just been pressed on: {frame, t0}. It stays there in your hands' version until the server's one is up
local function show()
	if not equipped then plr:SetAttribute("AmmoText", ""); return end
	if plr:GetAttribute("Has_Breach") == 0 and not plr:GetAttribute("ChargePlanted") then plr:SetAttribute("AmmoText", "BREACH CHARGE: none left"); return end
	plr:SetAttribute("AmmoText", plr:GetAttribute("ChargePlanted") and ("CHARGE SET: " .. Binds.label(L.BindFor(plr, "Breach") or "Detonate") .. " to blow")
		or ("BREACH CHARGE: hold " .. Binds.label("Fire") .. " on a wall"))
end
plr:GetAttributeChangedSignal("ChargePlanted"):Connect(show)

local function buildVM()
	local m, list = BC.Build(true)
	m.Name = "ChargeViewmodel"
	for _, e in ipairs(list) do e[1].CastShadow = false end
	m.Parent = cam
	return m, list, Arms.New(m)
end

-- placement sounds (Sfx cues): Unfold when the hold reaches the unfold stage, Press when it's pushed onto
-- the wall, Stick when it's set. Letting go early stops the ones from this hold.
local holdSounds, stage = {}, 0
local function cue(name)
	local s = Sfx.Play(name, plr.Character and plr.Character:FindFirstChild("Head"))
	if s then table.insert(holdSounds, s) end
end
local function stopHoldSounds()
	for _, s in ipairs(holdSounds) do if s.Parent then s:Stop() end end
	holdSounds = {}
end

local function surfaceAhead()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {plr.Character, cam}
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * REACH, rp)
	local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	if m and m:FindFirstChildOfClass("Humanoid") then return nil end -- not on people (the server says no as well)
	return hit
end
local function blocked() return _G.MechMenuOpen or _G.Rappelling or plr:GetAttribute("Vaulting") or plr:GetAttribute("MatchFrozen") or plr:GetAttribute("MatchBusy") end
local function progress(k) if _G.PlaceProgress then _G.PlaceProgress(k) end end -- the bar under the crosshair (GadgetClient)
local function cancelHold()
	progress(nil)
	if holdT then holdT = nil; stopHoldSounds() end
end
local function away()
	if not equipped then return end
	equipped = false; cancelHold(); show()
	placed = nil; _G.PlaceStep = nil
	if vm then vm:Destroy(); vm = nil end
end
tool.Equipped:Connect(function()
	if equipped then return end
	equipped = true; show()
	Sfx.Play("BreachEquip", plr.Character and plr.Character:FindFirstChild("Head"))
	vm, vmList, rig = buildVM()
	shownK = 0; placed = nil
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.Died:Once(away) end -- dying doesn't unequip it
end)
tool.Unequipped:Connect(away)
UIS.InputBegan:Connect(function(i, gp)
	if gp or not equipped or blocked() then return end
	if Binds.is(i, "Fire") and not plr:GetAttribute("ChargePlanted") and plr:GetAttribute("Has_Breach") ~= 0 and not holdT and not placed and surfaceAhead() then
		holdT = os.clock(); stage = 0; holdSounds = {}
	end
end)
UIS.InputEnded:Connect(function(i) if Binds.is(i, "Fire") then cancelHold() end end)

local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function lerpCF(a, b, t) return a:Lerp(b, t) end
RunService.RenderStepped:Connect(function(dt)
	if not equipped or not vm then return end
	for _, d in ipairs(tool:GetDescendants()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end end
	local hit = surfaceAhead()
	local k = 0
	if holdT then
		local held = os.clock() - holdT
		if not hit or blocked() or not Binds.down("Fire") then cancelHold() -- looked away from the wall, opened a menu, climbed: cancel
		else
			k = math.clamp(held / PLACE_TIME, 0, 1)
			progress(k)
			if stage < 1 and k >= UNFOLD_A then stage = 1; cue("BreachUnfold") end
			if stage < 2 and k >= UNFOLD_B then stage = 2; cue("BreachPress") end
		end
	end
	-- shown values follow the hold, easing back quickly when you let go
	if placed and (plr:GetAttribute("ChargePlanted") or os.clock() - placed.t0 > 1.2) then placed = nil; shownK = 0 end -- (or the server said no)
	if placed then shownK = 1 elseif holdT then shownK = k else shownK = math.max(0, shownK - dt * 2.5) end
	local u = math.clamp((shownK - UNFOLD_A) / (UNFOLD_B - UNFOLD_A), 0, 1)
	local press = ease((shownK - UNFOLD_B) / (1 - UNFOLD_B))
	-- folded: low right, tilted, igniter side facing you; unfolding: comes up to the centre, upright;
	-- press: pushed forward onto the surface you're looking at
	local folded = CFrame.new(0.55, -0.75, -1.6) * CFrame.Angles(math.rad(-35), math.rad(-18), math.rad(8))
	local open = CFrame.new(0, -0.55, -2.2) * CFrame.Angles(math.rad(-8), 0, 0)
	local wall = placed and placed.frame or hit and BC.Frame(hit.Position, hit.Normal, cam.CFrame.LookVector)
	local far = wall and (wall.Position - cam.CFrame.Position).Magnitude or 0
	_G.PlaceStep = holdT and k > 0.3 and math.clamp(far + (_G.PlaceStepped or 0) - 2.4, 0, 2.2) or placed and _G.PlaceStep or nil -- a step in, so the hands get there (GadgetClient)
	local rel = lerpCF(folded, open, ease(u * 1.6))
	local frame = cam.CFrame * rel
	if press > 0 and wall then frame = lerpCF(frame, wall, press) end -- ends up exactly where it's placed
	-- once it's on the wall there's nothing left in your hands
	local hide = not placed and (plr:GetAttribute("ChargePlanted") or plr:GetAttribute("Has_Breach") == 0) and 1 or 0
	for _, d in ipairs(vm:GetDescendants()) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = hide elseif d:IsA("SurfaceGui") then d.Enabled = hide == 0 end
	end
	BC.Pose(vmList, frame, u)
	-- hands: hold the folded pad by its sides, then move onto the front to press it on
	for _, side in ipairs({-1, 1}) do
		local hold = frame * CFrame.new(side * 0.5, -0.65, 0.02) * CFrame.Angles(0, 0, math.rad(side * -80))
		local onFace = frame * CFrame.new(side * 0.22, side > 0 and 0.35 or -0.45, 0.12) * CFrame.Angles(math.rad(90), 0, 0)
		local gcf = lerpCF(hold, onFace, ease(u * 1.2 + press))
		if side < 0 and Melee.Knife() then Arms.Hide(rig, side)
		else Arms.Pose(rig, side, "Open", gcf * CFrame.new(0, 0.04, 0.28), Arms.Shoulder(cam.CFrame, side)) end
	end
	Near.Shrink(vm)
	if holdT and k >= 1 then
		progress(nil)
		holdT = nil; holdSounds = {} -- placed: let this hold's sounds finish
		remotes.Plant:FireServer(cam.CFrame.Position, cam.CFrame.LookVector)
		cue("BreachStick")
		placed = {frame = frame, t0 = os.clock()}
	end
end)

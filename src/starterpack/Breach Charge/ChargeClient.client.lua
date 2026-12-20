-- Breach charge: Breach (3) takes it out - it's shown folded in your hands.
-- Hold Interact (F) for 1 s facing a wall/hatch within reach to place it; then Breach (3) or
-- Detonate (4) blows it (Loadout handles those keys, even after you've switched back to a gun).
-- While it's out, interaction prompts (reinforce, barricade) are switched off so F only places the charge.
local tool = script.Parent
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Binds = require(RS:WaitForChild("Binds"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local PLACE_TIME = 1.0
local REACH = 6

local equipped, holdT, vm, vmParts = false, nil, nil, nil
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
	local m = Instance.new("Model"); m.Name = "ChargeViewmodel"
	local list = {}
	local function add(size, color, off, mat) table.insert(list, {part(m, size, color, mat), off}) end
	-- folded charge: green pad stack with straps and a small igniter box (placeholder look)
	add(Vector3.new(0.9, 0.12, 0.7), Color3.fromRGB(74, 92, 58), CFrame.new(0, 0, 0), Enum.Material.Fabric)
	add(Vector3.new(0.86, 0.1, 0.66), Color3.fromRGB(64, 80, 50), CFrame.new(0, 0.1, 0), Enum.Material.Fabric)
	add(Vector3.new(0.92, 0.04, 0.08), Color3.fromRGB(30, 30, 30), CFrame.new(0, 0.07, -0.2))
	add(Vector3.new(0.92, 0.04, 0.08), Color3.fromRGB(30, 30, 30), CFrame.new(0, 0.07, 0.2))
	add(Vector3.new(0.22, 0.12, 0.16), Color3.fromRGB(40, 40, 42), CFrame.new(0.25, 0.2, 0.1))
	add(Vector3.new(0.04, 0.04, 0.04), Color3.fromRGB(255, 50, 40), CFrame.new(0.25, 0.27, 0.1), Enum.Material.Neon)
	-- gloves holding it
	add(Vector3.new(0.26, 0.1, 0.32), Color3.fromRGB(28, 30, 32), CFrame.new(-0.5, 0, 0.1) * CFrame.Angles(0, 0, math.rad(80)), Enum.Material.Fabric)
	add(Vector3.new(0.26, 0.1, 0.32), Color3.fromRGB(28, 30, 32), CFrame.new(0.5, 0, 0.1) * CFrame.Angles(0, 0, math.rad(-80)), Enum.Material.Fabric)
	m.Parent = cam
	return m, list
end
local function setPrompts(on)
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then d.Enabled = on and (d:GetAttribute("WasEnabled") ~= false) or false end
	end
end
tool.Equipped:Connect(function()
	equipped = true; show()
	vm, vmParts = buildVM()
	for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("ProximityPrompt") then d:SetAttribute("WasEnabled", d.Enabled) end end
	setPrompts(false)
end)
tool.Unequipped:Connect(function()
	equipped = false; holdT = nil; show()
	if vm then vm:Destroy(); vm = nil end
	setPrompts(true)
end)
UIS.InputBegan:Connect(function(i, gp)
	if gp or not equipped then return end
	if Binds.is(i, "Interact") and not plr:GetAttribute("ChargePlanted") then holdT = os.clock() end
end)
UIS.InputEnded:Connect(function(i) if Binds.is(i, "Interact") then holdT = nil end end)
RunService.RenderStepped:Connect(function()
	if not equipped or not vm then return end
	-- hands push the charge forward as you hold to place it
	local k = holdT and math.clamp((os.clock() - holdT) / PLACE_TIME, 0, 1) or 0
	local base = cam.CFrame * CFrame.new(0.7 - 0.55 * k, -0.95 + 0.45 * k, -1.5 - 0.6 * k) * CFrame.Angles(math.rad(50 + 35 * k), math.rad(-25 * (1 - k)), math.rad(-15 * (1 - k)))
	for _, e in ipairs(vmParts) do e[1].CFrame = base * e[2] end
	for _, d in ipairs(tool:GetDescendants()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end end
	if holdT and k >= 1 then
		holdT = nil
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {plr.Character, cam}
		if workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * REACH, rp) then
			remotes.Plant:FireServer(cam.CFrame.Position, cam.CFrame.LookVector)
		end
	end
end)

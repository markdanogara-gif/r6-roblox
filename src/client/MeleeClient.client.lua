-- Melee: picks the swing (a person in reach = knife, anything else = the gun's stock), plays it and tells the
-- server at the moment it lands. Timings and poses: Guns/Melee. GunClient moves the gun and drops a reload.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Guns = RS:WaitForChild("Guns")
local Melee = require(Guns:WaitForChild("Melee"))
local Arms = require(Guns:WaitForChild("Arms"))
local Binds = require(RS:WaitForChild("Binds"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local function targetKind()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = {plr.Character, cam}
	local res = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * Melee.REACH, params)
	local m = res and res.Instance:FindFirstAncestorOfClass("Model")
	local hum = m and m:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and "Player" or "Wall"
end

local lastSwing = 0
UIS.InputBegan:Connect(function(i, gp)
	if gp or not Binds.is(i, "Melee") then return end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or _G.MechMenuOpen or _G.GadgetBusy or plr:GetAttribute("MatchFrozen") then return end
	if os.clock() - lastSwing < Melee.COOLDOWN then return end
	lastSwing = os.clock()
	local kind = targetKind()
	local tool = char:FindFirstChildOfClass("Tool")
	if not (tool and tool:GetAttribute("GunId")) then kind = "Player" end -- no gun in hand: use the knife
	Melee.Start(kind)
	if _G.GunMelee then _G.GunMelee() end -- stops a reload
	task.delay(Melee.Swings[kind].Hit, function()
		if hum.Health > 0 and plr.Character == char then remotes.Melee:FireServer(cam.CFrame.Position, cam.CFrame.LookVector) end
	end)
end)
plr.CharacterAdded:Connect(function() Melee.Stop() end)

-- ===== the knife arm =====
local model, rig, knife
local function part(size, color, mat, offset)
	local p = Instance.new("Part"); p.Size = size; p.Color = color; p.Material = mat
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = model; table.insert(knife, {p, offset}); return p
end
local STEEL, BLACK = Color3.fromRGB(150, 154, 160), Color3.fromRGB(30, 31, 34)
local function build()
	model = Instance.new("Model"); model.Name = "MeleeArm"; knife = {}
	rig = Arms.New(model)
	-- built along +Y from the middle of the fist
	part(Vector3.new(0.09, 0.44, 0.12), BLACK, Enum.Material.SmoothPlastic, CFrame.new(0, -0.02, 0))
	part(Vector3.new(0.1, 0.05, 0.24), BLACK, Enum.Material.Metal, CFrame.new(0, 0.21, 0))
	part(Vector3.new(0.03, 0.46, 0.13), STEEL, Enum.Material.Metal, CFrame.new(0, 0.46, 0))
	local tip = Instance.new("WedgePart") -- the point
	tip.Size = Vector3.new(0.03, 0.17, 0.13); tip.Color = STEEL; tip.Material = Enum.Material.Metal
	tip.Anchored = true; tip.CanCollide = false; tip.CanQuery = false; tip.CanTouch = false; tip.CastShadow = false
	tip.Parent = model; table.insert(knife, {tip, CFrame.new(0, 0.775, 0)})
	model.Parent = cam
end
RunService:BindToRenderStep("MeleeArm", Enum.RenderPriority.Camera.Value + 6, function()
	local pose = Melee.Knife()
	if not pose then
		if model then model:Destroy(); model = nil end
		return
	end
	if not model then build() end
	local view = cam.CFrame * CFrame.Angles(0, 0, _G.MechLeanRoll or 0)
	local fist = view * pose
	Arms.Pose(rig, -1, "Hold", fist * CFrame.new(0, 0.1, -0.08), Arms.Shoulder(view, -1))
	local grip = fist * CFrame.Angles(math.rad(-32), 0, 0)
	for _, e in ipairs(knife) do e[1].CFrame = grip * e[2] end
end)

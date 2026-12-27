-- Melee: picks the swing (someone in reach, or thin air = knife; a wall, barricade or gadget = the gun's stock), plays it and
-- tells the server when it starts and when it lands. Timings, poses and reach: Guns/Melee. GunClient moves the gun and drops a reload.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Guns = RS:WaitForChild("Guns")
local Melee = require(Guns:WaitForChild("Melee"))
local Near = require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("Near"))
local Arms = require(Guns:WaitForChild("Arms"))
local Skin = require(Guns:WaitForChild("Skin"))
local Binds = require(RS:WaitForChild("Binds"))
local Sfx = require(RS:WaitForChild("Sfx"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local lastSwing, wait = 0, 0
UIS.InputBegan:Connect(function(i, gp)
	if Binds.blocked(i, gp) or not Binds.is(i, "Melee") then return end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or _G.MechMenuOpen or _G.GadgetBusy or plr:GetAttribute("MatchFrozen") or plr:GetAttribute("MatchBusy") then return end
	if os.clock() - lastSwing < wait then return end
	local tool = char:FindFirstChildOfClass("Tool")
	local kind = "Player"
	if tool and tool:GetAttribute("GunId") then -- (no gun in hand: always the knife)
		local who, ahead = Melee.Find(cam.CFrame.Position, cam.CFrame.LookVector, {char, cam})
		if not who and ahead then kind = "Wall" end
	end
	lastSwing, wait = os.clock(), Melee.Swings[kind].Cooldown
	Melee.Start(kind)
	remotes.Melee:FireServer(kind) -- others see it, and a reload stops there too
	if _G.GunMelee then _G.GunMelee() end -- stops a reload
	task.delay(kind == "Player" and 0.13 or 0, function() -- as the arm comes into view
		if Sfx.CUES.MeleeSwing and hum.Health > 0 and plr.Character == char then Sfx.Play("MeleeSwing") end
	end)
	task.delay(Melee.Swings[kind].Hit, function()
		if hum.Health > 0 and plr.Character == char then remotes.Melee:FireServer(cam.CFrame.Position, cam.CFrame.LookVector) end
	end)
end)
plr.CharacterAdded:Connect(function() Melee.Stop() end)

-- ===== the knife arm: kept between swings, only parented while it's on screen =====
local model, rig, knife
local function part(size, color, mat, offset, wedge)
	local p = Instance.new(wedge and "WedgePart" or "Part"); p.Size = size; p.Color = color; p.Material = mat
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = model; table.insert(knife.parts, {p, offset})
end
local STEEL, BLACK = Color3.fromRGB(150, 154, 160), Color3.fromRGB(30, 31, 34)
Skin.Get("Knife") -- (tools/models/knife.py) starts loading
local function buildKnife()
	for _, e in ipairs(knife and knife.parts or {}) do e[1]:Destroy() end
	local set = Skin.Get("Knife")
	knife = {skinned = set ~= nil, parts = {}}
	if set then
		for key, e in pairs(set) do
			local p = e.part:Clone(); p.CastShadow = false
			if key == "Blade" then p.Material = Enum.Material.Metal; p.Reflectance = 0.12 end
			p.Parent = model; table.insert(knife.parts, {p, CFrame.new(e.c), key == "Fist"})
		end
		return
	end
	part(Vector3.new(0.09, 0.46, 0.13), BLACK, Enum.Material.SmoothPlastic, CFrame.new(0, 0.03, 0))
	part(Vector3.new(0.1, 0.1, 0.15), BLACK, Enum.Material.Metal, CFrame.new(0, 0.3, 0))
	part(Vector3.new(0.1, 0.04, 0.21), BLACK, Enum.Material.Metal, CFrame.new(0, -0.22, 0))
	part(Vector3.new(0.03, 0.36, 0.13), STEEL, Enum.Material.Metal, CFrame.new(0, -0.42, 0))
	part(Vector3.new(0.03, 0.16, 0.13), STEEL, Enum.Material.Metal, CFrame.new(0, -0.68, 0) * CFrame.Angles(math.pi, 0, 0), true) -- the point
end
RunService:BindToRenderStep("MeleeArm", Enum.RenderPriority.Camera.Value + 6, function()
	local pose, shoulder = Melee.Knife()
	if not pose then
		if model and model.Parent then model.Parent = nil end
		return
	end
	if not model then
		model = Instance.new("Model"); model.Name = "MeleeArm"
		rig = Arms.New(model)
	end
	if not knife or not knife.skinned and Skin.Get("Knife") then buildKnife() end
	local view = cam.CFrame * CFrame.Angles(0, 0, _G.MechLeanRoll or 0)
	local hand = view * pose
	Arms.Pose(rig, -1, "Hold", hand, view * shoulder)
	local grip = hand * Melee.GRIP
	for _, e in ipairs(knife.parts) do e[1].CFrame = (e[3] and hand or grip) * e[2] end
	if knife.skinned then rig.sides[-1].hand.Transparency = 1 end -- the glove that comes with the knife is closed tighter
	if model.Parent ~= cam then model.Parent = cam end
	Near.Shrink(model)
end)

-- The jolt when it lands. Up and down is added and taken away again, so your aim ends up where it was; Roblox's camera drops
-- the roll by itself every frame (the same way FPControls tilts the view). After the hands are placed: they don't jolt with it.
local nodded = 0
RunService:BindToRenderStep("MeleeView", Enum.RenderPriority.Camera.Value + 7, function()
	local nod, roll = Melee.View()
	local d = nod - nodded; nodded = nod
	if _G.CamsOpen or _G.Rappelling or _G.TestMenuOpen then return end
	if d ~= 0 or roll ~= 0 then cam.CFrame = cam.CFrame * CFrame.Angles(d, 0, 0) * CFrame.Angles(0, 0, roll) end
end)

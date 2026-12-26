-- The bombs' detailed look: the Blender model (tools/blender/bomb.py) built here from text, laid over the plain solid parts
-- MatchProps makes, which stay as what players and bullets hit. If the meshes can't be built, those parts just show.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Arms = require(Guns:WaitForChild("Arms"))
local SCALE = 3.3 -- studs to one of the model's metres (K in MatchProps)
local LAMP = Color3.fromRGB(255, 40, 28)

local template
local function build()
	local model = Instance.new("Model"); model.Name = "BombMesh"
	for _, file in ipairs({"BombMeshA", "BombMeshB", "BombMeshC"}) do
		for name, d in pairs(require(Guns:WaitForChild(file))) do
			if type(d) == "table" then
				local p = Arms.BuildMesh(d)
				p.Name = name; p.Size = d.size * SCALE; p.CFrame = CFrame.new(d.c * SCALE); p.Color = Color3.new(1, 1, 1)
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
				local lit = name == "Glow" or name == "Lamp"
				p.Material = lit and Enum.Material.Neon or name == "Metal" and Enum.Material.Metal or Enum.Material.SmoothPlastic
				p.CastShadow = not lit
				p.Parent = model
				task.wait() -- one piece a frame
			end
		end
	end
	local lamp = model:FindFirstChild("Lamp")
	if lamp then
		lamp.Color = LAMP
		local l = Instance.new("PointLight"); l.Color = LAMP; l.Range = 9; l.Brightness = 0.7; l.Parent = lamp
	end
	model.WorldPivot = CFrame.identity
	return model
end

local dressed = {} -- bomb -> its mesh
local function dress(m)
	local base = m:GetAttribute("Base")
	if not template or dressed[m] or not base or not m:IsDescendantOf(workspace) then return end
	local look = template:Clone(); look:PivotTo(base); look.Parent = m
	dressed[m] = look
	local function hide(p) if p:IsA("BasePart") and p.Parent == m then p.LocalTransparencyModifier = 1; p.CastShadow = false end end
	for _, p in ipairs(m:GetChildren()) do hide(p) end
	m.ChildAdded:Connect(hide)
end
CS:GetInstanceAddedSignal("BombChassis"):Connect(function(m) task.defer(dress, m) end)
CS:GetInstanceRemovedSignal("BombChassis"):Connect(function(m) dressed[m] = nil end)

local ok, made = pcall(build)
if ok then template = made else warn("BombClient: plain bombs instead: " .. tostring(made)) end
for _, m in ipairs(CS:GetTagged("BombChassis")) do dress(m) end

while true do -- the lamps on the bottles blink
	task.wait(0.1)
	local on = os.clock() % 1.4 < 0.7
	for _, look in pairs(dressed) do
		local lamp = look:FindFirstChild("Lamp")
		local light = lamp and lamp:FindFirstChildOfClass("PointLight")
		if light and light.Enabled ~= on then light.Enabled = on; lamp.Color = on and LAMP or Color3.fromRGB(90, 16, 12) end
	end
end

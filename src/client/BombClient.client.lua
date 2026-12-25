-- The bombs' detailed look: the Blender model (tools/blender/bomb.py) built here from text, laid over the plain solid parts
-- MatchProps makes, which stay as what players and bullets hit. If the meshes can't be built, those parts just show.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Arms = require(Guns:WaitForChild("Arms"))
local SCALE = 3 -- studs to one of the model's metres (K in MatchProps)
local LAMP = Color3.fromRGB(255, 40, 28)

-- Red smoke that leaks out round the drum and hangs low about the cage, with thin wisps off the bottles. Thin enough to see
-- through, so it's no cover.
local function smoke(model)
	local function vent(size, at, rate, big, life, speed, clear)
		local p = Instance.new("Part"); p.Name = "Vent"; p.Size = size; p.CFrame = CFrame.new(at); p.Transparency = 1
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Parent = model
		local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Color = ColorSequence.new(Color3.fromRGB(150, 34, 26), Color3.fromRGB(84, 30, 28)); e.LightEmission = 0.1; e.LightInfluence = 0.7
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, big * 0.35), NumberSequenceKeypoint.new(1, big)})
		e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, clear), NumberSequenceKeypoint.new(0.6, clear + 0.1), NumberSequenceKeypoint.new(1, 1)})
		e.Lifetime = NumberRange.new(life * 0.7, life); e.Rate = rate; e.Speed = NumberRange.new(speed * 0.4, speed); e.SpreadAngle = Vector2.new(70, 70)
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-18, 18); e.Drag = 0.6
		e.Parent = p
		return e
	end
	vent(Vector3.new(2.8, 0.45, 2.8), Vector3.new(0, 0.55, 0), 12, 5, 4.5, 1.3, 0.5) -- low round the base
	vent(Vector3.new(1.5, 0.2, 1.5), Vector3.new(0, 3.05, 0), 6, 3, 3, 0.9, 0.6) -- off the drum's lid
	vent(Vector3.new(0.8, 0.1, 0.75), Vector3.new(0, 5.9, 0.05), 5, 2, 2.4, 1.2, 0.66) -- off the bottles
end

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
	smoke(model)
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

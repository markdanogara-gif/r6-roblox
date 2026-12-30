-- The bombs' detailed look: the Blender model (tools/blender/bomb.py) built here from text, laid over the plain solid parts
-- MatchProps makes, which stay as what players and bullets hit. If the meshes can't be built, those parts just show.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Arms = require(Guns:WaitForChild("Arms"))
local SCALE = 3 -- studs to one of the model's metres (K in MatchProps)
local LAMP = Color3.fromRGB(255, 40, 28)

-- Keep the cage readable in Umbra's dark rooms without changing its hitboxes.
local function warningKit(model)
	local amber = Color3.fromRGB(255,119,35)
	local function trim(name,at,size,color)
		local p=Instance.new("Part")
		p.Name,p.Position,p.Size,p.Color=name,at*SCALE,size*SCALE,color
		p.Material=Enum.Material.Neon
		p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow=true,false,false,false,false
		p.Parent=model
		return p
	end
	local V=Vector3.new
	for _,sign in {-1,1} do
		for _,side in {-1,1} do
			for _,y in {.56,1.27} do
				trim("Reflector",V(sign*.425,y,side*.462),V(.054,.082,.008),amber)
			end
		end
		local vent=trim("HeatVent",V(0,.115,sign*.35),V(.56,.024,.038),amber)
		local light=Instance.new("PointLight")
		light.Color,light.Range,light.Brightness=amber,5.5,1.35
		light.Parent=vent
		local mist=Instance.new("ParticleEmitter")
		mist.Name="VentMist"
		mist.Texture="rbxasset://textures/particles/smoke_main.dds"
		mist.Color=ColorSequence.new(amber,Color3.fromRGB(135,79,61))
		mist.LightEmission,mist.LightInfluence=.5,.25
		mist.Transparency=NumberSequence.new({
			NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.24,.82),NumberSequenceKeypoint.new(1,1)})
		mist.Size=NumberSequence.new(.55,2.1)
		mist.Rate,mist.Lifetime,mist.Speed=7,NumberRange.new(.65,1.3),NumberRange.new(.7,1.45)
		mist.SpreadAngle,mist.RotSpeed=Vector2.new(38,38),NumberRange.new(-35,35)
		mist.Parent=vent
	end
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
		local l = Instance.new("PointLight"); l.Color = LAMP; l.Range = 8; l.Brightness = 2.2; l.Parent = lamp
	end
	warningKit(model)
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
	local phase = os.clock() % 1.6
	local on = phase < .32 or (phase > .47 and phase < .68)
	for _, look in pairs(dressed) do
		local lamp = look:FindFirstChild("Lamp")
		local light = lamp and lamp:FindFirstChildOfClass("PointLight")
		if light and light.Enabled ~= on then light.Enabled = on; lamp.Color = on and LAMP or Color3.fromRGB(90, 16, 12) end
	end
end

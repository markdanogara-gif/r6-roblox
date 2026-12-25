-- The operator standing on the menus (TestMenu and MainMenu): the same one as in the game (Guns/Operator), rifle in hand.
-- F.New() -> ViewportFrame, tint(side): the caller places it; tint shows the "Attack" or the "Defense" operator.
local Guns = game:GetService("ReplicatedStorage"):WaitForChild("Guns")
local Skin = require(Guns:WaitForChild("Skin"))
local Operator = require(Guns:WaitForChild("Operator"))
local F = {}
local LOOK = {Attack = "Attacker", Defense = "Defender"}
function F.New()
	local figure = Instance.new("ViewportFrame"); figure.BackgroundTransparency = 1
	figure.Ambient = Color3.fromRGB(150, 156, 168); figure.LightColor = Color3.fromRGB(255, 244, 230); figure.LightDirection = Vector3.new(0.7, -1, 1)
	local cam = Instance.new("Camera"); cam.FieldOfView = 24; cam.Parent = figure; figure.CurrentCamera = cam
	cam.CFrame = CFrame.lookAt(Vector3.new(-4.6, 4.2, -13), Vector3.new(0, 2.85, 0))
	local side, o = "Attack", nil
	local function draw()
		if o then Operator.Remove(o) end
		o = Operator.New(LOOK[side], figure, "Ridgeback")
		if o then Operator.Pose(o, CFrame.Angles(0, 0.12, 0), {move = Vector3.zero, phase = 0, aim = -0.12}) end
	end
	for _, name in ipairs({"Hands", "Ridgeback", "Attacker", "Defender"}) do Skin.OnReady(name, draw) end
	return figure, function(s) if s ~= side then side = s; draw() end end
end
return F

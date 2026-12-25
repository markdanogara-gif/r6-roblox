-- The Recruit standing on the menus (TestMenu and MainMenu), built from Guns/RecruitMesh on the player's own client.
-- F.New() -> ViewportFrame, tint(side): the caller places it; tint colours the armbands for "Attack" / "Defense".
local RS = game:GetService("ReplicatedStorage")
local Guns = RS:WaitForChild("Guns")
local L = require(RS:WaitForChild("Loadouts"))
local Arms = require(Guns:WaitForChild("Arms"))
local F = {}
local LOOK = {Cloth = {58, 64, 72}, Vest = {36, 39, 44}, Boots = {28, 27, 26}, Head = {24, 25, 28}, Helmet = {46, 51, 57}, Goggles = {176, 104, 44}, Gloves = {168, 130, 82}, Patches = {232, 92, 44}}
function F.New()
	local figure = Instance.new("ViewportFrame"); figure.BackgroundTransparency = 1
	figure.Ambient = Color3.fromRGB(120, 128, 142); figure.LightColor = Color3.fromRGB(255, 244, 230); figure.LightDirection = Vector3.new(-0.6, -1, 1)
	local fcam = Instance.new("Camera"); fcam.FieldOfView = 24; fcam.Parent = figure; figure.CurrentCamera = fcam
	fcam.CFrame = CFrame.lookAt(Vector3.new(-3.4, 4.7, -11), Vector3.new(0.1, 3.75, 0))
	local patches
	local side = "Attack"
	task.spawn(function()
		local ok, err = pcall(function()
			local data = require(Guns:WaitForChild("RecruitMesh"))
			for name, d in pairs(data) do
				local p = Arms.BuildMesh(d)
				p.Name = name; p.Anchored = true; p.Color = Color3.fromRGB(unpack(LOOK[name]))
				p.Material = name == "Goggles" and Enum.Material.Glass or name == "Cloth" and Enum.Material.Fabric or Enum.Material.SmoothPlastic
				p.CFrame = CFrame.new(d.c); p.Parent = figure
				if name == "Patches" then patches = p; p.Color = L.SideColor[side] end
			end
		end)
		if not ok then warn("RecruitFigure: no figure: " .. tostring(err)) end
	end)
	return figure, function(s) side = s; if patches then patches.Color = L.SideColor[s] end end
end
return F

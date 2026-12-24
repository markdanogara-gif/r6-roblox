-- Models for bomb mode, built from parts: the two bombs and the attackers' defuser. Original designs.
local M = {}

local STEEL, DARK, AMBER = Color3.fromRGB(96, 100, 104), Color3.fromRGB(28, 30, 33), Color3.fromRGB(196, 146, 52)
local function part(m, name, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.Size = size; p.Color = color; p.Material = mat or Enum.Material.Metal
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CFrame = cf; p.Parent = m
	return p
end

-- pos = floor point. Two pressure tanks strapped to a low frame, control box on the front (-Z of cf).
function M.bomb(cf, label)
	local m = Instance.new("Model"); m.Name = "Bomb" .. label
	local core = part(m, "Core", Vector3.new(2.6, 0.5, 1.6), cf * CFrame.new(0, 0.25, 0), DARK)
	m.PrimaryPart = core
	local up = CFrame.Angles(0, 0, math.rad(90)) -- cylinders lie along X: stand them up
	for _, x in ipairs({-0.62, 0.62}) do
		part(m, "Tank", Vector3.new(2.5, 1.1, 1.1), cf * CFrame.new(x, 1.75, 0.1) * up, STEEL, nil, Enum.PartType.Cylinder)
		part(m, "Cap", Vector3.new(0.3, 0.7, 0.7), cf * CFrame.new(x, 3.15, 0.1) * up, DARK, nil, Enum.PartType.Cylinder)
	end
	for _, y in ipairs({1.0, 2.5}) do part(m, "Strap", Vector3.new(2.5, 0.16, 1.24), cf * CFrame.new(0, y, 0.1), AMBER, Enum.Material.SmoothPlastic) end
	part(m, "Box", Vector3.new(1.1, 1, 0.4), cf * CFrame.new(0, 1.75, -0.6), DARK, Enum.Material.SmoothPlastic)
	local screen = part(m, "Screen", Vector3.new(0.8, 0.4, 0.05), cf * CFrame.new(0, 1.95, -0.82), Color3.fromRGB(150, 40, 32), Enum.Material.Neon)
	screen.CanCollide = false
	for i = -1, 1 do part(m, "Key", Vector3.new(0.16, 0.12, 0.05), cf * CFrame.new(i * 0.26, 1.5, -0.82), STEEL).CanCollide = false end
	return m, core
end

-- pos = floor point. A briefcase-sized unit with a lit screen and two aerials.
function M.defuser(cf, armed)
	local m = Instance.new("Model"); m.Name = "Defuser"
	local base = part(m, "Base", Vector3.new(1.3, 0.35, 0.9), cf * CFrame.new(0, 0.18, 0), DARK, Enum.Material.SmoothPlastic)
	m.PrimaryPart = base
	part(m, "Panel", Vector3.new(1.2, 0.8, 0.12), cf * CFrame.new(0, 0.7, 0.38) * CFrame.Angles(math.rad(-15), 0, 0), DARK, Enum.Material.SmoothPlastic)
	part(m, "Screen", Vector3.new(0.9, 0.5, 0.05), cf * CFrame.new(0, 0.72, 0.3) * CFrame.Angles(math.rad(-15), 0, 0),
		armed and Color3.fromRGB(120, 190, 90) or Color3.fromRGB(70, 78, 84), Enum.Material.Neon)
	for _, x in ipairs({-0.5, 0.5}) do part(m, "Aerial", Vector3.new(0.06, 0.9, 0.06), cf * CFrame.new(x, 1.3, 0.46), STEEL) end
	for i = -1, 1 do part(m, "Key", Vector3.new(0.22, 0.05, 0.22), cf * CFrame.new(i * 0.34, 0.37, -0.15), STEEL) end
	for _, p in ipairs(m:GetChildren()) do p.CanCollide = false end
	return m, base
end

return M

-- Models for bomb mode, built from parts: the two bombs and the attackers' defuser. Original designs.
local M = {}

local STEEL, DARK = Color3.fromRGB(96, 100, 104), Color3.fromRGB(28, 30, 33)
local function part(m, name, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.Size = size; p.Color = color; p.Material = mat or Enum.Material.Metal
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CFrame = cf; p.Parent = m
	return p
end

-- cf = floor point, front towards -Z: a drum and three gas bottles in a yellow lifting cage, 3 x 3 studs and 4.5 tall, with
-- a mast up to 7.8. These are the solid parts, in the sizes tools/blender/bomb.py has (metres there, 3.25 studs each).
-- Players see the detailed mesh BombClient puts over them; without it, these show.
M.BOMB_HALF = 1.5
function M.bomb(cf, label)
	local m = Instance.new("Model"); m.Name = "Bomb" .. label
	local YELLOW, OLIVE, BRASS = Color3.fromRGB(189, 120, 36), Color3.fromRGB(51, 52, 40), Color3.fromRGB(173, 150, 107)
	local PAINT = Enum.Material.SmoothPlastic
	local up = CFrame.Angles(0, 0, math.rad(90)) -- cylinders lie along X: stand them up
	local core = part(m, "Core", Vector3.new(2.86, 2.02, 2.02), cf * CFrame.new(0, 1.755, 0) * up, OLIVE, PAINT, Enum.PartType.Cylinder)
	m.PrimaryPart = core
	for _, b in ipairs({{0.44, -0.2, 89, 37, 27}, {-0.41, -0.28, 55, 62, 36}, {0, 0.5, 69, 68, 66}}) do
		part(m, "Bottle", Vector3.new(3.1, 0.81, 0.81), cf * CFrame.new(b[1], 4.72, b[2]) * up, Color3.fromRGB(b[3], b[4], b[5]), PAINT, Enum.PartType.Cylinder)
	end
	part(m, "Mast", Vector3.new(4.63, 0.11, 0.11), cf * CFrame.new(0, 5.48, 0.05) * up, BRASS, nil, Enum.PartType.Cylinder).CanCollide = false
	for _, x in ipairs({-1.38, 1.38}) do
		for _, z in ipairs({-1.38, 1.38}) do part(m, "Post", Vector3.new(0.23, 4.45, 0.23), cf * CFrame.new(x, 2.225, z), YELLOW, PAINT) end
		for _, y in ipairs({0.114, 1.72, 4.34}) do
			part(m, "Rail", Vector3.new(0.23, 0.22, 2.54), cf * CFrame.new(x, y, 0), YELLOW, PAINT)
			part(m, "Rail", Vector3.new(2.54, 0.22, 0.23), cf * CFrame.new(0, y, x), YELLOW, PAINT)
		end
	end
	-- nobody climbs in between the bars; bullets and gadgets still go through the gaps
	local block = part(m, "Block", Vector3.new(3, 4.45, 3), cf * CFrame.new(0, 2.225, 0), OLIVE)
	block.Transparency = 1; block.CanQuery = false; block.CastShadow = false
	m:SetAttribute("Base", cf)
	game:GetService("CollectionService"):AddTag(m, "BombChassis")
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

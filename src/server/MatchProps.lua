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

-- cf = floor point, front towards -Z: a drum and three gas bottles in a yellow lifting cage, 2.8 x 2.8 studs, with a mast up to 7.2. The
-- top yellow bar ends at 4.1, just below standing eye level (4.7), so you can look over it. These are the solid parts, in the
-- sizes tools/blender/bomb.py has: K studs to a metre there (BombClient's SCALE is the same number).
-- Players see the detailed mesh BombClient puts over them; without it, these show.
local K = 3
M.BOMB_HALF = 0.46 * K
function M.bomb(cf, label)
	local m = Instance.new("Model"); m.Name = "Bomb" .. label
	local YELLOW, OLIVE, BRASS = Color3.fromRGB(189, 120, 36), Color3.fromRGB(51, 52, 40), Color3.fromRGB(173, 150, 107)
	local PAINT = Enum.Material.SmoothPlastic
	local up = CFrame.Angles(0, 0, math.rad(90)) -- cylinders lie along X: stand them up
	local function solid(name, size, at, turn, ...) return part(m, name, size * K, cf * CFrame.new(at * K) * (turn or CFrame.identity), ...) end
	local V = Vector3.new
	local core = solid("Core", V(0.88, 0.622, 0.622), V(0, 0.54, 0), up, OLIVE, PAINT, Enum.PartType.Cylinder)
	m.PrimaryPart = core
	for _, b in ipairs({{0.135, -0.06, 89, 37, 27}, {-0.125, -0.085, 55, 62, 36}, {0, 0.155, 69, 68, 66}}) do
		solid("Bottle", V(0.954, 0.25, 0.25), V(b[1], 1.452, b[2]), up, Color3.fromRGB(b[3], b[4], b[5]), PAINT, Enum.PartType.Cylinder)
	end
	solid("Mast", V(1.425, 0.034, 0.034), V(0, 1.686, 0.015), up, BRASS, nil, Enum.PartType.Cylinder).CanCollide = false
	for _, x in ipairs({-0.425, 0.425}) do
		for _, z in ipairs({-0.425, 0.425}) do solid("Post", V(0.07, 1.37, 0.07), V(x, 0.685, z), nil, YELLOW, PAINT) end
		for _, y in ipairs({0.035, 0.53, 1.335}) do
			solid("Rail", V(0.07, 0.07, 0.78), V(x, y, 0), nil, YELLOW, PAINT)
			solid("Rail", V(0.78, 0.07, 0.07), V(0, y, x), nil, YELLOW, PAINT)
		end
	end
	-- nobody climbs in between the bars; bullets and gadgets still go through the gaps
	local block = solid("Block", V(0.92, 1.37, 0.92), V(0, 0.685, 0), nil, OLIVE)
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

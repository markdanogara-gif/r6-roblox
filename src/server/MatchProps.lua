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

-- cf = floor point, front towards -Z: a drum and three gas bottles in a yellow lifting cage, 3.1 x 3.1 studs, with a mast up to 7.9. The
-- top yellow bar ends at 4.5, just below standing eye level (5.2), so you can look over it. These are the solid parts, in the
-- sizes tools/blender/bomb.py has: K studs to a metre there (BombClient's SCALE is the same number).
-- Players see the detailed mesh BombClient puts over them; without it, these show.
local K = 3.3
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

-- cf = floor point, whoever set it down on its +Z side. state = "Dropped" (still in its pack) or "Armed" (open, screen on the far
-- side). Players see DefuserClient's detailed models instead (Guns/DefuserKit, the same sizes); without them, these show.
function M.defuser(cf, state, seconds)
	local m = Instance.new("Model"); m.Name = "Defuser"
	local SAND, INK = Color3.fromRGB(176, 158, 122), Color3.fromRGB(20, 21, 22)
	local base
	if state == "Dropped" then
		base = part(m, "Base", Vector3.new(1.1, 0.7, 1.45), cf * CFrame.new(0, 0.35, 0), Color3.fromRGB(140, 140, 128), Enum.Material.Fabric)
	else
		base = part(m, "Base", Vector3.new(1.5, 0.37, 1.17), cf * CFrame.new(0, 0.19, 0), SAND, Enum.Material.SmoothPlastic)
		local lid = cf * CFrame.new(0, 0.37, -0.585) * CFrame.Angles(math.rad(-14), 0, 0) * CFrame.new(0, 0.585, -0.09)
		part(m, "Lid", Vector3.new(1.5, 1.17, 0.18), lid, SAND, Enum.Material.SmoothPlastic)
		part(m, "Screen", Vector3.new(1, 0.7, 0.03), lid * CFrame.new(-0.15, 0.05, 0.1), Color3.fromRGB(150, 40, 30), Enum.Material.Neon)
		part(m, "Keys", Vector3.new(1.3, 0.03, 0.7), cf * CFrame.new(0, 0.39, 0.1), INK, Enum.Material.SmoothPlastic)
	end
	m.PrimaryPart = base
	for _, p in ipairs(m:GetChildren()) do p.CanCollide = false end
	m:SetAttribute("Base", cf); m:SetAttribute("State", state); m:SetAttribute("Time", seconds)
	game:GetService("CollectionService"):AddTag(m, "DefuserCase")
	return m, base
end

return M

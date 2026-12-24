-- Melee swings: which one is playing, and what it looks like. MeleeClient starts them and draws the knife arm;
-- GunClient moves the gun with them. Everything about the timing and the poses is in this file, so the swings
-- can be matched to a video by changing numbers here.
--   Wall   = the gun's stock smashed into what's in front of you (walls, barricades, or thin air)
--   Player = the gun drops to the side and the left hand stabs forward with a knife
local M = {}
M.REACH = 5       -- studs (the server checks the same)
M.COOLDOWN = 0.7  -- seconds between swings
M.Swings = {
	Wall = {Hit = 0.15, Length = 0.55},   -- Hit = when it lands, seconds after the key
	Player = {Hit = 0.13, Length = 0.6},
}

local now -- {kind, t0}
function M.Start(kind) now = {kind = kind, t0 = os.clock()} end
function M.Stop() now = nil end
-- the swing playing at the moment and how many seconds in it is, or nil
function M.State()
	if not now then return nil end
	local t = os.clock() - now.t0
	if t > M.Swings[now.kind].Length then now = nil; return nil end
	return now.kind, t
end

local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function deg(x, y, z) return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)) end
-- keys = {{time, CFrame}, ...}; the last leg into the hit is fast at the end (a blow), the rest is smooth
local function along(keys, t, hit)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b[1] then
			local k = math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
			return a[2]:Lerp(b[2], b[1] == hit and k * k or ease(k))
		end
	end
	return keys[#keys][2]
end

local ID = CFrame.identity
-- the gun, relative to where it's normally held (camera space: -Z forward, +X right)
local GUN = {
	Wall = {{0, ID}, {0.07, CFrame.new(0.18, 0.12, 0.35) * deg(12, 55, -8)},      -- wound back, muzzle swinging left
		{0.15, CFrame.new(-0.42, 0.24, -0.5) * deg(14, 112, -6)},                  -- stock driven forward
		{0.22, CFrame.new(-0.38, 0.2, -0.36) * deg(12, 106, -6)}, {0.55, ID}},
	Player = {{0, ID}, {0.13, CFrame.new(0.22, -0.3, 0.3) * deg(18, -14, -22)},
		{0.34, CFrame.new(0.22, -0.3, 0.3) * deg(18, -14, -22)}, {0.6, ID}},
}
function M.Gun()
	local kind, t = M.State()
	if not kind then return ID end
	return along(GUN[kind], t, kind == "Wall" and M.Swings.Wall.Hit or nil)
end

-- the left hand holding the knife, camera space (Hold pose from Guns/Arms, blade forward)
local STAB = {{0, CFrame.new(-1.0, -1.7, -0.7) * deg(-20, -10, 25)},
	{0.06, CFrame.new(-0.75, -0.55, -0.85) * deg(-30, -14, 25)},
	{0.13, CFrame.new(-0.2, -0.32, -1.75) * deg(-30, -26, 14)},                     -- lands
	{0.24, CFrame.new(-0.16, -0.36, -1.66) * deg(-30, -22, 10)},
	{0.6, CFrame.new(-1.0, -1.9, -0.7) * deg(-20, -10, 25)}}
function M.Knife()
	local kind, t = M.State()
	if kind ~= "Player" then return nil end
	return along(STAB, t, M.Swings.Player.Hit)
end

return M

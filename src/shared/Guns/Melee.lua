-- Melee swings: which one is playing, what it looks like and who it reaches. MeleeClient starts them, draws the knife arm and
-- nudges the view; GunClient moves the gun with them; MechanicsServer uses M.Find for who gets hit; MeleeBody shows it on others.
--   Wall   = the gun's stock smashed into what's in front of you (walls, barricades, glass, gadgets)
--   Player = the gun drops away and the left arm comes across with a knife held point-down (a person, or thin air)
-- The knife is measured frame by frame from Mark's clip (references/knife/knife-dec25-ref.mp4, 30 fps, two kills). KNIFE below is
-- those measurements: times are clip frames after the key, places are fractions of half the screen's height from its middle.
local M = {}
M.REACH = 5       -- studs
M.SWEEP = 22      -- degrees off the crosshair the knife still finds someone (in the clip the second kill is about that far off)
M.Swings = {
	Wall = {Hit = 0.15, Length = 0.55, Cooldown = 0.7},    -- Hit = when it lands, seconds after the key
	Player = {Hit = 10 / 30, Length = 32 / 30, Cooldown = 32 / 30}, -- lands on frame 10 to 11, the gun is back by frame 32
}
M.COOLDOWN = 0.7  -- the shortest gap between two swings (the server checks a little less)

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

-- ===== who it reaches =====
local function living(part)
	local m = part and part:FindFirstAncestorOfClass("Model")
	local h = m and m:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and h or nil, m
end
-- ignore = the one swinging, and what else to look through. spare(model) = true for people the sweep leaves alone (teammates).
-- Returns the Humanoid (or nil), and what's straight ahead (a RaycastResult or nil).
function M.Find(origin, dir, ignore, spare)
	dir = dir.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = ignore
	local ahead = workspace:Raycast(origin, dir * M.REACH, params)
	local hum = living(ahead and ahead.Instance)
	if hum then return hum, ahead end
	-- nobody on the crosshair: the arm sweeps across, so the one nearest to it, unless something is in between
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude; around.FilterDescendantsInstances = ignore
	local best, off = nil, math.cos(math.rad(M.SWEEP))
	for _, p in ipairs(workspace:GetPartBoundsInRadius(origin, M.REACH, around)) do
		local h, m = living(p)
		if h and not (spare and spare(m)) then
			local along = math.clamp((p.Position - origin):Dot(dir), 0, M.REACH)
			local l, half = p.CFrame:PointToObjectSpace(origin + dir * along), p.Size * 0.45
			local to = p.CFrame:PointToWorldSpace(Vector3.new(math.clamp(l.X, -half.X, half.X), math.clamp(l.Y, -half.Y, half.Y), math.clamp(l.Z, -half.Z, half.Z))) - origin
			local far = to.Magnitude
			local cos = far > 0.05 and to:Dot(dir) / far or 1
			if cos > off and far <= M.REACH and not (ahead and ahead.Distance < far) then
				local seen = workspace:Raycast(origin, to * 1.02, params)
				if not seen or living(seen.Instance) == h then best, off = h, cos end
			end
		end
	end
	return best, ahead
end

-- ===== the poses =====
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
local FRAME = 1 / 30
-- the gun, relative to where it's normally held (camera space: -Z forward, +X right)
local GUN = {
	Wall = {{0, ID}, {0.07, CFrame.new(0.12, 0.1, 0.3) * deg(8, 55, 0) * deg(0, 0, 45)}, -- wound back, muzzle swinging left, tipping over
		{0.15, CFrame.new(-0.42, 0.3, -0.5) * deg(8, 112, 0) * deg(0, 0, 82)},     -- lying on its side, stock driven forward
		{0.22, CFrame.new(-0.38, 0.26, -0.36) * deg(8, 106, 0) * deg(0, 0, 80)}, {0.55, ID}},
	Player = {{0, ID}, {1.2 * FRAME, CFrame.new(-0.2, 0.06, 0.1) * deg(4, 24, 8)}, -- the muzzle swings in towards the middle
		{3.2 * FRAME, CFrame.new(0.2, -1.9, 0.5) * deg(-20, 40, 20)},              -- and down out of sight
		{12 * FRAME, CFrame.new(1.5, -1.9, 0.5) * deg(0, 70, 0)}, {24 * FRAME, CFrame.new(2.1, -0.5, 0.1) * deg(4, 62, 6)},
		{27 * FRAME, CFrame.new(0.42, -0.12, 0.02) * deg(2, 34, 5)}, {32 * FRAME, ID}}, -- back in from the right side
}
function M.Gun()
	local kind, t = M.State()
	if not kind then return ID end
	return along(GUN[kind], t, kind == "Wall" and M.Swings.Wall.Hit or nil)
end

-- the left fist: frame, across, up (its middle), how far away (studs), how much the arm slopes up to the hand (degrees),
-- and how far the thumb side is tipped towards you (degrees), which points the blade away
local HALF = math.tan(math.rad(35)) -- half the view's height at 1 stud, at the usual field of view
local KNIFE = {
	{4.0, -1.30, -1.60, 0.95, 46, 24},
	{5.4, -0.66, -1.20, 0.92, 32, 28},   -- the sleeve comes in at the bottom left corner
	{6.6, 0.32, -0.66, 0.88, 16, 38},    -- across low, the fist right of the middle, the elbow under it
	{8.5, 0.15, -0.27, 0.92, 21, 40},    -- up to just under the crosshair
	{10.6, 0.17, -0.20, 0.95, 21, 43},   -- pressed home: the kill
	{12.0, 0.27, -0.17, 0.92, 20, 41},
	{13.0, 0.40, -0.22, 0.90, 17, 39},   -- dragged out to the right
	{14.3, 0.74, -0.50, 0.90, 11, 32},
	{15.3, 0.98, -0.88, 0.90, 8, 30},
	{16.3, 1.15, -1.12, 0.90, 8, 30},    -- and down out of the bottom right
	{18.0, 1.40, -1.80, 0.92, 10, 30},
}
local FIST = CFrame.new(0, 0.1, -0.08) -- from the middle of the fist to the hand's own origin (Guns/Arms, "Hold")
local ACROSS = CFrame.Angles(0, -math.pi / 2, 0) -- a hand pointing right
local OUT, IN = 3 * FRAME, 18 * FRAME -- while the arm is away from the gun
local function sample(f, c) -- through the measured points without stopping at each
	local n = #KNIFE
	local i = 2
	while i < n and f > KNIFE[i][1] do i += 1 end
	local a, b = KNIFE[i - 1], KNIFE[i]
	local function slope(j)
		local p, q = KNIFE[math.max(j - 1, 1)], KNIFE[math.min(j + 1, n)]
		return (q[c] - p[c]) / (q[1] - p[1])
	end
	local d = b[1] - a[1]
	local k = math.clamp((f - a[1]) / d, 0, 1)
	local k2, k3 = k * k, k * k * k
	return (2 * k3 - 3 * k2 + 1) * a[c] + (k3 - 2 * k2 + k) * d * slope(i - 1) + (3 * k2 - 2 * k3) * b[c] + (k3 - k2) * d * slope(i)
end
-- the hand holding the knife and where that arm's shoulder is (camera space), or nil when that hand has let go of it
function M.Knife()
	local kind, t = M.State()
	if kind ~= "Player" or t < OUT or t > IN then return nil end
	local f = t / FRAME
	local away, slope = sample(f, 4), sample(f, 5)
	local at = Vector3.new(sample(f, 2) * HALF * away, sample(f, 3) * HALF * away, -away)
	local arm = CFrame.new(at) * deg(0, 0, slope)
	local hand = arm * deg(0, 0, -0.6 * math.max(slope, 0)) * deg(sample(f, 6), 0, 0) * ACROSS * FIST -- the wrist bends so the blade still points down
	return hand, (arm * CFrame.new(-2.3, 0.2, 0.3)).Position -- the arm nearly straight, down and out to the left
end
-- the knife in that hand: its middle and which way it points, leaning back towards the wrist
M.GRIP = FIST:Inverse() * CFrame.Angles(math.rad(26), 0, 0) * CFrame.new(0, -0.05, 0)

-- the view while it plays: up/down and roll, radians. Nothing until it lands (the clip's view is still up to then), then a jolt.
function M.View()
	local kind, t = M.State()
	if not kind then return 0, 0 end
	local s = t - M.Swings[kind].Hit
	if s <= 0 then return 0, 0 end
	local k = math.min(s / 0.045, 1) * math.exp(-math.max(s - 0.045, 0) * 13)
	if k < 0.004 then return 0, 0 end
	if kind == "Wall" then return math.rad(-0.7) * k, math.rad(0.5) * k end
	return math.rad(1.5) * k, math.rad(-1.1) * k
end

return M

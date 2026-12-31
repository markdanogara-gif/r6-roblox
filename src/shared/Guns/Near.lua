-- Keeps what's in your hands out of walls, in two parts.
-- 1. Shrink: with a wall close by, everything first person is drawn as a small copy right in front of your eye. Scaled about
--    the eye it looks exactly the same (every point stays on its own line of sight), but it no longer reaches as far as the wall.
--    Call it last, once the model has been posed for the frame:
--        Near.Shrink(model, reach) -- every frame, after the last CFrame or Size has been set; reach = how far ahead it sticks out (3.2)
--        Near.Point(pos)           -- where a full-size point (a muzzle, say) is really drawn
--        Near.True(part)           -- a part's full-size CFrame (part.CFrame is the small copy's after Shrink)
-- 2. Press: how far a wall ahead pushes the weapon back, 0 to 1, smoothed. Back gives the pose for it.
-- Shots don't use any of this: they come from the camera.
local N = {}
local MARGIN = 0.3 -- room kept in front of the muzzle
local LONGEST = 3.4 -- however long the barrel, a wall further off than this doesn't move it
local TRAVEL = 1.6 -- studs a wall has to come inside the gun's reach for it to be fully back
local k = 0        -- how far back the gun is pushed

-- Only solid things count: bodies on the floor, triggers and broken glass don't collide. Whole glass does.
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude; params.RespectCanCollide = true
local whose
local function mine()
	local char = game:GetService("Players").LocalPlayer.Character
	if whose ~= char then whose = char; params.FilterDescendantsInstances = {char, workspace.CurrentCamera} end
end

-- ways something in your hands can stick out: direction from the eye and how far (0 = the reach that was asked for)
local OUT = {
	{Vector3.new(0, 0, -1), 0}, {Vector3.new(0.15, -0.1, -1), 0}, {Vector3.new(0, 0.3, -1), 0}, {Vector3.new(-0.25, -0.2, -1), 0},
	{Vector3.new(0.5, -0.25, -1), 2.6}, {Vector3.new(-0.5, -0.3, -1), 2.6}, {Vector3.new(1, 0, 0), 2.6}, {Vector3.new(-1, 0, 0), 2.6}, {Vector3.new(1, -0.7, -0.2), 1.7}, {Vector3.new(-1, -0.7, -0.2), 1.7},
	{Vector3.new(0.2, -0.9, -0.9), 2.1},
}
for _, o in ipairs(OUT) do o[1] = o[1].Unit end
local GAP = 0.06
local scale, at, far, when = 1, nil, 0, 0
local function room(reach) -- the size that fits, worked out once a frame
	local cam = workspace.CurrentCamera
	if at == cam.CFrame and far == reach and os.clock() - when < 0.004 then return end
	mine()
	at, far, when = cam.CFrame, reach, os.clock()
	local fits = 1
	for _, o in ipairs(OUT) do
		local long = o[2] == 0 and reach or o[2]
		local hit = workspace:Raycast(at.Position, at:VectorToWorldSpace(o[1]) * long, params)
		if hit then fits = math.min(fits, math.max(hit.Distance - GAP, 0.05) / long) end
	end
	-- in steps, so walking about by a wall doesn't resize every part on every frame
	if fits < 1 then fits = 0.86 ^ math.ceil(math.log(fits) / math.log(0.86)) end
	scale = math.clamp(fits, 0.12, 1)
end
function N.Scale() return scale end

local seen = setmetatable({}, {__mode = "k"}) -- part -> its full size and place, and what we last set
function N.Shrink(model, reach)
	room(reach or 3.2)
	local s = scale
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, p in ipairs(model:GetDescendants()) do
		if not p:IsA("BasePart") then continue end
		local e = seen[p]
		if not e then e = {}; seen[p] = e end
		local size, cf = p.Size, p.CFrame
		if not e.small or (size - e.small).Magnitude > 1e-5 then e.size, e.s = size, 1 end -- somebody has given it a size since
		if math.abs(e.s - s) > 1e-3 then
			e.s = s
			p.Size = Vector3.new(math.max(e.size.X * s, 0.001), math.max(e.size.Y * s, 0.001), math.max(e.size.Z * s, 0.001))
			e.small = p.Size
		end
		if not e.at or (cf.Position - e.at).Magnitude > 1e-4 then -- and posed it
			e.cf = cf; e.at = eye + (cf.Position - eye) * e.s
			p.CFrame = cf.Rotation + e.at
		end
	end
end
function N.Point(pos)
	local eye = workspace.CurrentCamera.CFrame.Position
	return eye + (pos - eye) * N.Scale()
end
function N.True(p) local e = seen[p]; return e and e.at and (p.CFrame.Position - e.at).Magnitude < 1e-4 and e.cf or p.CFrame end

local SPREAD = {Vector3.zero, Vector3.new(0.16, 0.12, 0), Vector3.new(-0.16, -0.05, 0)}
-- view = the camera, muzzle = where the barrel ends in it when nothing's in the way
function N.Press(dt, view, muzzle)
	mine()
	local reach, short = math.min(muzzle.Magnitude, LONGEST) + MARGIN, 0
	for _, o in ipairs(SPREAD) do
		local hit = workspace:Raycast(view.Position, view:VectorToWorldSpace((muzzle + o).Unit * reach), params)
		if hit then short = math.max(short, reach - hit.Distance) end
	end
	local want = math.clamp(short / TRAVEL, 0, 1)
	if math.abs(want - k) > 0.015 or want == 0 or want == 1 then
		k += (want - k) * (1 - math.exp(-dt * (want > k and 15 or 8))) -- quick to give way, slower to come back up
	end
	if k < 1e-3 then k = 0 end
	return k
end
function N.Pressed() return k end
function N.Clear() k = 0 end
-- drawn straight back towards the shoulder, the barrel still pointing where you look (Mark: it mustn't lift up). Shrink is what keeps it
-- out of the wall; this only shows that something's in the way. Down the sights it comes back less, so they stay lined up
function N.Back(ads, eye) -- eye: how far the sight is from it when aiming
	local h = k * (1 - ads)
	return CFrame.new(0, 0, 0.32 * h + math.min(0.18, eye - 0.4) * k * ads)
end
return N

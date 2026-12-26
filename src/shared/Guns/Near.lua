-- Keeps what's in your hands out of walls, in two parts.
-- 1. Shrink: everything first person is drawn as a small copy right in front of your eye. Scaled about the eye it looks exactly
--    the same (every point stays on its own line of sight), but it reaches a third as far, and less than a sixth with your face to a
--    wall, so it's inside your own body where no wall can be. Call it last, once the model has been posed for the frame:
--        Near.Shrink(model)        -- every frame, after the last CFrame or Size has been set
--        Near.Point(pos)           -- where a full-size point (a muzzle, say) is really drawn
--        Near.True(part)           -- a part's full-size CFrame (part.CFrame is the small copy's after Shrink)
-- 2. Press: how far a wall ahead pushes the weapon back, 0 to 1, smoothed. Back gives the pose for it.
-- Shots don't use any of this: they come from the camera.
local N = {}
local FRONT, PRESSED = 0.3, 0.67 -- full-size studs in front of the eye that the near plane may cut away: normally, and with the gun drawn in
local MARGIN = 0.3 -- room kept in front of the muzzle
local LONGEST = 3.4 -- however long the barrel, a wall further off than this doesn't move it
local TRAVEL = 1.6 -- studs a wall has to come inside the gun's reach for it to be fully back

local k, kAt = 0, 0 -- how far back the gun is pushed, and when that was last worked out
function N.Scale()
	local near = workspace.CurrentCamera.NearPlaneZ
	local front = FRONT + (PRESSED - FRONT) * (os.clock() - kAt < 0.2 and k or 0)
	return math.clamp((near and math.abs(near) or 0.1) / front, 0.1, 1)
end

local seen = setmetatable({}, {__mode = "k"}) -- part -> its full size and place, and what we last set
function N.Shrink(model)
	local s = N.Scale()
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

-- Only solid things count: bodies on the floor, triggers and broken glass don't collide, so they don't push. Whole glass does.
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude; params.RespectCanCollide = true
local whose
local SPREAD = {Vector3.zero, Vector3.new(0.16, 0.12, 0), Vector3.new(-0.16, -0.05, 0)}
-- view = the camera, muzzle = where the barrel ends in it when nothing's in the way, char = you
function N.Press(dt, view, muzzle, char)
	if whose ~= char then whose = char; params.FilterDescendantsInstances = {char, workspace.CurrentCamera} end
	kAt = os.clock()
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
-- drawn in to the chest with the barrel tipped up; down the sights it only comes back a little, so they stay lined up
function N.Back(ads)
	local h = k * (1 - ads)
	return CFrame.new(-0.05 * h, -0.02 * h, 0.5 * h + 0.18 * k * ads) * CFrame.Angles(math.rad(24) * h, math.rad(7) * h, math.rad(-7) * h)
end
return N

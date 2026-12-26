-- What a bullet can hit on somebody: capsules along the bones of the operator you see (Guns/Operator), the same for players, match
-- bots and targets. The head and neck, chest, hips, arms, hands, legs and boots only: helmets, vests, packs and guns don't count,
-- as in Siege. Damage: head and neck kill, the body takes it all, arms and legs three quarters (Siege's own numbers).
--   Hitbox.Cast(joints, origin, dir, max) -> distance, zone, further   -- zone "Head" | "Body" | "Limb"; further = the zone behind it
--   Hitbox.Near(root, origin, dir)        -> is the line anywhere close to this body?
-- On the server only:
--   Hitbox.Hit(origin, dir, max, skip)    -> {char, hum, dist, zone, further} the first living body along the line, or nil
--   Hitbox.Bodies()                       -> every character, to leave out of a raycast (their old blocks aren't what's hit)
local RunService = game:GetService("RunService")
local H = {}
local V = Vector3.new
local SIDES = {1, -1}

-- radii in studs, measured from the models without their gear (tools/models/operators.py), as big as Guns/Operator draws them
local R = {head = 0.38, neck = 0.22, chest = 0.43, shoulders = 0.27, hips = 0.43, upper = 0.235, fore = 0.185, hand = 0.16, thigh = 0.32, shin = 0.23, foot = 0.18}

-- where a line first meets a capsule from a to b, or nil. dir is a unit vector
local function capsule(o, dir, a, b, r)
	local ba, oa = b - a, o - a
	local baba, bard, baoa, rdoa, oaoa = ba:Dot(ba), ba:Dot(dir), ba:Dot(oa), dir:Dot(oa), oa:Dot(oa)
	local A, B, C = baba - bard * bard, baba * rdoa - baoa * bard, baba * oaoa - baoa * baoa - r * r * baba
	if A > 1e-6 then
		local h = B * B - A * C
		if h < 0 then return nil end
		local t = (-B - math.sqrt(h)) / A
		local y = baoa + t * bard
		if y > 0 and y < baba then return t end
		local oc = y <= 0 and oa or o - b
		B, C = dir:Dot(oc), oc:Dot(oc) - r * r
		h = B * B - C
		return h > 0 and -B - math.sqrt(h) or nil
	end
	local best -- along the capsule's own axis (or it's a ball)
	for _, c in ipairs({a, b}) do
		local oc = o - c
		local q, h = dir:Dot(oc), nil
		h = q * q - (oc:Dot(oc) - r * r)
		if h > 0 then local t = -q - math.sqrt(h); if not best or t < best then best = t end end
	end
	return best
end

function H.Cast(j, origin, dir, max)
	local near, zone, second, further = math.huge, nil, math.huge, nil
	local function try(z, a, b, r)
		local t = capsule(origin, dir, a, b, r)
		if not t or t > max or t < -r then return end
		t = math.max(t, 0)
		if t < near then
			if z ~= zone then second, further = near, zone end
			near, zone = t, z
		elseif t < second and z ~= zone then second, further = t, z end
	end
	local up = (j.head - j.neck).Unit
	try("Head", j.head - up * 0.08, j.head + up * 0.12, R.head)
	try("Head", j.neck - up * 0.1, j.head, R.neck)
	local chest = j.chest
	for _, s in ipairs(SIDES) do
		local l = j[s]
		try("Body", chest * V(s * 0.29, 0.13, 0), chest * V(s * 0.29, 1.02, 0), R.chest)
		try("Limb", l.shoulder, l.elbow, R.upper); try("Limb", l.elbow, l.wrist, R.fore)
		try("Limb", l.wrist, l.wrist + (l.wrist - l.elbow).Unit * 0.28, R.hand)
		try("Limb", l.hip, l.knee, R.thigh); try("Limb", l.knee, l.ankle, R.shin); try("Limb", l.ankle, l.toe, R.foot)
	end
	try("Body", j[1].shoulder:Lerp(j[-1].shoulder, 0.12), j[1].shoulder:Lerp(j[-1].shoulder, 0.88), R.shoulders)
	try("Body", j.pelvis * V(-0.27, 0.02, 0), j.pelvis * V(0.27, 0.02, 0), R.hips)
	if not zone then return nil end
	return near, zone, further
end
-- a bullet through an arm or leg goes on into the part behind, so an arm in front of the chest is no shield. Between the chest,
-- neck and head only the first one counts (Siege's limb penetration rules)
function H.Worst(zone, further) return zone == "Limb" and further or zone end

function H.Near(at, origin, dir, room)
	local to = at - origin
	local along = math.max(0, to:Dot(dir))
	return (to - dir * along).Magnitude < (room or 4.5)
end

-- can one person get their hands on the other, or is there a wall or a floor between them? (reviving)
function H.Reach(a, b)
	local ra, rb = a:FindFirstChild("HumanoidRootPart"), b:FindFirstChild("HumanoidRootPart")
	if not ra or not rb then return false end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {a, b}; rp.RespectCanCollide = true
	return workspace:Raycast(ra.Position, rb.Position - ra.Position, rp) == nil
end

if not RunService:IsServer() then return H end

-- ===== the server's own copy of everybody's pose =====
local Players = game:GetService("Players")
local CS = game:GetService("CollectionService")
local Operator = require(script.Parent:WaitForChild("Operator"))
local Attach = require(script.Parent:WaitForChild("Models")).Attach
local bodies = {} -- character -> {hum, root, phase, crouch, ... , o}
local function add(m)
	if bodies[m] or not m:IsA("Model") then return end
	bodies[m] = {char = m, phase = math.random() * 6, o = Operator.Bare()}
end
local function player(p)
	p.CharacterAdded:Connect(add)
	if p.Character then add(p.Character) end
end
Players.PlayerAdded:Connect(player)
for _, p in ipairs(Players:GetPlayers()) do player(p) end
CS:GetInstanceAddedSignal("MatchBot"):Connect(add)
for _, m in ipairs(CS:GetTagged("MatchBot")) do add(m) end
local function dummy(m) if m:IsA("Model") and (m.Name == "TestDummy" or m.Name == "Target") then add(m) end end
workspace.ChildAdded:Connect(dummy)
for _, m in ipairs(workspace:GetChildren()) do dummy(m) end

local tick, told = 0, 0
RunService.Heartbeat:Connect(function(dt)
	tick += 1; told += dt
	local tell = told > 0.2
	if tell then told = 0 end
	for char, b in pairs(bodies) do
		if not char:IsDescendantOf(workspace) then
			if b.seen then bodies[char] = nil end -- (a character is parented a moment after it's announced)
			continue
		end
		b.seen = true
		local root, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
		b.root, b.hum = root, hum
		if root and hum and hum.Health > 0 then
			Operator.Advance(b, char, root, hum, dt)
			if tell then -- everyone draws the legs at the same point in the step as here
				local g = math.floor(b.phase % (2 * math.pi) * 100) / 100
				if char:GetAttribute("Gait") ~= g then char:SetAttribute("Gait", g) end
			end
		end
	end
end)
local function gunOf(char)
	if char:GetAttribute("Downed") or char:GetAttribute("Reviving") then return nil end
	local p = Players:GetPlayerFromCharacter(char)
	if not p then return "Ridgeback" end
	local tool = char:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("GunId")
	return id, id and Attach.Kit(p, id) or nil
end
local function joints(b)
	if b.at ~= tick then
		b.at = tick
		local id, kit = gunOf(b.char)
		if b.gun ~= id or b.kit ~= kit then b.gun, b.kit = id, kit; Operator.BareGun(b.o, id, kit) end
		Operator.Stand(b.o, b, b.char)
	end
	return b.o.joints
end
H.Joints = function(char) local b = bodies[char]; return b and b.ground and joints(b) or nil end

function H.Hit(origin, dir, max, skip)
	local best
	for char, b in pairs(bodies) do
		if char ~= skip and b.ground and b.hum and b.hum.Health > 0 and H.Near(b.root.Position, origin, dir) then
			local t, zone, further = H.Cast(joints(b), origin, dir, best and best.dist or max)
			if t then best = {char = char, hum = b.hum, dist = t, zone = zone, further = further} end
		end
	end
	return best
end
function H.Bodies()
	local list = {}
	for char in pairs(bodies) do table.insert(list, char) end
	return list
end
return H

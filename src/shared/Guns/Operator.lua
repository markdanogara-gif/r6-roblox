-- An operator's body on screen: 16 pieces from Guns/Skin (tools/models/operators.py) and the gun in his hands, posed by
-- numbers instead of recorded animations. Client only.
--   local o = Operator.New("Attacker", parent, "Ridgeback")   -- nil until the meshes are ready
--   Operator.Pose(o, ground, {move, phase, crouch, prone, lean, aim})  -- ground = CFrame at the feet, facing -Z
--   Operator.Fall(o, velocity, push, inTheHead)   -- he's dead: goes limp from the pose he's in
--   Operator.FallStep(o, dt, raycastParams)       -- every frame after that; false once he's lying still
--   Operator.Remove(o)
local Skin = require(script.Parent:WaitForChild("Skin"))
local Models = require(script.Parent:WaitForChild("Models"))
local O = {}
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
-- joints, in studs; bone lengths as in tools/models/operators.py
local HIP, WAIST, NECK, SHOULDER, LEG = 2.72, V(0, 0.28, 0), V(0, 1.30, 0), V(0.60, 1.06, 0.02), V(0.26, -0.06, 0)
local UP, FORE, THIGH, SHIN, ANKLE = 0.92, 0.82, 1.24, 1.08, 0.30
local GUN = 0.8 -- the guns are made large for first person
O.HEIGHT = 5.3
local SIDES = {1, -1}
local FLIP = {[1] = "", [-1] = "L"}
local HOLD = { -- where the grip is from the chest, and how far along the gun the other hand holds it
	Ridgeback = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.18), pose = "Support"},
	M4 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.15), pose = "Support"},
	R4C = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.12), pose = "Support"},
	AK12 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.18), pose = "Support"},
	F2 = {at = V(0.32, 0.84, -1.30), left = CF(-0.02, 0.13, -0.72), pose = "Support"},
	M590A1 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.08, -1.18), pose = "Support", right = CF(0, 0.02, 0.18) * ANG(math.rad(-8), 0, 0)},
	TCSG12 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.12, -1.18), pose = "Support"},
	Hornet = {at = V(0.32, 0.88, -1.0), left = CF(-0.02, 0.05, -0.62), pose = "Support"},
	Warden = {at = V(0.12, 0.98, -1.42), pose = "Hold"},
}

function O.New(who, parent, gunId, kit)
	local set, hands = Skin.Get(who), Skin.Get("Hands")
	if not set or not hands then return nil end
	local o = {who = who, model = Instance.new("Model"), parts = {}, cfs = {}, at = {}, gunList = {}}
	o.model.Name = "Operator"
	local function add(key, e, scale)
		local p = e.part:Clone(); p.Parent = o.model
		if scale then p.Size *= scale end
		table.insert(o.parts, p); o.at[key] = {i = #o.parts, off = CF(e.c * (scale or 1))}
	end
	for key, e in pairs(set) do add(key, e) end
	for _, key in ipairs({"Grip", "Support", "LSupport", "LHold"}) do add("Hand" .. key, hands[key], 0.88) end
	o.hands = hands
	O.SetGun(o, gunId, kit)
	o.model.Parent = parent
	return o
end
function O.SetGun(o, id, kit) -- kit = its attachments
	if o.gunId == id and o.kit == kit and (not o.gun or o.gun:GetAttribute("Skinned") or not Skin.Get(id)) then return end
	if o.gun then o.gun:Destroy(); o.gun = nil end
	o.gunId = id; o.kit = kit; o.gunList = {}
	if not id or not Models.Specs[id] then return end
	o.spec = Models.Attach.SpecOf(id, kit)
	o.gun, o.gunList = Models.Build(id, true, false, kit)
	for _, e in ipairs(o.gunList) do
		e[1].Size *= GUN; e[1].CastShadow = true
		e[2] = CF(e[2].Position * GUN) * e[2].Rotation
	end
	o.gun.Parent = o.model
end
function O.Remove(o) o.model:Destroy() end

-- where the middle of the head goes in each stance: up from the floor, and out in front. The same numbers as STANCE in
-- MechanicsServer (what bullets hit) and EYE in FPControls (what you see from), so heads are where the crosshair looks.
local EYE = {crouch = {2.65, 0.6}, prone = {1.25, 1.1}}
local LEAN_OUT = 1.2
local HEADMID = 0.47 -- from the neck
local function ss(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

local FAR = CF(0, -5000, 0)
local function put(o, key, cf) local a = o.at[key]; if a then o.cfs[a.i] = cf and cf * a.off or FAR end end
-- the Chest of one operator is in two pieces: everything whose name starts with the key moves with it
local function putAll(o, key, cf)
	put(o, key, cf)
	for i = 2, 4 do put(o, key .. i, cf) end
end
-- a bone hanging from a to b, its front turned towards `front`
local function bone(a, b, front)
	local y = (a - b).Unit
	local z = -(front - y * front:Dot(y))
	z = z.Magnitude > 1e-3 and z.Unit or y:Cross(V(1, 0, 0)).Unit
	return CFrame.fromMatrix(a, y:Cross(z), y, z)
end
-- two bones from a towards b, bending towards pole -> joint, end
local function bend(a, b, l1, l2, pole)
	local d = b - a
	local len = math.clamp(d.Magnitude, 0.25, (l1 + l2) * 0.998)
	local dir = d.Magnitude > 1e-3 and d.Unit or V(0, -1, 0)
	local x = (len * len + l1 * l1 - l2 * l2) / (2 * len)
	local h = math.sqrt(math.max(0, l1 * l1 - x * x))
	local p = pole - dir * pole:Dot(dir)
	p = p.Magnitude > 1e-3 and p.Unit or V(0, 0, -1)
	return a + dir * x + p * h, a + dir * len
end

-- s.move = velocity in the operator's own space, s.phase = steps taken (radians), s.crouch / s.prone = 0 to 1, how far into it,
-- s.lean = -1 to 1, s.aim = look up/down in radians
function O.Pose(o, ground, s)
	local speed = V(s.move.X, 0, s.move.Z).Magnitude
	local walk = math.clamp(speed / 6, 0, 1)
	local lean = s.lean or 0
	local low = ss(s.prone or 0)
	local crouch = ss(s.crouch or 0) * (1 - low)
	local between = math.sin(math.pi * low) -- half way down: on his knees, tipping forward
	local hipY = HIP - 0.07 - 1.5 * crouch - 0.75 * between - math.abs(math.sin(s.phase)) * 0.07 * walk * (1 - low)
	local body = ground
	if low > 0 then body = ground * CF(0, 0.42 * low, 3.6 * low) * ANG(-math.rad(86) * low, 0, 0) end
	local blade = o.gun and o.gunId ~= "Warden" and math.rad(-30) * (1 - low) or 0 -- left shoulder forward behind a rifle
	local function upper(pelvisAt)
		local pelvis = body * CF(pelvisAt) * ANG(-0.05 - 0.48 * crouch - 0.10 * walk * (1 - low) - 0.35 * between, blade * 0.45, 0.05 * math.sin(s.phase) * walk - lean * 0.12)
		local chest = pelvis * CF(WAIST) * ANG(-0.05 - 0.22 * crouch + 0.3 * low + (s.aim or 0) * 0.5, blade * 0.55, -lean * 0.42 + 0.03 * math.sin(s.phase) * walk)
		local facing = body.Rotation * ANG((s.aim or 0) * 0.6 + math.rad(76) * low - 0.03, 0, -lean * 0.3 + (o.gun and -0.07 * (1 - low) or 0))
		return pelvis, chest, CF((chest * CF(NECK)).Position) * facing
	end
	local hipAt = V(0, hipY, 0.10 * crouch)
	local pelvis, chest, head = upper(hipAt)
	-- slide the hips so the head ends up where the stance and the lean say
	local at = ground:PointToObjectSpace(head * V(0, HEADMID, 0))
	local want = V(at.X, at.Y, at.Z):Lerp(V(0, EYE.crouch[1], -EYE.crouch[2]), crouch):Lerp(V(0, EYE.prone[1], -EYE.prone[2]), low)
	want = V(want.X * (1 - math.abs(lean)) + LEAN_OUT * lean, want.Y - 0.1 * math.abs(lean), want.Z)
	local bob = V(0, math.abs(math.sin(s.phase)) * 0.07 * walk * crouch, 0)
	pelvis, chest, head = upper(hipAt + body:VectorToObjectSpace(ground:VectorToWorldSpace(want - at - bob)))
	putAll(o, "Pelvis", pelvis); putAll(o, "Chest", chest); putAll(o, "Head", head)
	local j = {pelvis = pelvis, neck = head.Position, head = head * V(0, HEADMID, 0), [1] = {}, [-1] = {}} -- where every joint is (Fall)
	o.joints = j

	-- legs
	local front, right, up = body.LookVector, body.RightVector, body.UpVector
	local way = speed > 0.1 and V(s.move.X, 0, s.move.Z).Unit or V(0, 0, -1)
	local stride = math.clamp(speed * 0.085, 0, 0.85) * (1 - 0.35 * crouch) * (1 - low)
	local kneel = crouch * (1 - walk) + between
	for _, side in ipairs(SIDES) do
		local ph = s.phase + (side > 0 and 0 or math.pi)
		local hip = (pelvis * CF(LEG * V(side, 1, 1))).Position
		local x, y, z = side * 0.34, ANKLE, side * 0.16 * (o.gun and 1 or 0.3) -- stance: right foot a little back
		z += (side > 0 and 0.75 or -0.35) * crouch * (1 - walk) + 0.12 * crouch
		local lift = math.max(0, math.cos(ph)) * 0.42 * walk
		local swing = math.sin(ph) * stride
		local foot = V(x, y + lift, z * (1 - walk) + 0.12 * crouch) + way * swing
		local pole = front + right * side * 0.18 - (side > 0 and up * 0.9 * kneel or V(0, 0, 0)) -- crouched still: down on the right knee
		local toes = -math.max(0, -math.sin(ph)) * 0.5 * walk - (side > 0 and 0.7 * kneel or 0)
		if low > 0 then
			-- lying: legs apart, and crawling pulls the knees up in turn
			local crawl = math.sin(ph) * 0.3 * walk
			foot = foot:Lerp(V(side * (0.55 + 0.12 * walk), 0.34 + math.max(0, crawl), 0.1), low); toes = toes * (1 - low) - 0.9 * low
			pole = pole + right * side * 0.6 * low
		end
		local knee, ankle = bend(hip, body * foot, THIGH, SHIN, pole)
		put(o, FLIP[side] .. "Thigh", bone(hip, knee, front)); put(o, FLIP[side] .. "Shin", bone(knee, ankle, front))
		put(o, FLIP[side] .. "Boot", CF(ankle) * body.Rotation * ANG(toes, -side * 0.14, 0))
		j[side].hip, j[side].knee, j[side].ankle = hip, knee, ankle
	end

	-- the gun, then both hands on it
	local hold = o.gun and HOLD[o.gunId]
	local spec = hold and o.spec
	local hands = {}
	if hold then
		local base = CF(chest.Position) * body.Rotation * ANG((s.aim or 0) + math.rad(86) * low, 0, -lean * 0.42)
		local run = math.clamp((speed - 11) / 5, 0, 1) * (1 - low) -- sprinting: across the chest
		local g = base * CF(hold.at:Lerp(V(0.3, 0.42, -2.05), low) + V(-0.02, -0.12 * run - 0.25 * between, 0.12 * run)) * ANG(-0.55 * run - 0.05 - 0.4 * between, 0.75 * run + 0.03, 0.25 * run)
		o.gunCF = g
		for _, e in ipairs(o.gunList) do e[1].CFrame = g * e[2] end
		local function on(cf) return g * CF(cf.Position * GUN) * cf.Rotation end
		hands[1] = {"Grip", on(hold.right or spec.RightHand)}
		hands[-1] = {hold.pose, on(hold.left or spec.LeftHand)}
	else
		for _, side in ipairs(SIDES) do
			local wave = math.sin(s.phase + (side > 0 and math.pi or 0)) * 0.4 * walk
			local waist = body:PointToObjectSpace(pelvis.Position)
			hands[side] = {"Hold", body * CF(waist + V(side * 0.82, -0.12, -0.18 - wave):Lerp(V(side * 0.75, 1.9, -0.1), low)) * ANG(math.rad(-80), 0, 0)}
		end
	end
	for _, key in ipairs({"Grip", "Support", "LSupport", "LHold"}) do put(o, "Hand" .. key, nil) end
	for _, side in ipairs(SIDES) do
		local pose, cf = hands[side][1], hands[side][2]
		if side > 0 and pose == "Hold" then pose = "Grip" end
		local e = o.hands[FLIP[side] .. pose]
		local shoulder = (chest * CF(SHOULDER * V(side, 1, 1))).Position
		local wrist = cf * (e.w * 0.88)
		local elbow, tip = bend(shoulder, wrist, UP, FORE, pose == "Hold" and not hold and right * side * 0.4 - front or right * side * 0.55 - up - front * 0.1)
		if (tip - wrist).Magnitude > 0.01 then cf = cf + (tip - wrist) end -- can't quite reach: the hand stays on the arm
		put(o, FLIP[side] .. "UpperArm", bone(shoulder, elbow, front + up * 0.3)); put(o, FLIP[side] .. "Forearm", bone(elbow, tip, up + front * 0.3))
		put(o, "Hand" .. FLIP[side] .. pose, cf)
		j[side].shoulder, j[side].elbow, j[side].wrist = shoulder, elbow, tip
	end
	workspace:BulkMoveTo(o.parts, o.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ===== dying =====
-- He goes limp: 14 points (hips, shoulders, neck, head, elbows, wrists, knees, ankles) that fall, hit the map and rub along it,
-- held together by bone lengths and by how far joints bend. The body is drawn between them. It starts from the pose he died in,
-- with the speed he had and a push from what killed him, so no two falls are alike.
local FALL_G, RATE, SPEED_MAX = 46, 1 / 90, 45
local POINTS = { -- radius against the map, weight
	hip1 = {0.34, 3}, ["hip-1"] = {0.34, 3}, sh1 = {0.3, 2.5}, ["sh-1"] = {0.3, 2.5}, neck = {0.27, 2.5}, head = {0.4, 1.6},
	el1 = {0.2, 0.7}, ["el-1"] = {0.2, 0.7}, wr1 = {0.17, 0.5}, ["wr-1"] = {0.17, 0.5},
	kn1 = {0.25, 1.4}, ["kn-1"] = {0.25, 1.4}, an1 = {0.26, 1}, ["an-1"] = {0.26, 1},
}
local BONES = {} -- {point, point, shortest, longest}
do
	local function link(a, b, len, lo, hi) table.insert(BONES, {a, b, len * (lo or 1), len * (hi or 1)}) end
	local shY, neckY = WAIST.Y + SHOULDER.Y - LEG.Y, WAIST.Y + NECK.Y - LEG.Y
	link("hip1", "hip-1", LEG.X * 2); link("sh1", "sh-1", SHOULDER.X * 2); link("neck", "head", HEADMID)
	link("kn1", "kn-1", 1, 0.42, 9); link("an1", "an-1", 1, 0.4, 9) -- not through each other
	for _, s in ipairs(SIDES) do
		link("hip" .. s, "sh" .. s, math.sqrt((SHOULDER.X - LEG.X) ^ 2 + shY ^ 2), 0.86); link("hip" .. s, "sh" .. -s, math.sqrt((SHOULDER.X + LEG.X) ^ 2 + shY ^ 2), 0.88)
		link("hip" .. s, "neck", math.sqrt(LEG.X ^ 2 + neckY ^ 2), 0.86); link("neck", "sh" .. s, math.sqrt(SHOULDER.X ^ 2 + (NECK.Y - SHOULDER.Y) ^ 2))
		link("head", "sh" .. s, math.sqrt(SHOULDER.X ^ 2 + (NECK.Y - SHOULDER.Y + HEADMID) ^ 2), 0.78, 1.1); link("head", "hip" .. s, neckY + HEADMID, 0.82, 1.05)
		link("sh" .. s, "el" .. s, UP); link("el" .. s, "wr" .. s, FORE); link("sh" .. s, "wr" .. s, 1, 0.5, 9)
		link("el" .. s, "neck", 1, 0.62, 9); link("el" .. s, "hip" .. s, 1, 0.42, 9); link("wr" .. s, "hip" .. s, 1, 0.42, 9); link("wr" .. s, "neck", 1, 0.5, 9)
		link("hip" .. s, "kn" .. s, THIGH); link("kn" .. s, "an" .. s, SHIN); link("hip" .. s, "an" .. s, 1, 0.75, 9)
		link("kn" .. s, "hip" .. -s, 1, 0.8, 1.62); link("kn" .. s, "neck", 1, 0.95, 9)
	end
end
function O.Fall(o, velocity, push, inTheHead)
	local j = o.joints
	if not j then return end
	local f = {p = {}, was = {}, age = 0, still = 0, left = 0}
	local function point(name, at, share)
		local v = velocity + push * share + V(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5) * 1.6
		if v.Magnitude > SPEED_MAX then v = v.Unit * SPEED_MAX end
		f.p[name] = at; f.was[name] = at - v * RATE
	end
	point("neck", j.neck, inTheHead and 0.7 or 0.8); point("head", j.head, inTheHead and 1.5 or 0.6)
	for _, s in ipairs(SIDES) do
		local side, twist = j[s], 1 + s * 0.3 -- one shoulder takes more of it: he turns as he goes
		point("hip" .. s, side.hip, 0.25); point("sh" .. s, side.shoulder, (inTheHead and 0.45 or 0.9) * twist)
		point("el" .. s, side.elbow, 0.5); point("wr" .. s, side.wrist, 0.4); point("kn" .. s, side.knee, 0.05); point("an" .. s, side.ankle, 0)
	end
	if o.gunCF and #o.gunList > 0 then f.gun = {cf = o.gunCF, v = velocity * 0.7 + push * 0.15 + V(0, 1.5, 0), yaw = math.random() * 6} end
	o.fall = f
end
-- one point from where it was to where it wants to be, stopped and slowed by whatever is in the way
local function slide(from, to, radius, params)
	local go = to - from
	for _ = 1, 2 do
		local len = go.Magnitude
		if len < 1e-5 then return from end
		local hit = workspace:Spherecast(from, radius, go, params)
		if not hit then
			-- a cast that starts inside something doesn't see it: never let the middle through
			local block = workspace:Raycast(from, go, params)
			return block and from or from + go
		end
		local n = hit.Normal
		from += go.Unit * math.max(0, hit.Distance - 0.01)
		local rest = go.Unit * math.max(0, len - hit.Distance)
		go = (rest - n * rest:Dot(n)) * 0.45 + n * 0.002 -- (rubs)
	end
	return from
end
local function frame(at, x, y) -- axes from a rough right and an exact up
	y = y.Unit
	x = x - y * x:Dot(y)
	x = x.Magnitude > 1e-3 and x.Unit or y:Cross(V(0, 0, 1)).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end
local function torso(p)
	local mid = (p.hip1 + p["hip-1"]) / 2
	local pelvis = frame(mid, p.hip1 - p["hip-1"], (p.sh1 + p["sh-1"]) / 2 - mid)
	return pelvis * CF(0, -LEG.Y, 0), frame(p.neck, p.sh1 - p["sh-1"], p.neck - pelvis * (WAIST - V(0, LEG.Y, 0))) * CF(-NECK)
end
-- the middle joint of a limb only bends one way: push it back over if it's on the wrong side
local function hinge(p, a, b, c, way, give)
	local line = p[c] - p[a]
	local d = line.Magnitude > 1e-3 and line.Unit or V(0, -1, 0)
	way = way - d * way:Dot(d)
	if way.Magnitude < 0.2 then return end
	way = way.Unit
	local off = (p[b] - p[a]):Dot(way)
	if off < give then
		local fix = way * (give - off) * 0.5
		p[b] += fix; p[a] -= fix * 0.25; p[c] -= fix * 0.25
	end
end
local function fallStep(f, params)
	local p, was = f.p, f.was
	local top = 0
	local start = {}
	local calm = 0.996 - math.clamp((f.age - (f.since or 0) - 1.2) / 2, 0, 1) * 0.12 -- (settles instead of twitching)
	for name, at in pairs(p) do
		local v = (at - was[name]) * calm
		if v.Magnitude > SPEED_MAX * RATE then v = v.Unit * SPEED_MAX * RATE end
		start[name] = at
		p[name] = at + v - V(0, FALL_G * RATE * RATE, 0)
	end
	for _ = 1, 4 do
		for _, b in ipairs(BONES) do
			local d = p[b[2]] - p[b[1]]
			local len = d.Magnitude
			local want = math.clamp(len, b[3], b[4])
			if want ~= len and len > 1e-4 then
				local w1, w2 = 1 / POINTS[b[1]][2], 1 / POINTS[b[2]][2]
				local fix = d * ((len - want) / len / (w1 + w2))
				p[b[1]] += fix * w1; p[b[2]] -= fix * w2
			end
		end
		local pelvis, chest = torso(p)
		for _, s in ipairs(SIDES) do
			hinge(p, "hip" .. s, "kn" .. s, "an" .. s, pelvis.LookVector + pelvis.UpVector * 0.4, 0.03)
			hinge(p, "sh" .. s, "el" .. s, "wr" .. s, chest.RightVector * s * 0.5 - chest.LookVector - chest.UpVector * 0.3, 0.02)
			local back = (p["kn" .. s] - p["hip" .. s]):Dot(pelvis.LookVector) -- a thigh doesn't go far back
			if back < -0.4 then p["kn" .. s] += pelvis.LookVector * (-0.4 - back) * 0.5 end
		end
	end
	for name, to in pairs(p) do
		local at = slide(start[name], to, POINTS[name][1], params)
		was[name] = start[name]; p[name] = at
		top = math.max(top, (at - start[name]).Magnitude)
	end
	return top / RATE
end
function O.FallStep(o, dt, params)
	local f = o.fall
	if not f then return false end
	f.age += dt
	if f.asleep then
		if f.age > f.asleep then -- still something under him?
			f.asleep = f.age + 0.5
			if not workspace:Raycast((f.p.hip1 + f.p["hip-1"]) / 2, V(0, -1.2, 0), params) then f.asleep = nil; f.still = 0; f.since = f.age end
		end
		if f.asleep then return false end
	end
	if not f.begun then -- a knee on the floor or a gun arm through a wall: start clear of the map, on the side he's on
		f.begun = true
		local mid = (f.p.neck + f.p.hip1 + f.p["hip-1"]) / 3
		for name, at in pairs(f.p) do
			local r, to = POINTS[name][1], at
			local wall = workspace:Raycast(mid, at - mid, params)
			if wall then to = wall.Position + wall.Normal * (r + 0.02) end
			local floor = workspace:Raycast(V(to.X, math.max(to.Y, mid.Y), to.Z), V(0, -math.max(mid.Y - to.Y, 0) - r, 0), params)
			if floor then to = V(to.X, floor.Position.Y + r + 0.02, to.Z) end
			f.was[name] += to - at; f.p[name] = to
		end
	end
	f.left = math.min(f.left + dt, 0.05)
	while f.left >= RATE do
		f.left -= RATE
		f.still = fallStep(f, params) < 0.9 and f.still + RATE or 0
	end
	if f.still > 0.35 or f.age - (f.since or 0) > 6 then f.asleep = f.age + 0.5 end
	local g = f.gun
	if g and not g.down then
		g.v -= V(0, FALL_G * dt, 0)
		local at = g.cf.Position
		local hit = workspace:Spherecast(at, 0.14, g.v * dt, params)
		if hit then
			at += g.v.Unit * math.max(0, hit.Distance - 0.01)
			g.v = (g.v - hit.Normal * g.v:Dot(hit.Normal) * 1.25) * 0.55
			g.flat = g.flat or hit.Normal.Y > 0.6
			if g.v.Magnitude < 1 and g.flat then g.rest = (g.rest or 0) + dt end
		else at += g.v * dt end
		local flat = ANG(0, g.yaw, 0) * ANG(0, 0, math.rad(84))
		g.cf = CF(at) * g.cf.Rotation:Lerp(flat, math.min(1, dt * (g.flat and 14 or 3.5)))
		if (g.rest or 0) > 0.3 or f.age > 5 then g.down = true end
		for _, e in ipairs(o.gunList) do e[1].CFrame = g.cf * e[2] end
	end

	-- draw him between the points
	local p = f.p
	local pelvis, chest = torso(p)
	local front, out = pelvis.LookVector, chest.LookVector
	putAll(o, "Pelvis", pelvis); putAll(o, "Chest", chest)
	local skull = frame(p.neck, chest.RightVector, p.head - p.neck)
	putAll(o, "Head", skull)
	for _, key in ipairs({"Grip", "Support", "LSupport", "LHold"}) do put(o, "Hand" .. key, nil) end
	for _, s in ipairs(SIDES) do
		local k = FLIP[s]
		local hip, knee, ankle = pelvis * (LEG * V(s, 1, 1)), p["kn" .. s], p["an" .. s]
		local shin = bone(knee, ankle, front + pelvis.UpVector * 0.3)
		put(o, k .. "Thigh", bone(hip, knee, front + pelvis.UpVector * 0.3)); put(o, k .. "Shin", shin)
		put(o, k .. "Boot", CF(ankle) * shin.Rotation * ANG(-0.45, -s * 0.2, 0))
		local shoulder, elbow, wrist = chest * (SHOULDER * V(s, 1, 1)), p["el" .. s], p["wr" .. s]
		local fore = bone(elbow, wrist, out)
		put(o, k .. "UpperArm", bone(shoulder, elbow, out)); put(o, k .. "Forearm", fore)
		local key = s > 0 and "Grip" or "LHold" -- a loose fist, in line with the arm
		local cf = CFrame.fromMatrix(wrist, fore.RightVector, fore.LookVector, fore.UpVector)
		put(o, "Hand" .. key, cf + (wrist - cf * (o.hands[key].w * 0.88)))
	end
	workspace:BulkMoveTo(o.parts, o.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	return true
end
function O.Muzzle(o)
	local spec = o.gun and o.spec
	return spec and o.gunCF and o.gunCF * CF(spec.Muzzle * GUN)
end
return O

-- An operator's body on screen: 16 pieces from Guns/Skin (tools/models/operators.py) and the gun in his hands, posed by
-- numbers instead of recorded animations. Client only.
--   local o = Operator.New("Attacker", parent, "Ridgeback")   -- nil until the meshes are ready
--   Operator.Pose(o, ground, {move, phase, crouch, prone, lean, aim})  -- ground = CFrame at the feet, facing -Z
--   Operator.Fall(o, velocity, push, inTheHead, blast) -- he's dead: goes limp from the pose he's in
--   Operator.FallStep(o, dt, raycastParams)       -- every frame after that; false once he's lying still
--   Operator.Fade(o, 0 to 1)                      -- see-through, on the way out
--   Operator.Remove(o)
local Skin = require(script.Parent:WaitForChild("Skin"))
local Models = require(script.Parent:WaitForChild("Models"))
local Ragdoll = require(script.Parent:WaitForChild("Ragdoll"))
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

function O.New(who, parent, gunId)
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
	O.SetGun(o, gunId)
	o.model.Parent = parent
	return o
end
function O.SetGun(o, id)
	if o.gunId == id and (not o.gun or o.gun:GetAttribute("Skinned") or not Skin.Get(id)) then return end
	if o.gun then o.gun:Destroy(); o.gun = nil end
	o.gunId = id; o.gunList = {}
	if not id or not Models.Specs[id] then return end
	o.gun, o.gunList = Models.Build(id, true)
	for _, e in ipairs(o.gunList) do
		e[1].Size *= GUN; e[1].CastShadow = true
		e[2] = CF(e[2].Position * GUN) * e[2].Rotation
	end
	o.gun.Parent = o.model
end
function O.Remove(o) o.model:Destroy() end
function O.Fade(o, x)
	for _, p in ipairs(o.parts) do p.Transparency = x end
	for _, e in ipairs(o.gunList) do e[1].Transparency = x end
end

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
		local boot = CF(ankle) * body.Rotation * ANG(toes, -side * 0.14, 0)
		put(o, FLIP[side] .. "Boot", boot)
		j[side].hip, j[side].knee, j[side].ankle, j[side].toe = hip, knee, ankle, boot * Ragdoll.TOE
	end

	-- the gun, then both hands on it
	local hold = o.gun and HOLD[o.gunId]
	local spec = hold and Models.Specs[o.gunId]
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
-- He goes limp from the pose he died in, with the speed he had and a push from what killed him: Guns/Ragdoll works out where his
-- joints go, and the body is drawn between them.
local SKELETON = {WAIST = WAIST, NECK = NECK, SHOULDER = SHOULDER, LEG = LEG, UP = UP, FORE = FORE, THIGH = THIGH, SHIN = SHIN, HEADMID = HEADMID}
local TOE_TILT = math.atan2(-Ragdoll.TOE.Y, -Ragdoll.TOE.Z)
function O.Fall(o, velocity, push, inTheHead, blast)
	local j = o.joints
	if not j then return end
	local f = Ragdoll.New(SKELETON, j, velocity, push, {head = inTheHead, blast = blast})
	if o.gunCF and #o.gunList > 0 then
		f.gun = Ragdoll.Gun(o.gunCF, math.max(0.5, -Models.Specs[o.gunId].Muzzle.Z * GUN - 0.1), velocity * 0.7 + push * (blast and 0.8 or 0.2))
	end
	o.fall = f
end
function O.FallStep(o, dt, params)
	local f = o.fall
	if not f then return false end
	if f.gun then
		local cf = Ragdoll.GunStep(f.gun, dt, params)
		if cf then for _, e in ipairs(o.gunList) do e[1].CFrame = cf * e[2] end end
	end
	if not Ragdoll.Step(f, dt, params) then return false end

	-- draw him between the points
	local p = f.p
	local pelvis, chest = Ragdoll.Torso(SKELETON, p)
	local front, out = pelvis.LookVector, chest.LookVector
	putAll(o, "Pelvis", pelvis); putAll(o, "Chest", chest)
	putAll(o, "Head", Ragdoll.Frame(p.neck, chest.RightVector, p.head - p.neck))
	for _, key in ipairs({"Grip", "Support", "LSupport", "LHold"}) do put(o, "Hand" .. key, nil) end
	for _, s in ipairs(SIDES) do
		local k = FLIP[s]
		local hip, knee, ankle = pelvis * (LEG * V(s, 1, 1)), p["kn" .. s], p["an" .. s]
		local toes = p["to" .. s] - ankle
		put(o, k .. "Thigh", bone(hip, knee, front + pelvis.UpVector * 0.3)); put(o, k .. "Shin", bone(knee, ankle, toes + front * 0.2))
		local z = -toes.Unit
		local x = (knee - ankle):Cross(z)
		x = x.Magnitude > 1e-3 and x.Unit or pelvis.RightVector
		put(o, k .. "Boot", CFrame.fromMatrix(ankle, x, z:Cross(x), z) * ANG(TOE_TILT, 0, 0))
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
	local spec = o.gun and Models.Specs[o.gunId]
	return spec and o.gunCF and o.gunCF * CF(spec.Muzzle * GUN)
end
return O

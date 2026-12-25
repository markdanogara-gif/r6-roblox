-- An operator's body on screen: 16 pieces from Guns/Skin (tools/models/operators.py) and the gun in his hands, posed by
-- numbers instead of recorded animations. Client only.
--   local o = Operator.New("Attacker", parent, "Ridgeback")   -- nil until the meshes are ready
--   Operator.Pose(o, ground, {move, phase, drop, prone, lean, aim, dead})  -- ground = CFrame at the feet, facing -Z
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
	M590A1 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.08, -1.18), pose = "Support"},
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

-- s.move = velocity in the operator's own space, s.phase = steps taken (radians), s.drop = how far crouching lowers the hips,
-- s.prone / s.dead = 0 to 1, s.lean = -1 to 1, s.aim = look up/down in radians
function O.Pose(o, ground, s)
	local speed = Vector3.new(s.move.X, 0, s.move.Z).Magnitude
	local walk = math.clamp(speed / 6, 0, 1)
	local dead, prone, lean = s.dead or 0, s.prone or 0, s.lean or 0
	local low = math.max(dead, prone)
	local hipY = HIP - 0.07 - (s.drop or 0) * (1 - low) - math.abs(math.sin(s.phase)) * 0.07 * walk
	-- dead: over backwards; prone: face down
	local body = ground
	if dead > 0 then body = ground * CF(0, 0.32 * dead, 0.2 * dead) * ANG(math.rad(88) * dead, math.rad(12) * dead, 0)
	elseif prone > 0 then body = ground * CF(0, 0.42 * prone, 1.2 * prone) * ANG(-math.rad(86) * prone, 0, 0) end
	local blade = o.gun and o.gunId ~= "Warden" and math.rad(-30) * (1 - low) or 0 -- left shoulder forward behind a rifle
	local crouch = math.clamp((s.drop or 0) / 1, 0, 1) * (1 - low)
	local pelvis = body * CF(0, hipY, 0.10 * crouch) * ANG(-0.05 - 0.22 * crouch - 0.10 * walk * (1 - low), blade * 0.45, 0.05 * math.sin(s.phase) * walk)
	local chest = pelvis * CF(WAIST) * ANG(-0.05 + 0.14 * crouch + (s.aim or 0) * 0.5, blade * 0.55, -lean * 0.45 + 0.03 * math.sin(s.phase * 1) * walk)
	putAll(o, "Pelvis", pelvis); putAll(o, "Chest", chest)
	local neck = (chest * CF(NECK)).Position
	local facing = body.Rotation * ANG((s.aim or 0) * 0.6 + (prone > 0 and math.rad(70) * prone or 0) - 0.03, 0, -lean * 0.3 + (o.gun and -0.07 * (1 - low) or 0)) * ANG(0.35 * dead, 0.5 * dead, 0)
	putAll(o, "Head", CF(neck) * facing)

	-- legs
	local front, right, up = body.LookVector, body.RightVector, body.UpVector
	local way = speed > 0.1 and V(s.move.X, 0, s.move.Z).Unit or V(0, 0, -1)
	local stride = math.clamp(speed * 0.085, 0, 0.85)
	for _, side in ipairs(SIDES) do
		local ph = s.phase + (side > 0 and 0 or math.pi)
		local hip = (pelvis * CF(LEG * V(side, 1, 1))).Position
		local x, y, z = side * 0.34, ANKLE, side * 0.16 * (o.gun and 1 or 0.3) -- stance: right foot a little back
		local lift = math.max(0, math.cos(ph)) * 0.42 * walk
		local swing = math.sin(ph) * stride
		local foot = V(x, y + lift, z * (1 - walk) + 0.12 * crouch) + way * swing
		local pole = front + right * side * 0.18
		local toes = -math.max(0, -math.sin(ph)) * 0.5 * walk
		if low > 0 then
			local spread = dead > 0 and (side > 0 and V(0.62, 0.5, -0.28) or V(-0.42, 0.36, 0.05)) or V(side * 0.55, 0.34, 0.1)
			foot = foot:Lerp(spread, low); toes = toes + (-0.9) * low * (dead > 0 and 0.5 or 1)
		end
		local target = body * foot
		local knee, ankle = bend(hip, target, THIGH, SHIN, pole)
		put(o, FLIP[side] .. "Thigh", bone(hip, knee, front)); put(o, FLIP[side] .. "Shin", bone(knee, ankle, front))
		put(o, FLIP[side] .. "Boot", CF(ankle) * body.Rotation * ANG(toes, -side * 0.14, 0))
	end

	-- the gun, then both hands on it
	local hold = o.gun and HOLD[o.gunId]
	local spec = hold and Models.Specs[o.gunId]
	local hands = {}
	if hold and dead < 0.05 then
		local base = CF((chest * CF(0, 0, 0)).Position) * body.Rotation * ANG((s.aim or 0) + (prone > 0 and math.rad(84) * prone or 0), 0, -lean * 0.3)
		local run = math.clamp((speed - 11) / 5, 0, 1) * (1 - low) -- sprinting: across the chest
		local g = base * CF(hold.at + V(-0.02, -0.12 * run, 0.12 * run)) * ANG(-0.55 * run - 0.05, 0.75 * run + 0.03, 0.25 * run)
		o.gunCF = g
		for _, e in ipairs(o.gunList) do e[1].CFrame = g * e[2] end
		local function on(cf) return g * CF(cf.Position * GUN) * cf.Rotation end
		hands[1] = {"Grip", on(spec.RightHand)}
		hands[-1] = {hold.pose, on(hold.left or spec.LeftHand)}
	else
		if o.gunCF and dead > 0 then -- it drops beside him
			o.fall = o.fall or {cf = o.gunCF, t = os.clock()}
			local floor = ground * CF(0.9, 0.1, -0.4) * ANG(0, 0.6, math.rad(86))
			local k = math.clamp((os.clock() - o.fall.t) / 0.45, 0, 1); k *= k
			for _, e in ipairs(o.gunList) do e[1].CFrame = o.fall.cf:Lerp(floor, k) * e[2] end
		end
		for _, side in ipairs(SIDES) do
			local wave = math.sin(s.phase + (side > 0 and math.pi or 0)) * 0.4 * walk
			local rest = body * CF(V(side * 0.82, hipY - 0.12, -0.18 - wave):Lerp(V(side * 1.35, hipY + 0.5 + side * 0.35, 0.05), dead)) * ANG(math.rad(-80), 0, 0)
			hands[side] = {"Hold", rest}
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
	end
	workspace:BulkMoveTo(o.parts, o.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
function O.Muzzle(o)
	local spec = o.gun and Models.Specs[o.gunId]
	return spec and o.gunCF and o.gunCF * CF(spec.Muzzle * GUN)
end
return O

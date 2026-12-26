-- What a melee looks like on somebody else: laid over Guns/Operator's pose. Call it every frame straight after Operator.Pose:
--   MeleeBody.Pose(o, character, ground)
-- MechanicsServer counts swings up in the character's "MeleeSwing" attribute and puts their kind in "MeleeKind"; the timing is
-- the first-person one (Guns/Melee), a touch behind it because it starts when the news arrives.
local Melee = require(script.Parent:WaitForChild("Melee"))
local Skin = require(script.Parent:WaitForChild("Skin"))
local B = {}
local V, CF = Vector3.new, CFrame.new
local Operator = require(script.Parent:WaitForChild("Operator"))
local UP, FORE, HAND, TALL = Operator.UP, Operator.FORE, Operator.HAND, Operator.TALL -- arm lengths and hand size
local FAR = CF(0, -5000, 0)
local function deg(x, y, z) return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)) end
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

-- the left fist, from the neck, facing -Z: seconds, place, how far the thumb side tips back
local STAB = {
	{0.10, V(-1.0, -0.75, -0.45), 20}, {0.20, V(-0.75, -0.30, -1.05), 30},
	{0.29, V(-0.05, -0.18, -1.38), 40}, {0.37, V(0.02, -0.20, -1.42), 44},
	{0.45, V(0.42, -0.42, -1.12), 34}, {0.56, V(0.30, -0.95, -0.75), 20},
}
local HOME = 0.85 -- back on the gun
-- how far the gun is swung or lowered: seconds, turn about the grip and move, in the body's own directions
local GUNS = {
	Player = {{0, CF()}, {0.14, CF(0.12, -0.38, 0.12) * deg(-34, 18, 0)}, {0.62, CF(0.12, -0.38, 0.12) * deg(-34, 18, 0)}, {0.95, CF()}},
	Wall = {{0, CF()}, {0.07, CF(0.15, 0.05, 0.25) * deg(0, 45, 0)}, {0.15, CF(-0.25, 0.12, -0.35) * deg(6, 100, 0)}, {0.24, CF(-0.2, 0.08, -0.22) * deg(4, 92, 0)}, {0.55, CF()}},
}
local function between(keys, t)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b[1] then return a[2]:Lerp(b[2], ease((t - a[1]) / (b[1] - a[1]))), (a[3] or 0) + ((b[3] or 0) - (a[3] or 0)) * ease((t - a[1]) / (b[1] - a[1])) end
	end
	return keys[#keys][2], keys[#keys][3]
end

local function bone(a, b, front)
	local y = (a - b).Unit
	local z = -(front - y * front:Dot(y))
	z = z.Magnitude > 1e-3 and z.Unit or y:Cross(V(1, 0, 0)).Unit
	return CFrame.fromMatrix(a, y:Cross(z), y, z)
end
local function put(o, key, cf) local a = o.at[key]; if a then o.cfs[a.i] = cf * a.off end end
-- one arm from its shoulder to a hand (cf = where the hand goes), the elbow towards pole
local function arm(o, side, pose, cf, pole, turn)
	local k, e = side < 0 and "L" or "", o.hands[(side < 0 and "L" or "") .. pose]
	local j = o.joints[side]
	local from = j.shoulder
	local d = cf * (e.w * HAND) - from
	local len = math.clamp(d.Magnitude, 0.25, (UP + FORE) * 0.998)
	local dir = d.Unit
	local x = (len * len + UP * UP - FORE * FORE) / (2 * len)
	pole = pole - dir * pole:Dot(dir)
	pole = pole.Magnitude > 1e-3 and pole.Unit or V(0, -1, 0)
	local elbow, tip = from + dir * x + pole * math.sqrt(math.max(0, UP * UP - x * x)), from + dir * len
	cf = cf + (tip - cf * (e.w * HAND)) -- out of reach: the hand stays on the arm
	put(o, k .. "UpperArm", bone(from, elbow, turn)); put(o, k .. "Forearm", bone(elbow, tip, turn))
	for _, other in ipairs({"Grip", "Support", "LSupport", "LHold"}) do
		if (other:sub(1, 1) == "L") == (side < 0) and o.at["Hand" .. other] then o.cfs[o.at["Hand" .. other].i] = FAR end
	end
	put(o, "Hand" .. k .. pose, cf)
	j.elbow, j.wrist = elbow, tip
	return cf
end
local function handAt(o, key) -- where Operator just put that hand, or nil if it isn't in use
	local a = o.at["Hand" .. key]
	local cf = a and o.cfs[a.i]
	return cf and cf.Position.Y > -4000 and cf * a.off:Inverse() or nil
end

local function knifeParts(o) -- in his hand, made the first time he uses it
	if o.knife then return o.knife end
	local set = Skin.Get("Knife")
	if not set then return {} end
	o.knife = {}
	for key, e in pairs(set) do
		if key == "Fist" then continue end -- (first person only)
		local p = e.part:Clone(); p.Size *= HAND
		if key == "Blade" then p.Material = Enum.Material.Metal; p.Reflectance = 0.12 end
		p.Parent = o.model; table.insert(o.knife, {p, CF(e.c * HAND)})
	end
	return o.knife
end

local seen = setmetatable({}, {__mode = "k"}) -- character -> {n = swings so far, t0, kind}
function B.Pose(o, char, ground)
	local n = char:GetAttribute("MeleeSwing") or 0
	local s = seen[char]
	if not s then s = {n = n}; seen[char] = s end
	if n ~= s.n then s.n = n; s.t0 = os.clock(); s.kind = char:GetAttribute("MeleeKind") or "Player" end
	local t = s.t0 and os.clock() - s.t0
	if not t or t > Melee.Swings[s.kind].Length or not o.joints then
		s.t0 = nil
		if o.knifeOut then o.knifeOut = false; for _, e in ipairs(o.knife or {}) do e[1].CFrame = FAR end end
		return
	end
	local knife = s.kind == "Player"
	local body = CF(o.joints.neck) * ground.Rotation
	local right, front, up = ground.RightVector, ground.LookVector, ground.UpVector
	local leftKey = handAt(o, "LHold") and "Hold" or "Support"
	local left = handAt(o, "L" .. leftKey)

	-- the gun and the hands on it
	if #o.gunList > 0 and o.gunCF then
		local move = between(GUNS[s.kind], t)
		if knife and ground:PointToObjectSpace(o.joints.neck).Y < 1.6 then -- lying down: aside, not into the floor
			move = CF():Lerp(CF(0.3, 0.05, 0.25) * deg(0, -25, 0), math.clamp(-move.Position.Y / 0.38, 0, 1))
		end
		local pivot = CF(o.gunCF.Position) * ground.Rotation
		local shift = pivot * move * pivot:Inverse()
		local grip = handAt(o, "Grip")
		o.gunCF = shift * o.gunCF
		for _, e in ipairs(o.gunList) do e[1].CFrame = o.gunCF * e[2] end
		if grip then arm(o, 1, "Grip", shift * grip, right * 0.55 - up - front * 0.1, up + front * 0.3) end
		if left then
			left = shift * left
			if not knife then arm(o, -1, leftKey, left, right * -0.55 - up - front * 0.1, up + front * 0.3) end
		end
	end
	if knife and left then
		local at, tip = between(STAB, math.max(t, STAB[1][1]))
		local place = body * (at * TALL)
		local toward = place - o.joints[-1].shoulder -- the fist carries on in line with the forearm, more or less
		local along = (toward - up * toward:Dot(up) * 0.6 + right * 0.9).Unit
		local fist = CFrame.fromMatrix(place, up:Cross(-along).Unit, up, -along) * deg(0, 0, -tip)
		local on = ease(t / STAB[1][1]) * (1 - ease((t - STAB[#STAB][1]) / (HOME - STAB[#STAB][1])))
		local out = t > 0.06 and t < 0.7
		local cf = arm(o, -1, out and "Hold" or leftKey, left:Lerp(fist, on), right * -0.8 - up * 0.45, up + front * 0.3)
		if out then
			for _, e in ipairs(knifeParts(o)) do e[1].CFrame = cf * Melee.GRIP * e[2] end
			o.knifeOut = true
		elseif o.knifeOut then
			o.knifeOut = false
			for _, e in ipairs(o.knife or {}) do e[1].CFrame = FAR end
		end
	end
	workspace:BulkMoveTo(o.parts, o.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
return B

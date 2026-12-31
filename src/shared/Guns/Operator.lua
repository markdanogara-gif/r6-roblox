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
local Config = require(script.Parent:WaitForChild("Config"))
local fieldGear = require(script.Parent:WaitForChild("FieldGear"))
local O = {}
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
-- How big he is: the pieces were modelled 5.3 studs tall and slim. They are drawn TALL times that and much thicker, for somebody in a
-- plate carrier, helmet and full kit. Your own eyes stay at 4.7 studs (BodyMotion), so the others' heads come up about 0.2 past them:
-- they look big next to you, and the crosshair still rests on the lower half of the head.
local TALL = 1.04
O.TALL = TALL
local THICK = { -- how much wider and deeper each piece is drawn; Head and Boot the same all ways
	Chest = V(1.24, TALL, 1.26), Pelvis = V(1.22, TALL, 1.24), Head = V(1.14, 1.12, 1.14), UpperArm = V(1.28, TALL, 1.28), Forearm = V(1.24, TALL, 1.24),
	Thigh = V(1.27, TALL, 1.27), Shin = V(1.24, TALL, 1.24), Boot = V(1.18, 1.14, 1.15),
}
-- joints, in studs; bone lengths as in tools/models/operators.py
local HIP, WAIST, NECK, SHOULDER, LEG = 2.72 * TALL, V(0, 0.28, 0) * TALL, V(0, 1.30, 0) * TALL, V(0.60 * 1.17, 1.06 * TALL, 0.02), V(0.26 * 1.17, -0.06, 0)
local UP, FORE, THIGH, SHIN, ANKLE = 0.92 * TALL, 0.82 * TALL, 1.24 * TALL, 1.08 * TALL, 0.30 * 1.14
local GUN = 0.8 -- the guns are made large for first person
local HAND = 0.95 -- and so are the hands
O.HEIGHT = 5.3 * TALL
O.UP, O.FORE, O.HAND = UP, FORE, HAND
local SIDES = {1, -1}
local FLIP = {[1] = "", [-1] = "L"}
local HOLD = { -- where the grip is from the chest, and how far along the gun the other hand holds it
	Ridgeback = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.18), pose = "Support"},
	M4 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.15), pose = "Support"},
	R4C = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.12), pose = "Support"},
	AK12 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.15, -1.18), pose = "Support"},
	F2 = {at = V(0.32, 0.84, -1.30), left = CF(-0.02, 0.13, -0.72), pose = "Support"},
	M590A1 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.08, -1.18), pose = "Support", right = CF(0, 0.02, 0.18) * ANG(math.rad(-8), 0, 0)},
	ITA12 = {at = V(0.32, 0.88, -1.15), left = CF(-0.02, 0.08, -1.06), pose = "Support"},
	TCSG12 = {at = V(0.34, 0.86, -1.02), left = CF(-0.02, 0.12, -1.18), pose = "Support"},
	P90 = {at=V(.32,.84,-1.05),left=CF(0,-.1,-.66),pose="Hold"},
	MP7 = {at=V(.32,.84,-1.05),left=CF(0,-.06,-.82),pose="Hold"},
	MP5 = {at=V(.32,.84,-1.12),left=CF(0,.095,-1.14),pose="Support"},
	VSN = {at=V(.32,.84,-1.12),left=CF(0,.095,-1.14),pose="Support"},
	L85 = {at=V(.33,.86,-1.18),left=CF(-.02,.06,-.86),pose="Support"}, AUG = {at=V(.33,.86,-1.18),left=CF(-.02,-.03,-.93),pose="Hold"},
	G36C = {at=V(.34,.86,-1.05),left=CF(-.02,.08,-.86),pose="Support"}, C416 = {at=V(.34,.86,-1.05),left=CF(-.02,.12,-.9),pose="Support"},
	SR25 = {at=V(.34,.86,-1.02),left=CF(-.02,.12,-1.14),pose="Support"}, M249 = {at=V(.34,.8,-1.02),left=CF(-.02,.02,-1.1),pose="Support"},
	UMP = {at=V(.32,.84,-1.08),left=CF(-.02,.06,-.82),pose="Support"}, EVO = {at=V(.32,.84,-1.08),left=CF(-.02,.08,-.86),pose="Support"},
	Vector = {at=V(.32,.84,-1.08),left=CF(-.02,.0,-.84),pose="Support"},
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
		p.Size *= scale
		table.insert(o.parts, p); o.at[key] = {i = #o.parts, off = CF(e.c * scale)}
	end
	for key, e in pairs(set) do add(key, e, THICK[key:gsub("^L(%u)", "%1"):gsub("%d+$", "")] or V(TALL, TALL, TALL)) end
	for _, key in ipairs({"Grip", "Support", "LSupport", "LHold", "LOpen"}) do add("Hand" .. key, hands[key], V(HAND, HAND, HAND)) end
	o.hands = hands
	O.SetGun(o, gunId, kit)
	o.model.Parent = parent
	return o
end
function O.SetGun(o, id, kit) -- kit = its attachments
	if o.gunId == id and o.kit == kit and (not o.gun or o.gun:GetAttribute("Skinned") or not Skin.Get(o.gun:GetAttribute("Look") or id)) then return end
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

-- ===== a body nobody sees: only its joints (Guns/Hitbox, on the server) =====
local WRISTS = {Grip = V(0.115, -0.16, 0.4), Support = V(0.14, -0.15, 0.28), LSupport = V(-0.14, -0.15, 0.28), LHold = V(-0.115, -0.16, 0.4), LOpen = V(0,0,.04)} -- as in Guns/Arms
function O.Bare()
	local hands = {}
	for key, w in pairs(WRISTS) do hands[key] = {w = w} end
	return {parts = {}, cfs = {}, at = {}, gunList = {}, hands = hands}
end
function O.BareGun(o, id, kit)
	o.gun = id ~= nil and Models.Specs[id] ~= nil; o.gunId = id
	o.spec = o.gun and Models.Attach.SpecOf(id, kit) or nil
end
function O.Fade(o, x)
	for _, p in ipairs(o.parts) do p.Transparency = if p.Name == "Glass" then math.max(x, 0.62) else x end
	for _, e in ipairs(o.gunList) do e[1].Transparency = x end
end

-- where the middle of the head goes in each stance: up from the floor, and out in front. The same numbers as STANCE in
-- MechanicsServer (what bullets hit) and EYE in FPControls (what you see from), so heads are where the crosshair looks.
local EYE = {crouch = {2.65, 0.6}, prone = {1.25, 1.1}}
local LEAN_OUT = 1.2
local HEADMID = 0.47 * TALL -- from the neck
local function ss(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

local FAR = CF(0, -5000, 0)
local LEGS = {Pelvis = true, Pelvis2 = true, Pelvis3 = true, Pelvis4 = true, Thigh = true, Shin = true, Boot = true, LThigh = true, LShin = true, LBoot = true}
local function put(o, key, cf) -- (o.legsOnly: your own body seen from your own eyes, on a rope)
	local a = o.at[key]
	if a then o.cfs[a.i] = cf and (not o.legsOnly or LEGS[key]) and cf * a.off or FAR end
end
-- the Chest of one operator is in two pieces: everything whose name starts with the key moves with it
local function putAll(o, key, cf)
	if o.gear and (key=="Head" or key=="Chest") then
		for _,piece in o.gear do
			if piece[2]==key then o.cfs[piece[4]]=cf*piece[3] end
		end
		if key=="Head" then cf=nil end -- his kit has a head of its own
	end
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

-- ===== steps =====
-- Crouched and crawling, a foot that's down stays where it is on the floor while the body goes over it: STEP is how far that is
-- (studs a step), so the steps come as fast as he moves. GROUNDED = the part of the time each foot is down.
local STEP, GROUNDED = {crouch = 2.2, prone = 1.3}, 0.6
function O.Pace(crouch, prone) -- how much s.phase grows for every stud he moves
	local low = ss(prone or 0)
	return 0.95 + (math.pi / STEP.crouch - 0.95) * ss(crouch or 0) * (1 - low) + (math.pi / STEP.prone - 0.95) * low
end
-- where a foot is in its step: 1 = furthest ahead, -1 = furthest behind; and how far it's lifted, 0 to 1
local function stepAt(ph)
	local u = (ph / (2 * math.pi) + (1 + GROUNDED) / 2) % 1
	if u < GROUNDED then return 1 - 2 * u / GROUNDED, 0 end
	local k = (u - GROUNDED) / (1 - GROUNDED)
	return -1 + 2 * ss(k), math.sin(math.pi * k)
end

-- Somebody else's body arrives a few times a second, not every frame (measured: still for four frames, then most of a stud at once).
-- In between it goes on at its own speed, and is drawn gently to where it really is.
local function steady(a, cf, off, dt)
	local to = cf.Position
	if off or not a.at or (a.at - to).Magnitude > 4 then a.at = to; a.turn = cf.Rotation; return cf end
	local p = a.at + V(a.vel.X, 0, a.vel.Z) * dt
	local gap = p - to
	gap = V(gap.X, 0, gap.Z) * math.exp(-9 * dt) + V(0, gap.Y * math.exp(-16 * dt), 0)
	if gap.Magnitude > 1.2 then gap = gap.Unit * 1.2 end
	a.at = to + gap
	a.turn = a.turn:Lerp(cf.Rotation, 1 - math.exp(-20 * dt))
	return CF(a.at) * a.turn
end

-- how somebody is standing and moving, a moment on: a = {phase, ...} keeps it. The same on the server (what bullets hit) and on
-- everyone's screen; on a screen the step he's in follows the server's (attribute Gait).
local VaultMotion
function O.Advance(a, char, root, hum, dt)
	a.vel = root.AssemblyLinearVelocity
	-- how far into a crouch or prone, and the lean: paced like the view of whoever is doing it (FPControls)
	local stance = char:GetAttribute("Stance")
	local function go(v, to, time) return v + math.clamp(to - v, -dt / time, dt / time) end
	a.crouch = go(a.crouch or 0, stance == "Crouch" and 1 or 0, 0.3)
	a.prone = go(a.prone or 0, stance == "Prone" and 1 or 0, 0.65)
	-- the floor under the feet; HipHeight is lower when crouched
	local legs = hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0 -- an old six-part body (the targets) stands on its legs, not on HipHeight
	a.hip = (a.hip or hum.HipHeight) + (hum.HipHeight - (a.hip or hum.HipHeight)) * (1 - math.exp(-14 * dt)) -- (the body takes a moment to follow it)
	local at = root.CFrame
	if a.follow then at = steady(a, at, root.Anchored or char:GetAttribute("Rope") ~= nil, dt) end
	a.ground = at * CF(0, -root.Size.Y / 2 - a.hip - legs, 0)
	local move = root.CFrame:VectorToObjectSpace(V(a.vel.X, 0, a.vel.Z))
	a.move = (a.move or Vector3.zero):Lerp(move, 1 - math.exp(-12 * dt))
	a.phase += dt * math.min(a.move.Magnitude, 20) * O.Pace(a.crouch, a.prone)
	if a.follow then
		local g = char:GetAttribute("Gait")
		if g and g ~= a.gait then a.gait = g; a.off = (g - a.phase + math.pi) % (2 * math.pi) - math.pi end
		if a.off then local k = a.off * (1 - math.exp(-6 * dt)); a.phase += k; a.off -= k end
	end
	a.work = go(a.work or 0, (char:GetAttribute("DefuserWork") or char:GetAttribute("Reviving")) and 1 or 0, 0.45) -- down on a knee over the defuser, or a teammate
	a.hurt = go(a.hurt or 0, char:GetAttribute("Downed") and (char:GetAttribute("Holding") and 1 or 0.6) or 0, 0.5) -- down: a hand on the wound
	O.OnRope(a, char, root, go, dt)
	local lean = a.lean or {x = 0, v = 0}; a.lean = lean -- (the same spring as the view)
	local w = 21
	local d = lean.x - (char:GetAttribute("Lean") or 0)
	local t, e = (lean.v + w * d) * dt, math.exp(-w * dt)
	lean.v = (lean.v - w * t) * e; lean.x += (d + t) * e - d
end
-- ===== on a rope =====
-- The character's attributes say so: Rope = "Wall" (feet on it), "Kick" (swinging in through a window), "Heel" (from upside down over
-- the roof's edge, a heel hooked on it), RopeN = the wall's normal, RopeD = how far along it the wall is and RopeTop = the height of
-- the roof (RappelServer). The speed comes from how the body moves: a rope carries it, not physics.
local WALL_STEP, RUN_STEP = 1.15, 2.6 -- studs a step: walking on the wall, running along it
function O.RopeStride(speed, run) return WALL_STEP + (RUN_STEP - WALL_STEP) * run end
O.HEEL = 1.35 -- seconds from hanging upside down to standing on the roof
function O.OnRope(a, char, root, go, dt)
	local way = char:GetAttribute("Rope")
	if way == "Heel" then
		a.heel = math.min(1, (a.heel or 0) + dt / O.HEEL)
		if not a.edge then
			local n, p = char:GetAttribute("RopeN"), root.Position
			p += n * (char:GetAttribute("RopeD") - p:Dot(n))
			a.edge = V(p.X, char:GetAttribute("RopeTop") or p.Y + 1, p.Z)
		end
	elseif a.heel then a.heel, a.edge = nil, nil; if not way then a.land = 1 end end
	if a.kick and a.kick > 0.6 and not way then a.land = 1 end -- off the swing and onto his feet: the knees give
	a.rope = go(a.rope or 0, way and 1 or 0, 0.2)
	a.kick = go(a.kick or 0, way == "Kick" and 1 or 0, 0.16)
	a.land = math.max(0, (a.land or 0) - dt / 0.4)
	if not way then a.ropeAt = nil; return end
	local at = root.Position
	local v = a.ropeAt and dt > 0 and (at - a.ropeAt) / dt or Vector3.zero
	a.ropeAt = at
	if v.Magnitude > 60 then v = Vector3.zero end
	a.ropeV = (a.ropeV or Vector3.zero):Lerp(v, 1 - math.exp(-10 * dt))
	a.wallN, a.wallD = char:GetAttribute("RopeN"), char:GetAttribute("RopeD")
	a.vel = a.ropeV
	a.move = Vector3.zero
	local speed = a.ropeV.Magnitude
	a.ropeRun = ss((math.abs(a.ropeV:Dot(root.CFrame.RightVector)) - 6.5) / 4)
	if way == "Wall" then a.phase += dt * math.min(speed, 20) * math.pi / O.RopeStride(speed, a.ropeRun) end
end
function O.EdgeHand(edge, n) -- where the left hand goes on it
	local at = edge - (-n):Cross(Vector3.yAxis) * 0.95 - n * 0.2 + V(0, 0.14, 0)
	return CFrame.lookAt(at, at - n) * ANG(math.rad(-12), 0, 0)
end
function O.Kit(o, id) -- what that operator wears on top of his side's outfit
	if not id or not o.who or o.gear or o.legsOnly then return end -- (no who: only the pose, which is what the server aims its hits at)
	local look = Skin.Suits[id] and o.who .. "@" .. id
	if look and not o.suited then -- his own uniform, once it's painted
		o.suited = true
		Skin.OnReady(look, function()
			for key, e in Skin.Get(look) or {} do
				local at = o.at[key]
				if at and o.parts[at.i] then o.parts[at.i].TextureContent = e.part.TextureContent end
			end
		end)
	end
	local gear = fieldGear(o.model, id, THICK)
	if not gear then return end -- still being built: asked again the next time he's drawn
	o.gear = gear
	for _, piece in gear do
		table.insert(o.parts, piece[1])
		piece[4] = #o.parts
	end
end
-- everything Pose needs for how he is this moment -> where his feet are, the pose (replays keep these: OperatorClient)
function O.State(a, char, held)
	VaultMotion = VaultMotion or require(script.Parent:WaitForChild("VaultMotion"))
	local at, low = VaultMotion.Body(char, a.ground, a.crouch)
	local rope
	if a.rope and a.rope > 0 and a.wallN then rope = {k = ss(a.rope), kick = ss(a.kick), v = a.ropeV or Vector3.zero, run = a.ropeRun or 0, n = a.wallN, d = a.wallD, heel = a.heel, edge = a.edge} end
	if rope and rope.heel then rope.k *= 1 - ss((rope.heel - 0.72) / 0.2); rope.run = 0 end
	if a.land and a.land > 0 then low = math.max(low, 0.6 * math.sin(math.pi * math.min(1, a.land * 1.15))) end
	local bow = ss(a.work or 0); low = math.max(low, bow)
	local flip = char:GetAttribute("GunFlip")
	return at, {flip = flip and Config.FlipPhase(Config.Guns.F2, workspace:GetServerTimeNow()-flip) or 0, rise = char:GetAttribute("GunRise") or 0, hurt = a.hurt, press = char:GetAttribute("Reviving") and bow or 0, bow = bow, move = a.move, phase = a.phase, crouch = low, prone = a.prone, lean = a.lean.x, held = held, rope = rope}
end
function O.Stand(o, a, char, held)
	O.Kit(o, char:GetAttribute("OperatorReady"))
	local at, s = O.State(a, char, held)
	O.Pose(o, at, s)
	return at
end

-- s.held = {[1] = CFrame, [-1] = CFrame}, where the hands go on something that isn't a gun
-- s.move = velocity in the operator's own space, s.phase = steps taken (radians), s.crouch / s.prone = 0 to 1, how far into it,
-- s.hurt = 0 to 1, lying wounded: the left hand goes to the belly and he rolls onto that side,
-- s.flip = 0 to 1, his gun turning right round in his hand until it points at his face (the F2's trial),
-- s.press = 0 to 1, both hands down on somebody lying in front of him,
-- s.carry = CFrame, how the gun is held from the middle of the chest instead of ready to fire; s.free = CFrame, where the left hand
-- goes from the chest when it isn't on the gun (both: the match loading screen, Lineup),
-- s.bow = 0 to 1, bent right over something on the floor, s.lean = -1 to 1, s.aim = look up/down in radians
function O.Pose(o, ground, s)
	local speed = V(s.move.X, 0, s.move.Z).Magnitude
	local lean = s.lean or 0
	local low = ss(s.prone or 0)
	local crouch = ss(s.crouch or 0) * (1 - low)
	local bow = (s.bow or 0) * (1 - low)
	local hurt = ss(s.hurt or 0) * low
	local walk = math.clamp(speed / (6 - 3.5 * crouch - 4 * low), 0, 1)
	local sneak, crawl = walk * crouch, walk * low -- how much of a crouch-walk or a crawl it is
	local ahead = s.move.Z > 0.5 and speed > 0.1 and s.move.Z > 0.5 * speed and -1 or 1 -- backwards the same steps run the other way
	local sin, cos = math.sin(s.phase), math.cos(s.phase) -- sin: the right leg is ahead; cos: it's the one in the air
	local between = math.sin(math.pi * low) -- half way down: on his knees, tipping forward
	local hipY = HIP - 0.07 - 1.5 * crouch - 0.75 * between - math.abs(math.sin(s.phase)) * 0.07 * walk * (1 - low)
	local body = ground
	if low > 0 then body = ground * CF(0, 0.45 * low, 3.6 * TALL * low) * ANG(-math.rad(86) * low, 0, 0) end
	local blade = o.gun and o.gunId ~= "Warden" and math.rad(-30) * (1 - low) or 0 -- left shoulder forward behind a rifle
	local function upper(pelvisAt)
		local pelvis = body * CF(pelvisAt) * ANG(-0.05 - 0.48 * crouch - 0.22 * bow - 0.10 * walk * (1 - low) - 0.14 * sneak - 0.35 * between, blade * 0.45 + 0.17 * sin * ahead * sneak - 0.16 * cos * crawl,
			0.05 * sin * walk * (1 - low) + 0.06 * cos * sneak + 0.13 * sin * crawl - lean * 0.12)
			* ANG(0, -0.32 * hurt, 0)
		local chest = pelvis * CF(WAIST) * ANG(-0.05 - 0.22 * crouch - 0.38 * bow - 0.06 * sneak + 0.3 * low + (s.aim or 0) * 0.5, blade * 0.55 - 0.13 * sin * ahead * sneak + 0.24 * cos * crawl,
			-lean * 0.42 + 0.03 * sin * walk * (1 - low) - 0.05 * cos * sneak - 0.22 * sin * crawl)
		local facing = body.Rotation * ANG((s.aim or 0) * 0.6 - 0.6 * bow + math.rad(76) * low - 0.03, 0, -lean * 0.3 + (o.gun and -0.07 * (1 - low) or 0))
		return pelvis, chest, CF((chest * CF(NECK)).Position) * facing
	end
	local hipAt = V(0, hipY, 0.10 * crouch)
	local pelvis, chest, head = upper(hipAt)
	-- slide the hips so the head ends up where the stance and the lean say
	local rope = s.rope
	local at = ground:PointToObjectSpace(head * V(0, HEADMID, 0))
	local want = V(at.X, at.Y, at.Z):Lerp(V(0, EYE.crouch[1], -EYE.crouch[2]), crouch):Lerp(V(0, EYE.prone[1], -EYE.prone[2]), low):Lerp(V(0, 2.33, -1.02), bow)
	want = V(want.X * (1 - math.abs(lean)) + LEAN_OUT * lean, want.Y - 0.1 * math.abs(lean), want.Z)
	-- up over the leg he stands on, down as the feet change over, and across onto that leg. The head goes along with a little of it
	local bob = V(0.07 * cos * sneak + 0.05 * sin * crawl, (0.5 - cos * cos) * 0.09 * sneak + (0.5 - cos * cos) * 0.05 * crawl, 0)
	pelvis, chest, head = upper(hipAt + body:VectorToObjectSpace(ground:VectorToWorldSpace(want - at - bob)))
	local wall -- on a rope: {up along the wall, sideways, which way he's going on it}
	if rope then
		local up = body.UpVector; up = (up - rope.n * up:Dot(rope.n)).Unit
		local side = body.RightVector; side = (side - rope.n * side:Dot(rope.n)).Unit
		local v = rope.v - rope.n * rope.v:Dot(rope.n)
		local fast = v.Magnitude
		wall = {up = up, side = side, go = fast > 0.3 and v.Unit or up, amount = math.clamp(fast / 3, 0, 1) * (1 - rope.kick) * rope.k}
		-- sitting in the harness the hips fold and hang out from the wall; running along it they turn into the run, and swinging in he leans right back
		local turn = -math.clamp(v:Dot(side) / 9, -1, 1) * 0.65 * rope.run * rope.k * (1 - rope.kick)
		local give = V(0, -0.05 * rope.k - 0.06 * math.abs(cos) * wall.amount, 0.12 * rope.k * (1 - rope.kick))
		pelvis = pelvis * CF(give) * ANG(0.30 * rope.k + 0.28 * rope.kick, turn, turn * 0.25 + 0.05 * sin * wall.amount)
		chest = CF((pelvis * CF(WAIST)).Position) * chest.Rotation * ANG(0.10 * rope.kick, turn * 0.45, 0)
		head = CF((chest * CF(NECK)).Position) * head.Rotation
	end
	putAll(o, "Pelvis", pelvis); putAll(o, "Chest", chest); putAll(o, "Head", head)
	local j = {pelvis = pelvis, chest = chest, neck = head.Position, head = head * V(0, HEADMID, 0), [1] = {}, [-1] = {}} -- where every joint is (Fall)
	o.joints = j

	-- legs
	local front, right, up = body.LookVector, body.RightVector, body.UpVector
	local way = speed > 0.1 and V(s.move.X, 0, s.move.Z).Unit or V(0, 0, -1)
	local stride = math.clamp(speed * 0.085, 0, 0.85) * (1 - 0.35 * crouch) * (1 - low)
	local kneel = crouch * (1 - walk) + between
	local stepping = math.clamp(speed / 1.2, 0, 1)
	for _, side in ipairs(SIDES) do
		local ph = s.phase + (side > 0 and 0 or math.pi)
		local hip = (pelvis * CF(LEG * V(side, 1, 1))).Position
		local x, y, z = side * 0.40, ANKLE, side * 0.18 * (o.gun and 1 or 0.3) -- stance: right foot a little back
		z += (side > 0 and 0.42 or -0.40) * crouch * (1 - walk) + 0.12 * crouch
		local along, up01 = stepAt(low > 0.5 and ph * ahead or ph)
		local lift = math.max(0, math.cos(ph)) * 0.42 * walk * (1 - crouch) + up01 * 0.34 * sneak
		local swing = math.sin(ph) * stride * (1 - crouch) + along * STEP.crouch * GROUNDED * stepping * crouch * (1 - low)
		if crouch > 0 and along < -0.3 then lift += (-0.3 - along) * 0.32 * sneak end -- the heel comes up before the foot does
		local foot = V(x, y + lift, z * (1 - walk) + 0.12 * crouch) + way * swing
		local pole = front + right * side * 0.18 - (side > 0 and up * 0.9 * kneel or V(0, 0, 0)) -- crouched still: down on the right knee
		local toes = -math.max(0, -math.sin(ph)) * 0.5 * walk * (1 - crouch) - math.max(0, -0.1 - along) * 0.75 * sneak - (side > 0 and 0.7 * kneel or 0)
		if low > 0 then
			-- lying: legs apart, and crawling pulls the knees up in turn
			local drawn = (along + 1) / 2 -- the knee comes up along the floor beside him, then pushes him on
			foot = foot:Lerp(V(side * (0.60 + 0.42 * drawn * crawl), 0.36 + (body:PointToObjectSpace(hip).Y - 2.5 * TALL + STEP.prone * GROUNDED * 2 * drawn) * crawl, 0.1 + (0.1 * up01 - 0.06) * crawl), low); toes = toes * (1 - low) - 0.9 * low
			pole = pole * (1 - 0.95 * crawl) + right * side * (0.6 + 1.6 * crawl) * low
		end
		local target, kneeFront, bootTurn = body * foot, front, body.Rotation * ANG(toes, -side * (0.14 + 0.35 * crawl), 0)
		if rope then
			-- soles flat on the wall, a shoulder's width apart, stepping the way he goes; running along it the toes point into the run
			local run = rope.run
			local a, off = stepAt(ph)
			local reach = math.min(O.RopeStride(0, run) * GROUNDED, 1.0) * wall.amount
			local down = 0.64 - 0.2 * run
			local on = hip - rope.n * (hip:Dot(rope.n) - rope.d - ANKLE - 0.02 - off * (0.3 + 0.25 * run) * wall.amount)
				- wall.up * (down - (side > 0 and 0.16 or 0) * (1 - run)) + wall.side * side * 0.16 * (1 - run) + wall.go * a * reach
			local along = wall.side * math.clamp(rope.v:Dot(wall.side) / 6, -1, 1) * 1.2 * run + wall.up + wall.side * side * 0.18 * (1 - run)
			local sole = CFrame.fromMatrix(Vector3.zero, along:Cross(rope.n).Unit, rope.n, -along.Unit) * ANG(-0.55 * math.max(0, -0.2 - a) * wall.amount, 0, 0)
			-- the kick: both legs out in front, soles first, heels a little above the hips
			local fly = hip + front * 2.13 + up * 0.22 + right * side * 0.06
			on = on:Lerp(fly, rope.kick)
			sole = sole:Lerp(CFrame.fromMatrix(Vector3.zero, right, -front, -up) * ANG(-0.25, 0, 0), rope.kick)
			target = target:Lerp(on, rope.k); bootTurn = bootTurn:Lerp(sole, rope.k)
			pole = pole:Lerp(up * 1.1 + front * 0.35 + right * side * 0.35 * (1 - rope.kick) + wall.side * side * 0.1, rope.k)
			kneeFront = front:Lerp(up, 0.75 * rope.k)
			if rope.heel then -- over the roof's edge: the left heel hooks it and stays there, the right leg comes round over the top and lands
				local h, n, t = rope.heel, rope.n, (-rope.n):Cross(Vector3.yAxis)
				local e = rope.edge + V(0, ANKLE, 0)
				local w = ss(h / 0.16) * (1 - ss((h - 0.8) / 0.2))
				local spot = e + t * 1.15 - n * 0.25
				if side > 0 then
					local u = ss((h - 0.18) / 0.54)
					local from, over, to = e + t * 0.5 + n * 0.75 - V(0, 0.4, 0), e + t * 2.1 + n * 0.2 + V(0, 2.4, 0), e + t * 0.45 - n * 1.5
					spot = from:Lerp(over, u):Lerp(over:Lerp(to, u), u)
				end
				target = target:Lerp(spot, w)
				bootTurn = bootTurn:Lerp(CFrame.lookAt(Vector3.zero, -n + t * 0.35), w * (side < 0 and 1 or ss((h - 0.3) / 0.4)))
				pole = pole:Lerp(up * 0.2 - n * 0.6 + V(0, 1, 0), w); kneeFront = kneeFront:Lerp(-n + V(0, 0.4, 0), w)
			end
		end
		local knee, ankle = bend(hip, target, THIGH, SHIN, pole)
		if side > 0 and kneel > 0 and not rope then -- the knee he's down on rests on the floor, not in it
			for _ = 1, 6 do
				local deep = 0.3 - ground:PointToObjectSpace(knee).Y
				if deep <= 0 then break end
				pole += up * (0.12 + deep * 0.5)
				knee, ankle = bend(hip, target, THIGH, SHIN, pole)
			end
		end
		put(o, FLIP[side] .. "Thigh", bone(hip, knee, kneeFront)); put(o, FLIP[side] .. "Shin", bone(knee, ankle, kneeFront))
		local boot = CF(ankle) * bootTurn
		put(o, FLIP[side] .. "Boot", boot)
		j[side].hip, j[side].knee, j[side].ankle, j[side].toe = hip, knee, ankle, boot * Ragdoll.TOE
	end

	-- the gun, then both hands on it
	local hold = o.gun and HOLD[o.gunId]
	local spec = hold and o.spec
	local hands = {}
	if hold then
		local base = CF(chest.Position) * body.Rotation * ANG((s.aim or 0) + math.rad(86) * low, 0, -lean * 0.42)
		local run = math.max(math.clamp((speed - 11) / 5, 0, 1) * (1 - low), rope and rope.k * math.max(rope.run, rope.kick) or 0) -- sprinting: across the chest
		local g = base * CF((hold.at * V(1.08, TALL, 1.12)):Lerp(V(0.3, 0.42, -2.15), low) + V(-0.02, -0.12 * run - 0.25 * between, 0.12 * run)) * ANG(-0.55 * run - 0.05 - 0.4 * between, 0.75 * run + 0.03, 0.25 * run)
		-- it's held by moving shoulders: it sinks and rolls a little with every step, and crawling it's pulled along from elbow to elbow
		if sneak > 0 then g = g * CF(-0.03 * cos * sneak, (-0.05 - 0.035 * (0.5 - cos * cos)) * sneak, 0.03 * sin * sneak) * ANG((-0.05 + 0.02 * math.sin(2 * s.phase)) * sneak, 0.035 * sin * sneak, 0.05 * cos * sneak) end
		if crawl > 0 then g = g * CF(-0.05 * sin * crawl, 0.03 * cos * cos * crawl, 0.16 * sin * ahead * crawl) * ANG(-0.03 * crawl, -0.2 * sin * crawl, (0.3 + 0.16 * cos) * crawl) end
		if s.carry then g = base * s.carry end
		local neutral = g
		local turned = s.flip or 0
		local rise = s.rise or 0
		if rise > 0 then
			local pivot = CF((hold.right or spec.RightHand).Position * GUN)
			g = g * pivot * ANG(math.rad(38)*rise^2,0,0) * pivot:Inverse()
		end
		if turned > 0 then -- over the top about the hand on the grip, until the barrel is in his face
			local grip = CF((hold.right or spec.RightHand).Position * GUN)
			local over = body.Rotation * ANG(math.rad(180), 0, 0)
			local face = j.head + front * 0.78
			g = (g * grip):Lerp(CF(face - over * (spec.Muzzle * GUN)) * over * grip, turned) * grip:Inverse()
		end
		o.gunCF = g
		for _, e in ipairs(o.gunList) do e[1].CFrame = g * e[2] end
		local function on(cf) return g * CF(cf.Position * GUN) * cf.Rotation end
		hands[1] = {"Grip", on(hold.right or spec.RightHand)}
		hands[-1] = {hold.pose, on(hold.left or spec.LeftHand)}
		if turned > 0 or rise > .24 then
			local support = hold.left or spec.LeftHand
			local rest = neutral * CF(support.Position*GUN) * support.Rotation
			local hand,opened = Config.SupportSlip(hands[-1][2],rest,rise,turned,GUN)
			hands[-1] = {opened and "Open" or hold.pose,hand}
		end
	elseif s.held then -- both hands on a gadget (GadgetBodies)
		for _, side in ipairs(SIDES) do hands[side] = {"Hold", s.held[side]} end
	else
		for _, side in ipairs(SIDES) do
			local wave = math.sin(s.phase + (side > 0 and math.pi or 0)) * 0.4 * walk
			local waist = body:PointToObjectSpace(pelvis.Position)
			local at = body * CF(waist + V(side * 0.96, -0.12, -0.18 - wave):Lerp(V(side * 0.84, 2.1 + (side > 0 and 0.35 * sin * crawl * hurt or 0), -0.1), low)) * ANG(math.rad(-80), 0, 0)
			if hurt > 0 and side < 0 then at = at:Lerp(chest * CF(-0.05, 0.13, -0.53) * ANG(math.rad(-80), 0, math.rad(70)), hurt) end
			if (s.press or 0) > 0 then at = at:Lerp(ground * CF(side * 0.2, 0.8, -1.55) * ANG(math.rad(-35), side * math.rad(20), 0), s.press) end
			hands[side] = {"Hold", at}
		end
	end
	if s.free then hands[-1] = {"Hold", chest * s.free} end
	if rope and rope.heel then -- the left hand off the gun and onto the edge, pushing
		local w = ss((rope.heel - 0.12) / 0.2) * (1 - ss((rope.heel - 0.72) / 0.16))
		if w > 0 then hands[-1] = {"Hold", hands[-1][2]:Lerp(O.EdgeHand(rope.edge, rope.n), w)} end
	end
	for _, key in ipairs({"Grip", "Support", "LSupport", "LHold", "LOpen"}) do put(o, "Hand" .. key, nil) end
	for _, side in ipairs(SIDES) do
		local pose, cf = hands[side][1], hands[side][2]
		if side > 0 and pose == "Hold" then pose = "Grip" end
		local e = o.hands[FLIP[side] .. pose]
		local shoulder = (chest * CF(SHOULDER * V(side, 1, 1))).Position
		local wrist = cf * (e.w * HAND)
		local elbow, tip = bend(shoulder, wrist, UP, FORE, pose == "Hold" and not hold and not s.held and right * side * 0.4 - front or right * side * (0.55 + 0.3 * crawl) - up * (1 - 0.5 * crawl) + front * (0.5 * crawl - 0.1))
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
local SKELETON = {TALL = TALL, WAIST = WAIST, NECK = NECK, SHOULDER = SHOULDER, LEG = LEG, UP = UP, FORE = FORE, THIGH = THIGH, SHIN = SHIN, HEADMID = HEADMID}
local TOE_TILT = math.atan2(-Ragdoll.TOE.Y, -Ragdoll.TOE.Z)
function O.Fall(o, velocity, push, inTheHead, blast)
	local j = o.joints
	if not j then return end
	local f = Ragdoll.New(SKELETON, j, velocity, push, {head = inTheHead, blast = blast})
	if o.gunCF and #o.gunList > 0 then
		f.gun = Ragdoll.Gun(o.gunCF, math.max(0.5, -Models.Specs[o.gunId].Muzzle.Z * GUN - 0.1), velocity * 0.7 + push * (blast and 0.8 or 0.2))
	end
	for _, e in ipairs(o.knife or {}) do e[1].CFrame = FAR end -- (MeleeBody's)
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
	local j = o.joints -- (blood lands on the fallen too)
	j.pelvis, j.chest, j.neck, j.head = pelvis, chest, p.neck, p.head
	local front, out = pelvis.LookVector, chest.LookVector
	putAll(o, "Pelvis", pelvis); putAll(o, "Chest", chest)
	putAll(o, "Head", Ragdoll.Frame(p.neck, chest.RightVector, p.head - p.neck))
	for _, key in ipairs({"Grip", "Support", "LSupport", "LHold", "LOpen"}) do put(o, "Hand" .. key, nil) end
	for _, s in ipairs(SIDES) do
		local k = FLIP[s]
		local hip, knee, ankle = pelvis * (LEG * V(s, 1, 1)), p["kn" .. s], p["an" .. s]
		local toes = p["to" .. s] - ankle
		j[s].hip, j[s].knee, j[s].ankle, j[s].toe = hip, knee, ankle, p["to" .. s]
		put(o, k .. "Thigh", bone(hip, knee, front + pelvis.UpVector * 0.3)); put(o, k .. "Shin", bone(knee, ankle, toes + front * 0.2))
		local z = -toes.Unit
		local x = (knee - ankle):Cross(z)
		x = x.Magnitude > 1e-3 and x.Unit or pelvis.RightVector
		put(o, k .. "Boot", CFrame.fromMatrix(ankle, x, z:Cross(x), z) * ANG(TOE_TILT, 0, 0))
		local shoulder, elbow, wrist = chest * (SHOULDER * V(s, 1, 1)), p["el" .. s], p["wr" .. s]
		local fore = bone(elbow, wrist, out)
		j[s].shoulder, j[s].elbow, j[s].wrist = shoulder, elbow, wrist
		put(o, k .. "UpperArm", bone(shoulder, elbow, out)); put(o, k .. "Forearm", fore)
		local key = s > 0 and "Grip" or "LHold" -- a loose fist, in line with the arm
		local cf = CFrame.fromMatrix(wrist, fore.RightVector, fore.LookVector, fore.UpVector)
		put(o, "Hand" .. key, cf + (wrist - cf * (o.hands[key].w * HAND)))
	end
	workspace:BulkMoveTo(o.parts, o.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	return true
end
function O.Muzzle(o)
	local spec = o.gun and o.spec
	return spec and o.gunCF and o.gunCF * CF(spec.Muzzle * GUN)
end
return O

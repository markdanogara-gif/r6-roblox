-- How your own body moves the view and the gun: going between stances, the floor under you, and crouch-walking and
-- crawling. Only numbers in and out (FPControls puts them on the camera), so it can be tested without a game.
-- One of these per player: local body = BodyMotion.new(); then, every frame, before Roblox's camera reads the character:
--   body:Move(stance, dt)              -- body.y eye height, .nod .tip .push .b
--   body:Hip(base, stance, dt)         -- what HipHeight should be right now
--   body:Floor(measured, dt, jump)     -- the floor's height, without the bumps
--   body:Walk(stance, speed, dt, aim)  -- body.gait: .cam (x, y, z), .roll, .gun (CFrame)
local B = {}
B.__index = B
-- Eye height above the floor. Everyone's head sits at the same heights (MechanicsServer STANCE, Guns/Operator), so with the
-- view level the crosshair is on the heads of whoever is in the same stance.
B.EYE = {Stand = 4.7, Crouch = 2.65, Prone = 1.25}
B.DROP = {Stand = 0, Crouch = 1.0, Prone = 1.2} -- how much lower the root rides (MechanicsServer STANCE[*].drop)
B.MIN_HIP = 0.6                                 -- never lower: the Humanoid bounces along the floor under about 0.5

local function ss(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
B.ease = ss
-- a value that sets off gently, moves fast and settles without overshooting (critically damped spring)
local function glide(s, to, w, dt)
	local d = s.x - to
	local t = (s.v + w * d) * dt
	local e = math.exp(-w * dt)
	s.v = (s.v - w * t) * e; s.x = to + (d + t) * e
	return s.x
end
B.glide = glide

-- ===== how the view moves between stances =====
-- Down to a crouch is one smooth dip. Going prone takes longer and has weight: you drop to a knee, tip forward onto your
-- hands and land; getting up is a push and then a rise. nod / tip / push are the view's pitch, tilt and slide forward on the way.
local MOVES = {
	crouch = {time = 0.3, path = ss, nod = 1.2, tip = 0, push = 0, land = 0.5},
	down = {time = 0.62, path = function(u) return 0.35 * ss(u / 0.55) + 0.65 * ss((u - 0.28) / 0.72) end, nod = 5, tip = 2.5, push = 0.45, land = 1.5},
	up = {time = 0.7, path = function(u) return 0.4 * ss(u / 0.55) + 0.6 * ss((u - 0.3) / 0.7) end, nod = 3, tip = -2, push = 0.25, land = 0.3},
}
local CARRY = 11 -- changed your mind half way: how fast the old movement dies away (per second)

function B.new()
	local s = setmetatable({}, B)
	s:Reset()
	return s
end
function B:Reset() -- standing still (a new life)
	local E = B.EYE.Stand
	self.y, self.vy, self.from, self.to, self.stance, self.u, self.time, self.move = E, 0, E, E, "Stand", 1, 0.3, MOVES.crouch
	self.carry, self.age = 0, 0
	self.n, self.t, self.p = {x = 0, v = 0}, {x = 0, v = 0}, {x = 0, v = 0}
	self.nod, self.tip, self.push, self.b, self.bv = 0, 0, 0, 0, 0
	self.hip, self.floor = nil, nil
	self.phase, self.low, self.flat, self.go = 0, {x = 0, v = 0}, {x = 0, v = 0}, {x = 0, v = 0}
	self.gait = {cam = Vector3.zero, roll = 0, gun = CFrame.identity}
end

function B:Move(stance, dt)
	if self.stance ~= stance then
		local a, b = self.stance, stance
		self.move = b == "Prone" and MOVES.down or a == "Prone" and MOVES.up or MOVES.crouch
		self.from, self.to = self.y, B.EYE[b]
		-- turned round half way, or between crouched and prone: less far to go, so quicker
		self.time = self.move.time * math.clamp(math.abs(self.to - self.from) / (self.move == MOVES.crouch and 2.05 or 3.45), 0.55, 1)
		self.u, self.landed, self.stance = 0, false, b
		self.carry, self.age = self.vy, 0 -- a body doesn't stop dead: the speed it had runs out while the new move sets off
	end
	local m = self.move
	self.u = math.min(1, self.u + dt / self.time)
	self.age += dt
	local y = self.from + (self.to - self.from) * m.path(self.u) + self.carry * self.age * math.exp(-CARRY * self.age)
	if dt > 0 then self.vy = (y - self.y) / dt end
	self.y = y
	if self.u > 0.86 and not self.landed then self.landed = true; self.bv = -m.land end
	for _ = 1, 2 do -- a short springy settle when the weight lands
		self.bv += (-300 * self.b - 20 * self.bv) * dt / 2; self.b += self.bv * dt / 2
	end
	local s = math.sin(math.pi * self.u)
	self.nod = glide(self.n, -math.rad(m.nod) * s, 44, dt)
	self.tip = glide(self.t, math.rad(m.tip) * s, 44, dt)
	self.push = glide(self.p, m.push * s, 44, dt)
end

-- ===== the body underneath =====
-- The server lowers HipHeight for a crouch, but it says so a network trip late and all at once. So this player's own copy is
-- eased down (and up) from the moment the key is pressed.
local PULLDOWN = 150 -- how hard it speeds up and slows down: less than gravity (196), or the body can't keep up with it falling
function B:Hip(base, stance, dt)
	local to = math.max(B.MIN_HIP, base - B.DROP[stance])
	local h = self.hip
	if not h then h = {x = to, v = 0}; self.hip = h end
	local n = math.ceil(dt * 240)
	for _ = 1, n do
		local e = to - h.x
		local v = math.sign(e) * math.min(16 * math.abs(e), math.sqrt(1.2 * PULLDOWN * math.abs(e)))
		h.v += math.clamp(v - h.v, -PULLDOWN * dt / n, PULLDOWN * dt / n)
		h.x += h.v * dt / n
	end
	if math.abs(h.x - to) < 0.004 and math.abs(h.v) < 0.1 then h.x, h.v = to, 0 end
	return math.max(B.MIN_HIP, h.x), h.x == to
end
-- `measured` = where the floor would be if the body rode at exactly HipHeight. The body bobs a little around that while a
-- stance changes and steps up stairs in jerks, so the view follows it like this: no lag on a slope, no jerks. jump = go
-- straight there (vaults, ropes, coming back to life). looked = it was looked for with rays, which jumps from step to step.
local FOLLOW, LOOKED = 26, 13
function B:Floor(measured, dt, jump, looked)
	local f = self.floor
	if not f or jump or math.abs(f.x - measured) > 2.5 then self.floor = {x = measured, v = 0}; return measured end
	local n = math.ceil(dt * 150)
	local h = dt / n
	self.follow = looked and LOOKED or math.min(FOLLOW, (self.follow or FOLLOW) + 26 * dt)
	local w = self.follow
	for _ = 1, n do
		local e = measured - f.x
		f.v += w * w * 0.5 * e * h
		f.x += (f.v + 1.6 * w * e) * h
	end
	return f.x
end

-- ===== crouch-walking and crawling =====
-- Tied to the ground you cover, not to time: a footfall every STEP studs, an elbow pull every PULL. Slower means shorter
-- ones, as people do. It fades away when you stop. The view only slides and tilts, never turns, so your aim stays put.
local STEP, PULL = 2.7, 1.7
local CROUCH_V, CRAWL_V = 6.6, 3 -- the speeds those lengths are for (studs/s)
-- one step or pull as a wave from 1 (the weight comes down, quickly) to -1 (it rises again, slowly)
local function drop(p) return math.cos(p - 0.55 * math.sin(p)) end
function B:Walk(stance, speed, dt, aim, amount)
	local low = glide(self.low, stance == "Crouch" and 1 or 0, 14, dt)
	local flat = glide(self.flat, stance == "Prone" and 1 or 0, 10, dt)
	local go = glide(self.go, math.clamp(speed / 2.2, 0, 1), 11, dt)
	local long = flat > 0.5 and PULL * math.clamp(speed / CRAWL_V, 0.25, 1.6) ^ 0.4 or STEP * math.clamp(speed / CROUCH_V, 0.15, 1.6) ^ 0.45
	self.phase = (self.phase + math.min(speed, 20) * dt / long * math.pi) % (math.pi * 2) -- pi = one step: left at 0, right at pi
	amount = (amount or 1) * go
	local g = self.gait
	if amount < 1e-4 or low + flat < 1e-4 then g.cam, g.roll, g.gun = Vector3.zero, 0, CFrame.identity; return g end
	local p = self.phase
	local c, f = low * amount * (1 - 0.7 * aim), flat * amount * (1 - 0.7 * aim)
	-- crouched: the view glides, like slow walking upright (Mark). Only a hint of each foot landing is left
	local side, down = math.sin(p + 0.35), drop(2 * p)
	-- crawling: up and over the elbow that's planted, then the pull: slow back, quicker forward
	local pull, over = drop(2 * p + 0.6), math.sin(p + 0.2)
	g.cam = Vector3.new(0.012 * side * c + 0.075 * over * f, -0.01 * down * c + 0.04 * drop(2 * p + 2.2) * f - 0.02 * f, 0.075 * (1 + pull) * f)
	g.roll = -math.rad(0.08) * side * c - math.rad(1.5) * over * f
	-- the gun is carried by all that, a moment later and a bit further
	c, f = 0.25 * low * amount * (1 - 0.65 * aim), flat * amount * (1 - 0.65 * aim)
	local late, sink = math.sin(p - 0.45), drop(2 * p - 0.9)
	local lateF, pullF = math.sin(p - 0.5), drop(2 * p - 0.5)
	g.gun = CFrame.new(-0.035 * late * c - 0.05 * lateF * f, -0.026 * sink * c - 0.05 * f - 0.03 * pullF * f, 0.015 * down * c + 0.06 * pullF * f)
		* CFrame.Angles(math.rad(-0.7) * sink * c - math.rad(1.6) * pullF * f, math.rad(0.9) * late * c + math.rad(2.2) * lateF * f, math.rad(-1.6) * late * c - math.rad(4) * lateF * f)
	return g
end

return B

-- The vault: a hurdle. A gloved hand goes down on the ledge, the weight goes onto it, the body swings over low with the gun
-- pulled in out of the way, and drops onto its feet. Quick if you run at it, slower from standing, higher or through a window.
--   local v = VaultMotion.new()
--   v:Start(root.CFrame, points, fwd, {speed, room, floor, armed}) -- FPControls works out the points
--   v:Step(dt) -> v.at, v.vel while v.going; v.y v.nod v.roll for the view, v.gun (CFrame or nil), also a little after landing
--   v:Hand(view) -> pose, CFrame for the left hand, or nil
--   VaultMotion.Body(char, ground, crouch) -> the same three for drawing somebody else (OperatorClient)
local M = {}
M.__index = M
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local function ss(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

-- times in seconds
local T = {
	Plant = 0.26, Climb = 0.055, -- getting up there: at least this, and this much more per stud you go up
	Over = 0.2, OverSlow = 0.11, -- across: running flat out, and how much more from standing
	Down = 0.23, Drop = 0.035,   -- to your feet, and more per stud of fall
	Window = 1.12,               -- a gap you have to duck through
}
local RUN = 16 -- studs/s that count as flat out
-- where the gun goes: in against the right side, muzzle up and across
local GRIP = CF(0.42, -0.5, -0.85) -- (turned about the hand that holds it, not about your eyes)
local GUN = CF(0.18, -0.2, 0.22) * GRIP * ANG(rad(28), rad(30), rad(-14)) * GRIP:Inverse()
local FROM = V(0.02, -0.5, -1.2) -- the left hand on its way to and from the gun, from your eyes

function M.new() return setmetatable({t = 0, y = 0, nod = 0, roll = 0, b = 0, bv = 0}, M) end

-- a curve through points at given times that never swings past them; ends has the speeds at both ends
local function curve(t, x, from, to)
	local n, d, m = #t, {}, {}
	for i = 1, n - 1 do d[i] = (x[i + 1] - x[i]) / (t[i + 1] - t[i]) end
	local function cap(v, slope) return slope >= 0 and math.clamp(v, 0, 3 * slope) or math.clamp(v, 3 * slope, 0) end
	m[1], m[n] = cap(from, d[1]), cap(to, d[n - 1])
	for i = 2, n - 1 do m[i] = d[i - 1] * d[i] > 0 and 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]) or 0 end
	return function(now)
		if now <= t[1] then return x[1], m[1] elseif now >= t[n] then return x[n], m[n] end
		local i = 1
		while now > t[i + 1] do i += 1 end
		local h = t[i + 1] - t[i]
		local u = (now - t[i]) / h
		local a, b, p, q = x[i], x[i + 1], m[i] * h, m[i + 1] * h
		local c2, c3 = 3 * (b - a) - 2 * p - q, 2 * (a - b) + p + q
		return a + u * (p + u * (c2 + u * c3)), (p + u * (2 * c2 + 3 * u * c3)) / h
	end
end

-- pts: {where the root is, over the near edge, over the far edge, where it lands, ledge = top of the near edge}
function M:Start(root, pts, fwd, o)
	local A, B, C, D = pts[1], pts[2], pts[3], pts[4]
	local right = fwd:Cross(Vector3.yAxis)
	local function along(p) return (p - A):Dot(fwd) end
	local fast = math.clamp((o.speed or 0) / RUN, 0, 1)
	local duck = o.room < 4.5 and T.Window or 1
	local fall = math.max(0, C.Y - D.Y)
	local up = math.max(0, B.Y - A.Y)
	local near = math.max(0.05, along(B))
	local t1 = math.clamp(math.max(T.Plant * (1.2 - 0.2 * fast) + T.Climb * up, near / math.max(o.speed or 0, 7)), 0.2, 0.62) * duck
	local t2 = t1 + (T.Over + T.OverSlow * (1 - fast)) * duck * math.clamp((along(C) - near) / 1.3, 0.8, 1.35)
	local t3 = t2 + T.Down * (1.12 - 0.12 * fast) + T.Drop * math.max(0, fall - 1)
	self.t1, self.t2, self.t3, self.t, self.going = t1, t2, t3, 0, true
	local far = math.max(along(C), near + 0.3)
	local stop = math.max(along(D), far + 0.2)
	self.out = o.keep or 4 -- the speed you walk away with
	local times = {0, t1, t2, t3}
	self.px = curve(times, {0, near, far, stop}, math.max(0, o.speed or 0), self.out)
	self.py = curve({0, t1 * 0.45, t1, t2, t3}, {A.Y, A.Y + up * 0.14, B.Y, C.Y, D.Y}, 0, -- (you sink onto the hand first, then push)
		 D.Y < C.Y and -math.min(1.9 * fall / (t3 - t2), 11) or 0)
	self.side = (B - A):Dot(right)
	self.A, self.fwd, self.right, self.rot = A, fwd, right, CFrame.lookAt(Vector3.zero, fwd)
	self.armed = o.armed
	self.wrist = CFrame.lookAt(Vector3.zero, fwd) * ANG(0, rad(-14), 0) + (pts.ledge - right * 0.42 + fwd * 0.12 + V(0, 0.12, 0))
	self.at, self.vel = root, Vector3.zero
	self.hard = math.clamp(fall, 1, 6)
end

-- over the top and dropping: the gun can come up again
function M:Free() return not self.going or self.t >= self.t2 end
function M:Step(dt)
	self.t += dt
	local t, t1, t2, t3 = self.t, self.t1, self.t2, self.t3
	if self.going then
		local s = math.min(t, t3)
		local x, vx = self.px(s)
		local y, vy = self.py(s)
		local flat = self.A + self.fwd * x + self.right * self.side * ss(s / t1)
		self.at = self.rot + V(flat.X, y, flat.Z)
		self.vel = self.fwd * vx + V(0, vy, 0)
		if t >= t3 then
			self.going = false
			self.bv = math.min(vy, -2) -- the legs take the speed out of the fall
		end
	end
	for _ = 1, 2 do self.bv += (-190 * self.b - 23 * self.bv) * dt / 2; self.b += self.bv * dt / 2 end
	if t1 and t < t3 + 0.5 then
		local up, over, down = ss(t / t1), ss((t - t1 * 0.45) / (t2 - t1 * 0.45)), ss((t - t2) / (t3 - t2))
		local crouch = ss(t / (t1 * 0.5)) * (1 - ss((t - t1 * 0.5) / (t1 * 0.75))) -- down over the hand to push off
		self.y = -0.85 * crouch - 0.35 * over * (1 - down) + self.b
		self.nod = -rad(11) * crouch - rad(5) * up * (1 - down) + self.b * 0.2
		self.roll = rad(7) * over * (1 - down) + rad(1.5) * crouch
		local k = ss(t / (t1 * 0.6)) * (1 - ss((t - t2) / (0.8 * (t3 - t2)))) -- back up on the way down, ready to aim
		local swing = ss((t - t1 * 0.6) / (t2 - t1 * 0.6)) * (1 - down) -- it hangs and rolls out as the body goes over
		self.gun = k > 1e-3 and CFrame.identity:Lerp(GUN, k) * GRIP * CF(0.05 * swing, -0.13 * swing, 0.06 * swing) * ANG(rad(-9) * swing, 0, rad(-13) * swing) * GRIP:Inverse() * CF(0, self.b * 0.35, 0) or math.abs(self.b) > 1e-3 and CF(0, self.b * 0.35, 0) or nil
	else
		self.y, self.nod, self.roll, self.gun = self.b, self.b * 0.2, 0, nil
		if math.abs(self.b) + math.abs(self.bv) < 1e-3 then self.b, self.bv, self.y, self.nod = 0, 0, 0, 0 end
	end
end

-- the hand: off the gun, down on the ledge, held there while the ledge goes by underneath, and back
function M:Hand(view)
	local t, t1, t2, t3 = self.t, self.t1, self.t2, self.t3
	if not t1 or t > t3 + 0.12 then return nil end
	local rest = view * CF(self.armed and FROM or V(-0.6, -1.7, -0.5)) * ANG(rad(20), rad(-20), 0)
	local go, back = ss(t / (t1 * 0.42)), ss((t - t1 - 0.62 * (t2 - t1)) / (t2 + 0.6 * (t3 - t2) - t1 - 0.62 * (t2 - t1)))
	local k = go * (1 - back)
	local cf = rest:Lerp(self.wrist, k)
	return "Open", cf + V(0, 0.35 * math.sin(math.pi * go) * (1 - back), 0) - view.UpVector * 0.55 * math.sin(math.pi * back)
end
function M:Cancel() self.going, self.t1, self.gun, self.y, self.nod, self.roll, self.b, self.bv = false, nil, nil, 0, 0, 0, 0, 0 end

-- somebody else vaulting: the server marks the body with when and how long. Legs tucked and swung over to the right, body
-- tipped onto the left hand. ground is the CFrame at his feet, crouch how far he's crouched.
function M.Body(char, ground, crouch)
	local t0, long = char:GetAttribute("VaultAt"), char:GetAttribute("VaultTime")
	if not t0 or not long then return ground, crouch, false end
	local u = (workspace:GetServerTimeNow() - t0) / long
	if u < 0 or u > 1.25 then return ground, crouch, false end
	local tuck = ss(u / 0.42) * (1 - ss((u - 0.72) / 0.3))
	local soft = ss((u - 0.8) / 0.15) * (1 - ss((u - 0.98) / 0.27)) -- knees give as he lands
	local pivot = CF(0, 2.87, 0)
	return ground * CF(0, 1.15 * tuck, 0) * pivot * ANG(rad(-14) * tuck, 0, rad(24) * tuck) * pivot:Inverse(), math.max(crouch, tuck, 0.45 * soft), true
end

return M

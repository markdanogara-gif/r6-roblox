-- One walk for everything you see and hear of yourself: your footfalls, the gun in your hands and how you get up to speed.
-- It all runs off the ground you cover, so a boot lands exactly when the gun reaches the end of its swing.
-- FPControls moves it on every frame, GunClient asks it for the gun, SfxClient plays the boots.
-- The view itself never bobs: stepping through Siege footage it stays level to within a pixel while running, and Mark doesn't want it to.
-- Measured in Siege footage (31 December): a step every 0.34 s at a run; the sight goes from 11% to 51% of the screen's width and back
-- once every two steps, 81% down at the left end and 68% down at the right; the gun lies nearly flat across the chest. Walking it moves
-- about 1% of the screen. Everything marked "guess" is one.
local G = {}
G.phase = 0      -- pi = one step; the boots land at pi/2 and 3pi/2, when the swing is at its ends
G.last = "Walk"

G.STRIDE = {Sprint = 5, Walk = 3.7, Slow = 2.9} -- studs from one step to the next (15 studs/s and 0.34 s; walking is a guess)
local SPRINT, WALK = 11, 6.2 -- studs/s from which it's that gait
local FIRST = 0.35 -- how much of the first step is still to go when you set off

function G.Kind(speed, stance)
	if stance == "Prone" then return "Crawl" end
	return stance == "Stand" and (speed >= SPRINT and "Sprint" or speed >= WALK and "Walk") or "Slow"
end
-- moves on by what was covered in dt -> the gait of a boot that lands in this frame, or nil
function G.Go(speed, stance, dt)
	local kind = G.Kind(speed, stance)
	G.last = kind
	if speed < 0.8 then
		if G.moving then G.moving = false; G.still = 0 end
		G.still = (G.still or 0) + dt
		return nil
	end
	if not G.moving then -- setting off, the first boot is down soon
		G.moving = true
		if (G.still or 9) > 0.15 then
			local n = math.floor(G.phase / math.pi + 0.5) -- the next landing is at (n + 0.5) pi
			G.phase = (n + 0.5 - FIRST) * math.pi
		end
	end
	local long = G.STRIDE[kind] or G.STRIDE.Slow
	local was = math.floor(G.phase / math.pi - 0.5)
	G.phase += math.min(speed, 24) * dt / long * math.pi
	local lands = math.floor(G.phase / math.pi - 0.5) > was
	if G.phase > 200 * math.pi then G.phase -= 200 * math.pi end
	return lands and kind ~= "Crawl" and kind or nil
end

-- ===== getting up to speed =====
-- Nobody is at a run in one frame. From standing you start at SET_OFF of it and gather the rest; turning right round costs you most of it.
-- Stopping stays short, or it would feel like ice. (guesses: no published figures; the run's build-up lasts as long as the gun takes to swing down)
local SET_OFF, UP, UP_RUN, DOWN = 0.45, 0.2, 0.4, 0.1 -- share of the speed; seconds to all of it
local pace, heading = 0, Vector3.zero
function G.Pace(want, dir, running, dt)
	if want <= 0 then pace = 0; return want end
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.05 then pace, heading = math.min(pace, want * SET_OFF), Vector3.zero; return want * SET_OFF end
	dir = dir.Unit
	if heading.Magnitude < 0.5 then pace = math.max(pace, want * SET_OFF)
	else
		local along = dir:Dot(heading)
		if along < 0.5 then pace = math.min(pace, want * (SET_OFF + (1 - SET_OFF) * math.max(0, along))) end
	end
	heading = dir
	if pace < want then pace = math.min(want, pace + want * (1 - SET_OFF) / (running and UP_RUN or UP) * dt)
	else pace = math.max(want, pace - math.max(want, 10) / DOWN * dt) end
	return pace
end

-- ===== the gun =====
local AT, SWING = Vector3.new(-0.52, -0.38, -1.1), Vector3.new(0.55, 0.096, 0) -- where the sight is (studs from the eye, at 70 degrees of view), and half its travel
local TURN = CFrame.fromEulerAnglesYXZ(math.rad(-5), math.rad(76), math.rad(6)) -- nearly flat, barrel to the left
local SMALL_AT, SMALL_SWING = Vector3.new(0.12, -0.5, -1.15), Vector3.new(0.3, 0.07, 0) -- a pistol: lower, less of a swing (guess)
local SMALL_TURN = CFrame.fromEulerAnglesYXZ(math.rad(-32), math.rad(34), math.rad(12))
-- just after a boot lands: 1, gone a moment later
local function thud(p)
	local since = (p / math.pi - 0.5) % 1 -- share of a step
	return math.exp(-since * 7) * math.min(1, since * 14)
end
-- where the gun is, from the eye, while you run. sight: its sight, from the gun's own middle
function G.Run(sight, small, amount)
	local p = G.phase
	local s = math.sin(p) * amount
	local at, swing, turn = small and SMALL_AT or AT, small and SMALL_SWING or SWING, small and SMALL_TURN or TURN
	at = at + swing * s + Vector3.new(0, -0.035 * thud(p) * amount, -0.05 * math.cos(p) * amount)
	return CFrame.new(at) * CFrame.Angles(0, math.rad(-7) * s, 0) * turn * CFrame.Angles(math.rad(-2.5) * thud(p) * amount, 0, math.rad(4) * s) * CFrame.new(-sight)
end
-- what walking adds to it: a slow figure of eight, and a small drop as each boot lands
function G.Stroll(amount)
	local p = G.phase
	return CFrame.new(0.016 * math.sin(p) * amount, (-0.008 * (1 + math.cos(2 * p)) - 0.012 * thud(p)) * amount, 0.006 * math.cos(2 * p) * amount)
		* CFrame.Angles(math.rad(-0.5) * thud(p) * amount, math.rad(0.35) * math.sin(p) * amount, math.rad(0.7) * math.sin(p) * amount)
end

-- ===== its weight =====
-- The gun is heavy: it's left behind when you turn or set off and carries on for a moment when you stop (guesses, kept small).
local LAG, HEAVY = 6, 0.0075
local slow, swing = Vector3.zero, {x = Vector3.zero, v = Vector3.zero}
function G.Weight(velocity, look, mouse, dt)
	dt = math.min(dt, 0.05)
	local v = look:VectorToObjectSpace(Vector3.new(velocity.X, 0, velocity.Z))
	if v.Magnitude > 30 then v = slow end -- (put somewhere else)
	slow += (v - slow) * (1 - math.exp(-LAG * dt))
	local lag = (slow - v) * HEAVY
	-- the turn: a spring, so it swings a touch past the middle as it catches up
	local want = Vector3.new(math.clamp(-mouse.X * 0.0016, -0.09, 0.09), math.clamp(-mouse.Y * 0.0016, -0.08, 0.08), math.clamp(slow.X * -0.0022, -0.03, 0.03))
	local n = math.max(1, math.ceil(dt * 240))
	for _ = 1, n do
		swing.v += ((want - swing.x) * 210 - swing.v * 20) * dt / n
		swing.x += swing.v * dt / n
	end
	return Vector3.new(math.clamp(lag.X, -0.06, 0.06), -0.35 * math.min(0.07, math.abs(lag.Z)), math.clamp(lag.Z, -0.07, 0.07)), swing.x
end

return G

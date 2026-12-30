-- Reloads: where the gun, the magazine and both hands are at each moment. GunClient asks every frame and draws it.
-- The gun stays up by its ready position, tipped just enough to see the magazine well (spec.Present). The left hand goes down
-- for the magazine, pulls it, comes back with a full one, seats it and taps it home. From empty the old magazine is thrown
-- away and the bolt is let go or pulled at the end. How long it takes: Guns/Config; the order: stills of Siege's own reloads.
local L = {}
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local function ease(x) x = math.clamp(x, 0, 1); return x * x * x * (x * (6 * x - 15) + 10) end
local function span(t, a, b) return math.clamp((t - a) / (b - a), 0, 1) end
local function bump(t, at, wide) return math.exp(-((t - at) / wide) ^ 2) end
local function knock(t, at) local x = t - at; return x > 0 and math.exp(-x * 13) * math.sin(x * 26) * 1.7 or 0 end -- a blow that rings out, up to 1

-- the steps in seconds, for a reload of `len`; other lengths are stretched to fit
local RIFLE = {
	tac = {len = 2.6, grab = .32, strip = .42, gone = .86, back = 1.14, line = 1.62, seat = 1.78, tap = 2.0, home = 2.42},
	empty = {len = 3.4, grab = .28, strip = .36, gone = .78, back = 1.06, line = 1.50, seat = 1.65, tap = 1.85, bolt = 2.18, pull = 2.40, free = 2.50, home = 3.05},
}
local PISTOL = {
	tac = {len = 1.8, grab = .22, strip = .30, gone = .60, back = .78, line = 1.10, seat = 1.22, tap = 1.36, home = 1.64},
	empty = {len = 2.1, grab = .16, strip = .18, gone = .50, back = .66, line = 1.02, seat = 1.14, tap = 1.27, bolt = 1.50, pull = 1.55, free = 1.62, home = 1.90},
}
local function steps(g, empty) return (g.Class == "Pistol" and PISTOL or RIFLE)[empty and "empty" or "tac"] end

-- when to play what, in seconds: {{0.5, "MagOut"}, ...}
function L.Cues(g, spec, dur, empty)
	local s = steps(g, empty)
	local k = dur / s.len
	local out = {{s.strip * k, "MagOut"}, {s.line * k, "MagIn"}}
	if empty and g.Class == "Pistol" then table.insert(out, {(s.free - 0.02) * k, "Slide"})
	elseif empty then
		if spec.Finish and spec.Finish.how == "Pull" then table.insert(out, {(s.bolt + .12) * k, "BoltBack"}) end
		table.insert(out, {s.free * k, "BoltHome"})
	end
	return out
end

local DOWN = V(-.34, -1.25, .5) -- from its well to the pouch, off the bottom of the screen
local grips = {}
-- where the magazine's held (low down, clear of the well) and which way it slides out
local function magazine(id, spec, at, size)
	local e = grips[id]
	if not e then
		local tilt = 0
		for _, d in ipairs(spec.parts) do if d[1] == spec.Mag then tilt = d[4] end end
		e = {at = at, tilt = tilt, axis = ANG(rad(tilt), 0, 0) * V(0, -1, 0), slide = size.Y * .62}
		-- the fist closes round (0,-.1,.08) of the hand's frame
		e.grip = CF(at) * ANG(rad(tilt), 0, 0) * CF(0, -size.Y * .2 + .1, -.08)
		if size.Y < .4 then e.grip = CF(at) * ANG(rad(tilt), 0, 0) * CF(0, -.1, -.08) end -- a pistol's: only its foot sticks out
		if spec.TopFeed then
			e.axis, e.slide = V(0,1,0), .28
			e.grip = CF(at + V(-.11,.16,.34))
		end
		grips[id] = e
	end
	return e
end
local function turned(p, cf) return CF(p) * cf * CF(-p) end -- turned about a point

-- r = {gun, mag, hidden, left, pose, bolt, right, rightPose, shell, pump}: all in the gun's own frame but gun, which moves the gun itself
function L.Pose(id, g, spec, magAt, magSize, t, dur, empty)
	local s = steps(g, empty)
	t = t * s.len / dur
	local m = magazine(id, spec, magAt, magSize)
	local pistol = g.Class == "Pistol"
	local r = {pose = spec.LeftPose, left = spec.LeftHand}
	-- ===== the magazine =====
	local slide, carry = 0, 0
	if t < s.back then
		local d = s.gone - s.strip
		slide = ease(span(t, s.strip, s.strip + d * .45)); carry = ease(span(t, s.strip + d * .22, s.gone))
	else
		carry = 1 - ease(span(t, s.back, s.line))
		slide = 1 - span(t, s.line - .04, s.seat) ^ 2 -- lined up, then pushed home hard
	end
	local out
	if spec.MagTurn then -- rocked out about its front edge
		out = CF(0, -.1 * slide, 0) * turned(spec.MagTurn.pivot, ANG(rad(spec.MagTurn.deg) * slide, 0, 0))
	else out = CF(m.axis * m.slide * slide) end
	local pouch = CF(DOWN) * turned(m.at, ANG(rad(24), rad(-10), rad(24)))
	r.mag = out:Lerp(pouch, carry)
	r.mag = CF(-.10 * math.sin(carry * math.pi), 0, 0) * r.mag -- swung out round the gun, not through it
	if spec.TopFeed then
		r.mag = CF(-.62 * math.sin(carry * math.pi), .22 * math.sin(carry * math.pi), 0) * r.mag
	end
	local onMag = r.mag * m.grip
	local away -- thrown clear: when the hand lets go
	if empty and t < s.back then
		away = pistol and s.strip or s.strip + (s.gone - s.strip) * .42
		if t > away then
			local x = t - away
			if pistol then r.mag = CF(m.axis * (1.2 * x + 13 * x * x)) -- its own weight takes it down the grip
			else
				local from = CF(m.axis * m.slide)
				if spec.MagTurn then from = CF(0, -.1, 0) * turned(spec.MagTurn.pivot, ANG(rad(spec.MagTurn.deg), 0, 0)) end
				r.mag = CF(V(-1.5 * x, -1.1 * x - 13 * x * x, .3 * x)) * from * turned(m.at, ANG(rad(200 * x), 0, rad(260 * x)))
			end
			r.hidden = x > .5
		end
	end
	-- ===== the left hand =====
	local rest, low = spec.LeftHand, pouch * m.grip
	if t < s.strip then
		if empty and pistol then r.left = rest:Lerp(low, ease(span(t, 0, s.gone)))
		else
			local k = ease(span(t, 0, s.grab))
			r.left = CF(-.05 * math.sin(k * math.pi), -.10 * math.sin(k * math.pi), 0) * rest:Lerp(m.grip, k)
			r.pose = k > .45 and "Hold" or r.pose
		end
	elseif t < s.seat then
		r.pose = "Hold"
		if away and t > away then
			local from = pistol and rest or CF(m.axis * m.slide) * m.grip
			r.left = from:Lerp(low, ease(span(t, pistol and 0 or away, s.gone + .06)))
		else r.left = onMag end
		if away and pistol and t < s.gone * .6 then r.pose = spec.LeftPose end
	elseif t < s.tap then -- off the bottom of it, and a slap with the heel of the hand
		local k = span(t, s.seat, s.tap)
		r.pose = "Hold"
		r.left = CF(m.axis * (k < .6 and .17 * ease(k / .6) or .17 * (1 - ((k - .6) / .4) ^ 2))) * m.grip
	else
		local f = empty and spec.Finish
		local go = f and s.bolt or s.home
		if f and t >= s.bolt then
			local hand = f.hand
			if f.how == "Pull" then
				local d = f.d or spec.Moves and spec.Moves[f.part] and spec.Moves[f.part].d
				local b = ease(span(t, s.bolt + .06, s.pull)) * (1 - ease(span(t, s.free, s.free + .10)) * .35)
				hand = CF((d or Vector3.zero) * b) * hand
			else hand = CF(V(.05, 0, 0) * bump(t, s.free, .07)) * hand end
			local k = ease(span(t, s.free + .06, s.home))
			r.left = CF(-.08 * math.sin(k * math.pi), 0, 0) * hand:Lerp(rest, k)
			r.pose = k > .55 and spec.LeftPose or f.pose
		else
			local k = ease(span(t, s.tap, go))
			local to = f and f.hand or rest
			r.left = CF(-.12 * math.sin(k * math.pi), 0, 0) * m.grip:Lerp(to, k)
			r.pose = k > .55 and (f and f.pose or spec.LeftPose) or "Hold"
		end
	end
	-- ===== the bolt =====
	if empty then
		local f = spec.Finish
		if f and f.how == "Pull" then
			r.bolt = ease(span(t, s.bolt + .06, s.pull)) * (1 - span(t, s.free, s.free + .05))
			-- a bolt that's locked back waits there until the handle's let go
			r.held = t < s.free and 1 or 1 - span(t, s.free, s.free + .05)
		else r.bolt = 1 - span(t, s.free, s.free + .05); r.held = r.bolt end
	end
	-- ===== the gun =====
	local tip = ease(span(t, 0, s.strip)) * (1 - ease(span(t, s.home - .42, s.len - .02)))
	local cant = spec.Present or CFrame.identity
	if empty then cant = cant:Lerp(spec.PresentBolt or CFrame.identity:Lerp(cant, .55), ease(span(t, s.tap, s.bolt))) end
	local loose = ease(span(t, .05, s.grab)) * (1 - ease(span(t, s.home - .3, s.home))) -- one hand's hold on it: it sags and drifts
	local pull = r.bolt and spec.Finish and spec.Finish.how == "Pull" and r.bolt or 0
	local seat, tap, free = knock(t, s.seat), knock(t, s.tap), empty and knock(t, s.free) or 0
	local tug = bump(t, s.strip + .03, .07)
	r.gun = CFrame.identity:Lerp(cant, tip)
		* CF(.004 * math.sin(t * 3.1) * loose, -.018 * loose - .03 * tug + .035 * seat + .025 * tap, .035 * pull - .03 * free)
		* ANG(rad(-.8 * loose - 1.6 * tug + 1.7 * seat + 1.3 * tap + 1.2 * pull - 1.5 * free), rad(.5 * math.sin(t * 2.3) * loose), rad(-1.2 * loose + 1.4 * tug - 1.2 * seat + 2 * pull))
	return r
end

-- ===== one shell at a time =====
-- From empty the pump's drawn back, the right hand drops the first shell in through the port, and the pump closes on it. The
-- rest go into the tube from below with the left hand.
function L.Shells(g, spec, t, shells, empty)
	local s0, each = g.ReloadStart, g.ReloadShell
	local last = s0 + shells * each
	local r = {pose = "Hold", left = spec.LeftHand}
	local feed = spec.Feed
	local low = feed * CF(-.22, -.95, .4) * ANG(rad(35), 0, 0)
	local lead = empty and 1 or 0 -- shells that go in through the port
	local n = (t - s0) / each
	local first = s0 + lead * each -- when the tube loading starts
	if empty then
		r.pump = ease(span(t, .06, .26)) * (1 - ease(span(t, s0 + .70 * each, s0 + .92 * each)))
		r.bolt = r.pump
		r.pose = spec.LeftPose
		local port = CF(spec.Port) * ANG(0, rad(8), 0)
		local side = port * CF(.42, -.42, .55) * ANG(rad(25), rad(-25), 0)
		local up, back = ease(span(t, .05, s0 + .34 * each)), ease(span(t, s0 + .66 * each, s0 + 1.0 * each))
		if t < first then
			local hold = CF(.02, .02, .1) * ANG(rad(-55), rad(20), 0) -- the shell in its fingers
			local drop = ease(span(t, s0 + .36 * each, s0 + .60 * each))
			local shell = side:Lerp(port * CF(.13, .05, 0), up):Lerp(port * CF(-.06, 0, 0), drop)
			if t > .10 and t < s0 + .66 * each then r.shell = shell end
			r.right = spec.RightHand:Lerp(shell * hold, ease(span(t, 0, .3))):Lerp(spec.RightHand, back)
			r.rightPose = (t > .12 and back < .6) and "Hold" or "Grip"
		end
	end
	if t < first then
		if not empty then
			local k = ease(span(t, 0, s0))
			r.left = spec.LeftHand:Lerp(low * spec.FeedHand, k); r.pose = k > .4 and "Hold" or spec.LeftPose
		end
	elseif t < last then
		local p = n % 1
		local up, push, back = ease(span(p, .06, .46)), ease(span(p, .44, .66)), ease(span(p, .72, 1))
		local shell = low:Lerp(feed, up)
		shell = CF(0, -.10 * math.sin(up * math.pi), 0) * shell * CF(0, 0, -spec.FeedPush * push)
		if p < .7 then r.shell = shell end
		r.left = (low:Lerp(feed, up) * CF(0, 0, -spec.FeedPush * .7 * push)):Lerp(low, back) * spec.FeedHand
		if empty and n < 1.5 then r.left = spec.LeftHand:Lerp(r.left, ease((n - 1) / .3)) end
	else
		local k = ease(span(t, last, last + g.ReloadEnd * .9))
		r.left = (low * spec.FeedHand):Lerp(spec.LeftHand, k); r.pose = k > .5 and spec.LeftPose or "Hold"
	end
	local tip = ease(span(t, 0, s0 * .9)) * (1 - ease(span(t, last - .05, last + g.ReloadEnd)))
	local cant = spec.Present
	if empty then cant = spec.PresentPort:Lerp(cant, ease(span(t, first - .12, first + .18))) end
	local nudge = 0
	if t > first and t < last then nudge = bump(n % 1, .6, .10) elseif empty and t < first then nudge = .7 * bump(t, s0 + .92 * each, .05) end
	local rack = r.pump and bump(t, .2, .08) or 0
	r.gun = CFrame.identity:Lerp(cant, tip) * CF(0, .018 * nudge, -.03 * nudge + .05 * rack) * ANG(rad(1.4 * nudge - 1.5 * rack), 0, rad(-1.2 * nudge + 2 * rack))
	return r
end
return L

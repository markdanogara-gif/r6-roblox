-- The defuser as it's seen and handled: a hard case with a keyboard and a screen, the pack its carrier has on, and a
-- defender's gun stock coming down on it. Client only; the meshes are made by tools/blender/defuser.py.
--   local k = Kit.New("Case" / "Pack", parent)   -- nil until the meshes are ready
--   Kit.Place(k, frame, lid, aerial)           -- frame = floor point, whoever works at it is on its +Z side; lid, aerial 0 to 1
--   Kit.Screen(k, "Off" / "Boot" / "Work" / "Armed" / "Broken", amount)
--   Kit.Plant(frame, carried, t, T)             -- where the case and both hands are, t seconds in
--   Kit.Smash(frame, carried, t, T, butt, grip) -- the same for the gun
--   Kit.PLANT_SOUNDS                           -- {cue, seconds in}
-- The order of the work (carry it round, set it down, catches, lid, aerial up while the other hand types, both hands type)
-- follows stills of Siege; its own length for each step isn't published, so those are estimates inside the 7 seconds.
local Arms = require(script.Parent:WaitForChild("Arms"))
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local Kit = {}
local S = 3.25 -- studs to a metre
local W, D, H = 0.23 * S, 0.18 * S, 0.115 * S -- half width, half depth and height of the case's bottom
Kit.HEIGHT = H
local PARTS = {Case = {"Case", "Lid", "Aerial", "Leds"}, Pack = {"Pack"}}
-- if the meshes can't be made: boxes the same size (where the middle is, size, colour)
local PLAIN = {
	Case = {V(0, H / 2, 0), V(W * 2, H, D * 2), Color3.fromRGB(176, 158, 122)}, Lid = {V(0, D, -0.09), V(W * 2, D * 2, 0.17), Color3.fromRGB(176, 158, 122)},
	Aerial = {V(0, 0.38, 0), V(0.06, 0.78, 0.06), Color3.fromRGB(20, 20, 20)}, Leds = {V(0.57, 0.34, -0.07), V(0.12, 0.02, 0.02), Color3.new(1, 1, 1)},
	Pack = {V(0, 0, -0.3), V(1, 1.4, 0.6), Color3.fromRGB(140, 140, 128)},
}
local AERIAL = CF(0.186 * S, 0.111 * S, -0.110 * S)

local templates
local function dress(p, name)
	p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Material = name == "Leds" and Enum.Material.Neon or name == "Pack" and Enum.Material.Fabric or Enum.Material.SmoothPlastic
	p.CastShadow = name ~= "Leds" and name ~= "Aerial"
	return p
end
task.spawn(function()
	local made = {}
	local ok, err = pcall(function()
		for _, file in ipairs({"DefuserMeshA", "DefuserMeshB"}) do
			for name, d in pairs(require(script.Parent:WaitForChild(file))) do
				if type(d) == "table" and name ~= "Unit" then -- (Unit: an old hand device, no longer used)
					local p = Arms.BuildMesh(d)
					local k = S
					p.Size = d.size * k; p.Color = Color3.new(1, 1, 1)
					made[name] = {part = dress(p, name), at = CF(d.c * k)}
					task.wait() -- one piece a frame
				end
			end
		end
	end)
	if not ok then
		warn("DefuserKit: plain boxes instead: " .. tostring(err))
		for name, b in pairs(PLAIN) do
			local p = Instance.new("Part"); p.Size = b[2]; p.Color = b[3]
			made[name] = {part = dress(p, name), at = CF(b[1])}
		end
	end
	templates = made
end)

-- ===== the screen =====
local RED, DIM, GREEN, WHITE = Color3.fromRGB(255, 58, 40), Color3.fromRGB(96, 20, 14), Color3.fromRGB(96, 230, 130), Color3.fromRGB(206, 214, 214)
local BARS = 14
local function screen(k)
	local p = Instance.new("Part"); p.Size = V(0.300 * S, 0.215 * S, 0.012); p.Color = Color3.fromRGB(8, 9, 10)
	dress(p, "Screen"); p.CastShadow = false; p.Parent = k.model
	k.parts.Screen = {part = p, at = CF(-0.045 * S, 0.200 * S, -0.004 * S + 0.007), on = "Lid"}
	local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Back; g.CanvasSize = Vector2.new(300, 215); g.LightInfluence = 0; g.Brightness = 1.4; g.MaxDistance = 60
	g.Adornee = p; g.Parent = p
	local function text(y, h, size, color)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Position = UDim2.fromOffset(12, y); l.Size = UDim2.fromOffset(276, h)
		l.Font = Enum.Font.Code; l.TextSize = size; l.TextColor3 = color; l.TextXAlignment = Enum.TextXAlignment.Left; l.Text = ""; l.Parent = g
		return l
	end
	k.top, k.code, k.foot = text(8, 18, 15, WHITE), text(116, 46, 44, RED), text(178, 24, 18, GREEN)
	k.bars = {}
	for i = 1, BARS do
		local b = Instance.new("Frame"); b.BorderSizePixel = 0; b.AnchorPoint = Vector2.new(0, 1); b.Position = UDim2.fromOffset(12 + (i - 1) * 20, 108); b.Size = UDim2.fromOffset(14, 0)
		b.BackgroundColor3 = RED; b.Parent = g; k.bars[i] = b
	end
end
local function digits(seed, known) -- 000-000-00; the first "known" of them have settled
	local out, n = "", 0
	for i = 1, 10 do
		if i == 4 or i == 8 then out ..= "-" else
			n += 1
			out ..= tostring((n <= known and (n * 37 + 11) or math.floor(seed * 9 + n * n * 13)) % 10)
		end
	end
	return out
end
function Kit.Screen(k, mode, x)
	if not k.top then return end
	local now = os.clock()
	if k.mode == mode and now - (k.drawn or 0) < 0.1 then return end -- ten times a second is plenty
	k.mode, k.drawn = mode, now
	x = x or 0
	local lit = mode ~= "Off"
	for i, b in ipairs(k.bars) do
		local up = mode == "Work" and (i / BARS <= x and 74 or 14 + 40 * math.abs(math.sin(now * 5 + i * 1.9))) or mode == "Armed" and 74 * math.clamp(x * BARS - i + 1, 0.06, 1)
			or mode == "Broken" and (math.noise(now * 9, i * 0.9) > x - 0.35 and 74 * math.abs(math.noise(now * 21, i * 3.3)) * 2 or 0) or 0
		b.Size = UDim2.fromOffset(14, up)
		b.BackgroundColor3 = mode == "Broken" and math.noise(now * 14, i) > 0.2 and WHITE or (mode == "Work" and i / BARS > x) and DIM or RED
	end
	k.top.Text = not lit and "" or mode == "Boot" and "SELF TEST" or mode == "Work" and "LINK  " .. math.floor(x * 100) .. "%" or mode == "Armed" and "DEVICE ACTIVE" or math.noise(now * 13, 4.2) > -0.1 and "D V CE  FA LT" or ""
	k.code.Text = mode == "Work" and digits(now, math.floor(x * 8)) or mode == "Armed" and digits(0, 8) or mode == "Broken" and math.noise(now * 11, 8.1) > x - 0.45 and digits(now * 3, 0) or ""
	k.code.TextColor3 = RED
	k.foot.Text = mode == "Boot" and ("RADIO OK   KEYS OK"):sub(1, math.floor(x * 18)) or mode == "Work" and "ENTER SEQUENCE" .. (now % 0.8 < 0.4 and "_" or "") or ""
	local led = k.parts.Leds and k.parts.Leds.part
	if led then led.Color = not lit and Color3.fromRGB(40, 12, 10) or mode == "Armed" and (now % 0.5 < 0.25 and RED or DIM) or mode == "Broken" and (math.noise(now * 25, 2.2) > 0 and RED or DIM) or Color3.fromRGB(255, 180, 60) end
end

-- ===== the pieces =====
function Kit.New(what, parent)
	if not templates then return nil end
	local model = Instance.new("Model"); model.Name = "Defuser" .. what
	local k = {model = model, parts = {}}
	for _, name in ipairs(PARTS[what]) do
		local t = templates[name]
		if t then
			local p = t.part:Clone(); p.Parent = model
			k.parts[name] = {part = p, at = t.at}
		end
	end
	if what == "Case" then screen(k) end
	model.Parent = parent
	return k
end
function Kit.Lid(frame, lid) return frame * CF(0, H, -D) * ANG(rad(90 - 104 * lid), 0, 0) end -- shut: flat over the case; open: leaning back 14 degrees
function Kit.Aerial(frame, up) return frame * AERIAL * ANG(0, 0, rad(-8 * up)) * ANG(rad(89 - 89 * up), 0, 0) end
function Kit.Place(k, frame, lid, aerial)
	lid, aerial = lid or 0, aerial or 0
	if k.frame == frame and k.lid == lid and k.up == aerial then return end
	k.frame, k.lid, k.up = frame, lid, aerial
	local on = {Lid = k.parts.Lid and Kit.Lid(frame, lid), Aerial = k.parts.Aerial and Kit.Aerial(frame, aerial)}
	for name, p in pairs(k.parts) do p.part.CFrame = (on[p.on or name] or frame) * p.at end
end
function Kit.Remove(k) k.model:Destroy() end

-- ===== the work =====
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function mix(a, b, x) return x <= 0 and a or x >= 1 and b or a:Lerp(b, x) end
local ROW, HOME = {-0.10, 0, 0.09, 0.17}, {[-1] = -0.46, [1] = 0.21}
-- a hand on the keys at time t: fingers over a key, down on it, over to the next one
local function typing(frame, side, t)
	local beat = t * 5.2 + (side > 0 and 0.5 or 0)
	local i, x = math.floor(beat), beat % 1
	local function spot(n) local r = math.noise(n * 0.73, side * 3.1, 0.5) + 0.5; return V((math.noise(n * 1.31, side * 7.7, 2.5)) * 0.24, 0, ROW[1 + math.floor(math.clamp(r, 0, 0.99) * 4)]) end
	local at = spot(i):Lerp(spot(i + 1), ease(x / 0.55))
	local tap = math.sin(math.clamp((x - 0.55) / 0.35, 0, 1) * math.pi)
	return frame * CF(V(HOME[side], 0.60 - 0.05 * tap + 0.035 * math.sin(math.min(x / 0.55, 1) * math.pi), 0.58) + at) * ANG(rad(-19 - 5 * tap), rad(side * 15), rad(side * -5))
end
local DOWN, OPEN, UP, TYPE = 0.80, 1.20, 2.15, 2.95 -- set down, lid starts, aerial starts, both hands on the keys
Kit.PLANT_SOUNDS = {{"DefuserDown", DOWN - 0.02}, {"DefuserOpen", OPEN - 0.18}, {"DefuserAerial", UP}, {"DefuserWork", 1.95}}
-- carried = the case in both hands in front of you. Back: {frame, lid, aerial, screen, amount, hands = {[side] = {pose, CFrame}}}
function Kit.Plant(frame, carried, t, T)
	local go = ease((t - 0.30) / (DOWN - 0.30))
	local at = mix(carried * CF(0, -0.8 * (1 - ease(t / 0.3)), 0.5 * (1 - ease(t / 0.3))), frame, go)
	if t > DOWN then at = frame * CF(0, 0.035 * math.exp(-(t - DOWN) * 16) * math.abs(math.sin((t - DOWN) * 26)), 0) end
	local l = math.clamp((t - OPEN) / 0.5, 0, 1)
	local lid = ease(l) + (l >= 1 and -0.035 * math.exp(-(t - OPEN - 0.5) * 9) * math.sin((t - OPEN - 0.5) * 20) or 0)
	local up = ease((t - UP - 0.12) / 0.5)
	local hands = {}
	for _, s in ipairs({-1, 1}) do
		local grip = at * CF(s * (W + 0.02), 0.20, 0.10) * ANG(0, 0, rad(s * 62)) -- a hand flat against each end
		local catch = at * CF(s * 0.118 * S, 0.36, D + 0.62) * ANG(rad(-6 + 22 * math.sin(math.clamp((t - OPEN + 0.22) / 0.2, 0, 1) * math.pi)), rad(s * 8), 0)
		local h = mix(grip, catch, ease((t - DOWN - 0.03) / 0.16))
		if s > 0 then -- the right one lifts the lid by its edge, pulls the aerial up, then types as well
			local edge = Kit.Lid(at, lid) * CF(0.30, D * 2 + 0.06, 0.10)
			h = mix(h, CF(edge.Position) * at.Rotation * CF(0, 0.05, 0.55) * ANG(rad(-14 + 10 * lid), 0, 0), ease((t - OPEN + 0.02) / 0.1))
			local rod = Kit.Aerial(at, up) * CF(0, 0.52, 0)
			h = mix(h, CF(rod.Position) * at.Rotation * CF(0.06, 0.06, 0.42) * ANG(rad(-18 * (1 - up) + 12 * up), rad(20), rad(-30)), ease((t - UP + 0.24) / 0.26))
			h = mix(h, typing(at, s, t), ease((t - TYPE + 0.12) / 0.3))
			local enter = at * CF(0.113 * S, 0.60 - 0.09 * ease((t - T + 0.22) / 0.08) + 0.12 * math.sin(math.clamp((t - T + 0.5) / 0.28, 0, 1) * math.pi), 0.66 - 0.05 * S) * ANG(rad(-24), rad(6), 0) -- the red key
			h = mix(h, enter, ease((t - T + 0.55) / 0.22))
		else
			h = mix(h, typing(at, s, t), ease((t - OPEN - 0.45) / 0.35))
		end
		hands[s] = {"Open", h}
	end
	local boot = OPEN + 0.35
	local mode = t < boot and "Off" or t < boot + 0.75 and "Boot" or "Work"
	return {frame = at, lid = lid, aerial = up, screen = mode, amount = mode == "Boot" and (t - boot) / 0.75 or math.clamp((t - boot - 0.75) / (T - boot - 0.95), 0, 1), hands = hands}
end

-- Destroying it: the gun is turned muzzle up and its stock is driven down into the case, over and over. The blows are spread
-- over the whole hold so the last one lands as it ends.
--   frame = the case seen from whoever hits it, butt = the middle of the stock's end (the gun's own space),
--   grip = {[-1], [1] = {pose, CFrame}} where the hands go on that gun
-- Back: {gun = CFrame, hits = blows landed so far, since = seconds since the last one, of = how many it takes, hands}
local BEAT = 1.15 -- about this long from one blow to the next (an estimate: a heavy, tired swing)
local SPOTS = {V(0.06, 0.42, 0.10), V(-0.26, 0.42, -0.02), V(0.22, 0.42, 0.02), V(-0.06, 0.40, 0.16), V(0.10, 0.40, -0.08)}
function Kit.Blows(T) return math.max(1, math.floor(T / BEAT + 0.5)) end
function Kit.Smash(frame, carried, t, T, butt, grip)
	local n = Kit.Blows(T)
	local beat = (T - 0.12) / n -- (the last one a moment early: the hold's end mustn't cut it off)
	local hits = math.clamp(math.floor(t / beat + 1e-4), 0, n)
	local since = t - hits * beat
	local f = hits >= n and 0 or math.clamp(since / beat, 0, 1)
	local function spot(i) return SPOTS[(i - 1) % #SPOTS + 1] end
	-- down: the stock on the case, the barrel leaning up over the left shoulder. up: hauled back to the chest, stock well clear
	local function down(i) return frame * CF(spot(i)) * ANG(0, 0, rad(20 + 4 * math.sin(i * 2.3))) * ANG(rad(86), 0, 0) end
	local function up(i) return frame * CF(spot(i) * V(0.6, 1, 1) + V(0.16, 1.05, 0.10)) * ANG(0, 0, rad(30 + 4 * math.sin(i * 1.7))) * ANG(rad(76), 0, 0) end
	local at
	local rise = ease((f - 0.08) / 0.50)
	if hits == 0 then at = mix(carried, up(1), ease(f / 0.60)) else
		at = mix(down(hits), up(hits + 1), rise)
		at *= CF(0, 0, -0.10 * math.exp(-since * 11) * math.abs(math.sin(since * 30))) -- it bounces off
	end
	if f > 0.80 then local k = (f - 0.80) / 0.20; at = mix(up(hits + 1), down(hits + 1), k * k) end
	local gun = at * CF(-butt)
	return {gun = gun, hits = hits, of = n, since = since, lift = f > 0.80 and 1 - ((f - 0.80) / 0.20) ^ 2 or hits == 0 and ease(f / 0.6) or rise,
		hands = {[-1] = {grip[-1][1], gun * grip[-1][2]}, [1] = {grip[1][1], gun * grip[1][2]}}}
end
-- how it looks after so many blows (0 to 1 of the way): the lid folds back, the aerial goes over. since = seconds since the last
function Kit.Damage(done, since)
	local jolt = math.exp(-since * 12) * math.sin(since * 45)
	return 1 + 0.62 * done ^ 1.4 + 0.10 * jolt, math.clamp(1 - done * 1.25, 0.04, 1)
end

return Kit

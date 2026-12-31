-- Gadgets: models, numbers and placing rules for everything that isn't a gun, a frag, a flashbang or the soft breach
-- charge. Shared by the menu pictures, the hands (GadgetClient, GrenadeClient) and the server (GadgetServer).
-- Own designs after Mark's pictures in references/gadgets.
--
--   Gd.Build(kind, anchored) -> model, list of {part, offset, group}   (same list shape as Grenade.Build)
--   Gd.Pose(kind, list, frame, u)      u = barbed wire: 0 bunched up .. 1 sprung open; nothing else folds
--   Gd.Find(kind, origin, look, ignore) -> frame, hit, or nil and why it can't go there
-- Frames: things that stand on the floor face -Z with their feet at y = 0. Things that go on a surface have their back
-- on it at z = 0 and face +Z.
local Gd = {}
local M = 3.25 -- studs in a metre
local V, CF, ANG, RGB = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

-- ===== numbers (distances in studs, times in seconds) =====
-- way = how it leaves your hands. count = how many a player gets where they are counted; the testing ground gives
-- endless ones but only keeps `keep` of each on the map, the oldest going first.
-- Time = setting it up. Published for Siege: hard breach charge 2 s to place and 4 s from then until it goes off (Rainbow Six
-- wiki, golemsix; Ubisoft's first version on the test server was 3 and 6), claymore lasers on 1.5 s after it's down (same wiki).
-- Fuse + Burn = those 4 s: a beep, then it burns for as long as Mark's recording of that lasts (3.4 s).
-- Smoke: 12 s (NamuWiki); Height is Mark's "slightly taller than doorways" (they're 6.5).
-- No figure is published for placing the claymore, shield, wire or camera; the shield's 1.4 s was timed from footage.
Gd.INFO = {
	Smoke      = {way = "Throw", count = 2, keep = 3, Fuse = 1, Time = 12, Radius = 3.4 * M, Height = 7.4},
	EMP        = {way = "Throw", count = 2, keep = 9, Radius = 2 * M, Time = 9},
	Impact     = {way = "Throw", count = 2, keep = 9, Full = 1 * M, Max = 3 * M, Damage = 60, Hole = 2.9},
	C4         = {way = "Throw", count = 1, keep = 1, Full = 2.5 * M, Max = 5 * M, Damage = 200, Hole = 4.2, electronic = true, pickup = true},
	Alarm      = {way = "Throw", count = 2, keep = 2, Radius = 3 * M, Beep = 0.32, electronic = true, pickup = true},
	HardBreach = {way = "Place", count = 2, keep = 2, Time = 2, Fuse = 0.6, Burn = 3.4, Hole = 2.05 --[[ half the square's width ]], Damage = 60, Full = 2, Max = 6},
	Claymore   = {way = "Place", count = 2, keep = 2, Time = 1.2, Laser = 2 * M, Arm = 1.5, Delay = 0.25, Full = 2 * M, Max = 6 * M, Damage = 142, electronic = true, pickup = true},
	Shield     = {way = "Place", count = 1, keep = 1, Time = 1.4, pickup = true},
	Wire       = {way = "Place", count = 2, keep = 2, Time = 2, Radius = 1.25 * M, Slow = 0.5, DroneSlow = 0.8, Hits = 2, pickup = true},
	BPCam      = {way = "Place", count = 1, keep = 1, Time = 1.4, electronic = true, pickup = true},
	Drone      = {keep = 2, Speed = 13, Boost = 20, Jump = 3, JumpWait = 1.5, Size = 0.23, pickup = true},
	SecCam     = {electronic = true},
}

-- ===== part lists =====
local MET, PLA, FAB, GLA, NEO, DIA = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Fabric, Enum.Material.Glass, Enum.Material.Neon, Enum.Material.DiamondPlate
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local UPR, OUT = ANG(0, 0, pi / 2), ANG(0, pi / 2, 0) -- a cylinder's length runs along X: turn it to Y, or to Z
local OLIVE, OLIVE_D, BLACK, GREY, STEEL = RGB(92, 96, 62), RGB(62, 66, 44), RGB(28, 29, 31), RGB(74, 77, 80), RGB(160, 163, 166)
local RED, AMBER, GLASS = RGB(205, 48, 40), RGB(206, 158, 58), RGB(70, 116, 112)

local spec -- the list being filled
local group = "Body"
local function add(name, size, cf, col, mat, shape, extra)
	local d = {name, size, cf, col, mat or PLA, shape, group, extra}
	table.insert(spec, d)
	return d
end
local function rod(name, a, b, d, col, mat) -- round bar from a to b
	local x = (b - a).Unit
	local up = math.abs(x.Y) > 0.95 and Vector3.zAxis or Vector3.yAxis
	local z = x:Cross(up).Unit
	return add(name, V((b - a).Magnitude, d, d), CFrame.fromMatrix((a + b) / 2, x, z:Cross(x)), col, mat or MET, CYL)
end
local function blade(name, a, b, w, t, col, mat) -- flat bar from a to b
	local d = rod(name, a, b, t, col, mat)
	d[2], d[6] = V((b - a).Magnitude, t, w), nil
end
local function loop(name, c, r, d, n, col, mat, from, to) -- a ring in c's XY plane, made of short bars
	from, to = from or 0, to or 2 * pi
	for i = 0, n - 1 do
		local a = from + (to - from) * (i + 0.5) / n
		add(name, V(d, r * (to - from) / n + d * 0.4, d), c * CF(cos(a) * r, sin(a) * r, 0) * ANG(0, 0, a), col, mat or MET)
	end
end

local MAKE = {}
function MAKE.Smoke() -- olive canister, light band, painted cloud, lever down one side, pull ring hanging off the head
	local paint, head = RGB(186, 186, 174), RGB(112, 97, 74)
	add("Body", V(0.44, 0.19, 0.19), UPR, OLIVE, MET, CYL)
	add("Band", V(0.075, 0.193, 0.193), CF(0, -0.1, 0) * UPR, paint, PLA, CYL)
	for _, y in ipairs({0.215, -0.215}) do add("Rim", V(0.02, 0.202, 0.202), CF(0, y, 0) * UPR, OLIVE_D, MET, CYL) end
	add("Fuse", V(0.03, 0.12, 0.12), CF(0, 0.235, 0) * UPR, OLIVE_D, MET, CYL)
	add("Head", V(0.085, 0.075, 0.13), CF(0, 0.28, 0.01), head, MET)
	add("HeadTop", V(0.05, 0.03, 0.08), CF(0, 0.325, -0.015), head, MET)
	add("Hinge", V(0.12, 0.032, 0.032), CF(0, 0.325, -0.055), STEEL, MET, CYL)
	add("SpoonTop", V(0.06, 0.014, 0.16), CF(0, 0.338, 0.035) * ANG(rad(10), 0, 0), GREY, MET)
	add("SpoonBend", V(0.06, 0.05, 0.014), CF(0, 0.305, 0.122) * ANG(rad(-20), 0, 0), GREY, MET)
	add("SpoonSide", V(0.06, 0.34, 0.014), CF(0, 0.115, 0.126) * ANG(rad(-2), 0, 0), GREY, MET)
	add("RingPin", V(0.15, 0.016, 0.016), CF(0.045, 0.285, 0.035), STEEL, MET, CYL)
	loop("Ring", CF(0.116, 0.238, 0.035) * ANG(0, pi / 2, 0) * ANG(rad(8), 0, 0), 0.05, 0.012, 12, STEEL)
	for _, x in ipairs({-0.0935, 0.0935}) do -- own mark on both sides: a cloud
		for _, m in ipairs({{-0.028, 0.054, 0.042}, {0.03, 0.05, 0.034}, {0.004, 0.066, 0.058}}) do add("Mark", V(0.006, m[3], m[3]), CF(x, m[2], m[1]), paint, PLA, CYL) end
		add("Mark", V(0.006, 0.018, 0.068), CF(x, 0.042, 0.002), paint)
	end
end
function MAKE.EMP() -- dark ball in metal staves with copper windings in the slots between them, blue seal, ribbed screw cap
	add("Body", V(0.268, 0.268, 0.268), CF(), RGB(30, 31, 34), MET, BALL)
	for i = 0, 9 do
		local a = i / 10 * 2 * pi
		for k = -2, 1 do -- each stave follows the ball, worn lighter low down
			local e = (k + 0.5) * rad(33)
			add("Stave", V(0.066 * math.max(0.6, cos(e)), 0.082, 0.012), ANG(0, a, 0) * ANG(e, 0, 0) * CF(0, 0, -0.137), k == -1 and RGB(132, 135, 138) or RGB(84, 88, 93), MET)
		end
		add("Coil", V(0.026, 0.075, 0.01), ANG(0, a + pi / 10, 0) * ANG(rad(14), 0, 0) * CF(0, 0, -0.133), RGB(222, 112, 62), MET)
	end
	add("Foot", V(0.02, 0.1, 0.1), CF(0, -0.133, 0) * UPR, RGB(56, 59, 63), MET, CYL)
	add("Neck", V(0.04, 0.17, 0.17), CF(0, 0.1, 0) * UPR, RGB(56, 59, 63), MET, CYL)
	add("Seal", V(0.02, 0.196, 0.196), CF(0, 0.127, 0) * UPR, RGB(40, 120, 220), NEO, CYL)
	add("Cap", V(0.046, 0.2, 0.2), CF(0, 0.159, 0) * UPR, RGB(38, 39, 42), PLA, CYL)
	for i = 0, 5 do add("Grip", V(0.206, 0.036, 0.022), CF(0, 0.158, 0) * ANG(0, i * pi / 6, 0), RGB(58, 60, 64)) end
	add("CapIn", V(0.01, 0.14, 0.14), CF(0, 0.181, 0) * UPR, RGB(92, 96, 100), MET, CYL)
	add("CapSlot", V(0.1, 0.008, 0.024), CF(0, 0.186, 0), BLACK)
end
function MAKE.Impact() -- pale green ribbed ball, black fuse clamp and plunger, steel strap over the top, big ring at the side
	local g, dark = RGB(128, 154, 104), RGB(36, 37, 40)
	add("Body", V(0.29, 0.29, 0.29), CF(), g, FAB, BALL)
	for i = -3, 2 do
		local y = i * 0.04
		local d = 2 * math.sqrt(0.021025 - y * y) + (i == 0 and 0.007 or 0.0015)
		add("Rib", V(i == 0 and 0.014 or 0.007, d, d), CF(0, y, 0) * UPR, RGB(104, 128, 84), PLA, CYL)
	end
	for i = 0, 11 do -- broken band of amber paint
		add("Mark", V(i % 3 == 0 and 0.044 or 0.02, 0.024, 0.004), ANG(0, i * pi / 6, 0) * ANG(rad(-10.5), 0, 0) * CF(0, 0, -0.1445), AMBER)
	end
	add("Collar", V(0.034, 0.21, 0.21), CF(0, 0.115, 0) * UPR, dark, PLA, CYL)
	add("Plunger", V(0.034, 0.175, 0.175), CF(0, 0.143, 0) * UPR, RGB(62, 64, 68), DIA, CYL)
	add("PlungerTop", V(0.016, 0.125, 0.125), CF(0, 0.164, 0) * UPR, RGB(74, 76, 80), DIA, CYL)
	for _, x in ipairs({-1, 1}) do
		add("Lug", V(0.05, 0.065, 0.085), CF(x * 0.108, 0.125, 0), dark)
		blade("Strap", V(x * 0.112, 0.155, 0), V(x * 0.06, 0.18, 0), 0.026, 0.01, STEEL)
	end
	add("Strap", V(0.13, 0.01, 0.026), CF(0, 0.182, 0), STEEL, MET)
	add("RingPin", V(0.05, 0.018, 0.018), CF(0.15, 0.122, 0), STEEL, MET, CYL)
	loop("Ring", CF(0.168, 0.052, 0) * ANG(0, pi / 2, 0) * ANG(rad(-6), 0, 0), 0.07, 0.014, 14, RGB(186, 182, 170))
end
function MAKE.C4() -- wrapped blocks taped together, with a handset wired onto the front. Back on the surface, front +Z
	for i = -1, 1 do
		add(i == 0 and "Body" or "Block", V(0.127, i == 0 and 0.56 or 0.54, 0.12), CF(i * 0.13, 0, i == 0 and 0.062 or 0.06), i == 0 and RGB(76, 82, 52) or RGB(90, 96, 62), FAB)
	end
	for _, y in ipairs({-0.19, 0.12}) do add("Tape", V(0.4, 0.085, 0.13), CF(0, y, 0.064), RGB(150, 152, 154), PLA) end
	for i = 0, 3 do add("Mark", V(0.012, i % 2 == 0 and 0.05 or 0.025, 0.004), CF(-0.15, 0.05 - i * 0.045, 0.121), AMBER) end
	local b, k = RGB(36, 124, 200), RGB(34, 36, 40)
	add("Phone", V(0.17, 0.36, 0.05), CF(0.03, -0.02, 0.15), b)
	add("PhoneHead", V(0.2, 0.15, 0.054), CF(0.03, 0.125, 0.15), b)
	add("PhoneTop", V(0.054, 0.2, 0.2), CF(0.03, 0.2, 0.15) * OUT, b, PLA, CYL)
	add("PhoneEnd", V(0.05, 0.17, 0.17), CF(0.03, -0.2, 0.15) * OUT, b, PLA, CYL)
	add("Aerial", V(0.12, 0.034, 0.034), CF(0.1, 0.32, 0.145) * UPR, k, PLA, CYL)
	add("Aerial", V(0.05, 0.044, 0.044), CF(0.1, 0.26, 0.145) * UPR, b, PLA, CYL)
	add("Earpiece", V(0.006, 0.062, 0.062), CF(0.02, 0.24, 0.178) * OUT, RGB(20, 70, 124), PLA, CYL)
	add("Power", V(0.008, 0.026, 0.026), CF(0.092, 0.215, 0.178) * OUT, RED, PLA, CYL)
	add("Bezel", V(0.155, 0.105, 0.006), CF(0.03, 0.135, 0.178), k)
	add("Screen", V(0.125, 0.075, 0.006), CF(0.03, 0.135, 0.181), RGB(168, 200, 150), PLA)
	add("Digits", V(0.07, 0.018, 0.004), CF(0.04, 0.128, 0.184), RGB(52, 66, 48))
	add("Board", V(0.19, 0.12, 0.012), CF(0.035, 0.015, 0.182), RGB(206, 160, 98))
	add("Light", V(0.03, 0.03, 0.024), CF(0.108, 0.055, 0.194), RGB(70, 190, 255), NEO)
	add("Chip", V(0.055, 0.032, 0.014), CF(-0.005, 0.0, 0.192), k)
	add("Chip", V(0.05, 0.016, 0.016), CF(0.075, -0.012, 0.192) * ANG(0, 0, rad(-25)), RGB(226, 220, 200), PLA, CYL)
	for r = 0, 3 do for c = -1, 1 do add("Key", V(0.038, 0.022, 0.008), CF(0.03 + c * 0.048, -0.075 - r * 0.034, 0.178), RGB(222, 226, 232)) end end
	add("Speaker", V(0.1, 0.022, 0.006), CF(0.03, -0.235, 0.177), k)
	for i = 0, 1 do -- detonator wires: up over the top of the blocks, and a slack loop at the side
		local dx = i * 0.045
		local pts = {V(-0.045 + dx * 0.4, 0.05, 0.19), V(-0.105 + dx, 0.17, 0.195), V(-0.15 + dx, 0.29, 0.165), V(-0.13 + dx, 0.33, 0.115), V(-0.11 + dx, 0.265, 0.075)}
		for j = 1, 4 do rod("WireRed", pts[j], pts[j + 1], 0.012, RED, PLA) end
	end
	local pts = {V(0.12, 0.0, 0.188), V(0.2, -0.02, 0.18), V(0.235, -0.09, 0.15), V(0.205, -0.17, 0.125), V(0.15, -0.21, 0.13)}
	for j = 1, 4 do rod("WireBlk", pts[j], pts[j + 1], 0.013, BLACK, PLA) end
end
function MAKE.Alarm() -- three-armed puck with a rounded triangle of grille, rubber feet. Back on the surface, front +Z
	local shell, rubber, dark = RGB(122, 127, 130), RGB(84, 88, 62), RGB(30, 31, 33)
	add("Body", V(0.09, 0.25, 0.25), CF(0, 0, 0.05) * OUT, RGB(78, 82, 85), PLA, CYL)
	add("Grille", V(0.012, 0.13, 0.13), CF(0, 0, 0.1) * OUT, dark, DIA, CYL)
	add("Light", V(0.016, 0.052, 0.052), CF(0, 0, 0.108) * OUT, RGB(60, 220, 110), NEO, CYL)
	for i = 0, 2 do
		local a = ANG(0, 0, i * 2 * pi / 3)
		add("Grille", V(0.085, 0.09, 0.012), a * CF(0, 0.06, 0.0995), dark, DIA)
		add("Arm", V(0.13, 0.17, 0.08), a * CF(0, 0.15, 0.047), shell)
		for _, x in ipairs({-0.04, 0.04}) do add("Edge", V(0.012, 0.09, 0.006), a * CF(x, 0.17, 0.089), RGB(70, 74, 77)) end
		add("Foot", V(0.165, 0.07, 0.085), a * CF(0, 0.235, 0.0435), rubber)
		add("Tip", V(0.145, 0.05, 0.075), a * CF(0, 0.268, 0.0385), rubber)
		add("Cap", V(0.115, 0.012, 0.004), a * CF(0, 0.215, 0.0875), RGB(170, 174, 176))
	end
end
function MAKE.Claymore() -- curved olive case on scissor legs, sensor eye on top. Stands on the floor, faces -Z
	local n, R = 7, 1.05 -- the case bends round a circle behind it
	local khaki, light, dark = RGB(146, 144, 96), RGB(160, 158, 108), RGB(118, 116, 74)
	for i = 0, n - 1 do
		local a = rad(-19 + 38 * i / (n - 1))
		local at = CF(0, 0.62, R - 0.1) * ANG(rad(-6), 0, 0) * ANG(0, -a, 0) * CF(0, 0, -R)
		add(i == 3 and "Body" or "Case", V(0.125, 0.4, 0.13), at, khaki, PLA)
		add("Front", V(0.123, 0.31, 0.03), at * CF(0, 0.005, -0.07), light, PLA)
		add("Lip", V(0.125, 0.03, 0.17), at * CF(0, -0.19, 0), dark, PLA)
		for _, y in ipairs({0.055, -0.075}) do -- raised lines, broken like a row of letters
			if y < 0 or i % 6 ~= 0 then add("Emboss", V(i % 2 == 0 and 0.09 or 0.06, 0.02, 0.008), at * CF(0, y, -0.086), dark, PLA) end
		end
	end
	local steel = RGB(92, 96, 102)
	add("Housing", V(0.2, 0.17, 0.2), CF(0, 0.79, -0.02), RGB(58, 61, 66), MET)
	add("Hood", V(0.23, 0.03, 0.26), CF(0, 0.885, -0.04), steel, MET)
	for _, x in ipairs({-0.108, 0.108}) do add("Ear", V(0.016, 0.15, 0.13), CF(x, 0.8, -0.09), steel, MET) end
	add("Chin", V(0.17, 0.035, 0.05), CF(0, 0.703, -0.125), RGB(176, 178, 180), MET)
	add("Light", V(0.03, 0.1, 0.1), CF(0, 0.79, -0.125) * OUT, RGB(255, 90, 30), NEO, CYL)
	loop("LensRim", CF(0, 0.79, -0.13), 0.06, 0.02, 12, GREY)
	add("Clip", V(0.045, 0.13, 0.06), CF(0.215, 0.765, 0) * ANG(0, 0, rad(-12)), RED)
	add("Clip", V(0.08, 0.04, 0.06), CF(0.215, 0.83, 0) * ANG(0, 0, rad(20)), RED)
	add("Well", V(0.05, 0.07, 0.07), CF(-0.22, 0.735, 0) * UPR, dark, PLA, CYL)
	for _, x in ipairs({-0.26, 0.26}) do
		add("LegPin", V(0.07, 0.035, 0.035), CF(x, 0.405, 0.03) * OUT, STEEL, MET, CYL)
		for _, k in ipairs({-1, 1}) do blade("Leg", V(x, 0.42, 0.03 + k * 0.012), V(x + k * 0.075, 0, k * 0.14), 0.045, 0.014, STEEL) end
	end
end
-- hard breach: a cloth panel on a pipe frame, with a round hole in the middle. Front +Z
local HB, HR = 1.75, 1.2 -- half width, hole radius
Gd.HB_HALF = HB
local function quarter(x, y) return (y >= 0 and "T" or "B") .. (x >= 0 and "R" or "L") end
function MAKE.HardBreach()
	local cloth, trim, pipe = RGB(124, 117, 113), RGB(196, 72, 64), RGB(150, 154, 158)
	local n = 40
	local RC, C = 0.62, HB * math.sqrt(2) -- the corners are scooped out by circles round the elbows
	local function reach(a) -- how far the cloth goes in this direction
		local c, s = math.abs(cos(a)), math.abs(sin(a))
		local e, f = 1.55 / math.max(c, s), math.atan2(math.min(c, s), math.max(c, s)) - pi / 4
		local q = RC * RC - (C * sin(f)) ^ 2
		return q > 0 and math.min(e, C * cos(f) - math.sqrt(q)) or e
	end
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * 2 * pi
		group = quarter(cos(a), sin(a))
		local e = math.min(reach(a), reach(a - pi / n) + 0.02, reach(a + pi / n) + 0.02)
		add(i == 0 and "Body" or "Cloth", V(e - HR, 2 * pi * e / n * 1.04, 0.05), ANG(0, 0, a) * CF((HR + e) / 2, 0, 0.05), cloth, FAB)
		add("Trim", V(0.06, 2 * pi * HR / n * 1.06, 0.075), ANG(0, 0, a) * CF(HR, 0, 0.05), trim, FAB)
	end
	for _, sx in ipairs({-1, 1}) do for _, sy in ipairs({-1, 1}) do
		group = quarter(sx, sy)
		local b, w = HB - 0.12, HB - RC
		add("Cloth", V(w, 0.4, 0.046), CF(sx * w / 2, sy * (HB - 0.26), 0.05), cloth, FAB); add("Cloth", V(0.4, w, 0.046), CF(sx * (HB - 0.26), sy * w / 2, 0.05), cloth, FAB)
		loop("Trim", CF(sx * HB, sy * HB, 0.05), RC, 0.065, 7, trim, FAB, math.atan2(-sy, -sx) - pi / 4 + 0.08, math.atan2(-sy, -sx) + pi / 4 - 0.08)
		rod("Pipe", V(sx * 0.02, sy * HB, 0.06), V(sx * b, sy * HB, 0.06), 0.07, pipe); rod("Pipe", V(sx * HB, sy * 0.02, 0.06), V(sx * HB, sy * b, 0.06), 0.07, pipe)
		rod("Elbow", V(sx * (b - 0.12), sy * HB, 0.06), V(sx * (HB - 0.03), sy * (HB - 0.03), 0.06), 0.11, GREY, PLA)
		rod("Elbow", V(sx * HB, sy * (b - 0.12), 0.06), V(sx * (HB - 0.03), sy * (HB - 0.03), 0.06), 0.11, GREY, PLA)
		for _, a in ipairs({20, 70}) do -- igniter pads, own mark: a ring round a dot
			local c = CF(sx * cos(rad(a)) * 1.47, sy * sin(rad(a)) * 1.47, 0.08) * OUT
			for k, d in ipairs({0.19, 0.155, 0.07}) do add("Pad", V(0.006 + k * 0.004, d, d), c, k == 2 and cloth or RGB(206, 202, 196), PLA, CYL) end
		end
		for _, t in ipairs({0.45, 1.05}) do add("Tie", V(0.03, 0.12, 0.1), CF(sx * t, sy * HB, 0.06), BLACK); add("Tie", V(0.12, 0.03, 0.1), CF(sx * HB, sy * t, 0.06), BLACK) end
	end end
	group = "TL"
	add("Igniter", V(0.34, 0.2, 0.08), CF(-0.2, HB - 0.24, 0.1), RGB(58, 104, 62), PLA)
	add("Light", V(0.05, 0.05, 0.03), CF(-0.08, HB - 0.19, 0.15), RGB(255, 60, 40), NEO)
	add("Battery", V(0.16, 0.075, 0.075), CF(-0.26, HB - 0.21, 0.15), BLACK, PLA, CYL); add("Tape", V(0.045, 0.08, 0.08), CF(-0.26, HB - 0.21, 0.15), AMBER, PLA, CYL)
	add("Chip", V(0.09, 0.05, 0.03), CF(-0.14, HB - 0.3, 0.15), BLACK)
	for k, x in ipairs({-0.32, -0.26}) do rod("WireRed", V(x, HB - 0.32, 0.13), V(x - 0.05 * k, HR * 0.955, 0.09), 0.022, k == 1 and RED or BLACK, PLA) end
	group = "Body"
end
-- shield: two leaves in a shallow V, each a lower and an upper plate. Always open. Stands on the floor, faces -Z
local SW, SH1, SH2 = 2.15, 1.9, 1.75 -- leaf width, lower and upper plate heights
function MAKE.Shield()
	local dark, rail, rib = RGB(66, 69, 73), RGB(88, 92, 96), RGB(140, 144, 147)
	local VY = -0.055 -- the slit you can see through, from the middle of the upper plate
	for _, s in ipairs({-1, 1}) do
		local g = s < 0 and "L" or "R"
		for _, up in ipairs({false, true}) do
			group = g .. (up and "T" or "B")
			local h, y, z = up and SH2 or SH1, up and SH1 + SH2 / 2 - 0.1 or SH1 / 2, up and 0.09 or 0
			local c = CF(s * SW / 2, y, z)
			local function plate(x, py, w, ph) add((s < 0 and not up) and "Body" or "Plate", V(w, ph, 0.09), c * CF(x, py, 0), dark, MET).solid = true end
			if up then -- the plate leaves a gap at crouched eye height, glazed: this slit can be looked through
				local top, low = h / 2 - VY - 0.08, h / 2 + VY - 0.08
				plate(0, h / 2 - top / 2, SW, top); plate(0, low / 2 - h / 2, SW, low)
				for _, e in ipairs({-1, 1}) do plate(e * (SW / 2 + 0.43) / 2, VY, SW / 2 - 0.43, 0.16) end
				add("Slit", V(0.86, 0.16, 0.05), c * CF(0, VY, 0), RGB(120, 176, 190), GLA).solid = true
				for _, e in ipairs({-0.1, 0.1}) do add("Frame", V(0.98, 0.05, 0.13), c * CF(0, VY + e, 0), rib, MET) end
				for _, x in ipairs({-0.46, 0.46}) do add("Frame", V(0.06, 0.2, 0.13), c * CF(x, VY, 0), rib, MET) end
			else plate(0, 0, SW, h) end
			for i, e in ipairs({-0.36, 0.4}) do add("Scuff", V(SW - 0.3 - i * 0.5, 0.012, 0.004), c * CF(0.12 * i * s, h * e, -0.046) * ANG(0, 0, rad(i * 3)), RGB(104, 107, 110), MET) end
			for _, x in ipairs({-SW / 2 + 0.06, SW / 2 - 0.06}) do add("Rail", V(0.12, h, 0.15), c * CF(x, 0, 0), rail, MET) end
			add("Edge", V(SW, 0.09, 0.15), c * CF(0, up and h / 2 - 0.045 or -h / 2 + 0.045, 0), rail, MET)
			-- armoured panes in light frames, bent off each other
			for _, w in ipairs(up and {{0.68, 0.24, 52, 0.62}} or {{-0.38, 0.5, 0, 0.72}, {0.2, 0.2, -45, 0.84}}) do
				local at = c * CF(w[1] * s, w[2], 0) * ANG(0, 0, rad(w[3] * s))
				add("Frame", V(w[4], 0.2, 0.13), at, rib, MET); add("Pane", V(w[4] - 0.13, 0.1, 0.145), at, RGB(120, 182, 194), GLA)
			end
			local vent = c * CF((up and -0.68 or -0.55) * s, up and 0.42 or -0.2, 0)
			add("Vent", V(0.26, 0.5, 0.12), vent, rail, MET)
			for _, x in ipairs({-0.05, 0.05}) do add("VentSlot", V(0.035, 0.4, 0.126), vent * CF(x, 0, 0), BLACK) end
		end
		group = g .. "B"
		add("Foot", V(0.16, 0.1, 1.0), CF(s * (SW - 0.15), 0.05, 0.35), rail, MET)
		rod("Brace", V(s * (SW - 0.15), 0.1, 0.8), V(s * (SW - 0.15), 1.3, 0.07), 0.08, rib)
		local grip = CF(s * SW / 2, 2.0, 0.3) * ANG(0, 0, rad(s * 40)) -- slanted grips, one for each hand
		add("Handle", V(0.09, 0.74, 0.09), grip, BLACK); for _, y in ipairs({-0.33, 0.33}) do add("HandleArm", V(0.07, 0.07, 0.26), grip * CF(0, y, -0.12), BLACK) end
	end
	group = "LB"; rod("Hinge", V(0, 0, 0.05), V(0, SH1, 0.05), 0.15, rib)
	group = "Body"
end
function MAKE.WireSpool() -- the drum of wire carried in the hands, lying flat
	local drum, wire = RGB(52, 53, 55), RGB(178, 181, 184)
	add("Body", V(0.34, 0.76, 0.76), UPR, RGB(104, 106, 108), DIA, CYL)
	for _, y in ipairs({-0.2, 0.2}) do
		add("Flange", V(0.05, 1.05, 1.05), CF(0, y, 0) * UPR, drum, PLA, CYL)
		for i = 0, 17 do add("Rib", V(0.27, 0.012, 0.022), CF(0, y + (y > 0 and 0.028 or -0.028), 0) * ANG(0, i / 18 * 2 * pi, 0) * CF(0.36, 0, 0), RGB(112, 114, 117)) end
	end
	for k = 0, 5 do loop("Coil", CF(0, -0.145 + k * 0.058, 0) * ANG(pi / 2 + rad(k % 2 == 0 and 2 or -2), 0, 0), 0.42 + (k % 2) * 0.03, 0.022, 18, wire) end
	for i = 0, 11 do local a = i * 2.4; add("Barb", V(0.012, 0.11, 0.022), ANG(0, a, 0) * CF(0.47, -0.13 + (i % 5) * 0.06, 0) * ANG(rad(40), 0, rad(35)), STEEL, MET) end
	for i = 0, 2 do add("Strap", V(0.09, 0.44, 0.02), ANG(0, i * 2.1, 0) * CF(0, 0, -0.54), AMBER, FAB); add("StrapTop", V(0.09, 0.02, 0.3), ANG(0, i * 2.1, 0) * CF(0, 0.236, -0.4), AMBER, FAB) end
	add("Hub", V(0.06, 0.24, 0.24), CF(0, 0.23, 0) * UPR, BLACK, PLA, CYL)
	add("Bar", V(1.0, 0.05, 0.1), CF(0, 0.27, 0), BLACK); add("Grip", V(0.34, 0.07, 0.12), CF(0, 0.28, 0), RED)
end
function MAKE.Wire() -- concertina wire filling a circle on the floor
	local R = Gd.INFO.Wire.Radius
	local rng = Random.new(5)
	add("Body", V(0.14, 0.5, 0.5), CF(0, 0.07, 0) * UPR, RGB(44, 45, 47), PLA, CYL)
	for k, z in ipairs({-2.35, -0.8, 0.8, 2.35}) do
		local half = math.sqrt(R * R - z * z) - 0.45
		local tall = k % 2 == 0 and 0.72 or 0.6 -- coil radius
		local turns, seg = math.floor(half * 2 / 0.62), 9
		local last
		for i = 0, turns * seg do
			local t = i / seg
			local a = t * 2 * pi + k
			local p = V(-half + t * (half * 2 / turns) + rng:NextNumber(-0.04, 0.04), tall * 0.94 + sin(a) * tall * 0.94 + 0.03, z + cos(a) * tall)
			if last then
				rod("Coil", last, p, 0.04, i % 9 < 5 and RGB(166, 169, 172) or RGB(138, 136, 131))
				if i % 3 == 0 then add("Barb", V(0.012, 0.19, 0.045), CF(p) * ANG(a, k, rad(45)), STEEL, MET) end
			end
			last = p
		end
	end
end
function MAKE.BPCam() -- armoured glass box with a dome camera behind it. Back on the surface, front +Z
	local W, H, D = 1.5, 1.08, 0.36
	add("Body", V(W - 0.02, H - 0.02, 0.1), CF(0, 0, 0.05), OLIVE_D, MET).solid = true
	add("Back", V(W - 0.36, H - 0.22, 0.05), CF(0, 0, 0.12), RGB(158, 163, 154), MET)
	for _, x in ipairs({-0.44, 0.44}) do for _, y in ipairs({-0.3, 0.3}) do add("Gusset", V(0.22, 0.05, 0.03), CF(x, y, 0.15) * ANG(0, 0, rad(x * y > 0 and 45 or -45)), RGB(112, 117, 108), MET); add("Bolt", V(0.02, 0.06, 0.06), CF(x * 1.12, y * 1.15, 0.15) * OUT, STEEL, MET, CYL) end end
	add("Mount", V(0.05, 0.44, 0.44), CF(0, 0.05, 0.16) * OUT, RGB(96, 100, 98), MET, CYL)
	add("Dome", V(0.31, 0.31, 0.31), CF(0, 0.05, 0.158), RGB(20, 21, 24), GLA, BALL)
	add("Lens", V(0.03, 0.1, 0.1), CF(0, 0.05, 0.302) * OUT, RGB(120, 160, 190), GLA, CYL)
	add("Vent", V(0.38, 0.17, 0.03), CF(0, -0.33, 0.15), RGB(30, 34, 44), MET)
	for i = 0, 3 do add("VentBar", V(0.32, 0.018, 0.012), CF(0, -0.385 + i * 0.037, 0.168), RGB(200, 60, 50), NEO) end
	add("Plate", V(0.09, 0.11, 0.008), CF(0, -0.33, 0.177), AMBER)
	add("Glass", V(W - 0.34, H - 0.12, 0.05), CF(0, 0, D - 0.02), GLASS, GLA)
	for _, s in ipairs({-1, 1}) do
		add("Side", V(0.17, H, D - 0.004), CF(s * (W / 2 - 0.085), 0, D / 2 + 0.002), OLIVE, MET).solid = true
		add("Pocket", V(0.012, 0.5, 0.2), CF(s * W / 2, 0.08, D / 2), RGB(36, 38, 36)); add("Strut", V(0.03, 0.8, 0.045), CF(s * W / 2, 0, D / 2 - 0.13), OLIVE_D, MET)
		for i = 0, 2 do add("Switch", V(0.018, 0.04, 0.05), CF(s * W / 2, -0.08 + i * 0.09, D / 2 + 0.04), i == 1 and AMBER or RGB(150, 154, 150)) end
		rod("Bar", V(-W / 2 + 0.1, s * (H / 2 - 0.03), D - 0.02), V(W / 2 - 0.1, s * (H / 2 - 0.03), D - 0.02), 0.06, STEEL)
		add("TopBar", V(W - 0.33, 0.05, D - 0.05), CF(0, s * (H / 2 - 0.03), D / 2 - 0.03), OLIVE_D, MET)
		add("Light", V(0.075, 0.1, 0.03), CF(s * (W / 2 - 0.085), 0.24, D + 0.01), RGB(235, 50, 40), NEO)
		add("Stripe", V(0.05, 0.1, 0.01), CF(s * (W / 2 - 0.085), 0.37, D + 0.004), AMBER)
		for _, y in ipairs({-0.45, 0.46}) do add("Bolt", V(0.04, 0.08, 0.08), CF(s * (W / 2 - 0.085), y, D + 0.01) * OUT, STEEL, MET, CYL) end
		for i = 0, 2 do add("Slat", V(0.09, 0.02, 0.01), CF(s * (W / 2 - 0.085), -0.12 - i * 0.05, D + 0.004) * ANG(0, 0, rad(25)), OLIVE_D) end
	end
end
function MAKE.Drone() -- a tube between two paddle wheels with the camera in the middle. Faces -Z, centre at the axle
	local green, dark = RGB(70, 84, 68), RGB(46, 54, 47)
	add("Body", V(0.5, 0.2, 0.2), CF(), green, MET, CYL)
	for _, x in ipairs({-0.17, 0.17}) do add("Sleeve", V(0.09, 0.226, 0.226), CF(x, 0, 0), dark, MET, CYL); add("Seam", V(0.012, 0.232, 0.232), CF(x * 0.72, 0, 0), STEEL, MET, CYL) end
	add("Eye", V(0.05, 0.115, 0.115), CF(0, 0.015, -0.09) * OUT, RGB(150, 154, 158), MET, CYL)
	add("EyeIn", V(0.05, 0.092, 0.092), CF(0, 0.015, -0.094) * OUT, BLACK, PLA, CYL)
	add("Lens", V(0.02, 0.06, 0.06), CF(0, 0.015, -0.113) * OUT, RGB(96, 160, 200), GLA, CYL)
	add("Light", V(0.03, 0.026, 0.026), CF(0.085, 0.03, -0.093) * OUT, RGB(90, 200, 255), NEO, CYL)
	add("Sensor", V(0.03, 0.03, 0.03), CF(-0.085, 0.03, -0.093) * OUT, BLACK, PLA, CYL)
	for i = 0, 6 do add("Fin", V(0.014, 0.022, 0.14), CF(-0.12 + i * 0.04, -0.1, 0), RGB(120, 124, 126), MET) end
	rod("Tail", V(0, -0.02, 0.09), V(0, -0.12, 0.3), 0.03, BLACK, PLA)
	add("TailFoot", V(0.1, 0.03, 0.06), CF(0, -0.14, 0.31), BLACK)
	for _, s in ipairs({-1, 1}) do
		group = s < 0 and "WheelL" or "WheelR"
		local c = CF(s * 0.32, 0, 0)
		add("Hub", V(0.15, 0.31, 0.31), c, RGB(36, 37, 40), PLA, CYL)
		add("HubRim", V(0.02, 0.27, 0.27), c * CF(s * 0.071, 0, 0), RGB(88, 118, 110), MET, CYL)
		add("HubCap", V(0.02, 0.21, 0.21), c * CF(s * 0.074, 0, 0), RGB(44, 60, 57), MET, CYL)
		add("HubNut", V(0.03, 0.07, 0.07), c * CF(s * 0.076, 0, 0), RGB(110, 114, 116), MET, CYL)
		for i = 0, 11 do -- fat rounded vanes, set aslant
			add("Paddle", V(0.165, 0.09, 0.09), c * ANG(i / 12 * 2 * pi, 0, 0) * CF(0, 0, -0.168) * ANG(0, 0, rad(30 * s)), i % 2 == 0 and RGB(62, 65, 69) or RGB(50, 52, 56), PLA, CYL)
		end
	end
	group = "Body"
end
function MAKE.PoleCam()
	local enamel=RGB(218,219,208)
	add("Body",V(.48,.46,.09),CF(0,0,.045),enamel,MET)
	rod("Bracket",V(0,.13,.06),V(0,.13,.62),.12,enamel,MET)
	rod("Neck",V(0,.13,.62),V(0,-.08,.62),.17,enamel,MET)
	add("Cap",V(.26,.68,.68),CF(0,-.12,.62)*UPR,enamel,PLA,CYL)
	add("Band",V(.05,.72,.72),CF(0,-.23,.62)*UPR,STEEL,MET,CYL)
	add("Face",V(.57,.57,.57),CF(0,-.24,.62),RGB(46,32,38),GLA,BALL)
	group="Head"
	add("Lens",V(.12,.2,.2),CF(0,-.11,.54)*OUT,BLACK,GLA,CYL)
	add("Light",V(.085,.085,.085),CF(0,-.11,.61),RED,NEO,BALL)
	group="Body"
end

function MAKE.SecCam() -- wall camera: bracket, sun hood, lens. The bracket's back is at z = 0 and it looks along +Z
	add("Body", V(0.42, 0.42, 0.07), CF(0, 0, 0.035), RGB(196, 198, 198), PLA)
	for _, x in ipairs({-0.15, 0.15}) do for _, y in ipairs({-0.15, 0.15}) do add("Screw", V(0.02, 0.05, 0.05), CF(x, y, 0.075) * OUT, GREY, MET, CYL) end end
	rod("Arm", V(0, 0, 0.06), V(0, -0.02, 0.34), 0.11, RGB(170, 172, 172), PLA)
	add("Joint", V(0.19, 0.19, 0.19), CF(0, -0.02, 0.36), GREY, PLA, BALL)
	group = "Head"
	add("Case", V(0.32, 0.3, 0.74), CF(0, 0, 0.3), RGB(206, 208, 208), PLA)
	add("Hood", V(0.38, 0.03, 0.92), CF(0, 0.165, 0.36), RGB(226, 228, 226), PLA)
	add("Face", V(0.28, 0.26, 0.02), CF(0, 0, 0.675), BLACK, PLA)
	add("LensRim", V(0.03, 0.205, 0.205), CF(0, 0.01, 0.69) * OUT, RGB(150, 154, 158), MET, CYL)
	add("Lens", V(0.05, 0.17, 0.17), CF(0, 0.01, 0.69) * OUT, RGB(46, 72, 104), GLA, CYL)
	add("Light", V(0.035, 0.035, 0.02), CF(0.11, -0.1, 0.69), RGB(255, 50, 40), NEO)
	for _, x in ipairs({-0.162, 0.162}) do add("Tag", V(0.004, 0.07, 0.3), CF(x, 0, 0.27), RGB(40, 90, 150), PLA) end
	add("Collar", V(0.336, 0.316, 0.05), CF(0, 0, 0.62), RGB(120, 124, 126), PLA)
	add("Back", V(0.26, 0.24, 0.03), CF(0, 0, -0.08), GREY, PLA)
	group = "Body"
end

local cache = {}
local function specOf(kind)
	if not cache[kind] then spec, group = {}, "Body"; MAKE[kind](); cache[kind] = spec end
	return cache[kind]
end
function Gd.Has(kind) return MAKE[kind] ~= nil end

function Gd.Build(kind, anchored)
	local model = Instance.new("Model"); model.Name = kind
	local list = {}
	for _, d in ipairs(specOf(kind)) do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = d[1], d[2], d[4], d[5]
		if d[6] then p.Shape = d[6] end
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if d[5] == GLA then p.Transparency = (d[1] == "Glass" or d[1] == "Slit") and 0.7 or 0.1; p.Reflectance = 0.08 end
		if kind == "Smoke" or kind == "EMP" then p.Reflectance = 0.03 end
		p.Anchored = anchored ~= false; p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Massless = true; p.CastShadow = kind ~= "Wire" and d[2].Magnitude > 0.2
		if d.solid then p:SetAttribute("Solid", true) end
		p.Parent = model
		if d[1] == "Body" and not model.PrimaryPart then model.PrimaryPart = p end
		table.insert(list, {p, d[3], d[7]})
	end
	return model, list
end

-- ===== posing =====
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
Gd.ease = ease
local LEAF = {L = ANG(0, rad(10), 0), R = ANG(0, rad(-10), 0)} -- the shield's two halves
local function groupCF(kind, g) return kind == "Shield" and LEAF[g:sub(1, 1)] or CFrame.identity end
Gd.SHIELD_TOP = SH1 + SH2 - 0.1
function Gd.ShieldGrip(side) return LEAF[side < 0 and "L" or "R"] * CF(side * SW / 2, 2.0, 0.3) * ANG(0, 0, rad(side * 40)) end -- where a hand holds it
Gd.HEAD = CF(0, -0.02, 0.36) -- where a wall camera's head turns on its bracket
function Gd.Pose(kind, list, frame, u, head) -- head: which way a wall camera's head is turned
	u = u or 1
	if kind == "Wire" then -- springs open from the middle
		local k = 0.12 + 0.88 * ease(u)
		for _, e in ipairs(list) do
			local p = e[2].Position
			e[1].CFrame = frame * CF(p.X * k, p.Y * (0.5 + 0.5 * k), p.Z * k) * e[2].Rotation
		end
		return
	end
	local g = {}
	for _, e in ipairs(list) do
		local c = g[e[3]]
		if not c then c = e[3] == "Head" and Gd.HEAD * (head or CFrame.identity) or groupCF(kind, e[3]); g[e[3]] = c end
		e[1].CFrame = frame * c * e[2]
	end
end

-- ===== placing =====
local REACH = 6
local function solid(ignore)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = ignore; rp.RespectCanCollide = true
	return rp
end
local function person(part) local m = part:FindFirstAncestorOfClass("Model"); return m ~= nil and m:FindFirstChildOfClass("Humanoid") ~= nil end
function Gd.SurfaceFrame(pos, n, look) -- back on the surface, +Z out of it
	local up = Vector3.yAxis
	if math.abs(n.Y) > 0.9 then
		up = V(look.X, 0, look.Z); up = up.Magnitude > 0.01 and up.Unit or Vector3.zAxis
	end
	return CFrame.lookAt(pos + n * 0.01, pos - n, up)
end
-- a reinforced wall has ribs, clamps and boards standing out from its solid face: how far out a hard breach has to sit to lie on top
local FACE = {Sheet = true, Rib = true, Clamp = true, Bolt = true, Plywood = true, BoltStar = true}
local function onTop(frame, half)
	local out, n = 0, frame.ZVector
	for _, p in ipairs(workspace:GetPartBoundsInBox(frame, half or V(HB * 2, HB * 2, 1))) do
		if FACE[p.Name] and p.Parent and p.Parent.Name == "Reinforcement" then
			local c, s = p.CFrame, p.Size
			local half = (math.abs(c.XVector:Dot(n)) * s.X + math.abs(c.YVector:Dot(n)) * s.Y + math.abs(c.ZVector:Dot(n)) * s.Z) / 2
			local d = (c.Position - frame.Position):Dot(n) + half
			if d < 0.5 then out = math.max(out, d) end
		end
	end
	return frame + n * out
end
-- where a breach charge goes (its hands: ChargeClient; the charge itself: MechanicsServer). It lies over the anchors that stick
-- out of the far side of a reinforced wall instead of on the tip of one
local PAD = V(1.7, 2.4, 1)
function Gd.FindBreach(origin, look, ignore)
	local hit = workspace:Raycast(origin, look.Unit * REACH, solid(ignore))
	if not hit or person(hit.Instance) then return nil end
	return onTop(Gd.SurfaceFrame(hit.Position, hit.Normal, look), PAD), hit
end
function Gd.Find(kind, origin, look, ignore)
	look = look.Unit
	local rp = solid(ignore)
	if kind == "HardBreach" or kind == "BPCam" then
		local hit = workspace:Raycast(origin, look * REACH, rp)
		if not hit or person(hit.Instance) then return nil, "AIM AT A WALL" end
		if kind == "HardBreach" then
			if math.abs(hit.Normal.Y) > 0.9 and not (hit.Instance:GetAttribute("SoftFloor") or hit.Instance:GetAttribute("Plank")) then -- floors and ceilings: soft ones and hatches
				local h = hit.Instance
				local m = h.Parent
				if not (h:GetAttribute("Hatch") or m and m.Name == "Reinforcement") then return nil, "NEEDS A WALL, A SOFT FLOOR OR A HATCH" end
				local c = h:GetAttribute("Hatch") and h or m.PrimaryPart or h
				return onTop(Gd.SurfaceFrame(V(c.Position.X, hit.Position.Y, c.Position.Z), hit.Normal, look)), hit
			end
			return onTop(Gd.SurfaceFrame(hit.Position, hit.Normal, look)), hit
		end
		if hit.Normal.Y > 0.7 then -- on the floor it stands up and faces you
			local f = V(-look.X, 0, -look.Z)
			if f.Magnitude < 0.05 then return nil, "AIM FURTHER AWAY" end
			return CFrame.lookAt(hit.Position + V(0, 0.55, 0), hit.Position + V(0, 0.55, 0) - f.Unit), hit
		end
		return Gd.SurfaceFrame(hit.Position, hit.Normal, look), hit
	end
	-- floor things
	local flat = V(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then return nil, "AIM AT THE FLOOR AHEAD" end
	flat = flat.Unit
	local far = kind == "Shield" and 2.7 or kind == "Wire" and 4.6 or 4
	local ahead = workspace:Raycast(origin, look * 7.5, rp)
	local dist = far
	if kind == "Claymore" and ahead and ahead.Normal.Y > 0.7 then dist = math.clamp(((ahead.Position - origin) * V(1, 0, 1)).Magnitude, 1.6, 5) end
	local wall = workspace:Raycast(origin - V(0, 1.2, 0), flat * (dist + 0.6), rp)
	if wall then
		dist = math.min(dist, (wall.Position - origin + V(0, 1.2, 0)).Magnitude - (kind == "Wire" and 1.2 or 0.7))
		if dist < 1.2 then return nil, "TOO CLOSE TO THE WALL" end
	end
	local down = workspace:Raycast(origin + flat * dist, V(0, -9, 0), rp)
	if not down or down.Normal.Y < 0.7 or person(down.Instance) then return nil, "NEEDS A FLOOR" end
	local frame = CFrame.lookAt(down.Position, down.Position + flat)
	if kind == "Shield" then
		local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = ignore; op.RespectCanCollide = true
		local room = workspace:GetPartBoundsInBox(frame * CF(0, 1.9, 0.1), V(3.4, 3.2, 0.5), op)
		if #room > 0 then return nil, "NOT ENOUGH ROOM" end
	end
	return frame, down
end
return Gd

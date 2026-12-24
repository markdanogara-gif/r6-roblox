-- Gadgets: models, numbers and placing rules for everything that isn't a gun, a frag, a flashbang or the soft breach
-- charge. Shared by the menu pictures, the hands (GadgetClient, GrenadeClient) and the server (GadgetServer).
-- Own designs after Mark's pictures in references/gadgets.
--
--   Gd.Build(kind, anchored) -> model, list of {part, offset, group}   (same list shape as Grenade.Build)
--   Gd.Pose(kind, list, frame, u)      u = 0 folded in the hands .. 1 set up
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
Gd.INFO = {
	Smoke      = {way = "Throw", count = 2, keep = 3, Fuse = 1, Time = 12, Radius = 3.4 * M},
	EMP        = {way = "Throw", count = 2, keep = 9, Radius = 2 * M, Time = 9},
	Impact     = {way = "Throw", count = 2, keep = 9, Full = 1 * M, Max = 3 * M, Damage = 60, Hole = 2.3},
	C4         = {way = "Throw", count = 1, keep = 1, Full = 2.5 * M, Max = 5 * M, Damage = 200, Hole = 4.2, electronic = true, pickup = true},
	Alarm      = {way = "Throw", count = 2, keep = 2, Radius = 3 * M, Beep = 0.32, electronic = true, pickup = true},
	HardBreach = {way = "Place", count = 2, keep = 2, Time = 3, Fuse = 4, Burn = 1.6, Hole = 1.9, Damage = 60, Full = 2, Max = 6},
	Claymore   = {way = "Place", count = 2, keep = 2, Time = 1.2, Laser = 2 * M, Arm = 1.2, Delay = 0.25, Full = 2 * M, Max = 6 * M, Damage = 142, electronic = true, pickup = true},
	Shield     = {way = "Place", count = 1, keep = 1, Time = 1.8, pickup = true},
	Wire       = {way = "Place", count = 2, keep = 2, Time = 2, Radius = 1.25 * M, Slow = 0.5, DroneSlow = 0.8, Hits = 2},
	BPCam      = {way = "Place", count = 1, keep = 1, Time = 1.4, electronic = true, pickup = true},
	Drone      = {keep = 2, Speed = 13, Jump = 3, JumpWait = 3, Size = 0.23, pickup = true},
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
local function loop(name, c, r, d, n, col, mat, from, to) -- a ring in c's XY plane, made of short bars
	from, to = from or 0, to or 2 * pi
	for i = 0, n - 1 do
		local a = from + (to - from) * (i + 0.5) / n
		add(name, V(d, r * (to - from) / n + d * 0.4, d), c * CF(cos(a) * r, sin(a) * r, 0) * ANG(0, 0, a), col, mat or MET)
	end
end

local MAKE = {}
function MAKE.Smoke() -- olive canister, light band, lever down one side, pull ring
	add("Body", V(0.44, 0.19, 0.19), UPR, OLIVE, MET, CYL)
	add("Band", V(0.07, 0.193, 0.193), CF(0, -0.1, 0) * UPR, RGB(176, 176, 166), PLA, CYL)
	add("Rim", V(0.02, 0.2, 0.2), CF(0, 0.215, 0) * UPR, OLIVE_D, MET, CYL)
	add("RimLow", V(0.02, 0.2, 0.2), CF(0, -0.215, 0) * UPR, OLIVE_D, MET, CYL)
	add("Fuse", V(0.05, 0.085, 0.085), CF(0, 0.245, 0) * UPR, RGB(96, 82, 62), MET, CYL)
	add("Head", V(0.08, 0.05, 0.12), CF(0, 0.285, 0.01), RGB(96, 82, 62), MET)
	add("SpoonTop", V(0.05, 0.015, 0.1), CF(0, 0.315, 0.06) * ANG(rad(12), 0, 0), GREY, MET)
	add("SpoonSide", V(0.05, 0.32, 0.015), CF(0, 0.15, 0.122) * ANG(rad(-3), 0, 0), GREY, MET)
	loop("Ring", CF(0.075, 0.255, -0.02) * ANG(0, rad(70), 0), 0.055, 0.012, 10, STEEL)
	for i = 0, 2 do add("Mark", V(0.004, 0.03, 0.1 - i * 0.015), CF(-0.094, 0.12 - i * 0.055, 0), RGB(176, 176, 166)) end
end
function MAKE.EMP() -- dark ball in metal staves with copper windows between them, blue seal, screw cap
	add("Body", V(0.27, 0.27, 0.27), CF(), RGB(38, 40, 44), MET, BALL)
	for i = 0, 11 do
		local a = i / 12 * 2 * pi
		for k = -2, 1 do -- each stave follows the ball
			local e = (k + 0.5) * rad(33)
			add("Stave", V(0.052 * math.max(0.55, cos(e)), 0.082, 0.012), ANG(0, a, 0) * ANG(e, 0, 0) * CF(0, 0, -0.137), i % 2 == 0 and RGB(66, 70, 76) or RGB(96, 100, 104), MET)
		end
		if i % 2 == 0 then add("Coil", V(0.024, 0.06, 0.012), ANG(0, a + pi / 12, 0) * ANG(rad(10), 0, 0) * CF(0, 0, -0.137), RGB(206, 104, 60), MET) end
	end
	add("Seal", V(0.022, 0.2, 0.2), CF(0, 0.118, 0) * UPR, RGB(36, 104, 190), NEO, CYL)
	add("Cap", V(0.05, 0.21, 0.21), CF(0, 0.15, 0) * UPR, BLACK, PLA, CYL)
	add("CapIn", V(0.01, 0.13, 0.13), CF(0, 0.177, 0) * UPR, GREY, MET, CYL)
end
function MAKE.Impact() -- pale green ribbed ball, black fuse collar and plunger, big ring
	local g = RGB(118, 142, 96)
	add("Body", V(0.29, 0.29, 0.29), CF(), g, FAB, BALL)
	for i = -2, 2 do
		local y = i * 0.05
		add("Rib", V(0.008, 2 * math.sqrt(0.0212 - y * y) + 0.004, 2 * math.sqrt(0.0212 - y * y) + 0.004), CF(0, y, 0) * UPR, RGB(98, 120, 80), PLA, CYL)
	end
	for i = 0, 3 do add("Mark", V(0.05, 0.026, 0.006), ANG(0, i * pi / 2, 0) * CF(0, 0.025, -0.1455), AMBER) end
	add("Collar", V(0.035, 0.2, 0.2), CF(0, 0.122, 0) * UPR, BLACK, PLA, CYL)
	add("Plunger", V(0.05, 0.15, 0.15), CF(0, 0.15, 0) * UPR, RGB(40, 41, 44), DIA, CYL)
	add("Strap", V(0.022, 0.012, 0.2), CF(0, 0.18, 0), STEEL, MET)
	loop("Ring", CF(0.115, 0.075, 0) * ANG(0, rad(15), 0) * CF(0.04, -0.03, 0), 0.068, 0.014, 12, RGB(170, 164, 150))
end
function MAKE.C4() -- wrapped blocks taped together, with a handset wired onto the front. Back on the surface, front +Z
	for i = -1, 1 do
		add(i == 0 and "Body" or "Block", V(0.125, 0.56, 0.12), CF(i * 0.13, 0, 0.062), i == 0 and OLIVE_D or RGB(72, 76, 50), FAB)
	end
	for _, y in ipairs({-0.19, 0.17}) do add("Tape", V(0.4, 0.07, 0.13), CF(0, y, 0.064), RGB(118, 120, 122), PLA) end
	local b = RGB(38, 112, 176)
	add("Phone", V(0.17, 0.4, 0.05), CF(0.03, 0, 0.15), b)
	add("PhoneTop", V(0.05, 0.17, 0.17), CF(0.03, 0.2, 0.15) * OUT, b, PLA, CYL)
	add("PhoneEnd", V(0.05, 0.17, 0.17), CF(0.03, -0.2, 0.15) * OUT, b, PLA, CYL)
	add("Aerial", V(0.03, 0.13, 0.03), CF(0.095, 0.29, 0.15), BLACK)
	add("Screen", V(0.12, 0.075, 0.006), CF(0.03, 0.12, 0.177), RGB(150, 178, 140), PLA)
	add("Board", V(0.15, 0.12, 0.012), CF(0.03, 0.01, 0.18), RGB(186, 142, 84))
	add("Light", V(0.028, 0.028, 0.02), CF(0.08, 0.045, 0.19), RGB(70, 190, 255), NEO)
	add("Chip", V(0.05, 0.03, 0.014), CF(0.0, 0.03, 0.19), BLACK)
	for r = 0, 3 do for c = -1, 1 do add("Key", V(0.034, 0.02, 0.008), CF(0.03 + c * 0.045, -0.085 - r * 0.034, 0.178), RGB(206, 212, 220)) end end
	local pts = {V(-0.02, 0.05, 0.19), V(-0.1, 0.12, 0.2), V(-0.13, 0.24, 0.16), V(-0.08, 0.31, 0.1)}
	for i = 1, 3 do rod("WireRed", pts[i], pts[i + 1], 0.012, RED, PLA); rod("WireBlk", pts[i] + V(0.03, 0, 0.004), pts[i + 1] + V(0.05, 0.01, 0), 0.012, BLACK, PLA) end
	rod("WireBlk", V(0.09, 0, 0.185), V(0.2, -0.05, 0.17), 0.012, BLACK, PLA); rod("WireBlk", V(0.2, -0.05, 0.17), V(0.17, -0.16, 0.12), 0.012, BLACK, PLA)
end
function MAKE.Alarm() -- flat puck on three arms. Back on the surface, front +Z
	add("Body", V(0.09, 0.22, 0.22), CF(0, 0, 0.05) * OUT, RGB(52, 55, 56), PLA, CYL)
	add("Grille", V(0.012, 0.15, 0.15), CF(0, 0, 0.1) * OUT, RGB(24, 25, 26), DIA, CYL)
	add("Light", V(0.014, 0.05, 0.05), CF(0, 0, 0.106) * OUT, RGB(60, 220, 110), NEO, CYL)
	for i = 0, 2 do
		local a = ANG(0, 0, i * 2 * pi / 3)
		add("Arm", V(0.1, 0.16, 0.07), a * CF(0, 0.14, 0.045), RGB(66, 70, 70))
		add("Foot", V(0.125, 0.09, 0.09), a * CF(0, 0.215, 0.046), RGB(88, 90, 70), PLA)
		add("Tip", V(0.09, 0.125, 0.125), a * CF(0, 0.25, 0.046) * OUT, RGB(88, 90, 70), PLA, CYL)
		add("Slot", V(0.06, 0.01, 0.005), a * CF(0, 0.21, 0.093), BLACK)
		add("Edge", V(0.02, 0.1, 0.02), a * CF(0.045, 0.13, 0.085), RGB(110, 112, 110))
	end
end
function MAKE.Claymore() -- curved olive case on scissor legs, sensor eye on top. Stands on the floor, faces -Z
	local n, R = 7, 1.05 -- the case bends round a circle behind it
	for i = 0, n - 1 do
		local a = rad(-19 + 38 * i / (n - 1))
		local at = CF(0, 0.62, R - 0.1) * ANG(rad(-6), 0, 0) * ANG(0, -a, 0) * CF(0, 0, -R)
		add(i == 3 and "Body" or "Case", V(0.125, 0.4, 0.13), at, RGB(126, 126, 78), PLA)
		add("Front", V(0.125, 0.33, 0.02), at * CF(0, 0, -0.07), RGB(142, 142, 90), PLA)
		add("Lip", V(0.125, 0.03, 0.17), at * CF(0, -0.19, 0), RGB(108, 108, 66), PLA)
		if i % 2 == 1 or i == 0 or i == 6 then add("Emboss", V(0.05, 0.035, 0.008), at * CF(0, -0.02, -0.081), RGB(112, 112, 70), PLA) end
	end
	add("Housing", V(0.2, 0.17, 0.2), CF(0, 0.79, -0.02), RGB(46, 48, 52), MET)
	add("Hood", V(0.22, 0.03, 0.24), CF(0, 0.885, -0.03), RGB(60, 62, 66), MET)
	add("Light", V(0.03, 0.1, 0.1), CF(0, 0.79, -0.125) * OUT, RGB(255, 90, 30), NEO, CYL)
	loop("LensRim", CF(0, 0.79, -0.13), 0.06, 0.02, 12, GREY)
	add("Clip", V(0.05, 0.12, 0.07), CF(0.23, 0.77, 0) * ANG(0, 0, rad(-12)), RED)
	add("Well", V(0.07, 0.05, 0.07), CF(-0.23, 0.73, 0), OLIVE_D)
	for _, x in ipairs({-0.27, 0.27}) do for _, z in ipairs({-0.14, 0.14}) do
		rod("Leg", V(x, 0.33, 0.02), V(x + (x > 0 and 0.04 or -0.04), 0, z), 0.022, STEEL)
	end end
end
-- hard breach: a cloth panel on a pipe frame, with a round hole in the middle. Folds in quarters. Front +Z
local HB, HR = 1.75, 1.2 -- half width, hole radius
Gd.HB_HALF = HB
local function quarter(x, y) return (y >= 0 and "T" or "B") .. (x >= 0 and "R" or "L") end
function MAKE.HardBreach()
	local cloth, trim, pipe = RGB(112, 106, 104), RGB(176, 62, 56), RGB(120, 124, 128)
	local n = 40
	local corner = 1.28 * HB -- the cloth is cut off across the corners
	local function edge(a) -- how far the cloth goes in this direction
		local c, s = math.abs(cos(a)), math.abs(sin(a))
		return math.min((HB - 0.07) / math.max(c, s), corner * 1.32 / (c + s))
	end
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * 2 * pi
		group = quarter(cos(a), sin(a))
		local e = edge(a)
		local w = 2 * pi * e / n * 1.04
		add(i == 0 and "Body" or "Cloth", V(e - HR, w, 0.05), ANG(0, 0, a) * CF((HR + e) / 2, 0, 0.05), cloth, FAB)
		add("Trim", V(0.05, 2 * pi * HR / n * 1.06, 0.075), ANG(0, 0, a) * CF(HR, 0, 0.05), trim, FAB)
		if math.abs(math.abs(cos(a)) - math.abs(sin(a))) < 0.42 then add("Trim", V(0.04, w, 0.07), ANG(0, 0, a) * CF(e, 0, 0.05), trim, FAB) end
	end
	for _, sx in ipairs({-1, 1}) do for _, sy in ipairs({-1, 1}) do
		group = quarter(sx, sy)
		local b = HB - 0.12
		rod("Pipe", V(sx * 0.02, sy * HB, 0.06), V(sx * b, sy * HB, 0.06), 0.07, pipe); rod("Pipe", V(sx * HB, sy * 0.02, 0.06), V(sx * HB, sy * b, 0.06), 0.07, pipe)
		rod("Elbow", V(sx * (b - 0.12), sy * HB, 0.06), V(sx * (HB - 0.03), sy * (HB - 0.03), 0.06), 0.11, GREY, PLA)
		rod("Elbow", V(sx * HB, sy * (b - 0.12), 0.06), V(sx * (HB - 0.03), sy * (HB - 0.03), 0.06), 0.11, GREY, PLA)
		for _, a in ipairs({20, 45, 70}) do -- igniter pads, own mark: a ring round a dot
			if a ~= 45 then
				local r = rad(a)
				local c = CF(sx * cos(r) * 1.47, sy * sin(r) * 1.47, 0.08)
				loop("Pad", c, 0.075, 0.014, 10, RGB(196, 192, 186), PLA); add("PadDot", V(0.012, 0.05, 0.05), c * OUT, RGB(196, 192, 186), PLA, CYL)
			end
		end
		for _, t in ipairs({0.45, 1.05}) do add("Tie", V(0.03, 0.12, 0.1), CF(sx * t, sy * HB, 0.06), BLACK); add("Tie", V(0.12, 0.03, 0.1), CF(sx * HB, sy * t, 0.06), BLACK) end
	end end
	group = "TL"
	add("Igniter", V(0.3, 0.15, 0.09), CF(-0.2, HB - 0.2, 0.1), OLIVE, PLA)
	add("Light", V(0.035, 0.035, 0.03), CF(-0.1, HB - 0.17, 0.155), RGB(255, 60, 40), NEO)
	add("Tape", V(0.09, 0.17, 0.095), CF(-0.27, HB - 0.2, 0.101), AMBER, PLA)
	group = "Body"
end
-- shield: two leaves on a hinge, each a lower plate and an upper one that slides up. Stands on the floor, faces -Z
local SW, SH1, SH2 = 2.15, 1.9, 1.75 -- leaf width, lower and upper plate heights
function MAKE.Shield()
	local dark, rib = RGB(46, 48, 51), RGB(92, 95, 98)
	for _, s in ipairs({-1, 1}) do
		local g = s < 0 and "L" or "R"
		for _, up in ipairs({false, true}) do
			group = g .. (up and "T" or "B")
			local h, y, z = up and SH2 or SH1, up and SH1 + SH2 / 2 - 0.1 or SH1 / 2, up and 0.09 or 0
			local c = CF(s * SW / 2, y, z)
			local bod = add((s < 0 and not up) and "Body" or "Plate", V(SW, h, 0.09), c, dark, MET); bod.solid = true
			add("Scuff", V(SW - 0.3, 0.015, 0.006), c * CF(0, -h * 0.3, -0.047), rib, MET)
			for _, x in ipairs({-SW / 2 + 0.06, SW / 2 - 0.06}) do add("Rail", V(0.12, h, 0.15), c * CF(x, 0, 0), RGB(62, 65, 69), MET) end
			add("Edge", V(SW, 0.09, 0.15), c * CF(0, up and h / 2 - 0.045 or -h / 2 + 0.045, 0), RGB(62, 65, 69), MET)
			-- viewing slits: see-through strips in a light frame, set at angles
			for _, w in ipairs(up and {{-0.38, 0.35, 40}, {0.4, -0.2, -42}} or {{0.3, 0.3, 42}, {-0.35, -0.25, -42}}) do
				local at = c * CF(w[1] * s, w[2], 0) * ANG(0, 0, rad(w[3] * s))
				add("Frame", V(0.8, 0.2, 0.13), at, rib, MET); add("Slit", V(0.66, 0.09, 0.14), at, RGB(120, 176, 190), GLA)
				for _, x in ipairs({-0.37, 0.37}) do add("Bolt", V(0.15, 0.05, 0.05), at * CF(x, 0, 0) * OUT, BLACK, MET, CYL) end
			end
		end
		group = g .. "B"
		add("Foot", V(0.16, 0.1, 1.0), CF(s * (SW - 0.15), 0.05, 0.35), RGB(62, 65, 69), MET)
		rod("Brace", V(s * (SW - 0.15), 0.1, 0.8), V(s * (SW - 0.15), 1.3, 0.07), 0.08, rib)
		add("Handle", V(0.5, 0.07, 0.07), CF(s * SW / 2, 1.2, 0.2), BLACK); for _, x in ipairs({-0.22, 0.22}) do add("HandleArm", V(0.06, 0.06, 0.16), CF(s * SW / 2 + x, 1.2, 0.12), BLACK) end
	end
	group = "LB"; rod("Hinge", V(0, 0, 0.05), V(0, SH1, 0.05), 0.15, rib)
	group = "Body"
end
function MAKE.WireSpool() -- the drum of wire carried in the hands, lying flat
	local drum, wire = RGB(44, 45, 47), RGB(150, 152, 154)
	add("Body", V(0.34, 0.62, 0.62), UPR, RGB(56, 57, 58), PLA, CYL)
	for _, y in ipairs({-0.2, 0.2}) do
		add("Flange", V(0.05, 1.05, 1.05), CF(0, y, 0) * UPR, drum, PLA, CYL)
		for i = 0, 17 do add("Rib", V(0.24, 0.012, 0.02), CF(0, y + (y > 0 and 0.028 or -0.028), 0) * ANG(0, i / 18 * 2 * pi, 0) * CF(0.38, 0, 0), RGB(88, 90, 92)) end
	end
	for k = 0, 5 do loop("Coil", CF(0, -0.145 + k * 0.058, 0) * ANG(pi / 2 + rad(k % 2 == 0 and 2 or -2), 0, 0), 0.42 + (k % 2) * 0.03, 0.022, 18, wire) end
	for i = 0, 11 do local a = i * 2.4; add("Barb", V(0.012, 0.1, 0.012), ANG(0, a, 0) * CF(0.47, -0.13 + (i % 5) * 0.06, 0) * ANG(rad(40), 0, rad(35)), STEEL, MET) end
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
				rod("Coil", last, p, 0.04, i % 9 < 5 and RGB(140, 142, 144) or RGB(118, 116, 112))
				if i % 3 == 0 then add("Barb", V(0.012, 0.17, 0.02), CF(p) * ANG(a, k, rad(45)), STEEL, MET) end
			end
			last = p
		end
	end
end
function MAKE.BPCam() -- armoured glass box with a dome camera behind it. Back on the surface, front +Z
	local W, H, D = 1.5, 1.08, 0.36
	add("Body", V(W, H, 0.1), CF(0, 0, 0.05), OLIVE_D, MET).solid = true
	add("Back", V(W - 0.3, H - 0.26, 0.05), CF(0, 0, 0.12), RGB(104, 108, 98), MET)
	for _, x in ipairs({-0.44, 0.44}) do for _, y in ipairs({-0.3, 0.3}) do add("Gusset", V(0.22, 0.05, 0.03), CF(x, y, 0.15) * ANG(0, 0, rad(x * y > 0 and 45 or -45)), RGB(84, 88, 80), MET) end end
	add("Mount", V(0.06, 0.42, 0.42), CF(0, 0.05, 0.16) * OUT, RGB(58, 60, 62), MET, CYL)
	add("Dome", V(0.32, 0.32, 0.32), CF(0, 0.05, 0.17), RGB(20, 21, 24), GLA, BALL)
	add("Lens", V(0.05, 0.09, 0.09), CF(0, 0.05, 0.315) * OUT, RGB(60, 80, 96), GLA, CYL)
	add("Vent", V(0.38, 0.17, 0.03), CF(0, -0.33, 0.15), RGB(30, 34, 44), MET)
	for i = 0, 3 do add("VentBar", V(0.32, 0.018, 0.012), CF(0, -0.385 + i * 0.037, 0.168), RGB(170, 56, 48), NEO) end
	add("Plate", V(0.09, 0.11, 0.008), CF(0, -0.33, 0.177), AMBER)
	add("Glass", V(W - 0.26, H - 0.12, 0.05), CF(0, 0, D - 0.04), GLASS, GLA)
	for _, s in ipairs({-1, 1}) do
		add("Side", V(0.17, H, D), CF(s * (W / 2 - 0.085), 0, D / 2), OLIVE, MET).solid = true
		rod("Bar", V(-W / 2 + 0.1, s * (H / 2 - 0.03), D - 0.02), V(W / 2 - 0.1, s * (H / 2 - 0.03), D - 0.02), 0.06, STEEL)
		add("TopBar", V(W - 0.3, 0.05, D - 0.05), CF(0, s * (H / 2 - 0.03), D / 2 - 0.03), OLIVE_D, MET)
		add("Light", V(0.075, 0.1, 0.03), CF(s * (W / 2 - 0.085), 0.24, D + 0.01), RGB(235, 50, 40), NEO)
		add("Stripe", V(0.05, 0.1, 0.01), CF(s * (W / 2 - 0.085), 0.37, D + 0.004), AMBER)
		for _, y in ipairs({-0.45, 0.46}) do add("Bolt", V(0.04, 0.08, 0.08), CF(s * (W / 2 - 0.085), y, D + 0.01) * OUT, STEEL, MET, CYL) end
		for i = 0, 2 do add("Slat", V(0.09, 0.02, 0.01), CF(s * (W / 2 - 0.085), -0.12 - i * 0.05, D + 0.004) * ANG(0, 0, rad(25)), OLIVE_D) end
	end
end
function MAKE.Drone() -- a rod between two paddle wheels with the camera in the middle. Faces -Z, centre at the axle
	local green = RGB(50, 58, 50)
	add("Body", V(0.5, 0.2, 0.2), CF(), green, MET, CYL)
	for _, x in ipairs({-0.17, 0.17}) do add("Sleeve", V(0.09, 0.23, 0.23), CF(x, 0, 0), RGB(38, 43, 40), MET, CYL) end
	add("Eye", V(0.1, 0.1, 0.08), CF(0, 0.02, -0.085), RGB(30, 33, 34), MET)
	add("Lens", V(0.02, 0.07, 0.07), CF(0, 0.02, -0.13) * OUT, RGB(80, 120, 150), GLA, CYL)
	add("Light", V(0.02, 0.02, 0.02), CF(0.09, 0.05, -0.09), RGB(90, 200, 255), NEO)
	for i = 0, 6 do add("Fin", V(0.012, 0.02, 0.14), CF(-0.12 + i * 0.04, -0.1, 0), BLACK) end
	rod("Tail", V(0, -0.02, 0.09), V(0, -0.12, 0.3), 0.03, BLACK, PLA)
	add("TailFoot", V(0.1, 0.03, 0.06), CF(0, -0.14, 0.31), BLACK)
	for _, s in ipairs({-1, 1}) do
		group = s < 0 and "WheelL" or "WheelR"
		local c = CF(s * 0.32, 0, 0)
		add("Hub", V(0.15, 0.3, 0.3), c, BLACK, PLA, CYL)
		add("HubCap", V(0.02, 0.2, 0.2), c * CF(s * 0.07, 0, 0), RGB(56, 78, 74), MET, CYL)
		for i = 0, 11 do
			add("Paddle", V(0.16, 0.055, 0.09), c * ANG(i / 12 * 2 * pi, 0, 0) * CF(0, 0, -0.175) * ANG(0, 0, rad(28 * s)), RGB(34, 35, 38), PLA)
		end
	end
	group = "Body"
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
	add("Lens", V(0.05, 0.17, 0.17), CF(0, 0.01, 0.69) * OUT, RGB(40, 52, 66), GLA, CYL)
	add("Light", V(0.03, 0.03, 0.02), CF(0.1, -0.09, 0.69), RGB(255, 50, 40), NEO)
	add("Tag", V(0.004, 0.09, 0.26), CF(0.162, 0, 0.25), RGB(40, 90, 150), PLA)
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
		if d[5] == GLA then p.Transparency = (d[1] == "Glass" or d[1] == "Slit") and 0.55 or 0.1; p.Reflectance = 0.08 end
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

-- ===== folding =====
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
Gd.ease = ease
local function groupCF(kind, g, u)
	if kind == "HardBreach" then -- the top folds down behind, then the right half behind the left
		local top, side = pi * (1 - ease(u / 0.5)), pi * (1 - ease((u - 0.45) / 0.55))
		local cf = CFrame.identity
		if g:sub(1, 1) == "T" then cf = ANG(-top, 0, 0) end
		if g:sub(2, 2) == "R" then cf = ANG(0, side, 0) * cf end
		return cf * CF()
	elseif kind == "Shield" then -- opens like a book, then the top plates slide up
		local open = ease(u / 0.6)
		local s = g:sub(1, 1) == "L" and -1 or 1
		local cf = ANG(0, rad(s > 0 and -170 * (1 - open) - 10 * open or 10 * open), 0)
		if g:sub(2, 2) == "T" then cf = cf * CF(0, -(SH1 - 0.15) * (1 - ease((u - 0.5) / 0.5)), 0) end
		return cf
	end
	return CFrame.identity
end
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
		if not c then c = e[3] == "Head" and Gd.HEAD * (head or CFrame.identity) or groupCF(kind, e[3], u); g[e[3]] = c end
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
function Gd.Find(kind, origin, look, ignore)
	look = look.Unit
	local rp = solid(ignore)
	if kind == "HardBreach" or kind == "BPCam" then
		local hit = workspace:Raycast(origin, look * REACH, rp)
		if not hit or person(hit.Instance) then return nil, "AIM AT A WALL" end
		if kind == "HardBreach" then
			if hit.Normal.Y > 0.9 or hit.Normal.Y < -0.9 then -- floors and ceilings: hatches only
				local h = hit.Instance
				local m = h.Parent
				if not (h:GetAttribute("Hatch") or m and m.Name == "Reinforcement") then return nil, "NEEDS A WALL OR A HATCH" end
				local c = h:GetAttribute("Hatch") and h or m.PrimaryPart or h
				return Gd.SurfaceFrame(V(c.Position.X, hit.Position.Y, c.Position.Z), hit.Normal, look), hit
			end
			return Gd.SurfaceFrame(hit.Position, hit.Normal, look), hit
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
	local far = kind == "Shield" and 3.2 or kind == "Wire" and 4.6 or 4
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

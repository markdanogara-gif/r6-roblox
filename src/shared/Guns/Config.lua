-- Gun data. Every gun in the game is one entry here; the server and client read the same table.
-- Units: studs, seconds, degrees. Damage is out of 100 HP.
-- recoil = list of {up, right} camera kicks in degrees, one per shot; after the list ends it loops from recoilLoop.

local C = {}

C.Shared = {
	HeadKills = true,      -- headshot kills outright
	LimbMult = 0.75,       -- arms and legs
	MaxRange = 600,
	MaxPenetrations = 3,   -- soft surfaces a bullet can pass through
	HipFov = 70,
	AdsSensitivity = 0.7,  -- mouse speed while aiming
	MoveSpread = 1.6,      -- extra hip spread (deg) at full walk speed
}

C.Guns = {
	Ridgeback = {
		Name = "Ridgeback AR", Class = "Assault rifle",
		Damage = 40, FalloffStart = 70, FalloffEnd = 130, FalloffMin = 0.65,
		Penetration = 0.6,
		Rate = 0.08,           -- 750 rpm
		Modes = {"Auto", "Single"},
		Mag = 30, Reserve = 150, Chamber = true,
		ReloadTac = 2.2, ReloadEmpty = 2.8, Equip = 0.5,
		HipSpread = 2.4, AdsSpread = 0.08, AdsTime = 0.22, AdsFov = 52,
		recoil = {{.62,0},{.6,.05},{.58,.1},{.55,.16},{.5,.12},{.46,-.04},{.44,-.16},{.42,-.22},{.4,-.12},{.4,.08},{.4,.2},{.4,.12}},
		recoilLoop = 7, RecoilJitter = 0.06, Recover = 0.35,
		KickBack = 0.12, KickRot = 2.2,
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 1.0, FireVol = 0.9, FireStart = 0.32},  -- file has 0.32 s of silence before the bang
		HipOffset = {0.62, -0.72, -1.25}, EyeDist = 1.35,
	},
	Hornet = {
		-- id stays "Hornet" (other scripts key on it); shown to players as SMG 11
		Name = "SMG 11", Class = "Machine pistol",
		Damage = 27, FalloffStart = 50, FalloffEnd = 100, FalloffMin = 0.55,
		Penetration = 0.5,
		Rate = 0.065,          -- ~920 rpm
		Modes = {"Auto", "Single"},
		Mag = 16, Reserve = 128, Chamber = true,   -- 16+1 = the 17 shots in Mark's spray pictures
		ReloadTac = 2.0, ReloadEmpty = 2.9, Equip = 0.45,
		HipSpread = 1.9, AdsSpread = 0.05, AdsTime = 0.18, AdsFov = 56,
		-- Traced from Mark's 10 m spray picture (Dec 19). Scale: target centre ~1.4 m above the floor = 208 px.
		-- Same angles land half as big at 5 m, which matches his 5 m picture's climb (163 vs 157 px).
		-- Total climb over a mag: 12.4 deg up, 2.7 deg left.
		recoil = {{.629,-.023},{.617,.042},{.655,-.008},{.805,-.443},{.988,-.004},{.499,-.544},{.625,-.755},{.761,.551},
			{.911,-.2},{1.018,-.158},{.606,-.462},{.694,-.554},{.83,-.119},{.968,.054},{1.158,-.142},{.627,.073}},
		recoilLoop = 9, RecoilJitter = 0.03, Recover = 0.4,
		KickBack = 0.09, KickRot = 1.6,
		Sounds = {Fire = "rbxassetid://6862108495", FirePitch = 1.22, FireVol = 0.75, FireStart = 0},
		HipOffset = {0.58, -0.66, -1.15}, EyeDist = 1.25,
	},
	Warden = {
		Name = "Warden P9", Class = "Pistol",
		Damage = 45, FalloffStart = 45, FalloffEnd = 90, FalloffMin = 0.6,
		Penetration = 0.45,
		Rate = 0.13,
		Modes = {"Single"},
		Mag = 15, Reserve = 60, Chamber = true,
		ReloadTac = 1.8, ReloadEmpty = 2.1, Equip = 0.35,
		HipSpread = 1.6, AdsSpread = 0.1, AdsTime = 0.15, AdsFov = 60,
		recoil = {{1.3,.08}},
		recoilLoop = 1, RecoilJitter = 0.18, Recover = 0.75,
		KickBack = 0.16, KickRot = 6,
		Sounds = {Fire = "rbxassetid://92967624763578", FirePitch = 1.0, FireVol = 0.8, FireStart = 0.06},
		HipOffset = {0.5, -0.62, -1.3}, EyeDist = 1.45,
	},
	-- ===== the Siege weapons (Dec 25). Damage, fire rate, magazine and reload times follow Siege's own numbers;
	-- ranges are Siege's metres x 3.25. Mesh and moving parts: Guns/Models and tools/models/siege.py. =====
	M4 = {
		Name = "M4", Class = "Assault rifle",
		Damage = 44, FalloffStart = 85, FalloffEnd = 130, FalloffMin = 0.57,
		Penetration = 0.6,
		Rate = 0.08,           -- 750 rpm
		Modes = {"Auto", "Single"},
		Mag = 30, Reserve = 150, Chamber = true,
		ReloadTac = 2.6, ReloadEmpty = 3.4, Equip = 0.5,
		HipSpread = 2.4, AdsSpread = 0.07, AdsTime = 0.24, AdsFov = 52,
		recoil = {{.6,.02},{.58,.06},{.56,.1},{.54,.08},{.5,0},{.48,-.08},{.46,-.14},{.44,-.1},{.42,.04},{.42,.14},{.42,.1},{.42,-.06}},
		recoilLoop = 7, RecoilJitter = 0.06, Recover = 0.35,
		KickBack = 0.12, KickRot = 2.0,
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 0.96, FireVol = 0.9, FireStart = 0.32},
		HipOffset = {0.62, -0.72, -1.2}, EyeDist = 1.15,
	},
	R4C = {
		Name = "R4-C", Class = "Assault rifle",
		Damage = 39, FalloffStart = 85, FalloffEnd = 130, FalloffMin = 0.57,
		Penetration = 0.6,
		Rate = 60 / 860,
		Modes = {"Auto", "Single"},
		Mag = 25, Reserve = 150, Chamber = true,
		ReloadTac = 2.7, ReloadEmpty = 3.4, Equip = 0.45,
		HipSpread = 2.3, AdsSpread = 0.07, AdsTime = 0.22, AdsFov = 52,
		recoil = {{.62,0},{.64,.04},{.66,.1},{.64,.16},{.6,.12},{.58,.02},{.56,-.1},{.54,-.18},{.54,-.1},{.54,.08},{.54,.16},{.54,.06}},
		recoilLoop = 7, RecoilJitter = 0.08, Recover = 0.32,
		KickBack = 0.11, KickRot = 2.2,
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 1.12, FireVol = 0.9, FireStart = 0.32},
		HipOffset = {0.62, -0.72, -1.15}, EyeDist = 1.15,
	},
	AK12 = {
		Name = "AK-12", Class = "Assault rifle",
		Damage = 45, FalloffStart = 85, FalloffEnd = 130, FalloffMin = 0.55,
		Penetration = 0.65,
		Rate = 60 / 850,
		Modes = {"Auto", "Single"},
		Mag = 30, Reserve = 150, Chamber = true,
		ReloadTac = 2.6, ReloadEmpty = 3.4, Equip = 0.55,
		HipSpread = 2.6, AdsSpread = 0.08, AdsTime = 0.26, AdsFov = 52,
		-- easy for three shots, then it climbs and drifts right
		recoil = {{.52,0},{.54,.04},{.6,.08},{.78,.2},{.8,.26},{.78,.24},{.74,.1},{.7,-.12},{.68,-.2},{.68,.06},{.7,.26},{.7,.2}},
		recoilLoop = 6, RecoilJitter = 0.1, Recover = 0.3,
		KickBack = 0.14, KickRot = 2.6,
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 0.86, FireVol = 0.95, FireStart = 0.32},
		HipOffset = {0.62, -0.72, -1.2}, EyeDist = 1.15,
	},
	F2 = {
		Name = "F2", Class = "Assault rifle",
		Damage = 37, FalloffStart = 85, FalloffEnd = 130, FalloffMin = 0.57,
		Penetration = 0.6,
		Rate = 60 / 980,
		Modes = {"Auto", "Single"},
		Mag = 25, Reserve = 150, Chamber = true,
		ReloadTac = 2.4, ReloadEmpty = 3.1, Equip = 0.5,
		HipSpread = 2.4, AdsSpread = 0.08, AdsTime = 0.24, AdsFov = 52,
		-- Deterministic vertical kick. No die roll or shot counter decides a reversal.
		recoil = {{1.45,0},{1.6,-.08},{1.75,-.16},{1.85,.12},{1.95,.18},{2,-.1}},
		recoilLoop = 4, RecoilJitter = 0, Recover = 0.12,
		KickBack = 0.17, KickRot = 4.2,
		Flip = {Climb = 3.25, Beats = 3},
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 1.22, FireVol = 0.88, FireStart = 0.32},
		HipOffset = {0.6, -0.74, -1.05}, EyeDist = 1.1,
	},
	M590A1 = {
		-- pump shotgun: 8 pellets a shot, one shell at a time into the tube, and a shot stops the loading
		Name = "M590A1", Class = "Shotgun",
		Damage = 48, FalloffStart = 16.25, FalloffEnd = 42.25, FalloffMin = 0.45,
		-- Siege's bands for every pellet shotgun (Y8S3 designer's notes): all of it to 5 m, 75% from 6 to 10 m, 45% from 13 m
		Falloff = {{16.25, 1}, {19.5, 0.75}, {32.5, 0.75}, {42.25, 0.45}},
		Penetration = 0.35,
		Rate = 0.7,            -- ~85 rpm: as fast as the pump goes
		Modes = {"Pump"},
		Mag = 6, Reserve = 54, Chamber = true, -- 60 in all, as in Siege: rotates eat shells
		Pellets = 8, HeadMult = 1.5, -- a single pellet to the head doesn't kill
		-- the cone the pellets stay in, degrees off the aim: from the hip (what the crosshair shows), in the sights, extra at a full walk
		-- (with these a chest shot kills with most of the pattern on him to about 5 m from the hip and 8 m in the sights, now and then at 10,
		-- hardly ever at 13: the shares are Siege's, the cones are measured on our own hitboxes since Ubisoft gives no angles)
		PelletSpread = 4.8, PelletAds = 2.9, PelletMove = 1.4,
		-- a whole pattern landing together opens a hole this wide (radius); a scattered or distant one less, or only pellet marks
		Blast = {Hole = 0.75, Hatch = 0.22, Range = 45}, -- Hatch: how much of a hatch's 3 each pellet takes; Range: past it, marks only
		Wear = 1.5,            -- how many bullets each stray pellet counts for on a soft wall
		ReloadStart = 0.45, ReloadShell = 0.55, ReloadEnd = 0.35, Equip = 0.55,
		HipSpread = 0, AdsSpread = 0, MoveSpread = 0, AdsTime = 0.24, AdsFov = 58, -- the pattern's middle is always the aim
		recoil = {{2.4,.15},{2.4,-.12}},
		recoilLoop = 1, RecoilJitter = 0.3, Recover = 0.75,
		KickBack = 0.3, KickRot = 7,
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 0.6, FireVol = 1.25, FireStart = 0.32},
		HipOffset = {0.6, -0.7, -1.2}, EyeDist = 0.95,
	},
	ITA12 = {
		-- Kiln's other sidearm (Mark, 31 December): a short pump shotgun with no stock. Every number here is an estimate, set from the
		-- M590A1's: a little weaker, a wider pattern, one shell fewer, quicker to bring up
		Name = "ITA 12", Class = "Shotgun",
		Damage = 42, FalloffStart = 16.25, FalloffEnd = 39, FalloffMin = 0.4,
		Falloff = {{16.25, 1}, {19.5, 0.7}, {29.25, 0.7}, {39, 0.4}},
		Penetration = 0.35,
		Rate = 0.7, Modes = {"Pump"},
		Mag = 5, Reserve = 25, Chamber = true,
		Pellets = 8, HeadMult = 1.5,
		PelletSpread = 5.6, PelletAds = 3.6, PelletMove = 1.2,
		Blast = {Hole = 0.75, Hatch = 0.22, Range = 42},
		Wear = 1.5,
		ReloadStart = 0.4, ReloadShell = 0.55, ReloadEnd = 0.35, Equip = 0.4,
		HipSpread = 0, AdsSpread = 0, MoveSpread = 0, AdsTime = 0.2, AdsFov = 60,
		recoil = {{3.0,.2},{3.0,-.16}},
		recoilLoop = 1, RecoilJitter = 0.35, Recover = 0.7,
		KickBack = 0.32, KickRot = 10,
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 0.68, FireVol = 1.2, FireStart = 0.32},
		HipOffset = {0.58, -0.68, -1.15}, EyeDist = 1.1,
	},
	TCSG12 = {
		-- semi-automatic shotgun that fires slugs: one hard, accurate round a pull
		Name = "TCSG12", Class = "Slug shotgun",
		Damage = 50, FalloffStart = 48.75, FalloffEnd = 81.25, FalloffMin = 0.6, -- Siege: 50 (Y11S4), falling from 15 to 25 m to 60% (Y9S4.2)
		Penetration = 0.7,
		Rate = 60 / 450,
		Modes = {"Single"},
		Mag = 10, Reserve = 50, Chamber = true,
		Blast = {Hole = 0.42, Hatch = 0.6, Range = 600}, -- one slug, one small hole: what sets it apart from a marksman rifle, which it otherwise shoots like
		Wear = 6,              -- where it's too spent for that, two in one place open a soft wall
		ReloadTac = 2.5, ReloadEmpty = 3.2, Equip = 0.55,
		HipSpread = 2.2, AdsSpread = 0.05, AdsTime = 0.26, AdsFov = 52,
		recoil = {{1.7,.08},{1.8,-.1},{1.8,.12}},
		recoilLoop = 1, RecoilJitter = 0.2, Recover = 0.55,
		KickBack = 0.24, KickRot = 5,
		Sounds = {Fire = "rbxassetid://76727380063178", FirePitch = 0.7, FireVol = 1.1, FireStart = 0.32},
		HipOffset = {0.62, -0.72, -1.2}, EyeDist = 0.9,
	},
}

-- Defender SMGs. Gameplay tuning values.
for id, d in pairs({
	P90={"P90",22,970,.85,1,50},
	MP7={"MP7",32,900,1.05,1.13},
	MP5={"MP5",27,800,.74,.93},
	VSN={"9x19VSN",34,750,.84,.84},
}) do
	local g = table.clone(C.Guns.Hornet)
	g.Name,g.Class,g.Damage,g.Rate=d[1],"Submachine gun",d[2],60/d[3]
	g.Mag,g.Reserve,g.AdsTime=d[6] or 30,150,.22
	g.Sounds=table.clone(g.Sounds)
	g.Sounds.FirePitch=d[5]
	g.recoil={}
	for i,p in ipairs(C.Guns.Hornet.recoil) do
		g.recoil[i]={p[1]*d[4],p[2]*(id=="VSN" and -.48 or .56)}
	end
	C.Guns[id]=g
end
-- The guns added on 31 December (tools/blender/arsenal.py). Damage, fire rate, magazine and rifle reloads are from published
-- figures; ranges, spread, handling and every recoil number are estimates, shaped after how each gun is described.
-- first = how much harder the first rounds kick, up = degrees a round, drift = where it leans, wave = how much it wanders after that
local function pattern(first, up, drift, wave)
	local out = {}
	for i = 1, 14 do
		local k = i <= 2 and first or i <= 6 and 1 or .92
		out[i] = {up * k, i <= 6 and drift * i / 6 or drift * .3 + wave * math.sin((i - 6) * 1.15)}
	end
	return out
end
local R, S9 = "Assault rifle", "Submachine gun"
for id, d in pairs({ -- from = whose handling and borrowed bang it starts from
	L85 = {from="M4", "L85A2", R, 47, 670, 30, 150, 2.7, 3.3, .22, pattern(1.1,.5,.14,.07), .9},
	AUG = {from="M4", "AUG A2", R, 42, 720, 30, 150, 2.6, 3.3, .22, pattern(1.25,.54,-.16,.1), 1.02},
	G36C = {from="R4C", "G36C", R, 38, 780, 30, 150, 2.4, 3.3, .22, pattern(1.05,.6,-.1,.16), 1.06},
	C416 = {from="R4C", "416-C", R, 38, 740, 25, 150, 2.4, 3.4, .22, pattern(1.3,.56,.06,.14), 1.1},
	SR25 = {from="M4", "SR-25", "Marksman rifle", 61, 450, 20, 100, 2.7, 3.5, .22, {{1.15,.06},{1.2,-.1},{1.2,.1}}, .78},
	M249 = {from="AK12", "M249", "Light machine gun", 48, 650, 100, 200, 5.4, 6.2, .22, pattern(1.3,.56,.1,.12), .8},
	UMP = {from="Hornet", "UMP45", S9, 42, 600, 25, 150, 2.4, 3.1, .22, pattern(1.05,.44,.06,.05), .82},
	EVO = {from="Hornet", "Scorpion EVO", S9, 23, 1080, 40, 160, 2.3, 3.0, .2, pattern(1.1,.5,.1,.3), 1.2},
	Vector = {from="Hornet", "Vector .45", S9, 23, 1200, 25, 150, 2.2, 2.9, .2, pattern(.8,.36,-.05,.1), 1.1},
}) do
	local g = table.clone(C.Guns[d.from])
	g.Name, g.Class, g.Damage, g.Rate, g.Mag, g.Reserve = d[1], d[2], d[3], 60 / d[4], d[5], d[6]
	g.ReloadTac, g.ReloadEmpty, g.AdsTime, g.recoil, g.recoilLoop = d[7], d[8], d[9], d[10], #d[10] > 3 and 7 or 1
	g.Sounds = table.clone(g.Sounds); g.Sounds.FirePitch = d[11]
	C.Guns[id] = g
end
C.Guns.SR25.Modes, C.Guns.SR25.Penetration, C.Guns.SR25.Recover = {"Single"}, .8, .55
C.Guns.SR25.KickBack, C.Guns.SR25.KickRot = .2, 4
C.Guns.M249.Chamber, C.Guns.M249.Modes, C.Guns.M249.HipSpread, C.Guns.M249.Equip = false, {"Auto"}, 3.4, .75 -- fires from an open bolt: no round waiting in it
C.Order = {"L85","AUG","G36C","C416","SR25","M249","UMP","EVO","Vector","MP7","MP5","P90","VSN","Ridgeback", "M4", "R4C", "AK12", "F2", "M590A1", "TCSG12", "ITA12", "Hornet", "Warden"} -- every gun the server and HUD keep ammo for

-- Borrowed sounds. How each gun is built out of its Sounds.Fire (and our own samples, once imported) is in Guns/GunSound.
C.Sounds = {
	MagOut = "rbxassetid://73101374043473",
	MagIn = "rbxassetid://137782748730401",
	Chamber = "rbxassetid://129779485177363",
	Dry = "rbxassetid://72166668675269",
	Hit = "rbxassetid://3748776946",
}
-- seconds of silence to skip at the start of each file (measured Dec 19)
C.SoundStart = {MagOut = 0.1, Hit = 0.06, Chamber = 0.04}

-- damage after range falloff
function C.RangeMult(g, dist)
	if g.Falloff then -- {studs, share} points, straight lines between them
		local a = g.Falloff[1]
		if dist <= a[1] then return a[2] end
		for i = 2, #g.Falloff do
			local b = g.Falloff[i]
			if dist <= b[1] then return a[2] + (b[2] - a[2]) * (dist - a[1]) / (b[1] - a[1]) end
			a = b
		end
		return a[2]
	end
	if dist <= g.FalloffStart then return 1 end
	local k = math.clamp((dist - g.FalloffStart) / (g.FalloffEnd - g.FalloffStart), 0, 1)
	return 1 + (g.FalloffMin - 1) * k
end

-- the cone a shotgun's pellets stay in, in degrees. ads: 0 hip to 1 in the sights; move: 0 still to 1 full walk
function C.Cone(g, ads, move)
	return g.PelletSpread + (g.PelletAds - g.PelletSpread) * ads + g.PelletMove * move * (1 - ads)
end

-- where a shotgun's pellets go: the same on the shooter's screen and the server, from the shot's seed.
-- One near the middle, the rest shared out round it, all inside the cone (degrees; the hip's if not given)
function C.Pellets(g, dir, seed, cone)
	local rng, aim, out = Random.new(seed), CFrame.lookAt(Vector3.zero, dir), {}
	local turn, wide = rng:NextNumber() * math.pi * 2, math.rad(cone or g.PelletSpread)
	for i = 1, g.Pellets do
		local r, a = wide * math.sqrt(rng:NextNumber()), turn + (i + rng:NextNumber()) / (g.Pellets - 1) * math.pi * 2
		if i == 1 then r *= 0.3 end
		out[i] = (aim * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
	end
	return out
end

function C.Recoil(g, i)
	local n = #g.recoil
	if i > n then i = g.recoilLoop + ((i - g.recoilLoop) % (n - g.recoilLoop + 1)) end
	return g.recoil[math.clamp(i, 1, n)]
end

-- Use the sight line before pellet spread. Limit the contribution of a mouse flick
-- to the kick of one round. Correcting aim brings the muzzle back down.
function C.FlipPhase(g, elapsed)
	-- Accelerate through the final frame. The last shot lands on the last beat.
	local t = math.clamp(elapsed / (g.Flip.Beats * g.Rate), 0, 1)
	return t * (0.55 + 0.45 * t)
end

-- The support hand loses contact before the gun rolls over. Work from the
-- unturned grip so the palm can't be dragged around the firing wrist.
function C.SupportSlip(contact, rest, rise, phase, scale)
	local slide = math.clamp((rise-0.24)/0.58,0,1)
	local loose = slide*slide*(3-2*slide)
	local drop = math.sqrt(phase)
	local offset = Vector3.new(-.13*slide-.42*drop, -.10*slide-.46*phase, .29*slide+.16*drop)
	local wrist = rest * CFrame.new(offset*scale) * CFrame.Angles(-.22*slide,-.34*drop,-.8*slide-.52*drop)
	return contact:Lerp(wrist,loose), slide > .62
end

function C.Loss(b, g, aim, now)
	local pitch = math.deg(math.asin(math.clamp(aim.Y,-1,1)))
	if not b.t or now-b.t > 0.22 then b.rise, b.pitch = 0, pitch end
	b.rise = math.clamp(b.rise + math.min(2.1, pitch-b.pitch), 0, g.Flip.Climb)
	b.t, b.pitch = now, pitch
	return b.rise/g.Flip.Climb
end
return C

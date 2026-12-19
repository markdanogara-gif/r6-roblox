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
		ReloadTac = 2.0, ReloadEmpty = 2.6, Equip = 0.45,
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
		ReloadTac = 1.6, ReloadEmpty = 2.0, Equip = 0.35,
		HipSpread = 1.6, AdsSpread = 0.1, AdsTime = 0.15, AdsFov = 60,
		recoil = {{1.3,.08}},
		recoilLoop = 1, RecoilJitter = 0.18, Recover = 0.75,
		KickBack = 0.16, KickRot = 6,
		Sounds = {Fire = "rbxassetid://92967624763578", FirePitch = 1.0, FireVol = 0.8, FireStart = 0.06},
		HipOffset = {0.5, -0.62, -1.3}, EyeDist = 1.45,
	},
}

C.Order = {"Ridgeback", "Hornet"} -- pistol removed from the loadout (Dec 19); its stats stay above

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
	if dist <= g.FalloffStart then return 1 end
	local k = math.clamp((dist - g.FalloffStart) / (g.FalloffEnd - g.FalloffStart), 0, 1)
	return 1 + (g.FalloffMin - 1) * k
end

function C.Recoil(g, i)
	local n = #g.recoil
	if i > n then i = g.recoilLoop + ((i - g.recoilLoop) % (n - g.recoilLoop + 1)) end
	return g.recoil[math.clamp(i, 1, n)]
end

return C

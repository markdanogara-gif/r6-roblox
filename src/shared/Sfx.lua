-- Event-driven sound cues (ReplicatedStorage.Sfx), shared by every gadget, grenade and wall hit.
--
-- Each cue is ONE short sound cut from Mark's recordings (repo audio/cues/*.ogg, cut points in
-- audio/cues/cues.json), played at the moment its gameplay event happens - never a whole recording, never
-- a timed delay. Why (Dec 20 audio fix):
--   * Before, the server created a brand-new Sound for every clank/explosion. Each client only started
--     downloading that audio when the Sound reached it, so clanks came late (worst on the first throws).
--     Now every client preloads every cue at join and plays a clone of a ready template instantly.
--   * Two of the four "clank" pieces for each grenade were really the equip / pin-pull handling from the
--     start of the recording, so bounces played handling sounds (out of order). Each stage now has its
--     own cue: Equip, Throw, Impact (first touch), Bounce, Roll, and the detonation.
--   * The breach charge played one 2 s clip from the start of the hold; it now plays Unfold, Press and
--     Stick when the animation actually reaches those stages (and stops them if you let go).
-- Every play is its own Sound, so overlapping cues and several gadgets never cut each other off.
--
-- API (same on server and client):
--   Sfx.Play(name, where, vol)  where = Vector3 (fixed spot), BasePart/Attachment (follows it) or nil (2D).
--     Server: plays for every client.  Client: plays locally at once (no network wait), and for cues
--     marked client = true the server passes it on to the other players.
--   Returns the Sound on the client (so a cancelled action can :Stop() it). On the server it returns a
--   handle: Sfx.Stop(handle) stops that sound on every client (a cancelled server-side hold).
--
-- UPLOADS: every file has a name (files = Mark's recordings, audio/cues; synth = made by tools/make_weapon_audio.py,
-- audio/weapons). A file is in the game once its name has an id, from either of these:
--   * S.FILE_IDS below: ["drone-throw"] = 123, or
--   * a Sound named like the file (with or without .ogg) put in ReplicatedStorage.SoundImports, SoundService or workspace:
--     that is what Studio makes when an imported sound is inserted, so nothing has to be typed in.
-- A cue plays its files, else S.IDS (older uploads), else synth, else fallback (borrowed), else nothing.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local S = {}

-- roll = {min, max} distance in studs (full volume inside min). pv = random pitch variation (+/-).
local NEAR, MID, FAR = {6, 70}, {12, 130}, {45, 600}
S.CUES = {
	-- ===== frag grenade (Grenade.wav) =====
	FragEquip  = {files = {"frag-equip"}, vol = 1.0, roll = NEAR, client = true},   -- taken out, pin pulled (key pressed)
	FragThrow  = {files = {"frag-throw"}, vol = 0.9, roll = NEAR, client = true},   -- leaves the hand (key released)
	FragImpact = {files = {"frag-impact"}, vol = 1.0, roll = MID, fallback = {110876586433346}},          -- first touch of a surface
	FragBounce = {files = {"frag-bounce-1", "frag-bounce-2", "frag-bounce-3"}, vol = 1.0, roll = MID, pv = 0.04,
		fallback = {116272601848944}},                                                                    -- every later bounce
	FragRoll   = {files = {"frag-roll"}, vol = 0.6, roll = MID, pv = 0.05, fallback = {116272601848944}}, -- rolling along the floor
	FragExplode = {files = {"frag-explode"}, vol = 1.2, roll = FAR, loud = true, fallback = {119756697667565}},
	-- ===== flashbang (Flashbang.wav) =====
	FlashEquip  = {files = {"flash-equip"}, vol = 1.0, roll = NEAR, client = true},
	FlashThrow  = {files = {"flash-throw"}, vol = 0.9, roll = NEAR, client = true},
	FlashImpact = {files = {"flash-impact"}, vol = 1.0, roll = MID, fallback = {129488658215834}},
	FlashBounce = {files = {"flash-bounce-1", "flash-bounce-2", "flash-bounce-3"}, vol = 1.0, roll = MID, pv = 0.04,
		fallback = {97193808763730}},
	FlashRoll   = {files = {"flash-bounce-2", "flash-bounce-3"}, vol = 0.45, roll = MID, pv = 0.06, fallback = {97193808763730}},
	FlashBang   = {files = {"flash-bang"}, vol = 1.0, roll = FAR, loud = true, fallback = {101724816726500}},
	-- ===== breach charge (Breach charge.wav) =====
	BreachEquip  = {files = {"breach-equip"}, vol = 1.0, roll = NEAR, client = true},   -- tool taken out
	BreachUnfold = {files = {"breach-unfold"}, vol = 1.0, roll = NEAR, client = true},  -- hold reaches the unfold stage
	BreachPress  = {files = {"breach-press"}, vol = 1.0, roll = MID, client = true},    -- pushed onto the wall
	BreachStick  = {files = {"breach-stick"}, vol = 1.0, roll = MID, client = true},    -- hold complete, charge set
	BreachClick  = {files = {"breach-click"}, vol = 1.0, roll = NEAR, client = true},   -- detonator pressed
	BreachBlast  = {files = {"breach-blast"}, vol = 1.4, roll = FAR, loud = true, fallback = {138917141510975}},
	-- ===== walls (Punching soft wall.wav, Bullets hitting wall.wav) =====
	WallPunch  = {files = {"wall-punch-1", "wall-punch-2", "wall-punch-3", "wall-punch-4"}, vol = 1.0, roll = MID, pv = 0.04,
		fallback = {126645609816652}},
	WallBullet = {files = {"wall-bullet-1", "wall-bullet-2", "wall-bullet-3", "wall-bullet-4", "wall-bullet-5",
		"wall-bullet-6", "wall-bullet-7"}, vol = 0.7, roll = MID, pv = 0.05, fallback = {131036980739699}},
	-- ===== window glass (free Creator Store sounds: Roblox's glass_shatter_09 / 01 / 02, daon's glass_impact_bullet4 / 3) =====
	GlassCrack = {fallback = {116374735080767, 93748663519982}, vol = 0.9, roll = MID, pv = 0.06}, -- a bullet that only cracks it
	GlassBreak = {fallback = {139826391278483, 118987440163311, 74769245504800}, vol = 1.2, roll = {10, 160}, pv = 0.05},
	-- every bullet going into a wall or barricade
	SoftHit5 = {fallback = {126645609816652}, vol = 0.3, pitch = 1.7, pv = 0.08, roll = MID},
	BeamHit = {fallback = {9119072660, 9119072674}, vol = 0.45, pitch = 1.25, pv = 0.08, roll = MID}, -- and one that hits a steel floor beam
	BarricadeMelee  = {fallback = {126645609816652}, vol = 1.0, roll = MID, pv = 0.08},
	-- whole recordings (not cut): the barricade build / teardown animations are timed to them (Destruction
	-- D.BARRICADE_TIME / D.BARRICADE_REMOVE), played from the start of the hold and stopped if it's cancelled
	-- segments = {from, to} pieces of the recording played back to back at normal speed (skips the quiet gaps),
	-- so the build fits ~2.4 s and the teardown ~1.5 s (Mark). Times match Destruction D.BARRICADE_TIME / _REMOVE.
	BarricadeBuild  = {files = {"barricade-build"}, vol = 1.0, roll = MID,   -- Barricade Build.wav: 4 hammer hits, 1.42 s
		segments = {{1.72, 2.04}, {2.20, 2.46}, {3.26, 3.60}, {3.90, 4.40}}}, -- (0-1.3 s = footsteps, cut; 4 staples: Mark)
	BarricadeRemove = {files = {"barricade-remove"}, vol = 1.0, roll = MID,  -- Barricade Removal.wav, 2.57 s -> 1.50 s
		segments = {{0.28, 0.40}, {0.50, 1.88}}},
	-- ===== bomb mode: the defuser is a hard case with a keyboard, a screen and an aerial (real case, aerial and key sounds
	-- from Roblox's own library). DefuserClient plays each as the hands do it =====
	DefuserDown  = {fallback = {9113589156, 9113589166}, vol = 1.0, roll = MID, pv = 0.04},          -- the case set on the floor
	DefuserOpen  = {fallback = {9113590591, 9113591012}, vol = 1.0, roll = MID, pv = 0.03},          -- catches and lid
	DefuserAerial = {fallback = {9119960999, 9119960755}, vol = 0.8, roll = MID, pv = 0.03},         -- pulled up
	DefuserWork  = {synth = {"defuser-work"}, fallback = {9116149587}, vol = 0.9, roll = MID},       -- typing, stopped when they let go
	DefuserShut  = {fallback = {9113590473, 9113590375}, vol = 0.9, roll = MID, pv = 0.04},          -- packed away again
	DefuserHack  = {fallback = {9118139616, 9118139573, 9118131995}, vol = 0.9, roll = MID, pv = 0.06}, -- a defender's device clipped on
	DefuserSet   = {synth = {"defuser-set"}, fallback = {9117060548}, vol = 1.0, roll = MID},        -- planted
	DefuserBeep  = {synth = {"defuser-beep"}, fallback = {9114234404}, vol = 1.0, roll = {14, 150}}, -- once planted, quicker towards the end
	-- ===== gadgets. Smoke, hard breach, claymore and drone use Mark's recordings once they're imported (files = ...). Until
	-- then, and for the rest, sounds of the real thing from Roblox's own library (ProSoundEffects). Never the frag's, flashbang's
	-- or breach charge's own sounds (Mark, Dec 26), except the impact grenade's bang and the hard breach's =====
	-- the smoke's metal clanks are Mark's flashbang recordings: asked for back, so keep them (Dec 26)
	SmokeEquip  = {files = {"smoke-equip"}, vol = 1.0, roll = NEAR, client = true, fallback = {100746223856628}},
	SmokeThrow  = {files = {"smoke-throw"}, vol = 0.9, roll = NEAR, client = true, fallback = {92790130135371}},
	SmokeImpact = {vol = 1.0, roll = MID, fallback = {116680105100332}},
	SmokeBounce = {vol = 1.0, roll = MID, pv = 0.05, fallback = {114635677930807, 92157395557550}},
	SmokeRoll   = {vol = 0.45, roll = MID, pv = 0.05, fallback = {92157395557550}},
	SmokeDeploy = {files = {"smoke-deploy"}, vol = 1.1, roll = {14, 140}}, -- Mark's Smoke grenade.wav: the gas bursting out. Nothing stands in for it (Mark)
	HardBreachEquip  = {files = {"hardbreach-equip"}, vol = 0.9, roll = NEAR, client = true, fallback = {9113241598, 9113241463}},
	HardBreachPlace  = {files = {"hardbreach-place"}, vol = 1.0, roll = MID, client = true, fallback = {9118266789, 9118266553}},
	HardBreachSet    = {vol = 1.0, roll = MID, fallback = {9116673678}},
	HardBreachArm    = {files = {"hardbreach-arm"}, vol = 1.0, roll = MID, fallback = {9125388626}},
	HardBreachBurn   = {files = {"hardbreach-burn"}, synth = {"thermite-burn"}, vol = 1.0, roll = FAR, fallback = {9114447505}},
	HardBreachBlast  = {files = {"hardbreach-blast"}, vol = 1.4, roll = FAR, loud = true, pitch = 0.85, fallback = {128580210727523}},
	ClaymoreEquip  = {files = {"claymore-equip"}, vol = 0.9, roll = NEAR, client = true, fallback = {9113242237, 9113242188}},
	ClaymorePlace  = {files = {"claymore-place"}, vol = 0.9, roll = MID, client = true, fallback = {9125759320}},
	ClaymoreSettle = {files = {"claymore-settle"}, vol = 1.0, roll = MID, fallback = {9117554954}},
	ClaymoreArm    = {files = {"claymore-arm"}, vol = 1.0, roll = MID, fallback = {9117060347}},
	ClaymoreTrip   = {vol = 1.0, roll = MID, fallback = {9118138192}},
	ClaymoreBlast  = {vol = 1.3, roll = FAR, loud = true, pitch = 1.1, fallback = {3149249837}},
	-- drone: small electric motors, plastic on the floor. Never a grenade's sounds (Mark). Sounds from Roblox's own library
	-- (ProSoundEffects) until the recordings are imported
	DroneReady = {files = {"drone-ready"}, vol = 0.7, roll = NEAR, client = true, fallback = {9119291341}},
	DroneThrow = {files = {"drone-throw"}, vol = 0.6, roll = MID, client = true, fallback = {9120718279}},
	DroneLand  = {synth = {"drone-land"}, vol = 0.8, roll = MID, client = true, pv = 0.06, fallback = {9117556114, 9117558803}},
	DroneHop   = {synth = {"drone-hop"}, vol = 0.6, roll = MID, client = true, pv = 0.05, fallback = {9119281360}},
	DroneMotor = {synth = {"drone-motor"}, vol = 0.35, roll = NEAR, fallback = {9119281546}}, -- looped by GadgetClient while a drone rolls
	EMPEquip = {vol = 0.9, roll = NEAR, client = true, fallback = {9113823745, 9113823418}}, EMPThrow = {vol = 0.8, roll = NEAR, client = true, fallback = {9120708843, 9120708588}},
	EMPImpact = {vol = 0.8, roll = MID, pv = 0.05, fallback = {9119240041}},
	EMPBurst = {vol = 1.2, roll = FAR, fallback = {9118067764}},
	ImpactEquip = {vol = 0.9, roll = NEAR, client = true, fallback = {9113824230, 9113823418}}, ImpactThrow = {vol = 0.8, roll = NEAR, client = true, fallback = {9120709480, 9120708588}},
	ImpactImpact = {vol = 0.6, roll = MID, fallback = {9117554954}},
	ImpactBlast = {vol = 1.1, roll = FAR, loud = true, fallback = {125152248226078}}, -- a grenade, so it keeps the grenade's bang
	C4Equip = {vol = 0.9, roll = NEAR, client = true, fallback = {9113242188, 9113241463}}, C4Throw = {vol = 0.8, roll = NEAR, client = true, fallback = {9120708588, 9120709477}},
	C4Impact = {vol = 0.7, roll = MID, fallback = {9119240041}}, C4Stick = {vol = 0.9, roll = MID, fallback = {9114200237}},
	C4Blast = {vol = 1.4, roll = FAR, loud = true, pitch = 0.85, fallback = {3149249837}},
	AlarmEquip = {vol = 0.8, roll = NEAR, client = true, fallback = {9113823418, 9113824230}}, AlarmThrow = {vol = 0.8, roll = NEAR, client = true, fallback = {9120708843, 9120709477}},
	AlarmImpact = {vol = 0.6, roll = MID, fallback = {9117554954}}, AlarmStick = {vol = 0.8, roll = MID, fallback = {9119727934}},
	AlarmBeep = {vol = 0.9, roll = {10, 100}, fallback = {9117060548}},
	ShieldEquip = {vol = 0.9, roll = NEAR, client = true, fallback = {9118267288, 9118266553}}, ShieldPlace = {vol = 1.0, roll = MID, client = true, fallback = {9125626478, 9125626484}},
	ShieldSet = {vol = 1.2, roll = MID, pitch = 0.9, fallback = {9116673944}},
	ShieldHit = {vol = 0.7, roll = MID, pv = 0.08, fallback = {9119072660, 9119072674}}, ShieldBreak = {vol = 1.1, roll = MID, pitch = 0.8, fallback = {9116603727}},
	WireEquip = {vol = 0.8, roll = NEAR, client = true, fallback = {9113763590, 9113763639}}, WirePlace = {vol = 0.8, roll = MID, client = true, fallback = {9113758601}},
	WireSet = {vol = 1.0, roll = MID, fallback = {9125434858}},
	WireRustle = {vol = 0.7, roll = MID, client = true, pv = 0.15, fallback = {9113763590, 9113763639, 9113754786}},
	WireHit = {vol = 1.0, roll = MID, pv = 0.08, fallback = {9125434829}}, WireBreak = {vol = 1.0, roll = MID, pitch = 0.9, fallback = {9113755181}},
	BPCamEquip = {vol = 0.9, roll = NEAR, client = true, fallback = {9113241598, 9113242237}}, BPCamPlace = {vol = 1.0, roll = MID, client = true, fallback = {9116728376}},
	BPCamSet = {vol = 1.0, roll = MID, fallback = {9116673771}},
	GadgetPickup = {vol = 0.9, roll = NEAR, fallback = {9113242237, 9113242188}}, GadgetBreak = {vol = 0.9, roll = MID, pv = 0.06, pitch = 1.3, fallback = {139826391278483}},
	GadgetDud = {vol = 0.7, roll = NEAR, fallback = {9118138519}},
	CamOpen = {vol = 0.6, fallback = {9117028601}}, CamClose = {vol = 0.6, fallback = {9117029050}},
	CamSwitch = {vol = 0.5, fallback = {9117028315}},
	-- the rope: a snap link and hands on the rope to hook on, boots on the wall, the rope running through the descender
	RappelHook = {vol = 0.9, roll = MID, client = true, pv = 0.04, fallback = {9116728376, 9116728377}}, RappelGrab = {vol = 0.9, roll = MID, client = true, pv = 0.05, fallback = {9118714577, 9118714980}},
	RappelClimb = {vol = 0.8, roll = MID, client = true, pv = 0.05, fallback = {9118713951}}, RappelSlide = {vol = 0.45, roll = NEAR, client = true, pv = 0.08, fallback = {9118718610}},
	RappelTurn = {vol = 0.8, roll = NEAR, client = true, pv = 0.05, fallback = {9118716580}}, RappelCreak = {vol = 0.5, roll = NEAR, client = true, pv = 0.06, fallback = {9118720383, 9117952181}},
	RappelSwing = {vol = 0.6, roll = MID, client = true, pv = 0.05, fallback = {9120709477, 9120709480}},
	RappelStep = {vol = 0.45, roll = {8, 90}, client = true, pv = 0.08, fallback = {9114523161, 9114523345, 9114523358, 9114523629, 9114523636, 9114523612}},
	RappelKick = {vol = 0.9, roll = MID, client = true, pv = 0.05, pitch = 0.9, fallback = {9114523351, 9114523358}}, RappelLand = {vol = 1.0, roll = MID, client = true, pv = 0.05, pitch = 0.8, fallback = {9114523161, 9114523629}},
	GunSlam = {vol = 0.8, roll = NEAR, pv = 0.08, fallback = {9113523399, 9113524237}}, -- the F2 trial: the gun wrenched round out of the left hand
	MeleeSwing = {synth = {"melee-swing"}, vol = 0.5, roll = NEAR, client = true, pv = 0.05, -- the swoosh
		fallback = {9120972321, 9120972323, 9120972444}},
	KnifeHit = {synth = {"knife-hit"}, vol = 0.9, roll = MID, pv = 0.05, fallback = {9116197520, 9116197517, 9116197790}},
}

-- Uploaded ids (Mark imported audio/cues Dec 20; each checked by name with GetProductInfo). Variants may be a subset of files.
S.IDS = {
	FragEquip = {104905198314698}, FragThrow = {117040995559862}, FragImpact = {81580232018657},
	FragBounce = {101739777625190, 120445031638248, 92556603893040}, FragRoll = {120314069757192},
	FragExplode = {125152248226078},
	FlashEquip = {100746223856628}, FlashThrow = {92790130135371}, FlashImpact = {116680105100332},
	FlashBounce = {114635677930807, 92157395557550}, FlashRoll = {92157395557550}, FlashBang = {72861469229007},
	BreachEquip = {100640732604676}, BreachUnfold = {78221844873695}, BreachPress = {81604939900257},
	BreachStick = {84721635015280}, BreachClick = {94132381437254}, BreachBlast = {128580210727523},
	WallPunch = {88367694561647, 72015519820107, 112764747709601, 85566733678451},
	WallBullet = {119892884465101, 129983745203417, 127323666889982, 76519719897843, 131286461665915,
		135232841942131, 133029742630054},
	-- Mark's barricade recordings (imported Dec 21 as the original .wav files, full length; checked by name)
	BarricadeBuild = {86227861196090}, BarricadeRemove = {132246202233641},
	-- flash-bounce-2 and the claymore / smoke / hard breach / drone files: not found in Mark's uploads yet
}

-- file name -> uploaded id, for everything imported from now on
S.FILE_IDS = {
}

-- Measured from the files (tools/measure_audio.py). START = quiet run-up to skip so a sound lands on its event; GAIN = how
-- much to raise the handling sounds, which were recorded with the bangs and so sit 15 to 25 dB under them.
S.START = {
	[81580232018657] = 0.027, [125152248226078] = 0.04, [116680105100332] = 0.03, [114635677930807] = 0.03, [72861469229007] = 0.028,
	[94132381437254] = 0.055, [81604939900257] = 0.03, [128580210727523] = 0.022,
	[72015519820107] = 0.065, [112764747709601] = 0.028,
	[119892884465101] = 0.025, [129983745203417] = 0.025, [127323666889982] = 0.025, [76519719897843] = 0.025, [131286461665915] = 0.025,
	[135232841942131] = 0.025, [133029742630054] = 0.023,
}
S.GAIN = {
	[104905198314698] = 2.4, [81580232018657] = 2.4, [101739777625190] = 4.5, [120445031638248] = 3.6, [92556603893040] = 3.6, [120314069757192] = 4,
	[100746223856628] = 3.2, [92790130135371] = 3, [116680105100332] = 2.4, [114635677930807] = 2.4, [92157395557550] = 4.5,
	[100640732604676] = 3.6, [78221844873695] = 2, [81604939900257] = 2.4, [84721635015280] = 3.6, [94132381437254] = 5, [112764747709601] = 2,
}
S.FILE_START = {["frag-explode"] = 0.04, ["hardbreach-blast"] = 0.085, ["hardbreach-place"] = 0.1, ["drone-ready"] = 0.11, ["drone-throw"] = 0.1, ["claymore-place"] = 0.05,
	["claymore-arm"] = 0.04, ["hardbreach-arm"] = 0.07}
S.FILE_GAIN = {["smoke-equip"] = 3, ["smoke-throw"] = 2.5, ["hardbreach-equip"] = 4, ["hardbreach-place"] = 1.6, ["hardbreach-arm"] = 1.8, ["claymore-equip"] = 2.4,
	["claymore-settle"] = 2.4, ["claymore-arm"] = 2, ["drone-ready"] = 2, ["flash-bounce-2"] = 4}
-- borrowed one-offs that other scripts still make themselves (the reinforcement); loaded up front so the first one isn't late
S.PRELOAD = {9116785204, 9116673944, 9113451892, 9118047781, 9114854551, 9116673771}

-- ===== file name -> id =====
local imported = {} -- name -> SoundId of a Sound somebody inserted under the file's name
local function plain(n) return (n:lower():gsub("%.%w+$", "")) end
local function learn(d) if d:IsA("Sound") and d.SoundId ~= "" and not d:GetAttribute("SfxOwn") then imported[plain(d.Name)] = d.SoundId end end
local function watch(place) for _, d in ipairs(place:GetChildren()) do learn(d) end; place.ChildAdded:Connect(learn) end
watch(game:GetService("SoundService")); watch(workspace)
local function drawer(f) if f.Name == "SoundImports" then watch(f) end end
for _, f in ipairs(RS:GetChildren()) do drawer(f) end
RS.ChildAdded:Connect(drawer)
function S.fileId(file) local id = S.FILE_IDS[file]; return id and id ~= 0 and id or imported[file] end

-- the ids a cue can play, and whether they're its own (true) or borrowed; the third result has the file behind each id
local function idsOf(name)
	local c = S.CUES[name]
	if not c then return {}, false, {} end
	local list, names = {}, {}
	local function add(files) for _, f in ipairs(files or {}) do local id = S.fileId(f); if id then table.insert(list, id); names[id] = f end end end
	add(c.files)
	if #list == 0 then for _, id in ipairs(S.IDS[name] or {}) do if id and id ~= 0 then table.insert(list, id) end end end
	if #list == 0 then add(c.synth) end
	if #list > 0 then return list, true, names end
	for _, id in ipairs(c.fallback or {}) do table.insert(list, id) end
	return list, false, names
end
S.idsOf = idsOf
local function url(id) return type(id) == "string" and id or "rbxassetid://" .. id end -- a string is a sound that ships with Roblox
S.url = url

local REMOTE = "SfxRemote"
local STOP = "__SfxStop" -- remote message: stop the sound the server started with this handle
local isServer = RunService:IsServer()

if isServer then
	-- ===== server: broadcast cues; pass client cues on to the other players =====
	local remote = RS:FindFirstChild(REMOTE)
	if not remote then remote = Instance.new("RemoteEvent"); remote.Name = REMOTE; remote.Parent = RS end
	-- An Instance that hasn't reached a client yet (just made, or streamed out) arrives there as nil, which used to play the sound
	-- flat in everyone's ears. So its position goes along with it.
	local function spot(w) return typeof(w) == "Instance" and (w:IsA("Attachment") and w.WorldPosition or w:IsA("BasePart") and w.Position) or nil end
	local budget = {} -- plr -> {t, n}: at most 20 relayed cues per second each
	remote.OnServerEvent:Connect(function(plr, name, where, vol, key)
		if name == STOP and type(where) == "number" then -- they let go: stop it for the others too
			for _, p in ipairs(Players:GetPlayers()) do if p ~= plr then remote:FireClient(p, STOP, plr.UserId .. ":" .. where) end end
			return
		end
		local c = type(name) == "string" and S.CUES[name]
		if not c or not c.client then return end
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		if typeof(where) == "Vector3" then
			if (where - root.Position).Magnitude > 30 then return end
		elseif typeof(where) == "Instance" then
			if not where:IsDescendantOf(char) then return end
		else
			where = nil
		end
		local b = budget[plr]
		local now = os.clock()
		if not b or now - b.t > 1 then b = {t = now, n = 0}; budget[plr] = b end
		b.n += 1
		if b.n > 20 then return end
		vol = type(vol) == "number" and math.clamp(vol, 0, 2) or 1
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= plr then remote:FireClient(p, name, where or root, vol, type(key) == "number" and plr.UserId .. ":" .. key or nil, spot(where or root)) end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)

	local nextKey = 0
	function S.Play(name, where, vol)
		if not S.CUES[name] then warn("Sfx: no cue " .. tostring(name)); return nil end
		nextKey += 1
		remote:FireAllClients(name, where, vol or 1, nextKey, spot(where))
		return nextKey
	end
	function S.Stop(handle)
		if type(handle) == "number" then remote:FireAllClients(STOP, handle) end
	end
	return S
end

-- ===== client: preload every cue once, then play clones of the ready templates =====
local SoundService = game:GetService("SoundService")
local remote = RS:WaitForChild(REMOTE)
local me = Players.LocalPlayer

-- Everything the game plays runs through one group, World (SfxClient turns it down behind the menus). The flashbang's Hearing
-- group (GrenadeClient) sits inside it, and guns (Guns/GunSound) inside that, so deafening reaches them all.
local world = Instance.new("SoundGroup"); world.Name = "World"; world.Volume = 1; world.Parent = SoundService
S.World = world
local hearing
local inside = {} -- groups that belong in Hearing once it exists
local function adoptGroup(d)
	if not d:IsA("SoundGroup") or d.Name ~= "Hearing" then return end
	hearing = d
	task.defer(function() d.Parent = world; for _, g in ipairs(inside) do g.Parent = d end end)
end
for _, d in ipairs(SoundService:GetChildren()) do adoptGroup(d) end
SoundService.ChildAdded:Connect(adoptGroup)
function S.Group(name)
	local g = Instance.new("SoundGroup"); g.Name = name; g.Volume = 1; g.Parent = hearing or world
	table.insert(inside, g)
	return g
end

local templates = Instance.new("Folder"); templates.Name = "SfxTemplates"; templates.Parent = SoundService
local byId = {}
local function template(id, loud)
	local key = url(id)
	local t = byId[key]
	if not t then
		t = Instance.new("Sound"); t:SetAttribute("SfxOwn", true); t.SoundId = key; t.Name = tostring(id)
		t.RollOffMode = Enum.RollOffMode.InverseTapered -- fades out to nothing at its range instead of being cut off there
		if loud then t:SetAttribute("NoMuffle", true); t.SoundGroup = world end -- flashbang deafening doesn't muffle the bangs themselves
		t.Parent = templates
		byId[key] = t
	end
	return t
end
local all = {}
for name, c in pairs(S.CUES) do
	for _, id in ipairs(idsOf(name)) do table.insert(all, template(id, c.loud)) end
end
for _, id in ipairs(S.PRELOAD) do table.insert(all, template(id)) end
task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(all) end) end)

local last = {} -- name -> index of the variant played last (so a variant isn't repeated twice in a row)
local byKey = {} -- handle -> Sound still playing (for Sfx.Stop)
local live = {} -- name -> what's playing of it now, oldest first
local MOST = 6 -- of one cue at a time; one more stops the oldest
-- A 3D sound sits on its own point in the world, which follows what it was played on. If that is destroyed (a grenade going
-- off, a body cleared away, a charge breaking) the sound stays where it was and finishes instead of being cut off.
local following = {} -- point -> the part or attachment it follows
RunService.Heartbeat:Connect(function()
	for h, w in pairs(following) do
		if not h.Parent or not w:IsDescendantOf(workspace) then following[h] = nil
		else h.WorldPosition = w:IsA("Attachment") and w.WorldPosition or w.Position end
	end
end)
local function play(name, where, vol, key, spot)
	if where == nil then where = spot end
	if name == STOP then
		local s = byKey[where]
		if s then byKey[where] = nil; s:Stop() end
		return nil
	end
	local c = S.CUES[name]
	if not c then return nil end
	local ids, own, names = idsOf(name)
	if #ids == 0 then return nil end
	local mine = typeof(where) == "Instance" and me.Character ~= nil and where:IsDescendantOf(me.Character)
	local at = typeof(where) == "Vector3" and where or typeof(where) == "Instance" and not mine and where.Parent and (where:IsA("Attachment") and where.WorldPosition or where:IsA("BasePart") and where.Position) or nil
	if not at and not mine then at = spot end
	if typeof(where) == "Instance" and not mine and not at then return nil end -- it was gone before we heard about it
	local now, list = os.clock(), live[name] or {}
	live[name] = list
	local newest = list[#list]
	if newest and now - newest.t < 0.03 and (newest.at == at or newest.at and at and (newest.at - at).Magnitude < 3) then
		if key then byKey[key] = newest.s end
		return newest.s -- the same thing twice in one moment is only louder
	end
	local i = math.random(#ids)
	if #ids > 1 and i == last[name] then i = i % #ids + 1 end
	last[name] = i
	local id = ids[i]
	local s = template(id, c.loud):Clone()
	local file = names[id]
	s.Volume = (c.vol or 1) * (vol or 1) * (file and S.FILE_GAIN[file] or S.GAIN[id] or 1)
	-- pitch is for the borrowed sounds. A recording of the cue's own never plays faster than it was recorded, only a hair slower
	local pv = c.pv or 0
	s.PlaybackSpeed = own and 1 - math.random() * pv or (c.pitch or 1) * (1 + (math.random() * 2 - 1) * pv)
	if not c.loud then s.SoundGroup = hearing or world end
	local roll = c.roll or MID
	s.RollOffMinDistance, s.RollOffMaxDistance = roll[1], roll[2]
	local holder
	if at then
		holder = Instance.new("Attachment"); holder.Name = "Sfx_" .. name
		holder.Parent = workspace.Terrain; holder.WorldPosition = at
		s.Parent = holder
		if typeof(where) == "Instance" then following[holder] = where end
	else
		s.Parent = SoundService -- your own hands: not from a point next to one ear
	end
	local segs = c.segments
	s.TimePosition = segs and segs[1][1] or file and S.FILE_START[file] or S.START[id] or 0
	s:Play()
	if key then byKey[key] = s end
	local rec = {s = s, t = now, at = at}
	table.insert(list, rec)
	if #list > MOST then list[1].quiet = true; list[1].s:Stop() end
	if segs then
		-- play the listed pieces back to back: jump the playhead over each gap, stop after the last piece
		task.spawn(function()
			local t0, acc = os.clock(), 0
			for i, seg in ipairs(segs) do
				acc += seg[2] - seg[1]
				while os.clock() - t0 < acc / s.PlaybackSpeed do
					RunService.Heartbeat:Wait()
					if not s.Parent or not s.IsPlaying then return end
				end
				if segs[i + 1] then s.TimePosition = segs[i + 1][1] else s:Stop() end
			end
		end)
	end
	local over = false
	local function done()
		if over then return end
		over = true
		if key and byKey[key] == s then byKey[key] = nil end
		local k = table.find(list, rec); if k then table.remove(list, k) end
		if holder then following[holder] = nil; holder:Destroy() else s:Destroy() end
	end
	s.Ended:Connect(done)
	s.Stopped:Connect(function()
		if rec.told and not rec.quiet and not over then remote:FireServer(STOP, rec.told) end -- cut short here: the others stop hearing it too
		done()
	end)
	task.delay(0.6, function() if not over and not s.IsLoaded and s.TimeLength == 0 then done() end end) -- never came: better silent than late
	task.delay(math.max(s.TimeLength, 8) / s.PlaybackSpeed + 1, done)
	return s, rec
end
remote.OnClientEvent:Connect(play)

local told = 0
function S.Play(name, where, vol)
	if name == STOP then return nil end
	local s, rec = play(name, where, vol)
	local c = S.CUES[name]
	if c and c.client then
		told += 1
		if rec and not c.segments then rec.told = told end
		remote:FireServer(name, where, vol or 1, told)
	end
	return s
end
function S.Stop(s) if typeof(s) == "Instance" and s:IsA("Sound") then s:Stop() end end
return S

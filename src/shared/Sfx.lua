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
-- UPLOADS: ids = {} until Mark imports audio/cues (Studio Asset Manager > Import, all at once); then put
-- each file's id in its cue's ids, in the file order listed. While ids is empty the cue uses fallback
-- (the clips already uploaded that hold the same sound), or stays silent if there is none.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local S = {}

-- roll = {min, max} distance in studs (full volume inside min). pv = random pitch variation (+/-).
local NEAR, MID, FAR = {5, 60}, {8, 90}, {20, 400}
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
	-- the old soft-wall bullet sounds, still selectable in the test map's Settings > Sound picker (1-5)
	SoftHit1 = {fallback = {79898560742269}, vol = 0.5, pv = 0.08, roll = MID},
	SoftHit2 = {fallback = {100725736694571}, vol = 0.5, pv = 0.08, roll = MID},
	SoftHit3 = {fallback = {93187250058836}, vol = 0.45, pv = 0.08, roll = MID},
	SoftHit4 = {fallback = {6962153997}, vol = 0.4, pitch = 0.85, pv = 0.08, roll = MID},
	SoftHit5 = {fallback = {126645609816652}, vol = 0.3, pitch = 1.7, pv = 0.08, roll = MID},
	BarricadeMelee  = {fallback = {126645609816652}, vol = 1.0, roll = MID, pv = 0.08},
	BarricadeBullet = {fallback = {131036980739699}, vol = 0.6, roll = MID, pv = 0.08},
	-- whole recordings (not cut): the barricade build / teardown animations are timed to them (Destruction
	-- D.BARRICADE_TIME / D.BARRICADE_REMOVE), played from the start of the hold and stopped if it's cancelled
	-- segments = {from, to} pieces of the recording played back to back at normal speed (skips the quiet gaps),
	-- so the build fits ~2.4 s and the teardown ~1.5 s (Mark). Times match Destruction D.BARRICADE_TIME / _REMOVE.
	BarricadeBuild  = {files = {"barricade-build"}, vol = 1.0, roll = MID,   -- Barricade Build.wav: 4 hammer hits, 1.42 s
		segments = {{1.72, 2.04}, {2.20, 2.46}, {3.26, 3.60}, {3.90, 4.40}}}, -- (0-1.3 s = footsteps, cut; 4 staples: Mark)
	BarricadeRemove = {files = {"barricade-remove"}, vol = 1.0, roll = MID,  -- Barricade Removal.wav, 2.57 s -> 1.50 s
		segments = {{0.28, 0.40}, {0.50, 1.88}}},
	-- ===== bomb mode: placeholders until there are recordings for the defuser =====
	DefuserWork = {fallback = {9118047781}, vol = 0.7, pitch = 0.9, roll = MID},          -- hands working while planting / disabling
	DefuserSet  = {fallback = {9116673771}, vol = 1.0, pitch = 1.1, roll = MID},          -- planted
	DefuserBeep = {fallback = {94132381437254}, vol = 0.8, pitch = 1.8, roll = {12, 120}}, -- ticking once planted
	-- ===== gadgets. Smoke, hard breach, claymore and drone use Mark's recordings once they're imported (files = ...);
	-- until then, and for the rest, fallback borrows from sounds that are already here =====
	SmokeEquip  = {files = {"smoke-equip"}, vol = 1.0, roll = NEAR, client = true, fallback = {100746223856628}},
	SmokeThrow  = {files = {"smoke-throw"}, vol = 0.9, roll = NEAR, client = true, fallback = {92790130135371}},
	SmokeImpact = {vol = 1.0, roll = MID, fallback = {116680105100332}},
	SmokeBounce = {vol = 1.0, roll = MID, pv = 0.05, fallback = {114635677930807, 92157395557550}},
	SmokeRoll   = {vol = 0.45, roll = MID, pv = 0.05, fallback = {92157395557550}},
	SmokeDeploy = {files = {"smoke-deploy"}, vol = 1.0, roll = FAR, fallback = {"rbxasset://sounds/HalloweenGhost.wav"}},
	HardBreachEquip  = {files = {"hardbreach-equip"}, vol = 1.0, roll = NEAR, client = true, fallback = {100640732604676}},
	HardBreachPlace  = {files = {"hardbreach-place"}, vol = 1.0, roll = MID, client = true, fallback = {78221844873695}},
	HardBreachSet    = {vol = 1.0, roll = MID, fallback = {84721635015280}},
	HardBreachArm    = {files = {"hardbreach-arm"}, vol = 1.0, roll = MID, fallback = {94132381437254}},
	HardBreachBurn   = {files = {"hardbreach-burn"}, vol = 1.0, roll = FAR},
	HardBreachBlast  = {files = {"hardbreach-blast"}, vol = 1.4, roll = FAR, loud = true, pitch = 0.85, fallback = {128580210727523}},
	ClaymoreEquip  = {files = {"claymore-equip"}, vol = 1.0, roll = NEAR, client = true, fallback = {104905198314698}},
	ClaymorePlace  = {files = {"claymore-place"}, vol = 1.0, roll = MID, client = true, fallback = {78221844873695}},
	ClaymoreSettle = {files = {"claymore-settle"}, vol = 1.0, roll = MID, fallback = {84721635015280}},
	ClaymoreArm    = {files = {"claymore-arm"}, vol = 1.0, roll = MID, fallback = {94132381437254}},
	ClaymoreTrip   = {vol = 1.0, roll = MID, pitch = 1.9, fallback = {94132381437254}},
	ClaymoreBlast  = {vol = 1.2, roll = FAR, loud = true, pitch = 1.1, fallback = {125152248226078}},
	DroneReady = {files = {"drone-ready"}, vol = 1.0, roll = NEAR, client = true, fallback = {100640732604676}},
	DroneThrow = {files = {"drone-throw"}, vol = 1.0, roll = MID, client = true, fallback = {117040995559862}},
	DroneLand  = {vol = 0.8, roll = MID, pv = 0.06, fallback = {101739777625190, 120445031638248}},
	DroneHop   = {vol = 0.6, roll = MID, client = true, pitch = 1.3, fallback = {117040995559862}},
	DroneMotor = {vol = 0.35, roll = NEAR}, -- looped by GadgetClient while a drone rolls
	EMPEquip = {vol = 1.0, roll = NEAR, client = true, fallback = {104905198314698}}, EMPThrow = {vol = 0.9, roll = NEAR, client = true, fallback = {117040995559862}},
	EMPImpact = {vol = 0.8, roll = MID, fallback = {81580232018657}},
	EMPBurst = {vol = 1.0, roll = FAR, pitch = 1.6, fallback = {101724816726500}},
	ImpactEquip = {vol = 1.0, roll = NEAR, client = true, fallback = {104905198314698}}, ImpactThrow = {vol = 0.9, roll = NEAR, client = true, fallback = {117040995559862}},
	ImpactImpact = {vol = 0.6, roll = MID, fallback = {81580232018657}},
	ImpactBlast = {vol = 1.1, roll = FAR, loud = true, pitch = 1.2, fallback = {125152248226078}},
	C4Equip = {vol = 1.0, roll = NEAR, client = true, fallback = {100640732604676}}, C4Throw = {vol = 0.9, roll = NEAR, client = true, fallback = {117040995559862}},
	C4Impact = {vol = 0.7, roll = MID, fallback = {81604939900257}}, C4Stick = {vol = 1.0, roll = MID, fallback = {84721635015280}},
	C4Blast = {vol = 1.4, roll = FAR, loud = true, pitch = 0.9, fallback = {125152248226078}},
	AlarmEquip = {vol = 1.0, roll = NEAR, client = true, fallback = {104905198314698}}, AlarmThrow = {vol = 0.9, roll = NEAR, client = true, fallback = {117040995559862}},
	AlarmImpact = {vol = 0.6, roll = MID, fallback = {81580232018657}}, AlarmStick = {vol = 1.0, roll = MID, fallback = {84721635015280}},
	AlarmBeep = {vol = 0.9, roll = {10, 100}, pitch = 2.2, fallback = {94132381437254}},
	ShieldEquip = {vol = 1.0, roll = NEAR, client = true, fallback = {100640732604676}}, ShieldPlace = {vol = 1.0, roll = MID, client = true, fallback = {78221844873695}},
	ShieldSet = {vol = 1.2, roll = MID, pitch = 0.8, fallback = {84721635015280}},
	ShieldHit = {vol = 0.7, roll = MID, pv = 0.08, pitch = 1.3, fallback = {81580232018657}}, ShieldBreak = {vol = 1.0, roll = MID, pitch = 0.7, fallback = {126645609816652}},
	WireEquip = {vol = 1.0, roll = NEAR, client = true, fallback = {100640732604676}}, WirePlace = {vol = 0.9, roll = MID, client = true, fallback = {78221844873695}},
	WireSet = {vol = 1.0, roll = MID, pitch = 1.2, fallback = {120314069757192}},
	WireRustle = {vol = 0.8, roll = MID, client = true, pitch = 1.3, pv = 0.15, fallback = {101739777625190, 92556603893040, 120445031638248}},
	WireHit = {vol = 1.0, roll = MID, pitch = 1.2, pv = 0.08, fallback = {81580232018657}}, WireBreak = {vol = 1.0, roll = MID, pitch = 0.9, fallback = {101739777625190}},
	BPCamEquip = {vol = 1.0, roll = NEAR, client = true, fallback = {100640732604676}}, BPCamPlace = {vol = 1.0, roll = MID, client = true, fallback = {78221844873695}},
	BPCamSet = {vol = 1.0, roll = MID, fallback = {84721635015280}},
	GadgetPickup = {vol = 1.0, roll = NEAR, fallback = {104905198314698}}, GadgetBreak = {vol = 0.9, roll = MID, pv = 0.06, pitch = 1.3, fallback = {139826391278483}},
	GadgetDud = {vol = 0.7, roll = NEAR, pitch = 0.6, fallback = {94132381437254}},
	CamOpen = {vol = 0.6, pitch = 1.4, fallback = {94132381437254}}, CamClose = {vol = 0.6, pitch = 1.0, fallback = {94132381437254}},
	CamSwitch = {vol = 0.5, pitch = 1.7, fallback = {94132381437254}}, ScanDone = {vol = 0.7, pitch = 2.0, fallback = {94132381437254}},
	RappelHook = {vol = 1.0, roll = MID, client = true, fallback = {84721635015280}}, RappelClimb = {vol = 0.8, roll = MID, client = true, fallback = {117040995559862}},
	RappelSwing = {vol = 0.9, roll = MID, client = true, pitch = 0.8, fallback = {117040995559862}}, RappelTurn = {vol = 0.7, roll = NEAR, client = true, pitch = 0.9, fallback = {117040995559862}},
	RappelStep = {vol = 0.5, roll = NEAR, client = true, pv = 0.1, pitch = 0.8, fallback = {81604939900257}},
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

local function idsOf(name)
	local c = S.CUES[name]
	if not c then return {} end
	local up = S.IDS[name]
	local list = {}
	if up then for _, id in ipairs(up) do if id and id ~= 0 then table.insert(list, id) end end end
	if #list == 0 and c.fallback then for _, id in ipairs(c.fallback) do table.insert(list, id) end end
	return list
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
	local budget = {} -- plr -> {t, n}: at most 20 relayed cues per second each
	remote.OnServerEvent:Connect(function(plr, name, where, vol)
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
			if p ~= plr then remote:FireClient(p, name, where or root, vol) end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)

	local nextKey = 0
	function S.Play(name, where, vol)
		if not S.CUES[name] then warn("Sfx: no cue " .. tostring(name)); return nil end
		nextKey += 1
		remote:FireAllClients(name, where, vol or 1, nextKey)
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
local templates = Instance.new("Folder"); templates.Name = "SfxTemplates"; templates.Parent = SoundService
local byId = {}
local function template(id, loud)
	local key = url(id)
	local t = byId[key]
	if not t then
		t = Instance.new("Sound"); t.SoundId = key; t.Name = tostring(id)
		if loud then t:SetAttribute("NoMuffle", true) end -- flashbang deafening doesn't muffle the bangs themselves
		t.Parent = templates
		byId[key] = t
	end
	return t
end
local all = {}
for name, c in pairs(S.CUES) do
	for _, id in ipairs(idsOf(name)) do table.insert(all, template(id, c.loud)) end
end
task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(all) end) end)

local last = {} -- name -> index of the variant played last (so a variant isn't repeated twice in a row)
local byKey = {} -- server handle -> Sound still playing (for Sfx.Stop)
local function play(name, where, vol, key)
	if name == STOP then
		local s = byKey[where]
		if s then byKey[where] = nil; s:Stop() end
		return nil
	end
	local c = S.CUES[name]
	if not c then return nil end
	local ids = idsOf(name)
	if #ids == 0 then return nil end
	local i = math.random(#ids)
	if #ids > 1 and i == last[name] then i = i % #ids + 1 end
	last[name] = i
	local s = template(ids[i], c.loud):Clone()
	s.Volume = (c.vol or 1) * (vol or 1)
	s.PlaybackSpeed = (c.pitch or 1) * (1 + (math.random() * 2 - 1) * (c.pv or 0))
	local roll = c.roll or MID
	s.RollOffMinDistance, s.RollOffMaxDistance = roll[1], roll[2]
	local holder
	if typeof(where) == "Vector3" then
		holder = Instance.new("Attachment"); holder.Name = "Sfx_" .. name; holder.WorldPosition = where
		holder.Parent = workspace.Terrain
		s.Parent = holder
	elseif typeof(where) == "Instance" and where.Parent then
		s.Parent = where
	else
		s.Parent = SoundService
	end
	local segs = c.segments
	if segs then s.TimePosition = segs[1][1] end
	s:Play()
	if key then byKey[key] = s end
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
	local function done()
		if key and byKey[key] == s then byKey[key] = nil end
		if holder then holder:Destroy() else s:Destroy() end
	end
	s.Ended:Connect(done)
	s.Stopped:Connect(done)
	task.delay(math.max(s.TimeLength, 8) / s.PlaybackSpeed + 1, function() if s.Parent then done() end end)
	return s
end
remote.OnClientEvent:Connect(play)

function S.Play(name, where, vol)
	if name == STOP then return nil end
	local s = play(name, where, vol)
	local c = S.CUES[name]
	if c and c.client then remote:FireServer(name, where, vol or 1) end
	return s
end
function S.Stop(s) if typeof(s) == "Instance" and s:IsA("Sound") then s:Stop() end end
return S

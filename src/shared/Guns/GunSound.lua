-- What guns sound like (client). One shot is several layers played together, each on a ready-made voice that is reused, so
-- firing makes no new Instances. Layers and environment follow how Siege treats guns: heard across the map, dulled by the
-- walls in between, and ringing differently in a room and outside.
--
--   GunSound.Fire(id, {char = shooter, pos = muzzle, suppressed = bool})   no pos = your own gun (played flat, not from a point)
--       suppressed can be left out: a tool with the attribute Suppressed = true is suppressed for everybody.
--   GunSound.Foley(key, vol, pitch, id)   handling: the keys of FOLEY below
--   GunSound.Warm(id)                     have a gun's voices made before its first shot
--
-- Every shot is a real recording (TAKES): single live shots from Roblox's licensed Pro Sound Effects library, where each file's
-- description names the weapon. Never the same one twice running. Level and tone were set by measuring each gun in Siege footage
-- (energy in five bands over the first 0.2 s) and bringing the recording to it. VOICES keeps how much the room answers, and the
-- older layered bangs in case a gun has no recording.
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local C = require(RS:WaitForChild("Guns"):WaitForChild("Config"))
local Sfx = require(RS:WaitForChild("Sfx"))
local G = {}

local RIFLE, SMG, PISTOL = C.Guns.Ridgeback.Sounds, C.Guns.Hornet.Sounds, C.Guns.Warden.Sounds
local BOOM = {Fire = "rbxassetid://128580210727523", FireStart = 0.022} -- Mark's breach blast: only its first low push, at its own speed

-- Per gun: file = our own dry shot, tail = how much of the room or the open answers it, kind = which suppressed sample.
-- layers (until the files are in) = {source, pitch, volume, low, mid, high (dB), hold, fade (s)}
G.VOICES = {
	Ridgeback = {file = "fire-ridgeback", kind = "rifle", tail = 0.5, layers = {{RIFLE, 1.0, 0.9, 0, 0, 0}}},
	-- slower and fuller
	M4 = {file = "fire-m4", kind = "rifle", tail = 0.55, layers = {{RIFLE, 0.92, 0.85, 3, 0, -2}, {PISTOL, 0.7, 0.3, 0, -3, 2, 0.05, 0.06}}},
	-- short barrel: the brightest crack of the rifles
	R4C = {file = "fire-r4c", kind = "rifle", tail = 0.5, layers = {{RIFLE, 1.1, 0.8, -2, 0, 4}, {PISTOL, 1.15, 0.4, -10, 0, 5, 0.04, 0.05}}},
	-- dull and heavy
	AK12 = {file = "fire-ak12", kind = "rifle", tail = 0.6, layers = {{RIFLE, 0.8, 0.95, 5, 1, -6}, {BOOM, 1, 0.16, 0, -14, -40, 0.05, 0.09}}},
	-- short and barky
	F2 = {file = "fire-f2", kind = "rifle", tail = 0.45, layers = {{RIFLE, 1.22, 0.75, -5, 3, 2, 0.11, 0.1}, {SMG, 0.95, 0.35, -8, 2, 3, 0.05, 0.05}}},
	-- a boom first, the crack second
	M590A1 = {file = "fire-m590a1", kind = "shotgun", tail = 0.85, layers = {{BOOM, 1, 0.75, 4, -4, -18, 0.12, 0.45}, {RIFLE, 0.6, 1.0, 5, 0, -8}, {PISTOL, 0.55, 0.45, 2, 2, -4, 0.09, 0.12}}},
	-- the same, shorter and sharper
	ITA12 = {file = "fire-ita12", kind = "shotgun", tail = 0.8, layers = {{BOOM, 1, 0.65, 3, -4, -18, 0.1, 0.35}, {RIFLE, 0.68, 0.95, 3, 1, -5}, {PISTOL, 0.62, 0.45, 1, 2, -1, 0.08, 0.1}}},
	TCSG12 = {file = "fire-tcsg12", kind = "shotgun", tail = 0.7, layers = {{BOOM, 1, 0.45, 3, -6, -24, 0.07, 0.2}, {RIFLE, 0.7, 0.95, 4, 1, -2, 0.3, 0.25}, {PISTOL, 0.75, 0.4, -4, 2, 3, 0.05, 0.07}}},
	-- 31 December's guns: each has its own shot in audio/weapons
	L85 = {file = "fire-l85", kind = "rifle", tail = 0.55, layers = {{RIFLE, 0.88, 0.9, 4, 1, -3}, {PISTOL, 0.65, 0.3, 0, -3, 1, 0.05, 0.06}}},
	AUG = {file = "fire-aug", kind = "rifle", tail = 0.5, layers = {{RIFLE, 1.03, 0.85, 0, 2, 0}, {SMG, 0.8, 0.25, -6, 1, 2, 0.05, 0.05}}},
	G36C = {file = "fire-g36c", kind = "rifle", tail = 0.5, layers = {{RIFLE, 1.07, 0.85, -1, 1, 2}}},
	C416 = {file = "fire-c416", kind = "rifle", tail = 0.5, layers = {{RIFLE, 1.14, 0.8, -3, 1, 4}, {PISTOL, 1.0, 0.35, -8, 0, 4, 0.04, 0.05}}},
	SR25 = {file = "fire-sr25", kind = "rifle", tail = 0.8, layers = {{RIFLE, 0.74, 1.0, 5, 0, -3}, {BOOM, 1, 0.25, 0, -12, -36, 0.06, 0.16}}},
	M249 = {file = "fire-m249", kind = "rifle", tail = 0.6, layers = {{RIFLE, 0.84, 0.95, 3, 2, -4}, {SMG, 0.6, 0.35, -4, 2, 2, 0.05, 0.06}}},
	UMP = {file = "fire-ump", kind = "pistol", tail = 0.4, layers = {{SMG, 0.8, 0.85, 4, 0, -4}}},
	EVO = {file = "fire-evo", kind = "pistol", tail = 0.3, layers = {{SMG, 1.3, 0.7, -2, 1, 3}}},
	Vector = {file = "fire-vector", kind = "pistol", tail = 0.32, layers = {{SMG, 1.05, 0.8, 3, 0, -1}}},
	Hornet = {file = "fire-smg11", kind = "pistol", tail = 0.3, layers = {{SMG, 1.22, 0.75, 0, 0, 0}}},
	Warden = {file = "fire-p9", kind = "pistol", tail = 0.4, layers = {{PISTOL, 1.0, 0.8, 0, 0, 0}}},
}
-- {asset, the second its shot starts, volume, low, high (dB)}
G.TAKES = {
	M4 = {{9113176563, 0.002, 0.76, 6, -2}, {9113198012, 0.002, 0.77, 6, -2}, {9113176781, 0.002, 0.75, 6, -2}}, -- M4A1 carbine (exact)
	R4C = {{9113178500, 0.002, 0.79, 6, -2}, {9113178765, 0.002, 0.80, 5, -2}, {9113185272, 0.001, 0.74, 1, 0}}, -- M4A1 carbine, the same family
	C416 = {{9113185628, 0.002, 0.51, 5, 2}, {9113185502, 0.001, 0.52, 5, 2}, {9113180098, 0.001, 0.45, 7, 4}}, -- M4A1 carbine, the same family
	L85 = {{9113185655, 0.002, 0.84, 1, 0}, {9113178765, 0.002, 0.89, 5, 0}, {9113194471, 0.001, 0.81, 5, 0}}, -- M4A1 carbine: same 5.56 round
	AUG = {{9113177553, 0.002, 0.91, 8, 0}, {9113177561, 0.002, 0.95, 7, 2}, {9113177792, 0.003, 0.71, 7, 2}}, -- Steyr AUG .223, short barrel (exact)
	G36C = {{9114551014, 0.001, 0.98, 2, -4}, {9114551492, 0.006, 0.88, 4, -4}, {9114551168, 0.001, 0.84, 4, -4}}, -- Galil .223: same round
	F2 = {{9114551147, 0.001, 0.80, 5, 0}, {9114550557, 0.001, 1.31, -2, 0}, {9114551386, 0.001, 0.76, 6, -2}}, -- Galil .223: same round
	M249 = {{9114551297, 0.001, 0.84, 5, -6}, {9114550688, 0.004, 0.75, 6, -4}, {9114550847, 0.002, 0.77, 6, -6}}, -- Galil .223: same round
	AK12 = {{9116337319, 0.007, 1.11, 4, -4}, {9116343569, 0.007, 1.65, -2, -2}, {9116337104, 0.008, 1.30, 0, -2}}, -- AK-47: same maker and layout
	SR25 = {{9116337319, 0.007, 1.15, 4, -2}, {9116337104, 0.008, 1.59, -2, -2}, {9116343569, 0.007, 1.71, -2, 0}}, -- AK-47: nearest 7.62
	M590A1 = {{9114706368, 0.001, 1.90, 1, -2}, {9114706444, 1.314, 1.84, 3, -4}, {9114705191, 1.366, 2.36, -1, -2}}, -- 14-inch Mossberg (exact maker)
	ITA12 = {{9112912936, 0.009, 2.41, 3, -2}, {9114724281, 0.002, 1.31, 10, 0}, {9114708745, 0.002, 1.10, 9, 2}}, -- Savage semi-auto and Remington 870, 12 gauge
	TCSG12 = {{9112912379, 0.003, 1.73, 6, 0}, {9112912844, 0.003, 1.52, 7, 0}, {9112912936, 0.009, 1.98, 4, 0}}, -- Savage semi-auto, 12 gauge
	UMP = {{9117400585, 0.002, 1.31, 8, 2}, {9117400340, 0.002, 1.64, 7, 4}, {9117402608, 0.001, 2.03, 1, -4}}, -- .45 L.A.R. Grizzly: same calibre
	Vector = {{9117400340, 0.002, 1.39, 10, 4}, {9117397554, 0.001, 1.18, 7, -2}, {9117403445, 0.001, 1.63, 5, -2}}, -- .45 L.A.R. Grizzly: same calibre
	EVO = {{9114715583, 0.002, 1.27, 3, 4}, {9114717754, 0.002, 1.38, 3, 2}, {9114715019, 0.001, 1.21, 4, 4}}, -- Beretta 9 mm: same round
	MP5 = {{9114719216, 0.001, 1.17, 4, 6}, {9114715741, 0.002, 1.35, 3, 2}, {9114718696, 0.001, 1.20, 4, 4}}, -- Beretta 9 mm: same round
	MP7 = {{9114693179, 0.005, 1.49, 8, 0}, {9114715851, 0.001, 1.38, 2, 2}, {9114713664, 0.005, 1.57, 3, 0}}, -- Beretta 9 mm: nearest small round
	P90 = {{9114717763, 0.001, 1.35, 2, 4}, {9114692143, 0.001, 0.98, 10, 6}, {9114718822, 0.001, 1.25, 3, 6}}, -- Beretta 9 mm: nearest small round
	VSN = {{9114695068, 0.001, 1.69, 1, 4}, {9114694703, 0.001, 1.64, 1, 6}, {9114694435, 0.001, 1.66, 1, 6}}, -- Beretta 9 mm: same round
	Hornet = {{9114713664, 0.005, 1.23, 1, 0}, {9114718032, 0.005, 1.19, 1, 4}}, -- Beretta 9 mm under the last shot of a real M-11 burst
	Warden = {{9114717487, 0.001, 1.47, 5, 4}, {9114714603, 0.005, 1.58, 5, 2}, {9114713460, 0.004, 1.25, 7, 2}}, -- Beretta 9 mm
}
G.TAKES.Ridgeback = G.TAKES.R4C
G.BITE = {Hornet = {{9116341076, 0.856, 2.05, 0, 0}, {9116341103, 2.096, 2.40, 0, 0}}} -- played on top of the take
G.QUIET = { -- suppressed: a real silenced rifle or pistol, silenced 9 mm, and a silenced .45 (H&K SOCOM Mk 23)
	rifle = {{9119137194, 0.003, 0.18, 0, 6}, {9119138066, 0.002, 0.23, 0, 4}, {9119136875, 0.003, 0.18, 0, 6}},
	pistol = {{9117398417, 0.002, 0.85, 0, -2}, {9117398607, 0.002, 0.75, 0, -2}, {9117398323, 0.003, 0.76, 0, -2}},
	heavy = {{9119135485, 0.004, 0.15, 0, 0}, {9119135228, 0.005, 0.15, 0, 0}, {9119136142, 0.005, 0.15, 0, -2}},
	shotgun = {{9119135485, 0.004, 0.14, 3, -4}, {9119135228, 0.005, 0.14, 3, -4}},
}
local lastTake = {}
local function takeOf(list, key)
	local i = math.random(#list)
	if i == lastTake[key] then i = i % #list + 1 end
	lastTake[key] = i
	return list[i]
end
local OWN = 0.85 -- volume of our own samples, which are all levelled at -1 dB
-- Suppressed: measured suppressors take about 25 dB off the peak, most of it below 2 kHz. In the game: a third of the volume,
-- the low end cut hardest, and gone past SUPP_RANGE.
local SUPP = {vol = 0.38, low = -16, mid = -7, high = -3, hold = 0.07, fade = 0.07}
local NEAR, RANGE, SUPP_NEAR, SUPP_RANGE = 32, 700, 9, 130 -- studs

-- ===== groups =====
local bus = Sfx.Group("Guns")
do -- a full magazine next to three others firing stays under the ceiling
	local comp = Instance.new("CompressorSoundEffect")
	comp.Threshold = -10; comp.Ratio = 4; comp.Attack = 0.003; comp.Release = 0.12; comp.GainMakeup = 0; comp.Parent = bus
end
local room = Instance.new("ReverbSoundEffect") -- the ringing, until the tail samples are in
room.DryLevel = 0; room.WetLevel = -80; room.DecayTime = 0.6; room.Density = 1; room.Diffusion = 1; room.Parent = bus

-- ===== voices =====
local pools, fading = {}, {} -- fading: voice -> when it starts and ends going quiet
local function voice(id, flat, most, key)
	key = (key or "") .. id .. (flat and "|flat" or "|world")
	local p = pools[key]
	if not p then p = {i = 0}; pools[key] = p end
	p.i = p.i % most + 1
	local v = p[p.i]
	if not v then
		v = {}
		if not flat then v.at = Instance.new("Attachment"); v.at.Name = "GunVoice"; v.at.Parent = workspace.Terrain end
		local s = Instance.new("Sound"); s.Name = "GunVoice"; s:SetAttribute("SfxOwn", true); s.SoundId = id; s.SoundGroup = bus
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		v.eq = Instance.new("EqualizerSoundEffect"); v.eq.Parent = s
		s.Parent = v.at or SoundService
		v.s = s; p[p.i] = v
	end
	return v
end
RunService.Heartbeat:Connect(function()
	if not next(fading) then return end
	local now = os.clock()
	for v, f in pairs(fading) do
		if now >= f.stop then fading[v] = nil; v.s:Stop()
		elseif now > f.from then v.s.Volume = f.vol * (1 - (now - f.from) / (f.stop - f.from)) ^ 2 end
	end
end)
local function gain(x) return math.clamp(x, -80, 10) end
local function start(v, o)
	local s = v.s
	if s.IsPlaying then s:Stop() end
	if v.at then v.at.WorldPosition = o.pos; s.RollOffMinDistance, s.RollOffMaxDistance = o.near or NEAR, o.range or RANGE end
	v.eq.LowGain, v.eq.MidGain, v.eq.HighGain = gain(o.low or 0), gain(o.mid or 0), gain(o.high or 0)
	s.Volume = o.vol; s.PlaybackSpeed = o.pitch or 1; s.TimePosition = o.from or 0
	fading[v] = o.hold and {from = os.clock() + o.hold, stop = os.clock() + o.hold + (o.fade or 0.08), vol = o.vol} or nil
	s:Play()
end

-- ===== the surroundings =====
local places = setmetatable({}, {__mode = "k"}) -- shooter -> {t, indoor, wall}
local function around(char, pos, ear)
	local key = char or places
	local p = places[key]
	local now = os.clock()
	if p and now - p.t < 0.2 then return p end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	local me = game:GetService("Players").LocalPlayer.Character
	rp.FilterDescendantsInstances = {char or workspace.CurrentCamera, me or workspace.CurrentCamera, workspace.CurrentCamera}
	p = {t = now, indoor = workspace:Raycast(pos, Vector3.new(0, 40, 0), rp) ~= nil, -- a ceiling overhead
		wall = ear ~= nil and (pos - ear).Magnitude > 1 and workspace:Raycast(ear, pos - ear, rp) ~= nil}
	places[key] = p
	return p
end

local function url(file) local id = Sfx.fileId(file); return id and Sfx.url(id) end

local function suppressedTool(char)
	local tool = char and char:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("Suppressed") == true
end

function G.Fire(id, o)
	o = o or {}
	local gun = C.Guns[id]
	if not gun then return end
	local v = G.VOICES[id] or {kind = gun.Class == "Submachine gun" and "pistol" or "rifle", tail = 0.5, layers = {{gun.Sounds, gun.Sounds.FirePitch, gun.Sounds.FireVol, 0, 0, 0}}}
	local flat = o.pos == nil
	local ear = workspace.CurrentCamera.CFrame.Position
	local pos = o.pos or ear
	local dist = (pos - ear).Magnitude
	local quiet = o.suppressed; if quiet == nil then quiet = suppressedTool(o.char) end
	if dist > (quiet and SUPP_RANGE or RANGE) then return end
	local at = around(o.char, pos, not flat and ear or nil)
	-- distance takes the treble first, then the body; so does a wall
	local far = math.clamp((dist - 50) / 250, 0, 1)
	local low, mid, high, k = 0, -7 * far, -26 * far, 1
	if at.wall then
		if not at.heard then at.heard, at.walls = Sfx.Route(pos) end -- a doorway on the way round lets it through (Sfx)
		local w = math.min(1, at.walls)
		low -= w; mid -= 6 * w; high -= 15 * w; k = 1 - 0.2 * w
		pos = at.heard
	end
	local near, range = quiet and SUPP_NEAR or NEAR, quiet and SUPP_RANGE or RANGE
	local pitch = 0.98 + math.random() * 0.04 -- no two alike
	local most = flat and 5 or 8
	local takes = quiet and (G.QUIET[(id == "UMP" or id == "Vector") and "heavy" or v.kind] or G.QUIET.rifle) or not quiet and G.TAKES[id]
	local own = not takes and (quiet and url("supp-" .. v.kind) or not quiet and url(v.file or ""))
	if takes then
		-- cut before its own outdoor echo: the room or the open air here answers instead. A fast gun's shots are shorter
		local hold = math.clamp(gun.Rate * 2.2, 0.13, v.kind == "shotgun" and 0.32 or 0.24)
		local function play(t) start(voice(Sfx.url(t[1]), flat, 3, id), {pos = pos, vol = t[3] * k, pitch = pitch, from = t[2],
			low = low + t[4], mid = mid, high = high + t[5], hold = hold, fade = hold * 1.7, near = near, range = range}) end
		play(takeOf(takes, id .. (quiet and "q" or "")))
		local bite = not quiet and G.BITE[id]
		if bite then play(takeOf(bite, id .. "b")) end
	elseif own then
		start(voice(own, flat, most, id), {pos = pos, vol = OWN * k * (quiet and 0.45 or 1), pitch = pitch * (quiet and v.kind == "rifle" and gun.Rate < 0.068 and 1.06 or 1), low = low, mid = mid, high = high, near = near, range = range})
	else
		for i, l in ipairs(v.layers) do
			if not (quiet and l[1] == BOOM) then
				start(voice(l[1].Fire, flat, most, id .. i), {pos = pos, vol = l[3] * k * (quiet and SUPP.vol or 1), pitch = l[1] == BOOM and 1 or l[2] * pitch, from = l[1].FireStart,
					low = low + l[4] + (quiet and SUPP.low or 0), mid = mid + l[5] + (quiet and SUPP.mid or 0), high = high + l[6] + (quiet and SUPP.high or 0),
					hold = quiet and SUPP.hold or l[7], fade = quiet and SUPP.fade or l[8], near = near, range = range})
			end
		end
	end
	-- how it rings on. Two voices taking turns: every shot of a burst starts it again, so it never piles up
	local tail = url(at.indoor and "tail-indoor" or "tail-outdoor")
	room.WetLevel = tail and -80 or at.indoor and -13 or -20
	room.DecayTime = at.indoor and 0.55 or 1.9
	if tail and not (quiet and dist > 40) then
		start(voice(tail, flat, flat and 2 or 4), {pos = pos, vol = v.tail * k * (quiet and 0.12 or 1), pitch = pitch, low = low, mid = mid, high = high, near = near * 1.4, range = range})
	end
	local roll = not flat and not quiet and dist > 90 and url("tail-far")
	if roll then start(voice(roll, false, 4), {pos = pos, vol = v.tail * math.clamp((dist - 90) / 120, 0, 1) * 1.6, pitch = pitch, near = near * 1.6, range = range}) end
end

function G.Warm(id)
	local v = G.VOICES[id]
	if G.TAKES[id] then
		for _, list in ipairs({G.TAKES[id], G.BITE[id] or {}}) do for _, t in ipairs(list) do for _ = 1, 3 do voice(Sfx.url(t[1]), true, 3, id) end end end
		return
	end
	if not v then return end
	local own = url(v.file)
	for _ = 1, 5 do
		if own then voice(own, true, 5, id) else for i, l in ipairs(v.layers) do voice(l[1].Fire, true, 5, id .. i) end end
	end
end

-- ===== handling =====
-- files = our own samples, each with the second it starts; id = the borrowed one until then (a key of Config.Sounds)
G.FOLEY = {
	MagOut = {files = {{"mag-out", 0}}, id = "MagOut"}, MagIn = {files = {{"mag-in", 0}}, id = "MagIn"},
	Chamber = {files = {{"bolt-back", 0}, {"bolt-home", 0.17}}, id = "Chamber"}, -- the whole pull
	BoltBack = {files = {{"bolt-back", 0}}, id = "Chamber"}, BoltHome = {files = {{"bolt-home", 0}}},
	Slide = {files = {{"slide", 0}}, id = "Chamber"},
	Pump = {files = {{"pump-back", 0}, {"pump-home", 0.21}}, id = "Chamber"}, -- matches pumpBack in GunClient: back by 0.15 s, home by 0.37
	PumpBack = {files = {{"pump-back", 0}}, id = "Chamber"}, PumpHome = {files = {{"pump-home", 0}}},
	ShellIn = {files = {{"shell-in", 0}}, id = "MagIn"},
	Dry = {files = {{"dry-fire", 0}}, id = "Dry"}, Select = {files = {{"selector", 0}}, id = "Dry"},
	Casing = {files = {{"casing-brass", 0}}}, CasingShell = {files = {{"casing-shell", 0}}},
	Hit = {id = "Hit"},
}
function G.Foley(key, vol, pitch, id)
	local f = G.FOLEY[key]
	if not f then warn("GunSound: no handling sound " .. tostring(key)); return end
	vol = vol or 0.6
	if f.files and url(f.files[1][1]) then
		for _, e in ipairs(f.files) do
			local u = url(e[1])
			if u then
				local function go() start(voice(u, true, 3), {vol = vol, pitch = 0.97 + math.random() * 0.06}) end
				if e[2] > 0 then task.delay(e[2], go) else go() end
			end
		end
	elseif f.id then
		start(voice(C.Sounds[f.id], true, 3), {vol = vol, pitch = pitch or 1, from = C.SoundStart[f.id]})
	end
end

-- load everything now, so nothing waits for a download later
do
	local all, seen = {}, {}
	local function want(id)
		if not id or seen[id] then return end
		seen[id] = true
		local s = Instance.new("Sound"); s.Name = "GunLoad"; s:SetAttribute("SfxOwn", true); s.SoundId = id; s.SoundGroup = bus; s.Parent = SoundService
		table.insert(all, s)
	end
	for id, g in pairs(C.Guns) do if not G.TAKES[id] then want(g.Sounds.Fire) end end
	for id, v in pairs(G.VOICES) do if not G.TAKES[id] then want(url(v.file)); for _, l in ipairs(v.layers) do want(l[1].Fire) end end end
	for _, set in ipairs({G.TAKES, G.BITE, G.QUIET}) do for _, list in pairs(set) do for _, t in ipairs(list) do want(Sfx.url(t[1])) end end end
	for _, f in pairs(G.FOLEY) do for _, e in ipairs(f.files or {}) do want(url(e[1])) end; if f.id then want(C.Sounds[f.id]) end end
	for _, n in ipairs({"tail-indoor", "tail-outdoor", "tail-far"}) do want(url(n)) end
	task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(all) end) end)
end
return G

-- What guns sound like (client). One shot is several layers played together, each on a ready-made voice that is reused, so
-- firing makes no new Instances. Layers and environment follow how Siege treats guns: heard across the map, dulled by the
-- walls in between, and ringing differently in a room and outside.
--
--   GunSound.Fire(id, {char = shooter, pos = muzzle, suppressed = bool})   no pos = your own gun (played flat, not from a point)
--       suppressed can be left out: a tool with the attribute Suppressed = true is suppressed for everybody.
--   GunSound.Foley(key, vol, pitch, id)   handling: the keys of FOLEY below
--   GunSound.Warm(id)                     have a gun's voices made before its first shot
--
-- Our own samples (audio/weapons, made by tools/make_weapon_audio.py) are used once they're imported (see Sfx: names -> ids).
-- Until then VOICES builds each gun out of the bangs already in the game.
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
	TCSG12 = {file = "fire-tcsg12", kind = "shotgun", tail = 0.7, layers = {{BOOM, 1, 0.45, 3, -6, -24, 0.07, 0.2}, {RIFLE, 0.7, 0.95, 4, 1, -2, 0.3, 0.25}, {PISTOL, 0.75, 0.4, -4, 2, 3, 0.05, 0.07}}},
	Hornet = {file = "fire-smg11", kind = "pistol", tail = 0.3, layers = {{SMG, 1.22, 0.75, 0, 0, 0}}},
	Warden = {file = "fire-p9", kind = "pistol", tail = 0.4, layers = {{PISTOL, 1.0, 0.8, 0, 0, 0}}},
}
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
	local v = G.VOICES[id] or {kind = "rifle", tail = 0.5, layers = {{gun.Sounds, gun.Sounds.FirePitch, gun.Sounds.FireVol, 0, 0, 0}}}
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
	if at.wall then low -= 1; mid -= 6; high -= 15; k = 0.8 end
	local near, range = quiet and SUPP_NEAR or NEAR, quiet and SUPP_RANGE or RANGE
	local pitch = 0.98 + math.random() * 0.04 -- no two alike
	local most = flat and 5 or 8
	local own = quiet and url("supp-" .. v.kind) or not quiet and url(v.file or "")
	if own then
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
	for _, g in pairs(C.Guns) do want(g.Sounds.Fire) end
	for _, v in pairs(G.VOICES) do want(url(v.file)); for _, l in ipairs(v.layers) do want(l[1].Fire) end end
	for _, f in pairs(G.FOLEY) do for _, e in ipairs(f.files or {}) do want(url(e[1])) end; if f.id then want(C.Sounds[f.id]) end end
	for _, n in ipairs({"tail-indoor", "tail-outdoor", "tail-far", "supp-rifle", "supp-pistol", "supp-shotgun"}) do want(url(n)) end
	task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(all) end) end)
end
return G

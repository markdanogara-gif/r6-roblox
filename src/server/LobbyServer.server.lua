-- Custom games. A host creates a lobby and invites up to nine more; everyone picks a side or watches, the host sets the rules and starts.
-- Published, a lobby is a reserved server of its own: Create (from a public server) reserves one and sends the host there, and the
-- others arrive through a Roblox invite (its launch data carries the code) or by typing the code. In Studio, where there's no going
-- anywhere, the lobby opens in the server you're in with everybody who's in it.
-- What clients read: ReplicatedStorage.LobbyState, attributes Active, Code, Host (UserId), Phase ("Lobby" / "Loading" / "Match"), Last (the
-- last result) and Set_<key> for every setting (Modes.SETTINGS); player attribute LobbyTeam ("Blue" / "Orange" / "Spec").
-- What they send (MechRemotes.Lobby): Create, Join code, Leave, Team side, Move userId side, Kick userId, Host userId, Shuffle,
-- Set key value, Start, Stop; and MapReady name once a map has arrived (MapLook).
local Players = game:GetService("Players")
local Career = require(script.Parent:WaitForChild("Career"))
local writing = 0
local function recordCustom(winner, participants)
	local id = game:GetService("HttpService"):GenerateGUID(false)
	for p, team in pairs(participants) do
		if p.Parent == Players and (team == "Blue" or team == "Orange") then
			local k, d = p:GetAttribute("MatchKills") or 0, p:GetAttribute("MatchDeaths") or 0
			writing += 1
			task.spawn(function()
				local ok, err = pcall(Career.recordCustom, p.UserId, id, team == winner, k, d)
				writing -= 1
				if not ok then warn("Custom result save failed", err) end
			end)
		end
	end
end
game:BindToClose(function() while writing > 0 do task.wait() end end)
local RS = game:GetService("ReplicatedStorage")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Modes = require(RS:WaitForChild("Modes"))
local Travel = require(script.Parent:WaitForChild("Travel"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remotes = RS:WaitForChild("MechRemotes")
local remote = Instance.new("RemoteEvent"); remote.Name = "Lobby"; remote.Parent = remotes
local state = Instance.new("Folder"); state.Name = "LobbyState"; state.Parent = RS

local SIDES = {Blue = true, Orange = true, Spec = true}
local CODE_LIFE = 45 * 60 -- a code is renewed while its lobby is open, and gone this long after
local LOAD_WAIT = 40      -- seconds to wait for a slow computer to get the map before starting anyway
local rng = Random.new()
local note = Travel.note
local lobby -- {code, id, settings, kicked = {userId = true}}, while this server is one

local codes
local function codeMap() codes = codes or MemoryStoreService:GetHashMap("LobbyCodes"); return codes end

-- ===== who's where =====
local function host() return Players:GetPlayerByUserId(state:GetAttribute("Host") or 0) end
local function isHost(plr) return state:GetAttribute("Host") == plr.UserId end
local function count(side, but)
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do if p ~= but and p:GetAttribute("LobbyTeam") == side then n += 1 end end
	return n
end
local function seat(plr) -- a newcomer: the smaller team, or a spectator when both are full
	local b, o = count("Blue", plr), count("Orange", plr)
	local side = o < b and "Orange" or "Blue"
	plr:SetAttribute("LobbyTeam", math.min(b, o) >= Modes.TEAM_SIZE and "Spec" or side)
end
local arrived = {} -- player -> when: the next host is whoever has been here longest
local function newHost()
	local best
	for _, p in ipairs(Players:GetPlayers()) do if arrived[p] and (not best or arrived[p] < arrived[best]) then best = p end end
	state:SetAttribute("Host", best and best.UserId or nil)
	if best then note(best, "You're the host now") end
end

-- ===== the map =====
local loading = 0
local function loadMap(name) -- true once it stands in the world
	while not _G.MechRange do task.wait(0.1) end
	loading += 1
	local mine = loading
	if workspace:GetAttribute("Map") ~= name then
		if not _G.MechRange.use(name) then return false end
		_G.MechRange.reset(lobby == nil)
	elseif lobby == nil then _G.MechRange.reset(true) end -- the lobby played on it: whole again
	return loading == mine
end

local function clearBodies()
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		p.Character = nil
		if c then c:Destroy() end
	end
end

-- ===== opening and closing =====
local function enter(plr)
	if not lobby or arrived[plr] then return end
	if lobby.kicked[plr.UserId] or #Players:GetPlayers() > Modes.LOBBY_SIZE then
		local why = lobby.kicked[plr.UserId] and "The host removed you from that lobby" or "That lobby is full"
		note(plr, why)
		if Travel.can() then Travel.send({plr}, {}, why, function(p) p:Kick(why) end) end
		return
	end
	arrived[plr] = os.clock()
	seat(plr)
	if lobby.wants == plr.UserId then lobby.wants = nil; state:SetAttribute("Host", plr.UserId)
	elseif not host() and not lobby.wants then newHost() end
end
local function open(code, settings, wants)
	lobby = {code = code, settings = settings, kicked = {}, wants = wants}
	for _, s in ipairs(Modes.SETTINGS) do
		if not Modes.valid(s[1], settings[s[1]]) then settings[s[1]] = s[5] end
		state:SetAttribute("Set_" .. s[1], settings[s[1]])
	end
	state:SetAttribute("Code", code); state:SetAttribute("Phase", "Lobby"); state:SetAttribute("Last", nil)
	Players.CharacterAutoLoads = false
	MS:SetAttribute("Room", "Custom")
	clearBodies()
	state:SetAttribute("Active", true)
	for _, p in ipairs(Players:GetPlayers()) do enter(p) end
	task.spawn(loadMap, settings.Map)
	if wants then task.delay(60, function() if lobby and lobby.wants then lobby.wants = nil; if not host() then newHost() end end end) end
end
local function close() -- Studio only: back to Clear House
	lobby = nil
	table.clear(arrived)
	for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("LobbyTeam", nil) end
	state:SetAttribute("Active", nil); state:SetAttribute("Host", nil)
	loadMap(Modes.HOME)
	Players.CharacterAutoLoads = true
	MS:SetAttribute("Room", nil)
end

-- ===== a match =====
local function start()
	if state:GetAttribute("Phase") ~= "Lobby" then return end
	local here = lobby
	if count("Blue") + count("Orange") == 0 then local h = host(); if h then note(h, "Put somebody on a team first") end return end
	state:SetAttribute("Phase", "Loading")
	local map = here.settings.Map
	if not loadMap(map) then
		state:SetAttribute("Phase", "Lobby")
		for _, p in ipairs(Players:GetPlayers()) do note(p, "The map didn't load. Try starting again.") end
		return
	end
	local t0 = os.clock()
	while os.clock() - t0 < LOAD_WAIT do
		local ready = true
		for p in pairs(arrived) do if p:GetAttribute("LobbyTeam") ~= "Spec" and p:GetAttribute("MapReady") ~= map then ready = false end end
		if ready then break end
		task.wait(0.25)
	end
	if lobby ~= here or state:GetAttribute("Phase") ~= "Loading" then return end
	local function sideOf(p) local s = arrived[p] and p:GetAttribute("LobbyTeam"); return s ~= "Spec" and s or nil end
	for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("HUDTeam", sideOf(p)) end
	state:SetAttribute("Phase", "Match")
	local settings = table.clone(here.settings); settings.Map = nil
	local r = _G.StartMatch(settings, {stay = true, onComplete = recordCustom, assign = function(p) enter(p); return sideOf(p) end}) or {}
	if lobby ~= here then return end
	local score = (r.blue or 0) .. " - " .. (r.orange or 0)
	state:SetAttribute("Last", r.broken and "The match stopped because of an error" or r.winner == "Draw" and "Draw " .. score
		or r.winner and string.upper(r.winner) .. " won " .. score or "Match ended early")
	state:SetAttribute("Phase", "Lobby")
end

-- ===== what players ask for =====
local ask = {}
local function create(plr)
	if lobby then return end
	if not Travel.can() then open(Modes.newCode(rng), Modes.defaults(), nil); state:SetAttribute("Host", plr.UserId); return end
	if plr:GetAttribute("Travelling") or plr:GetAttribute("Queue") then return end
	note(plr, "Creating your lobby")
	local id
	for _ = 1, 5 do -- a code nobody is using
		local code = Modes.newCode(rng)
		local ok, old = Travel.try(function() return codeMap():GetAsync(code) end, 2)
		if ok and not old then
			id = Travel.reserve({kind = "Custom", code = code, host = plr.UserId})
			if id then id = Travel.try(function() codeMap():SetAsync(code, id, CODE_LIFE) end) and id end
			break
		end
	end
	if not id then note(plr, "Couldn't create a lobby. Try again in a moment."); return end
	Travel.send({plr}, {reserved = id}, "Opening your lobby")
end
local function join(plr, text)
	local code = Modes.cleanCode(text)
	if not code then note(plr, "A lobby code has " .. Modes.CODE .. " letters and numbers"); return end
	if lobby then if lobby.code ~= code then note(plr, "Leave this lobby first") end return end
	if not Travel.can() then note(plr, "Joining by code works once the game is published"); return end
	if plr:GetAttribute("Travelling") or plr:GetAttribute("Queue") then return end
	local ok, id = Travel.try(function() return codeMap():GetAsync(code) end)
	if not ok then note(plr, "Couldn't look that lobby up. Try again in a moment.")
	elseif not id then note(plr, "There's no open lobby with the code " .. code)
	else Travel.send({plr}, {reserved = id}, "Joining the lobby") end
end
function ask.Create(plr) create(plr) end
function ask.Join(plr, code) join(plr, code) end
function ask.MapReady(plr, name) if type(name) == "string" and #name < 30 then plr:SetAttribute("MapReady", name) end end
function ask.Leave(plr)
	if not lobby then return end
	if Travel.can() then Travel.send({plr}, {}, "Leaving the lobby"); return end
	if state:GetAttribute("Phase") == "Match" then _G.StopMatch(); repeat task.wait(0.1) until not lobby or state:GetAttribute("Phase") ~= "Match" end
	if lobby then close() end
end

local function resting() return lobby and state:GetAttribute("Phase") == "Lobby" end
local function move(plr, side)
	if not SIDES[side] or plr:GetAttribute("LobbyTeam") == side then return true end
	if side ~= "Spec" and count(side) >= Modes.TEAM_SIZE then return false end
	plr:SetAttribute("LobbyTeam", side)
	return true
end
function ask.Team(plr, side)
	if resting() and arrived[plr] and not move(plr, side) then note(plr, "That team is full") end
end
local function other(userId) local p = type(userId) == "number" and Players:GetPlayerByUserId(userId); return p and arrived[p] and p or nil end
local hosts = {} -- only from the host
function hosts.Move(plr, userId, side)
	local p = other(userId)
	if resting() and p and not move(p, side) then note(plr, "That team is full") end
end
function hosts.Shuffle()
	if not resting() then return end
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do if arrived[p] and p:GetAttribute("LobbyTeam") ~= "Spec" then table.insert(list, p) end end
	rng:Shuffle(list)
	local first = rng:NextInteger(0, 1) -- an odd one out goes to either team
	for i, p in ipairs(list) do p:SetAttribute("LobbyTeam", (i + first) % 2 == 0 and "Blue" or "Orange") end
end
function hosts.Set(_, key, value)
	if not resting() or not Modes.valid(key, value) then return end
	lobby.settings[key] = value
	state:SetAttribute("Set_" .. key, value)
	if key == "Map" then task.spawn(loadMap, value) end
end
function hosts.Host(plr, userId)
	local p = other(userId)
	if p and p ~= plr then state:SetAttribute("Host", p.UserId); note(p, "You're the host now") end
end
function hosts.Kick(plr, userId)
	local p = other(userId)
	if not p or p == plr then return end
	if not Travel.can() then note(plr, "Removing players works once the game is published"); return end
	lobby.kicked[p.UserId] = true
	Travel.send({p}, {}, "The host removed you from the lobby", function(q) q:Kick("The host removed you from the lobby") end)
end
function hosts.Start() if resting() then start() end end
function hosts.Stop() if state:GetAttribute("Phase") == "Match" then _G.StopMatch() end end

local last = {}
remote.OnServerEvent:Connect(function(plr, what, a, b)
	if type(what) ~= "string" then return end
	if what ~= "MapReady" then
		if last[plr] and os.clock() - last[plr] < 0.12 then return end
		last[plr] = os.clock()
	end
	if ask[what] then ask[what](plr, a, b)
	elseif hosts[what] and lobby and isHost(plr) then hosts[what](plr, a, b) end
end)

Players.PlayerRemoving:Connect(function(plr)
	last[plr], arrived[plr] = nil, nil
	if lobby and state:GetAttribute("Host") == plr.UserId then newHost() end
end)

-- ===== this server's own job =====
local here = Travel.here()
if here.kind == "Custom" then
	open(here.code, Modes.defaults(), here.host)
	Players.PlayerAdded:Connect(enter)
	task.spawn(function() -- the code works for as long as somebody is here
		while true do
			task.wait(CODE_LIFE / 3)
			Travel.try(function() codeMap():SetAsync(here.code, game.PrivateServerId, CODE_LIFE) end)
		end
	end)
	game:BindToClose(function() pcall(function() codeMap():RemoveAsync(here.code) end) end)
else
	local function arrive(plr)
		if lobby then enter(plr); return end
		local data = plr:GetJoinData()
		if type(data.LaunchData) == "string" and not data.SourcePlaceId then -- invited to somebody's lobby
			local code = data.LaunchData:match("^lobby:(%w+)$")
			if code then join(plr, code) end
		end
	end
	Players.PlayerAdded:Connect(arrive)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(arrive, p) end
end

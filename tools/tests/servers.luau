-- Several pretend servers that share one memory store and one data store, to try what Studio can't: lobbies, the ranked queue, travelling
-- between servers and saving. Run with  lune run tools/tests/servers.luau
local fs, luau = require("@lune/fs"), require("@lune/luau")
local now, queue, seq, bad, n, errors = 1000, {}, 0, 0, 0, 0
local function is(name, got, want) n += 1; if got ~= want then bad += 1; print("FAIL", name, "got", got, "want", want) end end
local function run(co, ...) local ok, e = coroutine.resume(co, ...); if not ok then errors += 1; print("ERROR", e, debug.traceback(co)) end end
local function later(t, co, ...) seq += 1; table.insert(queue, {t = t, s = seq, co = co, a = table.pack(...)}) end
local task = {}
function task.spawn(f, ...) local co = type(f) == "thread" and f or coroutine.create(f); run(co, ...); return co end
function task.defer(f, ...) later(now, coroutine.create(f), ...) end
function task.delay(d, f, ...) later(now + d, coroutine.create(f), ...) end
function task.wait(d) later(now + math.max(d or 0, 0.03), coroutine.running()); coroutine.yield(); return d end
local function go(seconds) -- let time pass
	local stop = now + seconds
	while true do
		local best
		for i, e in ipairs(queue) do if e.t <= stop and (not best or e.t < queue[best].t or e.t == queue[best].t and e.s < queue[best].s) then best = i end end
		if not best then break end
		local e = table.remove(queue, best)
		now = math.max(now, e.t); run(e.co, table.unpack(e.a, 1, e.a.n))
	end
	now = stop
end
local function signal() local h = {}; return {Connect = function(_, f) table.insert(h, f) end, Fire = function(_, ...) for _, f in ipairs(table.clone(h)) do task.spawn(f, ...) end end} end
local function thing(name, extra)
	local a, sig, kids, self = {}, {}, {}, extra or {}
	self.Name = name; self.AttributeChanged = signal()
	function self:GetAttribute(k) return a[k] end
	function self:SetAttribute(k, v) if a[k] ~= v then a[k] = v; if sig[k] then sig[k]:Fire() end; self.AttributeChanged:Fire(k) end end
	function self:GetAttributeChangedSignal(k) sig[k] = sig[k] or signal(); return sig[k] end
	function self:WaitForChild(k) for _ = 1, 100 do if kids[k] then return kids[k] end; task.wait(0.1) end; error("no " .. k .. " in " .. name) end
	function self:FindFirstChild(k) return kids[k] end
	function self:Destroy() end
	self.kids = kids
	return self
end
local function copy(v) if type(v) ~= "table" then return v end local t = {}; for k, x in pairs(v) do t[k] = copy(x) end return t end

-- ===== what all servers share =====
local maps, data, sorted, flaky = {}, {}, {}, 0
local function maybe() if flaky > 0 then flaky -= 1; error("the service is busy", 0) end; task.wait(0.05) end
local function map(name)
	maps[name] = maps[name] or {}
	local m, o = maps[name], {}
	local function at(k) local e = m[k]; if e and e.till <= now then m[k] = nil; e = nil end return e end
	function o:GetAsync(k) maybe(); local e = at(k); return e and copy(e.v) or nil end
	function o:SetAsync(k, v, life) maybe(); assert(life, "no expiry"); m[k] = {v = copy(v), till = now + life} end
	function o:RemoveAsync(k) maybe(); m[k] = nil end
	function o:UpdateAsync(k, f, life) maybe(); assert(type(life) == "number", "no expiry"); local e = at(k); local v, order = f(e and copy(e.v) or nil, e and e.o); if v == nil then return nil end; m[k] = {v = copy(v), o = order, till = now + life}; return copy(v) end
	function o:GetRangeAsync(_, count) maybe(); local r = {}; for k in pairs(m) do local e = at(k); if e and #r < count then table.insert(r, {key = k, value = copy(e.v), sortKey = e.o}) end end; table.sort(r, function(x, y) return (x.sortKey or 0) < (y.sortKey or 0) end); return r end
	return o
end
local servers, guid = {}, 0
local newServer
local function publicServer() for _, s in ipairs(servers) do if not s.id and not s.closed then return s end end end
local function enter(s, p) -- a person arrives with their join data
	local plr = thing(p.name, {UserId = p.id, DisplayName = p.name, notes = {}})
	plr.Parent = s.Players; plr.LoadCharacter = function() end
	plr.GetJoinData = function() return p.join or {} end
	plr.Kick = function(_, why) p.kicked = why; s.leave(plr) end
	p.plr, p.server = plr, s
	table.insert(s.list, plr); s.Players.PlayerAdded:Fire(plr)
end
local people = {}
local function person(id, name) local p = {id = id, name = name or "P" .. id}; people[id] = p; return p end
local modules = {}
local PASSED = {"game", "workspace", "script", "task", "os", "require", "warn", "_G", "Enum", "Color3", "Random", "Instance"}
for _, path in ipairs({"server/Travel.lua", "server/Career.lua", "server/Matchmaker.lua", "shared/Modes.lua", "shared/Ranks.lua", "server/LobbyServer.server.lua", "server/RankedServer.server.lua"}) do
	-- (loaded once, out here: a freshly loaded chunk can't be called from inside a coroutine without lune taking it over)
	modules[path] = luau.load(luau.compile("return function(E__) local " .. table.concat(PASSED, ",") .. " = E__." .. table.concat(PASSED, ",E__.") .. "; return (function(...) " .. fs.readFile("src/" .. path) .. "\nend)() end"), {debugName = path})()
end

function newServer(id)
	local s = {id = id, list = {}, job = "job" .. #servers + 1, matches = {}}
	table.insert(servers, s)
	local Players = thing("Players"); s.Players = Players
	Players.PlayerAdded, Players.PlayerRemoving = signal(), signal()
	function Players:GetNameFromUserIdAsync(id) maybe(); if id == 666 then error("no such user", 0) end; return "name" .. id end
	function Players:GetPlayers() return table.clone(s.list) end
	function Players:GetPlayerByUserId(u) for _, p in ipairs(s.list) do if p.UserId == u then return p end end end
	function s.leave(plr) local i = table.find(s.list, plr); if i then Players.PlayerRemoving:Fire(plr); table.remove(s.list, i); plr.Parent = nil end end
	local function remote(class) return function(name)
		local r = thing(name); r.OnServerEvent = signal()
		function r:FireClient(p, ...) table.insert(p.notes, {name, ...}) end
		return r end end
	local RS, MR, HUD = thing("RS"), thing("MechRemotes"), thing("HUD"); RS.kids.MechRemotes = MR; RS.kids.HUD = HUD; HUD.kids.MatchState = thing("MatchState"); s.MS = HUD.kids.MatchState
	local SSS = thing("SSS")
	local workspace = thing("workspace"); workspace:SetAttribute("Map", "House"); function workspace:GetServerTimeNow() return now end
	local TS = {TeleportInitFailed = signal()}
	function TS:TeleportAsync(_, plrs, o)
		if s.failing and s.failing > 0 then s.failing -= 1; error("teleport failed", 0) end
		task.wait(0.2)
		if o.ServerInstanceId then for _, x in ipairs(servers) do if x.job == o.ServerInstanceId then s.to = x end end end
		local to
		if o.ReservedServerId then for _, x in ipairs(servers) do if x.id == o.ReservedServerId then to = x end end; to = to or newServer(o.ReservedServerId)
		elseif o.ServerInstanceId then to = s.to else to = publicServer() end
		task.delay(1, function()
			for _, p in ipairs(plrs) do
				local who = people[p.UserId]
				if p.Parent and not who.stuck then s.leave(p); who.join = {SourcePlaceId = 5, TeleportData = o.data and copy(o.data) or nil}; enter(to, who) end
			end
		end)
	end
	local G = {MechRange = {use = function(m) workspace:SetAttribute("Map", m); return true end, reset = function() end}}
	function G.StartMatch(settings, options)
		local m = {settings = settings, options = options, teams = {}}
		for _, p in ipairs(s.list) do m.teams[p.UserId] = p:GetAttribute("HUDTeam"); if p:GetAttribute("HUDTeam") then p:SetAttribute("MatchKills", 0); p:SetAttribute("MatchDeaths", 0) end end
		table.insert(s.matches, m); s.MS:SetAttribute("Phase", "Pick")
		Players.PlayerAdded:Connect(function(p) if not m.result then p:SetAttribute("HUDTeam", options.assign(p)) end end)
		while not m.result and not m.stop do task.wait(0.1) end
		return m.result or {blue = 1, orange = 0}
	end
	function G.StopMatch() s.matches[#s.matches].stop = true end
	local services = {Players = Players, ReplicatedStorage = RS, TeleportService = TS, RunService = {IsStudio = function() return false end},
		MemoryStoreService = {GetHashMap = function(_, k) return map(k) end, GetSortedMap = function(_, k) return map(k) end},
		DataStoreService = {GetOrderedDataStore = function(_, name) sorted[name] = sorted[name] or {}; local t = sorted[name]; return {
			SetAsync = function(_, k, v) maybe(); assert(type(v) == "number" and v == math.floor(v), "whole numbers only"); t[k] = v end,
			GetSortedAsync = function(_, up, size) maybe(); assert(size <= 100); local r = {}; for k, v in pairs(t) do table.insert(r, {key = k, value = v}) end; table.sort(r, function(x, y) if up then return x.value < y.value end return x.value > y.value end); while #r > size do table.remove(r) end; return {GetCurrentPage = function() return r end} end} end,
			GetDataStore = function() return {
			GetAsync = function(_, k) maybe(); return copy(data[k]) end,
			UpdateAsync = function(_, k, f) maybe(); local v = f(copy(data[k])); if v ~= nil then data[k] = copy(v) end return v end} end},
		HttpService = {GenerateGUID = function() guid += 1; return "guid-" .. guid end}}
	local loaded = {}
	local env = {math = math, table = table, string = string, ipairs = ipairs, pairs = pairs, type = type, select = select, next = next, tostring = tostring, tonumber = tonumber, pcall = pcall,
		error = error, assert = assert, coroutine = coroutine, print = print, task = task, _G = G, workspace = workspace, os = {clock = function() return now end, time = function() return math.floor(now) end},
		warn = function(...) table.insert(s, table.concat({...}, " ")) end, Enum = {SortDirection = {Ascending = 1}, TeleportResult = {IsTeleporting = 1}}, Color3 = {fromRGB = function() return {} end},
		Random = {new = function() return {NextInteger = function(_, a, b) return math.random(a, b) end, Shuffle = function(_, t) for i = #t, 2, -1 do local j = math.random(i); t[i], t[j] = t[j], t[i] end end} end},
		Instance = {new = function(class)
			if class == "TeleportOptions" then return {SetTeleportData = function(o, d) o.data = d end} end
			local o = remote(class)(class)
			return setmetatable({}, {__index = o, __newindex = function(_, k, v) if k == "Parent" then v.kids[o.Name] = o else o[k] = v end end})
		end},
		game = {PlaceId = 5, JobId = s.job, PrivateServerId = id or "", PrivateServerOwnerId = 0, BindToClose = function() end, GetService = function(_, k) return services[k] end},
		script = {Parent = SSS}}
	env.require = function(m) if not loaded[m] then loaded[m] = modules[m.path](env) end return loaded[m] end
	for _, k in ipairs({"Travel", "Career", "Matchmaker"}) do SSS.kids[k] = {path = "server/" .. k .. ".lua"} end
	for _, k in ipairs({"Modes", "Ranks"}) do RS.kids[k] = {path = "shared/" .. k .. ".lua"} end
	s.RS, s.G, s.MR = RS, G, MR
	for _, k in ipairs({"LobbyServer", "RankedServer"}) do task.spawn(function() modules["server/" .. k .. ".server.lua"](env) end) end
	return s
end
local function say(p, what, ...) p.server.MR.kids[what].OnServerEvent:Fire(p.plr, ...) ; go(0.2) end
local function notes(p) local t = {}; for _, x in ipairs(p.plr.notes) do table.insert(t, tostring(x[2])) end return table.concat(t, " | ") end

-- ===== a custom lobby =====
local hub, hub2 = newServer(), newServer(); go(1)
local host, pal, third = person(1, "Host"), person(2, "Pal"), person(3, "Third")
enter(hub, host); enter(hub2, pal); go(2)
flaky = 2; say(host, "Lobby", "Create"); go(12)
local lobby = host.server
is("the host is in a server of its own", lobby.id ~= nil, true); local L = lobby.RS.kids.LobbyState
is("lobby is open", L:GetAttribute("Active"), true); is("host", L:GetAttribute("Host"), 1); is("map", lobby.Players and L:GetAttribute("Set_Map"), "Umbra")
local code = L:GetAttribute("Code")
say(pal, "Lobby", "Join", "ZZZZZZ"); go(2); is("wrong code", notes(pal):find("no open lobby", 1, true) ~= nil, true)
say(pal, "Lobby", "Join", code:lower()); go(3); is("pal got in with the code", pal.server, lobby)
third.join = {LaunchData = "lobby:" .. code}; enter(hub, third); go(5); is("invited friend got in", third.server, lobby); is("no pair in one seat", pal.plr:GetAttribute("LobbyTeam") ~= host.plr:GetAttribute("LobbyTeam"), true)
say(pal, "Lobby", "Set", "Rounds", 4); is("guests can't change rules", L:GetAttribute("Set_Rounds"), 6); say(host, "Lobby", "Set", "Rounds", 5); is("only allowed values", L:GetAttribute("Set_Rounds"), 6)
say(host, "Lobby", "Set", "Rounds", 4); is("host can", L:GetAttribute("Set_Rounds"), 4)
say(host, "Lobby", "Move", 3, "Spec"); is("host moves somebody", third.plr:GetAttribute("LobbyTeam"), "Spec"); say(host, "Lobby", "Shuffle"); is("shuffle leaves spectators", third.plr:GetAttribute("LobbyTeam"), "Spec")
say(pal, "Lobby", "Start"); is("guests can't start", L:GetAttribute("Phase"), "Lobby")
say(host, "Lobby", "Start"); is("waits for the map", L:GetAttribute("Phase"), "Loading"); for _, p in ipairs({host, pal}) do say(p, "Lobby", "MapReady", "Umbra") end; go(1)
local m = lobby.matches[1]; is("match on", m ~= nil and L:GetAttribute("Phase"), "Match"); is("rounds setting", m.settings.Rounds, 4); is("spectator has no team", m.teams[3], nil); is("two teams", m.teams[1] ~= m.teams[2], true)
m.result = {winner = "Blue", blue = 3, orange = 1}; go(1); is("back in the lobby", L:GetAttribute("Phase"), "Lobby"); is("last result", L:GetAttribute("Last"), "BLUE won 3 - 1"); is("no career from custom games", next(data), nil)
say(host, "Lobby", "Kick", 3); go(4); is("removed", third.server.id, nil); say(third, "Lobby", "Join", code); go(5); is("can't come back", third.server.id, nil)
lobby.leave(host.plr); go(1); is("next host", L:GetAttribute("Host"), 2)
local extra = {}; for i = 1, 10 do extra[i] = person(100 + i); enter(hub, extra[i]); go(0.5); say(extra[i], "Lobby", "Join", code); go(3) end; go(6)
is("ten at most", #lobby.list, 10); is("the eleventh is back in the menu", extra[10].server.id, nil)
local teams = {Blue = 0, Orange = 0, Spec = 0}; for _, p in ipairs(lobby.list) do teams[p:GetAttribute("LobbyTeam")] += 1 end; is("full teams", teams.Blue .. "-" .. teams.Orange, "5-5")
for _, p in ipairs(table.clone(lobby.list)) do lobby.leave(p) end; lobby.closed = true
for _, s in ipairs({hub, hub2}) do for _, p in ipairs(table.clone(s.list)) do s.leave(p) end end

-- ===== ranked =====
local R = {}
for i = 1, 11 do R[i] = person(200 + i); enter(i % 2 == 0 and hub2 or hub, R[i]) end; go(5)
is("everyone starts unplaced", R[1].plr:GetAttribute("Placed"), 0); is("rank hidden", R[1].plr:GetAttribute("Rank"), nil)
say(R[1], "Ranked", "Invite", 203); say(R[3], "Ranked", "Accept", 201); is("squad", R[3].plr:GetAttribute("Squad"), 201)
say(R[5], "Ranked", "Accept", 201); is("no invite, no squad", R[5].plr:GetAttribute("Squad"), nil)
say(R[3], "Ranked", "Queue"); is("only the leader starts", R[3].plr:GetAttribute("Queue"), nil)
say(R[1], "Ranked", "Queue"); for i = 2, 9 do if i ~= 3 then say(R[i], "Ranked", "Queue") end end; go(40)
is("nine wait", R[1].server, hub); is("the squad waits together", R[3].plr:GetAttribute("Queue") ~= nil, true)
say(R[10], "Ranked", "Queue"); say(R[10], "Ranked", "Cancel"); go(20); is("nobody is matched with somebody who left", R[1].server, hub)
say(R[10], "Ranked", "Queue"); go(30)
local arena = R[1].server; is("a server for the match", arena.id ~= nil, true)
local all = true; for i = 1, 10 do if R[i].server ~= arena then all = false end end; is("all ten in one server", all, true)
is("waiting for the map", #arena.matches, 0); for i = 1, 10 do say(R[i], "Lobby", "MapReady", "Umbra") end; go(3)
m = arena.matches[1]; is("ranked match on", m ~= nil, true); is("ranked rules", m.settings, nil); is("squad on one team", m.teams[201], m.teams[203])
local b = 0; for _, t in pairs(m.teams) do if t == "Blue" then b += 1 end end; is("five a side", b, 5)
for i = 1, 10 do local p = R[i].plr; p:SetAttribute("MatchRole", "Attack"); p:SetAttribute("Operator", "Recruit"); p:SetAttribute("MatchKills", i); p:SetAttribute("MatchDeaths", 1) end; arena.MS:SetAttribute("Phase", "Action"); go(1)
local w = m.teams[201]; local leaver, dropped; for i = 1, 10 do if m.teams[200 + i] == w and i ~= 1 and i ~= 3 then if not leaver then leaver = R[i] elseif not dropped then dropped = R[i] end end end
arena.leave(leaver.plr); arena.leave(dropped.plr); go(5); enter(hub, dropped); dropped.join = nil; go(3); is("offered to rejoin", dropped.plr:GetAttribute("Rejoin"), true)
say(dropped, "Ranked", "Rejoin"); go(4); is("back in the match", dropped.server, arena); is("same team", dropped.plr:GetAttribute("HUDTeam"), w); is("kills kept", dropped.plr:GetAttribute("MatchKills"), dropped.id - 200)
arena.leave(R[1].plr); go(1); enter(arena, R[1]) go(1)
m.result = {winner = w, blue = w == "Blue" and 4 or 2, orange = w == "Orange" and 4 or 2}; flaky = 3; go(60)
is("everyone is back", #arena.list, 0); is("squad came back together", R[1].server == R[3].server and R[3].plr:GetAttribute("Squad"), 201)
is("winner's points", data.u201.rp, 200); is("placement counted", data.u201.placed, 1); is("kills", data.u201.season.k, 1); is("operator rounds", data.u201.ops.Attack.Recruit, 1); is("score", data.u201.last[1].us .. "-" .. data.u201.last[1].them, "4-2")
is("whoever left has lost", data["u" .. leaver.id].season.l, 1); is("marked as left", data["u" .. leaver.id].last[1].left, true); is("whoever came back has won", data["u" .. dropped.id].season.w, 1)
local lost; for i = 1, 10 do if m.teams[200 + i] ~= w then lost = 200 + i end end; is("loser floor", data["u" .. lost].rp, 0); is("loser's loss", data["u" .. lost].season.l, 1); is("no rejoin after", next(maps.RankedPlaying), nil)
-- somebody never connects: nobody plays, nobody loses
for i = 1, 10 do if not R[i].plr.Parent then enter(hub, R[i]) end end; go(3); say(R[3], "Ranked", "LeaveSquad"); R[4].stuck = true
for i = 1, 10 do say(R[i], "Ranked", "Queue") end; go(20); is("on their way", R[1].server.id ~= nil, true); go(140); is("sent back", R[1].server.id, nil); is("no change", data.u201.placed, 1)
-- ===== the global ranked leaderboard =====
local board = newServer(); go(1)
local function rec(rp, placed, w, l) return {rp = rp, placed = placed, season = {n = 1, k = 30, d = 10, w = w, l = l}, seasons = {}, all = {k = 30, d = 10}, ops = {Attack = {}, Defense = {}}, last = {}} end
is("nobody on it during placements", next(sorted.RankedBoard1 or {}), nil)
for i = 1, 120 do data["u" .. 5000 + i] = rec(500 + 10 * i, 5, i, 3); sorted.RankedBoard1 = sorted.RankedBoard1 or {}; sorted.RankedBoard1["u" .. 5000 + i] = (500 + 10 * i) * 1000 + i end
data.u9001 = rec(1705, 5, 7, 7); data.u9002 = rec(400, 3, 2, 1); data.u9003 = rec(100, 5, 1, 9)
local old, newbie, low = person(9001), person(9002), person(9003); enter(board, old); enter(board, newbie); enter(board, low); go(8)
is("a rank from before gets on it", sorted.RankedBoard1.u9001, 1705007); is("placements don't", sorted.RankedBoard1.u9002, nil)
local function look(p, first) local r; task.spawn(function() r = board.MR.kids.Career.OnServerInvoke(p.plr, "Global", first) end); go(3); return r end
local g = look(old); is("best first", g.rows[1].id, 9001); is("ten rows", #g.rows, 10); is("a hundred at most", g.total, 100); is("name", g.rows[1].name, "name9001"); is("rp", g.rows[1].rp, 1705); is("wins", g.rows[1].w, 7); is("kills", g.rows[1].k, 30); is("my place", g.me.place, 1); is("order", g.rows[2].id, 5120)
g = look(newbie, 11); is("second page", g.rows[1].place, 11); is("in placements: no rank shown", g.me.rp, nil); is("how many played", g.me.placed, 3)
g = look(low, 9999); is("last page", g.first, 91); is("last row", g.rows[#g.rows].place, 100); is("not in the top 100", g.me.place, nil); is("still their rank", g.me.rp, 100)
for _, odd in ipairs({0 / 0, -5, 1 / 0, "x", {}}) do g = look(old, odd); is("odd page " .. tostring(odd), g ~= nil and #g.rows > 0, true) end
sorted.RankedBoard1.u666 = 9000000; go(70); g = look(old); is("nobody's record: still a row", g.rows[1].name, "Player"); is("without figures", g.rows[1].w, nil)
go(70); flaky = 1; is("kept while it can't be read", look(old).total, 100)
print(n - bad .. " of " .. n .. " passed, " .. errors .. " errors"); for _, s in ipairs(servers) do for _, x in ipairs(s) do print("warned:", x) end end
if bad + errors > 0 then require("@lune/process").exit(1) end

-- Ranked: squads, the queue, the match and what it does to everyone's rank.
-- Public servers: a player or a squad's leader starts looking (MechRemotes.Ranked "Queue"). Every server keeps its own tickets alive in a
-- shared list (MemoryStore RankedQueue), and one of the servers with somebody waiting (whoever holds the lease) puts matches together
-- (Matchmaker): it takes the tickets, reserves a server and writes under each ticket where to go; the servers they wait in send them.
-- The match's own server waits for all ten, plays it (_G.StartMatch) and saves the result (Career), then sends everyone back.
-- No bots in ranked. Somebody who leaves and isn't back when it ends has lost; Rejoin brings them back while it's going on.
-- Attributes on a player: Squad (the leader's UserId, on everybody in one), Queue (server time they started looking), Rejoin, Rank
-- (points once they're through their placements), Placed. Ranked's own server: MatchState.Waiting ("7/10").
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Modes = require(RS:WaitForChild("Modes"))
local Ranks = require(RS:WaitForChild("Ranks"))
local Travel = require(script.Parent:WaitForChild("Travel"))
local Career = require(script.Parent:WaitForChild("Career"))
local Matchmaker = require(script.Parent:WaitForChild("Matchmaker"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remotes = RS:WaitForChild("MechRemotes")
local remote = Instance.new("RemoteEvent"); remote.Name = "Ranked"; remote.Parent = remotes
local career = Instance.new("RemoteFunction"); career.Name = "Career"; career.Parent = remotes
local note = Travel.note

local MAP = "Umbra"
local TICKET = 45        -- seconds a ticket lasts without being renewed (its server died)
local BEAT = 12          -- renewed this often
local LEASE = 15         -- seconds one server is in charge of putting matches together
local ALL_IN = 120       -- seconds for all ten to turn up; otherwise nobody plays and nobody loses anything
local PLAYING = 2 * 3600 -- how long Rejoin can find a match

-- ===== everyone's record =====
local function show(plr) -- for the menus: rank or placements
	local r = Career.get(plr.UserId)
	if not r or not plr.Parent then return end
	plr:SetAttribute("Placed", r.placed)
	plr:SetAttribute("Rank", r.placed >= Ranks.PLACEMENTS and r.rp or nil)
	Career.post(plr.UserId, r) -- (ranks from before the leaderboard, or a write that failed)
end
career.OnServerInvoke = function(plr, section, first)
	if section == "Global" then return Career.rankedBoard(plr, first) end
	if section == "Custom" then return Career.customBoard(plr) end
	local r = Career.get(plr.UserId)
	return r and Career.view(r) or nil
end

local function store(name, sorted) -- made on first use: they don't exist in an unpublished place
	local map
	return function()
		map = map or (sorted and MemoryStoreService:GetSortedMap(name) or MemoryStoreService:GetHashMap(name))
		return map
	end
end
local queue, found, lease, playingAt, whereIs = store("RankedQueue", true), store("RankedFound"), store("RankedLease"), store("RankedPlaying"), store("SquadServer")

-- ===== the match's own server =====
local function matchServer(info)
	MS:SetAttribute("Room", "Ranked")
	Players.CharacterAutoLoads = false
	local side, squadOf = {}, {} -- userId -> team, the leader they came with
	local ids = {}
	for _, team in ipairs({"Blue", "Orange"}) do
		for _, squad in ipairs(info[team]) do
			for _, id in ipairs(squad) do side[id] = team; squadOf[id] = squad[1]; table.insert(ids, id) end
		end
	end
	local tally = {} -- userId -> {k, d, ops}: kept here too, so it survives somebody dropping out
	for _, id in ipairs(ids) do tally[id] = {k = 0, d = 0, ops = {Attack = {}, Defense = {}}} end
	local started, over = false, false
	local function home(list, text) -- back to the menu, squads together
		local groups = {}
		for _, p in ipairs(list) do
			local lead = squadOf[p.UserId] or p.UserId
			groups[lead] = groups[lead] or {}; table.insert(groups[lead], p)
		end
		for lead, g in pairs(groups) do Travel.send(g, {data = #g > 1 and {squad = lead} or nil}, text, function(p) p:Kick(text) end) end
	end
	local function hook(plr)
		local id = plr.UserId
		if not side[id] or over then home({plr}, over and "That match is over" or "You aren't in this match"); return end
		plr:SetAttribute("MatchKills", tally[id].k); plr:SetAttribute("MatchDeaths", tally[id].d)
		task.spawn(show, plr)
		for name, k in pairs({MatchKills = "k", MatchDeaths = "d"}) do
			plr:GetAttributeChangedSignal(name):Connect(function() if started and not over then tally[id][k] = plr:GetAttribute(name) or tally[id][k] end end)
		end
	end
	remote.OnServerEvent:Connect(function(plr, what) if what == "Leave" then home({plr}, "Leaving the match") end end)
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	MS:GetAttributeChangedSignal("Phase"):Connect(function() -- a round began: who's playing whom
		if MS:GetAttribute("Phase") ~= "Action" then return end
		for _, p in ipairs(Players:GetPlayers()) do
			local role, op, t = p:GetAttribute("MatchRole"), p:GetAttribute("Operator"), tally[p.UserId]
			if t and role and op then t.ops[role][op] = (t.ops[role][op] or 0) + 1 end
		end
	end)

	while not _G.MechRange or not _G.StartMatch do task.wait(0.1) end
	if not _G.MechRange.use(MAP) then warn("RankedServer: no map"); over = true; home(Players:GetPlayers(), "The map didn't load. Nobody lost any RP."); return end
	_G.MechRange.reset(false)
	local t0 = os.clock()
	local here, ready
	repeat
		here, ready = 0, 0
		for _, p in ipairs(Players:GetPlayers()) do
			if side[p.UserId] then here += 1; if p:GetAttribute("MapReady") == MAP then ready += 1 end end
		end
		MS:SetAttribute("Waiting", here .. "/" .. #ids)
		task.wait(0.5)
	until ready == #ids or os.clock() - t0 > ALL_IN
	MS:SetAttribute("Waiting", nil)
	if here < #ids then
		over = true
		home(Players:GetPlayers(), "Somebody didn't connect, so the match is off. Nobody lost any RP.")
		return
	end

	started = true
	for _, id in ipairs(ids) do task.spawn(Travel.try, function() playingAt():SetAsync(tostring(id), {server = game.PrivateServerId, match = info.match}, PLAYING) end) end
	for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("HUDTeam", side[p.UserId]) end
	local r = _G.StartMatch(nil, {ranked = true, stay = true, assign = function(p) return side[p.UserId] end}) or {}
	over = true
	for _, id in ipairs(ids) do task.spawn(Travel.try, function() playingAt():RemoveAsync(tostring(id)) end) end
	local text = "Match over"
	if r.winner == "Blue" or r.winner == "Orange" then
		local left = #ids
		for _, id in ipairs(ids) do
			task.spawn(function()
				local plr, team = Players:GetPlayerByUserId(id), side[id]
				local won = plr ~= nil and team == r.winner
				local us, them = r.blue, r.orange
				if team == "Orange" then us, them = them, us end
				local was = plr and Career.get(id)
				local oldRp, oldPlaced = was and was.rp, was and was.placed
				local new = Career.record(id, {id = info.match, won = won, us = us, them = them, k = tally[id].k, d = tally[id].d, ops = tally[id].ops,
					map = Modes.MAPS[MAP], at = os.time(), left = plr == nil})
				if plr and plr.Parent then
					if new then show(plr) end
					remote:FireClient(plr, "Result", {won = won, saved = new ~= nil, placed = new and new.placed, rp = new and new.placed >= Ranks.PLACEMENTS and new.rp or nil,
						change = new and oldPlaced and oldPlaced >= Ranks.PLACEMENTS and new.rp - oldRp or nil})
				end
				left -= 1
			end)
		end
		local t1 = os.clock()
		repeat task.wait(0.2) until left == 0 or os.clock() - t1 > 45
		task.wait(8) -- time to read it
	elseif r.broken then text = "The match stopped because of an error. Nobody lost any RP." end
	home(Players:GetPlayers(), text)
end

-- ===== public servers =====
local squads = {}  -- leader -> {members, the leader first}
local tickets = {} -- leader -> {id, players, rp, since, list}, the ones looking from here
local invited = {} -- player -> {leader = when}
local leadOf = {}  -- member -> leader
local function squadOf(plr)
	local lead = leadOf[plr] or plr
	return squads[lead] or {plr}, lead
end
local function setQueue(list, since) for _, p in ipairs(list) do if p.Parent then p:SetAttribute("Queue", since) end end end
local function cancel(lead, why)
	local t = tickets[lead]
	if not t then return end
	tickets[lead] = nil
	setQueue(t.list, nil)
	if why then for _, p in ipairs(t.list) do note(p, why) end end
	task.spawn(Travel.try, function() queue():RemoveAsync(t.id) end)
end
local function leaveSquad(plr)
	local list, lead = squadOf(plr)
	if #list < 2 then return end
	cancel(lead, "Your squad changed, so the search stopped")
	if plr == lead or #list == 2 then
		for _, p in ipairs(list) do p:SetAttribute("Squad", nil); leadOf[p] = nil end
		squads[lead] = nil
	else
		table.remove(list, table.find(list, plr))
		plr:SetAttribute("Squad", nil); leadOf[plr] = nil
	end
end
local function joinSquad(plr, lead)
	if plr == lead then return end
	local list = squads[lead] or {lead}
	if table.find(list, plr) then return end
	if #list >= Modes.TEAM_SIZE then note(plr, "That squad is full"); return end
	if leadOf[lead] and leadOf[lead] ~= lead then note(plr, "They've joined another squad"); return end
	leaveSquad(plr); cancel(plr)
	cancel(lead, "Your squad changed, so the search stopped")
	squads[lead] = list
	table.insert(list, plr)
	for _, p in ipairs(list) do p:SetAttribute("Squad", lead.UserId); leadOf[p] = lead end
end

local function send(list, server) Travel.send(list, {reserved = server}, "Match found. Connecting") end
local ask = {}
function ask.Queue(plr)
	if not Travel.can() then note(plr, "Ranked works once the game is published"); return end
	local list, lead = squadOf(plr)
	if lead ~= plr then note(plr, "Only the squad's leader can start the search"); return end
	if tickets[plr] or plr:GetAttribute("Travelling") then return end
	local t = {id = HttpService:GenerateGUID(false), list = table.clone(list), players = {}, rp = 0, since = os.time()}
	tickets[plr] = t
	setQueue(list, workspace:GetServerTimeNow())
	for _, p in ipairs(list) do
		local r = Career.get(p.UserId)
		if tickets[plr] ~= t then return end
		if not r then cancel(plr, "Couldn't read your rank. Try again in a moment."); return end
		table.insert(t.players, p.UserId); t.rp += r.rp / #list
	end
	t.ready = true
end
function ask.Cancel(plr) local _, lead = squadOf(plr); cancel(lead, lead ~= plr and plr.DisplayName .. " stopped the search" or nil) end
function ask.Invite(plr, userId)
	local p = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	if not p or p == plr then return end
	local list, lead = squadOf(plr)
	if table.find(list, p) or #list >= Modes.TEAM_SIZE then return end
	invited[p] = invited[p] or {}
	if invited[p][lead] and os.clock() - invited[p][lead] < 8 then return end -- no pestering
	invited[p][lead] = os.clock()
	remote:FireClient(p, "Invite", lead.UserId, plr.DisplayName)
	note(plr, "Asked " .. p.DisplayName)
end
function ask.Accept(plr, userId)
	local lead = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	if lead and invited[plr] and invited[plr][lead] and os.clock() - invited[plr][lead] < 90 then joinSquad(plr, lead) end
end
function ask.LeaveSquad(plr) leaveSquad(plr) end
function ask.Outside(plr) -- about to invite over Roblox: write down where a friend who lands elsewhere can find them
	if Travel.can() then Travel.try(function() whereIs():SetAsync(tostring(plr.UserId), game.JobId, 3600) end) end
end
function ask.Rejoin(plr)
	if not plr:GetAttribute("Rejoin") then return end
	local ok, m = Travel.try(function() return playingAt():GetAsync(tostring(plr.UserId)) end)
	if ok and m then send({plr}, m.server) else plr:SetAttribute("Rejoin", nil); note(plr, "That match is over") end
end

local function putTogether() -- one server at a time (the lease)
	local mine = game.JobId
	local held = select(2, Travel.try(function()
		return lease():UpdateAsync("leader", function(old)
			if old and old.job ~= mine and old.till > os.time() then return nil end
			return {job = mine, till = os.time() + LEASE}
		end, LEASE * 2)
	end, 1))
	if type(held) ~= "table" or held.job ~= mine then return end
	local ok, rows = pcall(function() return queue():GetRangeAsync(Enum.SortDirection.Ascending, 200) end)
	if not ok then return end
	local list = {}
	for _, row in ipairs(rows) do
		local v = row.value
		if type(v) == "table" and not v.taken then table.insert(list, {id = row.key, players = v.players, rp = v.rp, since = v.since}) end
	end
	for _, m in ipairs(Matchmaker.form(list, os.time())) do
		local match = HttpService:GenerateGUID(false)
		local info, all = {kind = "Ranked", match = match}, {}
		for _, team in ipairs({"Blue", "Orange"}) do
			info[team] = {}
			for _, t in ipairs(m[team]) do table.insert(info[team], t.players); table.insert(all, t) end
		end
		local got = {}
		for _, t in ipairs(all) do -- still there, and nobody else's
			local fine, v = pcall(function()
				return queue():UpdateAsync(t.id, function(v, order) if not v or v.taken then return nil end; v.taken = match; return v, order end, TICKET)
			end)
			if fine and type(v) == "table" and v.taken == match then table.insert(got, t) else break end
		end
		local server = #got == #all and Travel.reserve(info) or nil
		for _, t in ipairs(got) do
			if server then Travel.try(function() found():SetAsync(t.id, server, 180) end)
			else pcall(function() queue():UpdateAsync(t.id, function(v, order) if not v then return nil end; if v.taken == match then v.taken = nil end; return v, order end, TICKET) end) end
		end
	end
end

local function publicServer()
	remote.OnServerEvent:Connect(function(plr, what, a) if type(what) == "string" and ask[what] then ask[what](plr, a) end end)
	local function arrive(plr)
		task.spawn(show, plr)
		local data = plr:GetJoinData()
		local from = data.TeleportData
		local lead = type(from) == "table" and type(from.squad) == "number" and from.squad or nil -- back from a match together
		if not lead and type(data.LaunchData) == "string" and not data.SourcePlaceId then lead = tonumber(data.LaunchData:match("^squad:(%d+)$")) end -- a Roblox invite
		if lead and lead ~= plr.UserId then
			task.spawn(function()
				local p
				for _ = 1, 20 do p = Players:GetPlayerByUserId(lead); if p or not plr.Parent then break end; task.wait(0.5) end
				if p and plr.Parent then joinSquad(plr, p); return end
				if type(from) == "table" or not Travel.can() or not plr.Parent then return end
				local ok, job = Travel.try(function() return whereIs():GetAsync(tostring(lead)) end)
				if ok and job and job ~= game.JobId then Travel.send({plr}, {instance = job, data = {squad = lead}}, "Joining your friend") end
			end)
		end
		if Travel.can() then
			local ok, m = Travel.try(function() return playingAt():GetAsync(tostring(plr.UserId)) end)
			if ok and m and plr.Parent then plr:SetAttribute("Rejoin", true) end
		end
	end
	Players.PlayerAdded:Connect(arrive)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(arrive, p) end
	Players.PlayerRemoving:Connect(function(plr)
		if not plr:GetAttribute("Travelling") then cancel(select(2, squadOf(plr)), "Somebody in your squad left, so the search stopped") end
		leaveSquad(plr)
		invited[plr] = nil
		Career.forget(plr.UserId)
	end)
	if not Travel.can() then return end
	local sinceTeam = 0
	while true do
		task.wait(3)
		for lead, t in pairs(table.clone(tickets)) do
			if t.ready then
				if not t.beat or os.clock() - t.beat > BEAT then
					t.beat = os.clock()
					task.spawn(function()
						local ok = Travel.try(function()
							queue():UpdateAsync(t.id, function(v) return {players = t.players, rp = t.rp, since = t.since, taken = v and v.taken or nil}, t.since end, TICKET)
						end, 2)
						if not ok then t.beat = nil end
						if tickets[lead] ~= t and not t.sent then pcall(function() queue():RemoveAsync(t.id) end) end -- cancelled meanwhile
					end)
				end
				task.spawn(function()
					local ok, server = pcall(function() return found():GetAsync(t.id) end)
					if ok and server and tickets[lead] == t then
						t.sent = true
						local list = {}
						for _, p in ipairs(t.list) do if p.Parent then table.insert(list, p) end end
						cancel(lead)
						send(list, server)
					end
				end)
			end
		end
		sinceTeam += 3
		if next(tickets) and sinceTeam >= 6 then sinceTeam = 0; task.spawn(putTogether) end
	end
end

local info = Travel.here()
if info.kind == "Ranked" then matchServer(info) elseif info.kind ~= "Custom" then publicServer()
else for _, p in ipairs(Players:GetPlayers()) do task.spawn(show, p) end; Players.PlayerAdded:Connect(show) end

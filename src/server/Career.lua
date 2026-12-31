-- Ranked records, the global ranked leaderboard and separate Custom Games totals. Only RankedServer writes Career1.
-- A record: {rp, placed = placement matches played, season = {n, k, d, w, l}, seasons = {past ones}, all = {k, d},
--   ops = {Attack = {operator = rounds}, Defense = {...}}, last = {newest match first, ten at most}}
-- apply and blank have no Roblox objects in them, so they can be tested outside Studio.
local Ranks = require(game:GetService("ReplicatedStorage"):WaitForChild("Ranks"))
local M = {}
M.LAST = 10
M.TOP = 5

local function newSeason() return {n = Ranks.SEASON, k = 0, d = 0, w = 0, l = 0} end
function M.blank() return {rp = 0, placed = 0, season = newSeason(), seasons = {}, all = {k = 0, d = 0}, ops = {Attack = {}, Defense = {}}, last = {}} end
-- fills in whatever is missing, and starts the new season when there is one
function M.fresh(data)
	local r = M.blank()
	if type(data) ~= "table" then return r end
	for k, v in pairs(data) do r[k] = v end
	if r.season.n ~= Ranks.SEASON then
		r.season.rp, r.season.placed = r.rp, r.placed
		table.insert(r.seasons, r.season)
		r.season, r.rp, r.placed = newSeason(), 0, 0
	end
	return r
end
-- m = {id, won, us, them (rounds), k, d, map, at (unix time), left (they walked out), ops = {Attack = {operator = rounds}, ...}}
-- -> the record with the match in it. The same match twice changes nothing (a save that's tried again)
function M.apply(data, m)
	local r = M.fresh(data)
	for _, old in ipairs(r.last) do if old.id == m.id then return r end end
	local rp, change = Ranks.after(r.rp, r.placed, m.won)
	r.rp = rp; r.placed = math.min(r.placed + 1, Ranks.PLACEMENTS)
	r.season.k += m.k; r.season.d += m.d
	if m.won then r.season.w += 1 else r.season.l += 1 end
	r.all.k += m.k; r.all.d += m.d
	for _, side in ipairs({"Attack", "Defense"}) do
		for op, n in pairs(m.ops and m.ops[side] or {}) do r.ops[side][op] = (r.ops[side][op] or 0) + n end
	end
	table.insert(r.last, 1, {id = m.id, won = m.won, us = m.us, them = m.them, k = m.k, d = m.d, map = m.map, at = m.at, left = m.left or nil,
		change = r.placed < Ranks.PLACEMENTS and 0 or change, rp = rp}) -- (points stay hidden during placements)
	while #r.last > M.LAST do table.remove(r.last) end
	return r
end
function M.top(ops) -- the most played, {name, rounds}
	local t = {}
	for name, n in pairs(ops or {}) do table.insert(t, {name, n}) end
	table.sort(t, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
	for i = #t, M.TOP + 1, -1 do t[i] = nil end
	return t
end
-- what the player gets to see: during placements the rank stays hidden
function M.view(r)
	local ranked = r.placed >= Ranks.PLACEMENTS
	return {
		placed = r.placed, rp = ranked and r.rp or nil, season = r.season, all = r.all, last = r.last,
		ops = {Attack = M.top(r.ops.Attack), Defense = M.top(r.ops.Defense)},
	}
end

-- One whole number to sort the leaderboard by: rank points, then wins this season. During placements there's none
function M.standing(r) return r.placed >= Ranks.PLACEMENTS and math.floor(r.rp) * 1000 + math.min(r.season.w, 999) or nil end

-- ===== saving =====
local store
local function data() store = store or game:GetService("DataStoreService"):GetDataStore("Career1"); return store end
local function key(userId) return "u" .. userId end
local function try(fn)
	local ok, a
	for i = 1, 5 do
		ok, a = pcall(fn)
		if ok then return true, a end
		task.wait(2 ^ (i - 1))
	end
	return false, a
end
local cache = {} -- userId -> {at, record}, for half a minute
function M.get(userId) -- the record, or nil when it can't be read just now
	local c = cache[userId]
	if c and os.clock() - c.at < 30 then return c.record end
	local ok, r = try(function() return data():GetAsync(key(userId)) end)
	if not ok then warn("Career: can't read a record: " .. tostring(r)); return nil end
	r = M.fresh(r)
	cache[userId] = {at = os.clock(), record = r}
	return r
end
-- The global ranked leaderboard: everybody through their placements, a list per season (RankedBoard1) with only their standing in it.
-- What else a row shows is read from the player's own record when somebody looks at that page.
local BOARD, PAGE = 100, 10
local ranked, posted = nil, {} -- posted: userId -> the standing last written from here
local function standings() ranked = ranked or game:GetService("DataStoreService"):GetOrderedDataStore("RankedBoard" .. Ranks.SEASON); return ranked end
function M.post(userId, r)
	local v = M.standing(r)
	if not v or posted[userId] == v then return end
	local ok, err = try(function() standings():SetAsync(key(userId), v) end)
	if ok then posted[userId] = v else warn("Career: the leaderboard wasn't updated: " .. tostring(err)) end
end
local top, topUntil, topLoading = nil, 0, false
local function topList() -- {{id, rp}, best first}, read once a minute
	while topLoading do task.wait() end
	if top and topUntil > os.clock() then return top end
	topLoading = true
	local ok, list = pcall(function()
		local t = {}
		for _, e in ipairs(standings():GetSortedAsync(false, BOARD):GetCurrentPage()) do
			local id = tonumber(string.match(e.key, "^u(%-?%d+)$"))
			if id then table.insert(t, {id = id, rp = e.value // 1000}) end
		end
		return t
	end)
	if ok then top, topUntil = list, os.clock() + 60 else warn("Career: can't read the leaderboard: " .. tostring(list)) end
	topLoading = false
	return ok and list or top
end
local shown, names = {}, {} -- userId -> {at, season}, for two minutes; userId -> name
local function rowOf(e, place)
	local s = shown[e.id]
	if not s or os.clock() - s.at > 120 then
		local ok, r = pcall(function() return data():GetAsync(key(e.id)) end)
		if ok and r then s = {at = os.clock(), season = M.fresh(r).season}; shown[e.id] = s end
	end
	if not names[e.id] then
		local ok, name = pcall(function() return game:GetService("Players"):GetNameFromUserIdAsync(e.id) end)
		names[e.id] = ok and name or nil
	end
	local f = s and s.season -- (nothing there: the figures couldn't be read just now)
	return {place = place, id = e.id, name = names[e.id] or "Player", rp = e.rp, w = f and f.w, l = f and f.l, k = f and f.k, d = f and f.d}
end
-- one page, from place `first` on -> {rows, first, total, me = {place, rp, placed}}, or nil when it can't be read
function M.rankedBoard(plr, first)
	local list = topList()
	if not list then return nil end
	first = type(first) == "number" and first == first and math.clamp(math.floor(first), 1, math.max(1, #list)) or 1
	first -= (first - 1) % PAGE
	local rows, pending = {}, 0
	for i = first, math.min(#list, first + PAGE - 1) do
		pending += 1
		task.spawn(function() rows[i - first + 1] = rowOf(list[i], i); pending -= 1 end)
	end
	while pending > 0 do task.wait() end
	local mine = M.get(plr.UserId)
	local me = mine and {placed = mine.placed, rp = mine.placed >= Ranks.PLACEMENTS and mine.rp or nil} or {}
	for i, e in ipairs(list) do if e.id == plr.UserId then me.place = i end end
	return {rows = rows, first = first, total = #list, me = me}
end
function M.record(userId, m) -- -> the new record, or nil if it couldn't be saved
	local new
	local ok, err = try(function() data():UpdateAsync(key(userId), function(old) new = M.apply(old, m); return new, {userId} end) end)
	if not ok then warn("Career: a match wasn't saved: " .. tostring(err)); return nil end
	cache[userId] = {at = os.clock(), record = new}
	task.spawn(M.post, userId, new)
	return new
end
-- Group the beta's compact totals so a large friend list needs at most 16 reads.
-- Names and friendships are resolved on the server and never stored.
local buckets, boards = {}, {}
local function bucket(id) return "b" .. (id % 16) end
local function customs() return game:GetService("DataStoreService"):GetDataStore("CustomCareer1") end
function M.recordCustom(id, matchId, won, kills, deaths)
	local b = bucket(id)
	local ok, err = try(function()
		customs():UpdateAsync(b, function(data)
			data = data or {}
			local row = data[key(id)] or {games=0, wins=0, k=0, d=0}
			if row.last == matchId then return nil end
			row.last = matchId
			row.games += 1
			row.wins += won and 1 or 0
			row.k += kills
			row.d += deaths
			data[key(id)] = row
			return data
		end)
	end)
	if not ok then error(err) end
	buckets[b] = nil
	table.clear(boards)
end

local function readBucket(b)
	local entry = buckets[b]
	if entry and entry.untilTime > os.clock() then
		while entry.loading do task.wait() end
		return entry.data
	end
	entry = {loading=true, untilTime=os.clock()+30}
	buckets[b] = entry
	local ok, data = pcall(function() return customs():GetAsync(b) end)
	if ok then entry.data = data or {} else entry.untilTime = 0 end
	entry.loading = false
	return entry.data
end

local function friendsBoard(plr)
	local names = {[plr.UserId]=plr.Name}
	local pages = game:GetService("Players"):GetFriendsAsync(plr.UserId)
	while true do
		for _, friend in ipairs(pages:GetCurrentPage()) do names[friend.Id] = friend.Username end
		if pages.IsFinished then break end
		pages:AdvanceToNextPageAsync()
	end
	local needed, rows, pending = {}, {}, 0
	for id in pairs(names) do needed[bucket(id)] = true end
	for b in pairs(needed) do
		pending += 1
		task.spawn(function()
			needed[b] = readBucket(b) or false
			pending -= 1
		end)
	end
	while pending > 0 do task.wait() end
	for id, name in pairs(names) do
		local data = needed[bucket(id)]
		if not data then return nil end
		local r = data[key(id)]
		if r then
			table.insert(rows, {id=id, name=name, games=r.games, wins=r.wins, k=r.k, d=r.d})
		end
	end
	table.sort(rows, function(a,b)
		if a.wins ~= b.wins then return a.wins > b.wins end
		if a.wins*b.games ~= b.wins*a.games then return a.wins*b.games > b.wins*a.games end
		local x,y = a.k/math.max(1,a.d), b.k/math.max(1,b.d)
		if x ~= y then return x > y end
		return a.name < b.name
	end)
	return rows
end
function M.customBoard(plr)
	local id = plr.UserId
	local entry = boards[id]
	if entry and entry.untilTime > os.clock() then
		while entry.loading do task.wait() end
		return entry.rows
	end
	entry = {loading=true, untilTime=os.clock()+30}
	boards[id] = entry
	local ok, rows = pcall(friendsBoard, plr)
	if ok then entry.rows = rows else warn("Custom leaderboard unavailable", rows) end
	entry.loading = false
	return entry.rows
end
function M.forget(userId) cache[userId], boards[userId], posted[userId] = nil, nil, nil end

return M

-- Who plays whom in ranked. No Roblox objects in here, so it can be tested outside Studio.
-- A ticket is one player or a squad: {id, players = {userId, ...}, rp = their average, since = when they started looking}.
-- There is one queue for everybody (a small game can't afford to split it). The longer somebody waits the further from their own rank
-- the others may be, and after ANYONE seconds rank doesn't matter: a lopsided match beats no match.
local M = {}
M.TEAM = 5
M.NEAR, M.WIDER, M.ANYONE = 300, 20, 90 -- RP apart at first; more per second waited; seconds until anybody will do
local MOST = 40 -- tickets looked at for one match

local function reach(t, now) local w = math.max(0, now - t.since); return w >= M.ANYONE and math.huge or M.NEAR + M.WIDER * w end

-- splits the tickets into two fives, squads whole, as even as they'll go -> blue, orange (lists of tickets) or nil
function M.split(list)
	local best, blue
	local function try(i, side, size, sum, total)
		if size == M.TEAM then
			local gap = math.abs(sum - (total - sum))
			if not best or gap < best then best = gap; blue = table.clone(side) end
			return
		end
		if i > #list then return end
		local t = list[i]
		if size + #t.players <= M.TEAM then
			side[t] = true
			try(i + 1, side, size + #t.players, sum + t.rp * #t.players, total)
			side[t] = nil
		end
		try(i + 1, side, size, sum, total)
	end
	local total, n = 0, 0
	for _, t in ipairs(list) do total += t.rp * #t.players; n += #t.players end
	if n ~= M.TEAM * 2 then return nil end
	try(1, {}, 0, 0, total)
	if not blue then return nil end
	local a, b = {}, {}
	for _, t in ipairs(list) do table.insert(blue[t] and a or b, t) end
	return a, b
end

-- every match that can start now -> {{Blue = tickets, Orange = tickets}, ...}. Whoever has waited longest goes first
function M.form(tickets, now)
	local queue, taken, busy, out = {}, {}, {}, {}
	for _, t in ipairs(tickets) do
		if #t.players >= 1 and #t.players <= M.TEAM then table.insert(queue, t) end
	end
	table.sort(queue, function(a, b) if a.since ~= b.since then return a.since < b.since end return a.id < b.id end)
	local function free(t)
		if taken[t] then return false end
		for _, id in ipairs(t.players) do if busy[id] then return false end end -- the same player twice (an old ticket)
		return true
	end
	for _, first in ipairs(queue) do
		if free(first) then
			local near = {}
			for _, t in ipairs(queue) do
				if t ~= first and #near < MOST and free(t) then
					local apart = math.abs(t.rp - first.rp)
					if apart <= reach(first, now) and apart <= math.max(reach(t, now), reach(first, now) * 0.5) then table.insert(near, t) end
				end
			end
			local blue, orange
			local steps = 0
			local list, seen = {first}, {}
			for _, id in ipairs(first.players) do seen[id] = true end
			local function fill(i, n) -- longest waiting first
				steps += 1
				if n == M.TEAM * 2 then blue, orange = M.split(list); return blue ~= nil end
				if i > #near or steps > 4000 then return false end
				for j = i, #near do
					local t, fits = near[j], n + #near[j].players <= M.TEAM * 2
					for _, id in ipairs(t.players) do if seen[id] then fits = false end end
					if fits then
						table.insert(list, t)
						for _, id in ipairs(t.players) do seen[id] = true end
						if fill(j + 1, n + #t.players) then return true end
						table.remove(list)
						for _, id in ipairs(t.players) do seen[id] = nil end
					end
				end
				return false
			end
			if fill(1, #first.players) then
				table.insert(out, {Blue = blue, Orange = orange})
				for _, t in ipairs(list) do
					taken[t] = true
					for _, id in ipairs(t.players) do busy[id] = true end
				end
			end
		end
	end
	return out
end

return M

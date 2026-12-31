-- The parts of the match, ranks, career and matchmaking that need no Roblox: run with  lune run tools/tests/rules.luau
local fs, luau = require("@lune/fs"), require("@lune/luau")
local ROOT = "src/"
local function load(path, env)
	return luau.load(luau.compile(fs.readFile(ROOT .. path)), {debugName = path, environment = env or {}, injectGlobals = true})()
end
local bad, n = 0, 0
local function is(name, got, want)
	n += 1
	if got ~= want then bad += 1; print("FAIL", name, "got", got, "want", want) end
end

local Rules = load("server/MatchRules.lua")
do
	local r = {}
	for i = 1, 9 do r[i] = Rules.blueRole(i) == "Attack" and "A" or "D" end
	is("sides", table.concat(r), "AAADDDADA")
	is("3-2 plays on", Rules.matchWinner(3, 2), nil); is("4-2", Rules.matchWinner(4, 2), "Blue"); is("4-0", Rules.matchWinner(0, 4), "Orange")
	is("3-3", Rules.matchWinner(3, 3), nil); is("4-3", Rules.matchWinner(4, 3), nil); is("5-3", Rules.matchWinner(5, 3), "Blue")
	is("4-4", Rules.matchWinner(4, 4), nil); is("5-4", Rules.matchWinner(4, 5), "Orange")
	Rules.apply({Overtime = false}); is("draw", Rules.matchWinner(3, 3), "Draw"); Rules.apply(nil)
	Rules.apply({Rounds = 2, SwapEvery = 1}); is("short 1-1", Rules.matchWinner(1, 1), nil); is("short 2-0", Rules.matchWinner(2, 0), "Blue"); is("short 3-2", Rules.matchWinner(3, 2), "Blue"); Rules.apply(nil)
	is("bots empty", Rules.botsFor(0), 3); is("bots with a player", Rules.botsFor(1), 0)
	Rules.apply({Bots = 5}); is("filled", Rules.botsFor(2), 3); Rules.apply(nil)
	-- every way a match can go ends, within nine rounds, with 4, or 5-3 / 5-4
	for seed = 0, 511 do
		local b, o, k, w = 0, 0, 0, nil
		while not w do if bit32.band(bit32.rshift(seed, k), 1) == 1 then b += 1 else o += 1 end; k += 1; w = Rules.matchWinner(b, o) end
		local hi, lo = math.max(b, o), math.min(b, o)
		if not (hi == 4 and lo <= 2 or hi == 5 and (lo == 3 or lo == 4)) then is("ending " .. b .. "-" .. o, false, true) end
	end
end

local Ranks = load("shared/Ranks.lua", {Color3 = {fromRGB = function() return {} end}})
is("start", Ranks.name(0), "Copper V"); is("100", Ranks.name(100), "Copper IV"); is("500", Ranks.name(500), "Bronze V"); is("3499", Ranks.name(3499), "Diamond I"); is("3500", Ranks.name(3500), "Champion")
is("placement win", (Ranks.after(0, 0, true)), 200); is("placement loss", (Ranks.after(300, 4, false)), 200); is("floor", (Ranks.after(50, 0, false)), 0)
is("win", (Ranks.after(200, 5, true)), 250); is("loss", (Ranks.after(200, 5, false)), 170)

local fakeRS = {WaitForChild = function(_, k) return k end}
local Career = load("server/Career.lua", {game = {GetService = function() return fakeRS end}, require = function() return Ranks end, warn = print})
do
	local d
	local function m(i, won) return {id = "m" .. i, won = won, us = 4, them = 1, k = 5, d = 2, map = "U", at = i, ops = {Attack = {Recruit = 3}, Defense = {Recruit = 2}}} end
	for i = 1, 5 do d = Career.apply(d, m(i, true)) end
	is("five placement wins", d.rp, 1000); is("placed", d.placed, 5); is("rank", Ranks.name(d.rp), "Silver V")
	local again = Career.apply(d, m(5, true)); is("same match twice", again.rp, 1000); is("same match twice, kills", again.all.k, 25)
	for i = 6, 14 do d = Career.apply(d, m(i, false)) end
	is("nine losses", d.rp, 730); is("last ten", #d.last, 10); is("newest first", d.last[1].id, "m14"); is("change", d.last[1].change, -30); is("losses", d.season.l, 9); is("rounds", d.ops.Attack.Recruit, 42)
	Ranks.SEASON = 2; local s = Career.fresh(d); is("new season rp", s.rp, 0); is("placements again", s.placed, 0); is("all time stays", s.all.k, 70); is("old season kept", s.seasons[1].rp, 730); is("season kills", s.season.k, 0); Ranks.SEASON = 1
	is("leaderboard number", Career.standing(d), 730005); is("none in placements", Career.standing(Career.apply(nil, m(1, true))), nil)
	is("hidden in placements", Career.view(Career.apply(nil, m(1, true))).rp, nil)
end

local Modes = load("shared/Modes.lua")
for _, s in ipairs(Modes.SETTINGS) do is("setting " .. s[1], Modes.valid(s[1], s[5]) and #s[3] == #s[4], true); if s[1] ~= "Map" then is("known to the rules: " .. s[1], Rules.CFG[s[1]] ~= nil, true); is("same default: " .. s[1], Rules.CFG[s[1]], s[5]) end end
is("code", Modes.cleanCode(" abc-234 "), "ABC234"); is("bad code", Modes.cleanCode("ABC10O"), nil); is("not text", Modes.cleanCode({}), nil)

local MM = load("server/Matchmaker.lua")
local uid = 0
local function t(size, rp, since) local p = {}; for i = 1, size do uid += 1; p[i] = uid end; return {id = "t" .. uid, players = p, rp = rp, since = since} end
local function size(l) local k = 0; for _, x in ipairs(l) do k += #x.players end return k end
do
	local q = {}; for i = 1, 9 do q[i] = t(1, 100, 0) end
	is("nine aren't enough", #MM.form(q, 10), 0); q[10] = t(1, 100, 0); is("ten are", #MM.form(q, 10), 1)
	local m = MM.form({t(5, 0, 0), t(5, 0, 0)}, 1); is("two fives", #m, 1)
	is("4 4 2 can't", #MM.form({t(4, 0, 0), t(4, 0, 0), t(2, 0, 0)}, 200), 0)
	m = MM.form({t(4, 0, 0), t(3, 0, 1), t(2, 0, 2), t(1, 0, 3)}, 10); is("4+1 v 3+2", #m, 1); is("five a side", size(m[1].Blue) .. size(m[1].Orange), "55")
	q = {}; for i = 1, 10 do q[i] = t(1, i <= 5 and 0 or 2000, 0) end
	is("too far apart at first", #MM.form(q, 5), 0); is("anybody after a while", #MM.form(q, 100), 1)
	m = MM.form(q, 100)[1]; local a = 0; for _, x in ipairs(m.Blue) do a += x.rp end; is("evened out", a == 4000 or a == 6000, true)
	q = {}; for i = 1, 200 do q[i] = t(i % 5 + 1, (i * 37) % 3000, i % 90) end
	local t0 = os.clock(); m = MM.form(q, 200); local used = {}
	for _, x in ipairs(m) do is("full", size(x.Blue) .. size(x.Orange), "55"); for _, l in ipairs({x.Blue, x.Orange}) do for _, y in ipairs(l) do if used[y] then is("used twice", true, false) end; used[y] = true end end end
	print(#m, "matches from 200 tickets in", string.format("%.2f s", os.clock() - t0))
end
print(n - bad .. " of " .. n .. " passed")
if bad > 0 then require("@lune/process").exit(1) end

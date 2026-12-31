-- The gamemodes, what a custom game's host can set, and the codes lobbies are joined with. Read by the menu (LobbyPage) and the
-- server (LobbyServer, MatchServer). The defaults are Ranked's rules too (but for the bans):
-- Siege's round times, swap after round 3, overtime first to 5.
local M = {}

M.TEAM_SIZE = 5
M.LOBBY_SIZE = 10 -- the host and nine more, spectators included
M.HOME = "Umbra" -- what stands when there's no match: Clear House is played in it
M.MAPS = {Umbra = "Umbra Observatory"}

-- {key, name, what each choice is worth, what it's called, the default}
M.SETTINGS = {
	{"Map", "Map", {M.HOME}, {M.MAPS[M.HOME]}, M.HOME},
	{"Site", "Bomb site", {"Vote", "Turn", "Random"}, {"Defenders choose", "Takes turns", "Random"}, "Vote"},
	{"Rounds", "Rounds", {2, 4, 6, 8, 10, 12}, {"2", "4", "6", "8", "10", "12"}, 6},
	{"SwapEvery", "Swap sides", {"Half", 1, 2}, {"At half time", "Every round", "Every 2 rounds"}, "Half"},
	{"Overtime", "Overtime", {true, false}, {"On", "Off"}, true},
	{"Bots", "Bots", {"Empty", 0, 2, 3, 4, 5}, {"3 if a team is empty", "Off", "Fill teams to 2", "Fill teams to 3", "Fill teams to 4", "Fill teams to 5"}, "Empty"},
	{"Bans", "Operator bans", {true, false}, {"On", "Off"}, false}, -- (ranked always has them: MatchRules)
	{"Pick", "Loadout time", {10, 20, 30, 45}, {"10 s", "20 s", "30 s", "45 s"}, 20},
	{"Prep", "Preparation", {15, 30, 45, 60}, {"15 s", "30 s", "45 s", "60 s"}, 45},
	{"Action", "Action phase", {60, 120, 180, 240, 300}, {"1 min", "2 min", "3 min", "4 min", "5 min"}, 180},
	{"Defuser", "Defuser timer", {30, 45, 60}, {"30 s", "45 s", "60 s"}, 45},
	{"Plant", "Plant time", {3, 5, 7}, {"3 s", "5 s", "7 s"}, 7},
	{"Disable", "Disable time", {3, 5, 7}, {"3 s", "5 s", "7 s"}, 7},
	{"Reinforcements", "Reinforcements", {0, 5, 10, 15}, {"None", "5", "10", "15"}, 10},
	{"FriendlyFire", "Friendly fire", {1, 0.5, 0}, {"On", "Half damage", "Off"}, 1},
}

function M.defaults()
	local t = {}
	for _, s in ipairs(M.SETTINGS) do t[s[1]] = s[5] end
	return t
end
local function find(key) for _, s in ipairs(M.SETTINGS) do if s[1] == key then return s end end end
function M.valid(key, value)
	local s = find(key)
	return s ~= nil and table.find(s[3], value) ~= nil
end
function M.label(key, value)
	local s = find(key)
	local i = s and table.find(s[3], value)
	return i and s[4][i] or "?"
end
-- the choice before or after this one, going round
function M.step(key, value, by)
	local s = find(key)
	local i = table.find(s[3], value) or 1
	return s[3][(i - 1 + by) % #s[3] + 1]
end

-- lobby codes: six characters, none of which can be mistaken for another (no 0 O 1 I L)
local LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
M.CODE = 6
function M.newCode(rng)
	local t = {}
	for i = 1, M.CODE do local n = rng:NextInteger(1, #LETTERS); t[i] = LETTERS:sub(n, n) end
	return table.concat(t)
end
function M.cleanCode(text) -- what somebody typed or a link carried -> a code, or nil
	if type(text) ~= "string" or #text > 40 then return nil end
	text = text:upper():gsub("[^%w]", "")
	if #text ~= M.CODE then return nil end
	for i = 1, #text do if not LETTERS:find(text:sub(i, i), 1, true) then return nil end end
	return text
end

return M

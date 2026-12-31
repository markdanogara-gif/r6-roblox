-- Bomb mode rules with no Roblox objects in them, so they can be tested outside Studio.
-- Teams are "Blue" / "Orange" for the whole match; roles ("Attack" / "Defense") swap between rounds.
local M = {}

-- Siege's numbers. A match copies its own settings over these (apply), so everything that reads CFG follows the host's choices.
M.CFG = {
	Pick = 20,                        -- seconds to choose a loadout, a spawn or a site before each round
	Prep = 45, Action = 180,
	Defuser = 45,                     -- planted defuser needs this long to finish
	Plant = 7, Disable = 7,           -- hold times
	RoundEnd = 7, MatchEnd = 8,
	RoundEndBanner = 2.6,             -- with a last kill to show: the result this long, then the killcam (HUDServer) instead of RoundEnd
	Rounds = 6,                       -- before overtime: more than half of them wins
	SwapEvery = "Half",               -- rounds before the teams change sides ("Half" = once, half way). Overtime swaps every round
	Overtime = true,                  -- level after the last round: first to two more than half (5 of 6: 5-3 or 5-4). Off = a draw
	Reinforcements = 10,              -- shared by the defending team each round
	FriendlyFire = 1,                 -- how much of the damage a teammate takes (none in the preparation phase)
	Site = "Vote",
	Bans = true, Ban = 15, BansPerHalf = 3, -- before each round both teams ban one operator the other side can't play until the sides change (Siege X); the time is an estimate
	Bots = "Empty",                   -- "Empty" = BotsEmpty stand-ins for a team with no players, or a number to fill both teams to
	BotsEmpty = 3,
	BotSetOff = {4, 16},              -- bot attackers leave their spawn this long after prep; the defuser goes last
	BotMoveSpot = {12, 24},           -- bot defenders change post this often
}
local BASE = table.clone(M.CFG)
function M.apply(settings) -- nil = back to the numbers above
	for k, v in pairs(BASE) do M.CFG[k] = v end
	for k, v in pairs(settings or {}) do if BASE[k] ~= nil then M.CFG[k] = v end end
end

-- How good the bots are. Angles in degrees, times in seconds.
M.BOT = {
	React = {0.7, 1.2},               -- between seeing you and the first shot
	SpreadFirst = 9, SpreadSettled = 3.5, SettleTime = 3, -- aim error, shrinking while it keeps seeing you
	SpreadPerSpeed = 0.12,            -- extra error per stud/s you (or it) are moving
	Damage = 14, HeadMult = 1.5,      -- lower than a player's rifle, and no one-shot headshots
	Burst = {3, 5}, Pause = {0.5, 1}, RateMult = 1.4, Reload = 2.8,
	ViewAngle = 120, ViewRange = 75, HearRange = 70,
	WalkSpeed = 10,
	SmashEvery = 0.8,                 -- hits on a barricade in the way (3 clear it)
	Blind = 3.5,                      -- after a flashbang
}

function M.other(team) return team == "Blue" and "Orange" or "Blue" end

-- Blue attacks first. In overtime the sides swap after every round, carrying on from the last one.
function M.blueRole(round, cfg)
	cfg = cfg or M.CFG
	local every = cfg.SwapEvery == "Half" and math.max(1, cfg.Rounds // 2) or cfg.SwapEvery
	local function regular(r) return ((r - 1) // every) % 2 == 0 end
	local attack = regular(math.min(round, cfg.Rounds))
	if round > cfg.Rounds and (round - cfg.Rounds) % 2 == 1 then attack = not attack end
	return attack and "Attack" or "Defense"
end

function M.overtime(blue, orange, cfg) cfg = cfg or M.CFG; return cfg.Overtime and blue + orange >= cfg.Rounds and math.min(blue, orange) >= cfg.Rounds // 2 end
-- rounds a team needs at this score
function M.target(blue, orange, cfg)
	cfg = cfg or M.CFG
	return cfg.Rounds // 2 + (M.overtime(blue, orange, cfg) and 2 or 1)
end
-- "Blue", "Orange" or "Draw" once it's decided
function M.matchWinner(blue, orange, cfg)
	cfg = cfg or M.CFG
	local need = M.target(blue, orange, cfg)
	if blue >= need then return "Blue" elseif orange >= need then return "Orange" end
	if blue + orange >= cfg.Rounds and not cfg.Overtime then return "Draw" end
	return nil
end
-- how many bots a team with this many players gets
function M.botsFor(players, cfg)
	cfg = cfg or M.CFG
	if cfg.Bots == "Empty" then return players == 0 and cfg.BotsEmpty or 0 end
	return math.max(0, cfg.Bots - players)
end

-- s = {planted, disabled, planting, timeLeft, attackers, defenders} -> winning role, reason (or nil: play on)
function M.winner(s)
	if s.disabled then return "Defense", "Defuser disabled" end
	if s.planted then
		-- killing the attackers isn't enough any more: the defuser has to be disabled
		if s.timeLeft <= 0 then return "Attack", "Bomb defused" end
		if s.defenders <= 0 then return "Attack", "Defenders eliminated" end
		return nil
	end
	if s.attackers <= 0 then return "Defense", "Attackers eliminated" end
	if s.defenders <= 0 then return "Attack", "Defenders eliminated" end
	if s.timeLeft <= 0 and not s.planting then return "Defense", "Time ran out" end -- a plant in progress may finish
	return nil
end

-- smaller team first, Blue on a tie
function M.pickTeam(blue, orange) return orange < blue and "Orange" or "Blue" end

function M.status(phase, blueScore, orangeScore)
	if phase == "Ban" then return "OPERATOR BANS" end
	if phase == "Pick" then return "CHOOSE YOUR LOADOUT" end
	if phase == "Prep" then return "PREPARATION PHASE" end
	if phase == "Planted" then return "DEFUSER PLANTED" end
	if math.max(blueScore, orangeScore) >= M.target(blueScore, orangeScore) - 1 then return "MATCH POINT" end
	if M.overtime(blueScore, orangeScore) then return "OVERTIME" end
	return ""
end

return M

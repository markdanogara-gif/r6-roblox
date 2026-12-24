-- Bomb mode rules with no Roblox objects in them, so they can be tested outside Studio.
-- Teams are "Blue" / "Orange" for the whole match; roles ("Attack" / "Defense") swap between rounds.
local M = {}

M.CFG = {
	Prep = 45, PrepAttackVsBots = 10, -- seconds; the short one is for a lone attacker with nobody to wait for
	Action = 180,
	Defuser = 45,                     -- planted defuser needs this long to finish
	Plant = 7, Disable = 7,           -- hold times
	RoundEnd = 7, MatchEnd = 8,
	WinScore = 4,
	SwapEvery = 3, SwapEveryVsBots = 1, -- rounds before the teams change sides
	Reinforcements = 10,              -- shared by the defending team each round
	Frags = 2, Flashes = 2,           -- per player each round
	Bots = 3,                         -- stand-ins for a team with no players
	BotPlantAfter = 40, BotRetry = 15, -- when bot attackers go for the plant, and again after a failed one
}

function M.other(team) return team == "Blue" and "Orange" or "Blue" end

-- Blue attacks first
function M.blueRole(round, swapEvery)
	return ((round - 1) // swapEvery) % 2 == 0 and "Attack" or "Defense"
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

function M.status(phase, blueScore, orangeScore, winScore)
	if phase == "Prep" then return "PREPARATION PHASE" end
	if phase == "Planted" then return "DEFUSER PLANTED" end
	if blueScore == winScore - 1 or orangeScore == winScore - 1 then return "MATCH POINT" end
	return ""
end

return M

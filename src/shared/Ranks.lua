-- Ranked's divisions and points (Mark's numbers): 100 RP to a division, five divisions to a rank as in Siege. Everyone starts at a
-- hidden Copper V and plays five placement matches worth +200 / -100; after that a win is +50 and a loss -30. RP can't go below 0.
local M = {}

M.SEASON = 1       -- a new number starts a new season: rank, placements and season figures begin again, the old ones are kept
M.PLACEMENTS = 5
M.PER_DIVISION = 100
M.TIERS = {
	{"Copper", Color3.fromRGB(176, 88, 52)}, {"Bronze", Color3.fromRGB(190, 134, 72)}, {"Silver", Color3.fromRGB(168, 178, 188)},
	{"Gold", Color3.fromRGB(232, 184, 60)}, {"Platinum", Color3.fromRGB(84, 196, 190)}, {"Emerald", Color3.fromRGB(56, 176, 106)},
	{"Diamond", Color3.fromRGB(150, 176, 255)}, {"Champion", Color3.fromRGB(226, 60, 92)},
}
local NUMERAL = {"V", "IV", "III", "II", "I"}
local TOP = (#M.TIERS - 1) * #NUMERAL * M.PER_DIVISION -- from here on: Champion

-- rp -> tier number, division ("V" to "I", nil for Champion), points into the division
function M.at(rp)
	if rp >= TOP then return #M.TIERS, nil, rp - TOP end
	local d = math.max(0, rp) // M.PER_DIVISION
	return d // #NUMERAL + 1, NUMERAL[d % #NUMERAL + 1], math.max(0, rp) % M.PER_DIVISION
end
function M.name(rp)
	local t, d = M.at(rp)
	return M.TIERS[t][1] .. (d and " " .. d or "")
end
function M.color(rp) return M.TIERS[(M.at(rp))][2] end

-- what a result does. placed = placement matches already played -> new rp, change
function M.after(rp, placed, won)
	local by = placed < M.PLACEMENTS and (won and 200 or -100) or placed >= M.PLACEMENTS and (won and 50 or -30)
	local new = math.max(0, rp + by)
	return new, new - rp
end

return M

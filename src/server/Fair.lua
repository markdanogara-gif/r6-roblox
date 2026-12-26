-- Friendly fire: how much of the damage somebody takes from a teammate. Everything that hurts people asks here first.
-- A match's host sets it (MatchState.FriendlyFire: 1, 0.5 or 0); in the preparation phase teammates can't be hurt, as in Siege.
local Players = game:GetService("Players")
local MS = game:GetService("ReplicatedStorage"):WaitForChild("HUD"):WaitForChild("MatchState")
local M = {}

-- by: the player who did it (or nil); victim: the character that's hit
function M.share(by, victim)
	if not by or MS:GetAttribute("Mode") ~= "Match" or by.Character == victim then return 1 end
	local who = Players:GetPlayerFromCharacter(victim) or victim
	local team = by:GetAttribute("HUDTeam")
	if not team or who:GetAttribute("HUDTeam") ~= team then return 1 end
	if MS:GetAttribute("Phase") == "Prep" then return 0 end
	return MS:GetAttribute("FriendlyFire") or 1
end

return M

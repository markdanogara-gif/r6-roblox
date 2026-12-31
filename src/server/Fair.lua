-- Friendly fire: how much of the damage somebody takes from a teammate. Everything that hurts people asks here first.
-- A match's host sets it (MatchState.FriendlyFire: 1, 0.5 or 0); in the preparation phase teammates can't be hurt, as in Siege.
-- Reverse friendly fire: once somebody has killed a teammate in ranked (HUDServer calls punish), what they'd do to a teammate for the
-- rest of the match happens to them instead. Kept by UserId, so leaving and coming back doesn't lift it.
local Players = game:GetService("Players")
local MS = game:GetService("ReplicatedStorage"):WaitForChild("HUD"):WaitForChild("MatchState")
local M = {}
local reversed = {} -- UserId -> true

local function mates(by, victim) -- not yourself
	if not by or MS:GetAttribute("Mode") ~= "Match" or by.Character == victim then return false end
	local who = Players:GetPlayerFromCharacter(victim) or victim
	local team = by:GetAttribute("HUDTeam")
	return team ~= nil and who:GetAttribute("HUDTeam") == team
end
-- by: the player who did it (or nil); victim: the character that's hit
function M.share(by, victim)
	if not mates(by, victim) then return 1 end
	if MS:GetAttribute("Phase") == "Prep" then return 0 end
	return MS:GetAttribute("FriendlyFire") or 1
end
-- the damage that really reaches the victim. With reverse friendly fire on, the shooter takes a teammate's share here and now
function M.deal(by, victim, damage, gun)
	damage *= M.share(by, victim)
	if damage < 1 or not by or not reversed[by.UserId] or not mates(by, victim) then return damage end
	local h = by.Character and by.Character:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 and not victim:GetAttribute("Downed") and not by.Character:GetAttribute("Downed") then
		h:SetAttribute("LastHitBy", by.UserId); h:SetAttribute("LastHitName", nil); h:SetAttribute("LastHitTeam", nil)
		h:SetAttribute("LastHitGun", gun); h:SetAttribute("LastHitHead", false)
		require(script.Parent:WaitForChild("Downed")).hurt(h, damage, false)
	end
	return 0
end
function M.punish(by) -- true the first time
	if reversed[by.UserId] then return false end
	reversed[by.UserId] = true
	return true
end
function M.reset() table.clear(reversed) end

return M

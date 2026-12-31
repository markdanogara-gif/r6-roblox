-- The game owner's own cheats (DevTools on the client): this only says who may use them. Nobody else ever gets the attribute.
-- They work in ranked and Custom Games, and in Studio so they can be tested. Everywhere else they stay off.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MS = game:GetService("ReplicatedStorage"):WaitForChild("HUD"):WaitForChild("MatchState")

local function owner(p)
	if game.CreatorType == Enum.CreatorType.User then return p.UserId == game.CreatorId end
	local ok, rank = pcall(p.GetRankInGroup, p, game.CreatorId)
	return ok and rank == 255
end
local function check(p)
	local room = MS:GetAttribute("Room")
	local on = (RunService:IsStudio() or room == "Ranked" or room == "Custom") and owner(p)
	p:SetAttribute("DevCheats", on or nil)
end
local function all() for _, p in ipairs(Players:GetPlayers()) do task.spawn(check, p) end end
Players.PlayerAdded:Connect(check)
MS:GetAttributeChangedSignal("Room"):Connect(all)
all()

-- Kill feed and score popups for the game HUD (StarterPlayerScripts.GameHUD).
-- Rounds, scores, timer and rosters (ReplicatedStorage.HUD.MatchState) are written by MatchServer.
-- Kill feed: GunServer tags humanoids with LastHitBy / LastHitGun / LastHitHead before damage.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local HUD = RS:WaitForChild("HUD")
local MS = HUD:WaitForChild("MatchState")
local KillFeed, Score = HUD:WaitForChild("KillFeed"), HUD:WaitForChild("Score")

-- ===== kill feed =====
local function teamOf(model)
	local p = Players:GetPlayerFromCharacter(model)
	if p then return p:GetAttribute("HUDTeam") or "Blue", p.DisplayName end
	return model:GetAttribute("HUDTeam") or "Orange", model.Name
end

local hooked = setmetatable({}, {__mode = "k"})
local function hook(h)
	if hooked[h] then return end
	hooked[h] = true
	h.Died:Connect(function()
		local model = h.Parent
		if not model then return end
		local killer = Players:GetPlayerByUserId(h:GetAttribute("LastHitBy") or 0)
		local vTeam, vName = teamOf(model)
		local head = h:GetAttribute("LastHitHead") == true
		local kTeam = killer and (killer:GetAttribute("HUDTeam") or "Blue") or nil
		local bot = not killer and h:GetAttribute("LastHitName") or nil -- a match bot got them
		if bot then kTeam = h:GetAttribute("LastHitTeam") end
		KillFeed:FireAllClients({
			killer = killer and killer.DisplayName or bot, killerTeam = kTeam,
			victim = vName, victimTeam = vTeam,
			gun = h:GetAttribute("LastHitGun"), head = head,
		})
		local enemy = MS:GetAttribute("Mode") ~= "Match" or kTeam ~= vTeam -- no points for a teammate
		if killer and killer.Character ~= model and enemy then
			Score:FireClient(killer, 100, "Enemy Killed")
			if head then Score:FireClient(killer, 20, "Headshot") end
			if h:GetAttribute("LastHitGun") == "Melee" then Score:FireClient(killer, 10, "Melee Bonus") end
		end
	end)
end
workspace.DescendantAdded:Connect(function(d) if d:IsA("Humanoid") then hook(d) end end)
for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("Humanoid") then hook(d) end end

-- ===== points for reinforcing =====
PPS.PromptTriggered:Connect(function(pr, plr)
	if pr.Name == "ReinforcePrompt" and plr:GetAttribute("MatchRole") ~= "Attack" then
		Score:FireClient(plr, 10, "Reinforcement")
	end
end)

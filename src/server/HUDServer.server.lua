-- Kill feed and score popups for the game HUD (StarterPlayerScripts.GameHUD).
-- Rounds, scores, timer and rosters (ReplicatedStorage.HUD.MatchState) are written by MatchServer.
-- Kill feed: GunServer tags humanoids with LastHitBy / LastHitGun / LastHitHead before damage.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local HUD = RS:WaitForChild("HUD")
local Loadouts = require(RS:WaitForChild("Loadouts"))
local MS = HUD:WaitForChild("MatchState")
local KillFeed, Score = HUD:WaitForChild("KillFeed"), HUD:WaitForChild("Score")

-- ===== kill feed =====
-- nobody's real name goes on the side of the screen: the operator they're playing, or YOU on your own (GameHUD)
local function callsign(p)
	local side = p:GetAttribute("TestSide")
	local list = side and Loadouts.Operators[side]
	for _, o in ipairs(list or {}) do if o.Id == p:GetAttribute("Operator") and o.Name ~= "RECRUIT" then return o.Name end end
	return side == "Attack" and "ATTACKER" or side == "Defense" and "DEFENDER" or "OPERATOR"
end
local function teamOf(model)
	local p = Players:GetPlayerFromCharacter(model)
	if p then return p:GetAttribute("HUDTeam") or "Blue", callsign(p), p.UserId end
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
		local vTeam, vName, vId = teamOf(model)
		local head = h:GetAttribute("LastHitHead") == true
		local kTeam = killer and (killer:GetAttribute("HUDTeam") or "Blue") or nil
		local bot = not killer and h:GetAttribute("LastHitName") or nil -- a match bot got them
		if bot then kTeam = h:GetAttribute("LastHitTeam") end
		KillFeed:FireAllClients({
			killer = killer and callsign(killer) or bot, killerTeam = kTeam, killerId = killer and killer.UserId, victimId = vId,
			victim = vName, victimTeam = vTeam,
			gun = h:GetAttribute("LastHitGun"), head = head,
		})
		local match = MS:GetAttribute("Mode") == "Match"
		local enemy = not match or kTeam ~= vTeam -- no points for a teammate
		if match then -- the scoreboard, and in ranked the career (RankedServer)
			local dead = Players:GetPlayerFromCharacter(model)
			if dead then dead:SetAttribute("MatchDeaths", (dead:GetAttribute("MatchDeaths") or 0) + 1) end
			if killer and enemy and killer.Character ~= model then killer:SetAttribute("MatchKills", (killer:GetAttribute("MatchKills") or 0) + 1) end
		end
		if killer and killer.Character ~= model and enemy then
			local mark = RS.MechRemotes:FindFirstChild("Hit") -- the red X (FPControls)
			if mark then mark:FireClient(killer, h:GetAttribute("LastHitHead") == true) end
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
	if pr.Name == "ReinforcePrompt" and (plr:GetAttribute("MatchRole") or plr:GetAttribute("TestSide")) == "Defense" then
		Score:FireClient(plr, 10, "Reinforcement")
	end
end)

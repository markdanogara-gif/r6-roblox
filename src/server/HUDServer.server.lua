-- Feeds the game HUD (StarterPlayerScripts.GameHUD).
-- Rounds, teams and operators don't exist yet, so the match state here is PLACEHOLDER data:
-- a looping 45 s prep + 3:00 action timer, fixed scores and rosters in ReplicatedStorage.HUD.MatchState.
-- Real systems should just write the same attributes and this loop can go.
-- Kill feed: GunServer tags humanoids with LastHitBy / LastHitGun / LastHitHead before damage.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local HUD = RS:WaitForChild("HUD")
local MS = HUD:WaitForChild("MatchState")
local KillFeed, Score = HUD:WaitForChild("KillFeed"), HUD:WaitForChild("Score")

local PREP, ACTION = 45, 180

local function status()
	if MS:GetAttribute("Phase") == "Prep" then return "PREPARATION PHASE" end
	local w = MS:GetAttribute("WinScore") or 4
	if (MS:GetAttribute("BlueScore") or 0) == w - 1 or (MS:GetAttribute("OrangeScore") or 0) == w - 1 then return "MATCH POINT" end
	return ""
end

-- placeholder round loop (not in Training mode: no time limit there)
task.spawn(function()
	while MS:GetAttribute("Mode") ~= "Training" do
		MS:SetAttribute("TeamReinforcements", 10)
		for _, ph in ipairs({{"Prep", PREP}, {"Action", ACTION}}) do
			local t0 = os.clock()
			MS:SetAttribute("Phase", ph[1])
			MS:SetAttribute("Status", status())
			repeat
				local left = math.max(0, ph[2] - (os.clock() - t0))
				MS:SetAttribute("TimeLeft", left)
				task.wait(0.1)
			until left <= 0
		end
	end
end)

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
		KillFeed:FireAllClients({
			killer = killer and killer.DisplayName or nil, killerTeam = kTeam,
			victim = vName, victimTeam = vTeam,
			gun = h:GetAttribute("LastHitGun"), head = head,
		})
		if killer and killer.Character ~= model then
			Score:FireClient(killer, 100, "Enemy Killed")
			if head then Score:FireClient(killer, 20, "Headshot") end
			if h:GetAttribute("LastHitGun") == "Melee" then Score:FireClient(killer, 10, "Melee Bonus") end
		end
	end)
end
workspace.DescendantAdded:Connect(function(d) if d:IsA("Humanoid") then hook(d) end end)
for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("Humanoid") then hook(d) end end

-- ===== team reinforcement pool + points =====
PPS.PromptTriggered:Connect(function(pr, plr)
	if pr.Name == "ReinforcePrompt" then
		MS:SetAttribute("TeamReinforcements", math.max(0, (MS:GetAttribute("TeamReinforcements") or 10) - 1))
		Score:FireClient(plr, 10, "Reinforcement")
	end
end)

-- Kill feed and score popups for the game HUD (StarterPlayerScripts.GameHUD).
-- Rounds, scores, timer and rosters (ReplicatedStorage.HUD.MatchState) are written by MatchServer.
-- Kill feed: GunServer tags humanoids with LastHitBy / LastHitGun / LastHitHead before damage.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local panelLocked = require(script.Parent:WaitForChild("Destruction")).PanelLocked
local HUD = RS:WaitForChild("HUD")
local Loadouts = require(RS:WaitForChild("Loadouts"))
local MS = HUD:WaitForChild("MatchState")
local KillFeed, Score = HUD:WaitForChild("KillFeed"), HUD:WaitForChild("Score")
local function award(player, points, reason)
	if MS:GetAttribute("Mode") == "Match" then
		player:SetAttribute("MatchPoints", (player:GetAttribute("MatchPoints") or 0) + points)
	end
	Score:FireClient(player, points, reason)
end

-- Only the server can request a clip, and only the victim receives it.
local replay = Instance.new("RemoteEvent")
replay.Name = "Killcam"
replay.Parent = HUD
local requests, serial = {}, 0
local function requestClip(dead, killer, bot)
	serial += 1
	local id, at = serial, workspace:GetServerTimeNow()
	replay:FireClient(dead, "Start", id, at, killer, bot)
	if not killer then return end
	requests[id] = {killer=killer, victim=dead, at=at, char=dead.Character, part=1}
	task.delay(5,function() requests[id]=nil end)
	replay:FireClient(killer, "Record", id, at)
end
local function validFrame(cf)
	return typeof(cf)=="CFrame" and cf.Position.Magnitude < 1e6
		and cf.LookVector.Magnitude < 1.01 and cf.UpVector.Magnitude < 1.01 and cf.RightVector.Magnitude < 1.01
end
replay.OnServerEvent:Connect(function(p,id,part,frames)
	local r = requests[id]
	if not r or r.killer~=p or part~=r.part or r.victim.Character~=r.char or not r.victim.Parent then return end
	if type(frames)~="table" or #frames>100 then return end
	local clean = {}
	local prev = r.at-3.1
	for _,f in ipairs(frames) do
		if type(f)~="table" or type(f[1])~="number" or not (f[1]>prev and f[1]<=r.at+2.1)
			or not validFrame(f[2]) or type(f[3])~="number" or not (f[3]>=1 and f[3]<=120) then return end
		prev = f[1]
		local sample = {prev,f[2],f[3]}
		if type(f[4])=="string" and #f[4]<40 and validFrame(f[5]) and f[5].Position.Magnitude<10 then
			sample[4],sample[5] = f[4],f[5]
		end
		table.insert(clean,sample)
	end
	r.part += 1
	if part==2 then requests[id]=nil end
	replay:FireClient(r.victim,"Frames",id,clean)
end)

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
	local hitters = {}
	local health = h.Health
	h.HealthChanged:Connect(function(value)
		if value < health and MS:GetAttribute("Mode") == "Match" then
			local id = h:GetAttribute("LastHitBy")
			if id then hitters[id] = true end
		end
		health = value
	end)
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
			if dead and dead.Character==model and enemy and kTeam and killer~=dead and dead:GetAttribute("MatchRole") then
				requestClip(dead,killer,bot)
			end
			if enemy and kTeam then
				for id in pairs(hitters) do
					local helper = Players:GetPlayerByUserId(id)
					if helper and helper ~= killer and helper:GetAttribute("HUDTeam") == kTeam then
						helper:SetAttribute("MatchAssists", (helper:GetAttribute("MatchAssists") or 0) + 1)
					end
				end
			end
			table.clear(hitters)
			if dead then dead:SetAttribute("MatchDeaths", (dead:GetAttribute("MatchDeaths") or 0) + 1) end
			if killer and enemy and killer.Character ~= model then killer:SetAttribute("MatchKills", (killer:GetAttribute("MatchKills") or 0) + 1) end
		end
		if killer and killer.Character ~= model and enemy then
			local mark = RS.MechRemotes:FindFirstChild("Hit") -- the red X (FPControls)
			if mark then mark:FireClient(killer, h:GetAttribute("LastHitHead") == true) end
			award(killer, 100, "Enemy Killed")
			if head then award(killer, 20, "Headshot") end
			if h:GetAttribute("LastHitGun") == "Melee" then award(killer, 10, "Melee Bonus") end
		end
	end)
end
workspace.DescendantAdded:Connect(function(d) if d:IsA("Humanoid") then hook(d) end end)
for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("Humanoid") then hook(d) end end

-- ===== points for reinforcing =====
panelLocked.Event:Connect(function(plr)
	if (plr:GetAttribute("MatchRole") or plr:GetAttribute("TestSide")) == "Defense" then
		award(plr, 10, "Reinforcement")
	end
end)

-- Kill feed and score popups for the game HUD (StarterPlayerScripts.GameHUD).
-- Rounds, scores, timer and rosters (ReplicatedStorage.HUD.MatchState) are written by MatchServer.
-- Kill feed: GunServer tags humanoids with LastHitBy / LastHitGun / LastHitHead before damage.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local panelLocked = require(script.Parent:WaitForChild("Destruction")).PanelLocked
local Fair = require(script.Parent:WaitForChild("Fair")) -- friendly fire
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

-- Only the server can request a clip. The victim sees it at once; the round's last kill is shown to everybody when it ends (FinalKillcam).
local replay = Instance.new("RemoteEvent")
replay.Name = "Killcam"
replay.Parent = HUD
local requests, serial = {}, 0
local final -- the round's latest kill: {id, at, killer, bot, frames}
local floored = setmetatable({}, {__mode = "k"}) -- character -> the clip of the shot that put them on the floor
local function show(r, dead) -- the victim sees it now; what's still to come from the killer follows (Frames)
	r.victim = dead
	replay:FireClient(dead, "Start", r.id, r.at, r.killer, r.bot, r.frames)
end
local function requestClip(char, dead, killer, bot) -- dead: the player who sees it now (nil: a bot, or somebody only just on the floor)
	serial += 1
	local id, at = serial, workspace:GetServerTimeNow()
	local actor = killer and killer.Character
	for _, m in ipairs(bot and CollectionService:GetTagged("MatchBot") or {}) do if m.Name == bot then actor = m; break end end
	replay:FireAllClients("Mark", id, at, actor, char) -- every screen keeps the bodies' poses round this moment (before Start, which needs them)
	local r = {id=id, at=at, killer=killer, bot=bot, char=char, part=1, frames={}}
	if killer then
		requests[id] = r
		task.delay(5,function() requests[id]=nil end)
		replay:FireClient(killer, "Record", id, at, char)
	end
	if dead then show(r, dead) end
	return r
end
-- MatchServer: reset() as a round starts, ready() once it's over, play() shows it on every screen
_G.FinalKillcam = {
	LENGTH = 5.4,
	reset = function() final = nil; table.clear(floored) end,
	ready = function() return final ~= nil end,
	settled = function() -- the two seconds after the kill have arrived (a killer on a slow line gets a second more)
		if not final then return true end
		local since = workspace:GetServerTimeNow() - final.at
		return since > 3.5 or since > 2.1 and (not final.killer or final.part > 2 or not final.killer.Parent)
	end,
	play = function()
		if final then replay:FireAllClients("Final", final.id, final.killer, final.bot, final.frames) end
	end,
}
local function validFrame(cf)
	return typeof(cf)=="CFrame" and cf.Position.Magnitude < 1e6
		and cf.LookVector.Magnitude < 1.01 and cf.UpVector.Magnitude < 1.01 and cf.RightVector.Magnitude < 1.01
end
replay.OnServerEvent:Connect(function(p,id,part,frames)
	local r = requests[id]
	if not r or r.killer~=p or part~=r.part then return end
	if type(frames)~="table" or #frames>100 then frames = {} end -- (a part that can't be used doesn't take the other one with it)
	local clean = {}
	local prev = r.at-3.1
	for _,f in ipairs(frames) do
		if type(f)~="table" or type(f[1])~="number" or not (f[1]>prev and f[1]<=r.at+2.1)
			or not validFrame(f[2]) or type(f[3])~="number" or not (f[3]>=1 and f[3]<=120) then continue end
		prev = f[1]
		local sample = {prev,f[2],f[3],false,false} -- (no holes: see MatchClient)
		if type(f[4])=="string" and #f[4]<40 and validFrame(f[5]) and f[5].Position.Magnitude<10 then
			sample[4],sample[5] = f[4],f[5]
		end
		if validFrame(f[6]) and (f[6].Position-f[2].Position).Magnitude<1500 then sample[6] = f[6] end -- where the killer saw the victim
		table.insert(clean,sample)
	end
	r.part += 1
	if part==2 then requests[id]=nil end
	table.move(clean,1,#clean,#r.frames+1,r.frames)
	if r.victim and r.victim.Parent and r.victim.Character==r.char then replay:FireClient(r.victim,"Frames",id,clean) end
end)

-- ===== names over heads =====
-- Roblox writes everybody's name (and a health bar) over them, enemies too: off for every player's body, before anybody sees it.
-- Teammates' names are drawn by NameTags on each player's own screen.
game:GetService("StarterPlayer").NameDisplayDistance = 0
game:GetService("StarterPlayer").HealthDisplayDistance = 0
local function nameless(char)
	local h = char:WaitForChild("Humanoid", 10)
	if not h then return end
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.NameDisplayDistance = 0; h.HealthDisplayDistance = 0
end
local function unnamed(p)
	p.CharacterAdded:Connect(nameless)
	if p.Character then task.spawn(nameless, p.Character) end
end
Players.PlayerAdded:Connect(unnamed)
for _, p in ipairs(Players:GetPlayers()) do unnamed(p) end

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
	local body = h.Parent
	if body then -- bled out later: the kill to show is still the shot that put them down
		body:GetAttributeChangedSignal("Downed"):Connect(function()
			if not body:GetAttribute("Downed") then
				if h.Health > 0 then floored[body] = nil end -- revived
				return
			end
			if MS:GetAttribute("Mode") ~= "Match" then return end
			local by = Players:GetPlayerByUserId(h:GetAttribute("LastHitBy") or 0)
			local bot = not by and h:GetAttribute("LastHitName") or nil
			local team = by and by:GetAttribute("HUDTeam") or bot and h:GetAttribute("LastHitTeam")
			if team and team ~= teamOf(body) then
				floored[body] = {clip = requestClip(body, nil, by, bot), by = h:GetAttribute("LastHitBy"), gun = h:GetAttribute("LastHitGun")}
			end
		end)
	end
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
			if dead and (dead.Character~=model or not dead:GetAttribute("MatchRole")) then dead = nil end
			if enemy and kTeam and killer~=(dead or false) then
				local phase = MS:GetAttribute("Phase")
				local playing = phase=="Prep" or phase=="Action" or phase=="Planted" -- (once the round is decided only its last kill is shown)
				local f = floored[model]
				floored[model] = nil
				if playing then
					local clip
					if f and f.by == h:GetAttribute("LastHitBy") and f.gun == h:GetAttribute("LastHitGun") then -- bled out: the shot that did it
						clip = f.clip
						if dead then show(clip, dead) end
					else clip = requestClip(model,dead,killer,bot) end
					if not final or clip.at>=final.at then final = clip end
				end
			end
			dead = Players:GetPlayerFromCharacter(model)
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
		if match and killer and killer.Character ~= model and not enemy then -- a teammate. In ranked it all comes back to them from now on
			award(killer, -100, "Teammate Killed")
			if MS:GetAttribute("BoardMode") == "RANKED" and Fair.punish(killer) then
				local event = RS.MechRemotes:FindFirstChild("Match")
				if event then event:FireClient(killer, "ReverseFire") end
			end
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

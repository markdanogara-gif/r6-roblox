-- Bomb mode: teams, rounds, scores, the two bombs and the attackers' defuser.
-- _G.StartMatch(settings, options) plays one match and returns the result; LobbyServer starts custom games with it, RankedServer
-- ranked ones. Until then the place stays in Training (no timer, respawns on). Who plays is decided before: a player with the
-- attribute HUDTeam ("Blue" / "Orange") is on that team, one without it watches. options:
--   assign(player) -> team or nil     for somebody who turns up while it's going on
--   ranked = true                     a team with nobody left for FORFEIT seconds loses
-- Rules and times: MatchRules. Bomb sites and spawns: MatchMap. Models: MatchProps.
--
-- What other scripts read:
--   ReplicatedStorage.HUD.MatchState  Mode ("Training" / "Match"), Phase (Pick / Prep / Action / Planted /
--     RoundEnd / MatchEnd), Round, TimeLeft, Status, BlueScore, OrangeScore, BlueRole, WinScore, TeamReinforcements, FriendlyFire,
--     Sites and Spawns (names to choose from, "|" between them), and one Slot1-5 per team (Alive, Down, Empty, UserId)
--   Pick is the loadout menu before every round (TestMenu): players choose what they carry (TestGround), defenders vote for a site
--     and attackers choose where they start (remote MatchPick; attributes PickSite / PickSpawn / PickPage / Ready)
--   player attributes  HUDTeam, MatchRole, HasDefuser, MatchFrozen (attackers during prep: can't move or use
--     anything but drones), MatchBusy (planting / disabling / reviving, or down: can't move or use anything), Downed (see Downed.lua)
--   player attributes  MatchKills, MatchDeaths (HUDServer counts them)
--   MechRemotes.Match  one-off events for the client's banners and effects (MatchClient)
-- Bots stand in for missing players (Rules.botsFor). They shoot back; attacking bots
-- carry, plant and pick up the defuser, defending bots hold the site and go to disable it. How they see, aim
-- and walk is in MatchBots; how good they are is Rules.BOT.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local panelLocked = require(script.Parent:WaitForChild("Destruction")).PanelLocked
local CS = game:GetService("CollectionService")
local Rules = require(script.Parent:WaitForChild("MatchRules"))
local Maps = require(script.Parent:WaitForChild("MatchMap"))
local Props = require(script.Parent:WaitForChild("MatchProps"))
local Bots = require(script.Parent:WaitForChild("MatchBots"))
local Downed = require(script.Parent:WaitForChild("Downed"))
local Fair = require(script.Parent:WaitForChild("Fair")) -- friendly fire
local Reach = require(RS:WaitForChild("Guns"):WaitForChild("Hitbox")).Reach
local Sfx = require(RS:WaitForChild("Sfx"))
local Loadouts = require(RS:WaitForChild("Loadouts"))
local CFG = Rules.CFG
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local Score = RS.HUD:WaitForChild("Score")
local function award(player, points, reason)
	if MS:GetAttribute("Mode") == "Match" then
		player:SetAttribute("MatchPoints", (player:GetAttribute("MatchPoints") or 0) + points)
	end
	Score:FireClient(player, points, reason)
end
local remotes = RS:WaitForChild("MechRemotes")
local event = remotes:FindFirstChild("Match")
if not event then event = Instance.new("RemoteEvent"); event.Name = "Match"; event.Parent = remotes end

local TEAMS = {"Blue", "Orange"}
local PROMPT_REACH = 9
local FORFEIT = 75    -- seconds a ranked team may be gone for
local match           -- nil in Training; else {round, score = {Blue, Orange}, map, options}
local round           -- the running round, see playRound

-- ===== small helpers =====
local function humOf(char) return char and char:FindFirstChildOfClass("Humanoid") end
local function rootOf(char) return char and char:FindFirstChild("HumanoidRootPart") end
local function isAlive(char) local h = humOf(char); return h ~= nil and h.Health > 0 and char.Parent ~= nil end
local function isUp(char) return isAlive(char) and not char:GetAttribute("Downed") end -- on their feet, not bleeding on the floor
local function teamPlayers(team)
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("HUDTeam") == team then table.insert(t, p) end end
	return t
end
local function roleOf(team)
	local blue = MS:GetAttribute("BlueRole")
	if team == "Blue" then return blue end
	return blue == "Attack" and "Defense" or "Attack"
end
local function teamOf(role) return roleOf("Blue") == role and "Blue" or "Orange" end

local function groundAt(pos, ignore)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	local skip = {}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(skip, p.Character) end end
	for _, o in ipairs(ignore or {}) do table.insert(skip, o) end
	rp.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), rp)
	return hit and hit.Position or pos
end

local function prompt(part, name, action, hold)
	local att = Instance.new("Attachment"); att.Name = "PromptAtt"; att.Parent = part
	local pr = Instance.new("ProximityPrompt")
	pr.Name = name; pr.ActionText = action; pr.ObjectText = ""; pr.HoldDuration = hold
	pr.KeyboardKeyCode = Enum.KeyCode.F; pr.MaxActivationDistance = PROMPT_REACH; pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Custom -- drawn by GameHUD
	CS:AddTag(pr, "MatchPrompt") -- MatchClient shows it only to the players who can use it
	pr.Parent = att
	return pr
end

-- ===== state for the HUD =====
local function setPhase(phase, seconds)
	MS:SetAttribute("Phase", phase)
	MS:SetAttribute("TimeLeft", seconds)
	MS:SetAttribute("Status", Rules.status(phase, match.score.Blue, match.score.Orange))
end
local function setPool(n)
	MS:SetAttribute("TeamReinforcements", n)
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("ReinforcementsLeft", p:GetAttribute("MatchRole") == "Defense" and n or 0)
	end
end
local function publishRosters()
	for _, team in ipairs(TEAMS) do
		local list = {}
		for _, p in ipairs(teamPlayers(team)) do table.insert(list, {id = p.UserId, alive = round ~= nil and round.living[p] == true, down = p:GetAttribute("Downed") == true}) end
		for _, b in ipairs(round and round.bots or {}) do
			if b:GetAttribute("HUDTeam") == team then table.insert(list, {id = 0, alive = isAlive(b), down = b:GetAttribute("Downed") == true}) end
		end
		local folder = MS:FindFirstChild(team)
		for i = 1, 5 do
			local s = folder and folder:FindFirstChild("Slot" .. i)
			if s then
				local e = list[i]
				s:SetAttribute("Empty", e == nil); s:SetAttribute("Alive", e ~= nil and e.alive); s:SetAttribute("Down", e ~= nil and e.alive and e.down)
				s:SetAttribute("UserId", e and e.id or 0); s:SetAttribute("Unknown", false)
			end
		end
	end
end
local function countAlive(role)
	local team, n = teamOf(role), 0
	for p in pairs(round.living) do if p:GetAttribute("HUDTeam") == team then n += 1 end end
	for _, b in ipairs(round.bots) do if b:GetAttribute("HUDTeam") == team and isAlive(b) then n += 1 end end
	return n
end

-- ===== the defuser =====
local function clearDropped()
	MS:SetAttribute("CaseDropped",nil)
	if round.dropped then round.dropped:Destroy(); round.dropped = nil end
end
local function giveDefuser(who) -- a player, or a bot's model
	clearDropped()
	round.carrier = who
	who:SetAttribute("HasDefuser", true)
	if who:IsA("Player") then
		event:FireClient(who, "GotDefuser")
	end
end
local function dropDefuser(pos)
	local who = round.carrier
	round.carrier = nil
	if who then who:SetAttribute("HasDefuser", nil) end
	if round.planted or round.over then return end
	local m, base = Props.defuser(CFrame.new(groundAt(pos, round.bots)), "Dropped")
	base:SetAttribute("Label", "D"); base:SetAttribute("VisibleTo", "Attack")
	CS:AddTag(base, "HUDObjective")
	local pr = prompt(base, "DefuserPickup", "Pick up defuser", 0.4)
	pr.Triggered:Connect(function(plr)
		if round and round.dropped == m and round.living[plr] and isUp(plr.Character) and plr:GetAttribute("MatchRole") == "Attack" then giveDefuser(plr) end
	end)
	m.Parent = round.folder
	round.dropped = m
	MS:SetAttribute("CaseDropped",true)
	for _, p in ipairs(teamPlayers(teamOf("Attack"))) do event:FireClient(p, "DefuserDropped") end
end

-- somebody starts or stops working at the defuser: everyone's screen draws it from these (DefuserClient, Guns/Operator)
local function working(char, kind, at)
	if not char then return end
	char:SetAttribute("DefuserAt", at)
	char:SetAttribute("DefuserTime", kind and (kind == "Plant" and CFG.Plant or CFG.Disable))
	char:SetAttribute("DefuserWork", kind)
end
-- where the case goes: on the floor an arm's length in front of whoever plants it, or the nearest way round from there that
-- has room (the bomb, a wall, a drop)
local REACH, ROOM = 1.6, 2.4
local function caseSpot(char, bomb)
	local root = rootOf(char)
	local feet = groundAt(root.Position - Vector3.new(0, 1, 0), round.bots)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Magnitude > 0.05 and look.Unit or Vector3.zAxis
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	local skip = {round.folder:FindFirstChild("Defuser")}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(skip, p.Character) end end
	for _, b in ipairs(round.bots) do table.insert(skip, b) end
	rp.FilterDescendantsInstances = skip
	local best, bestRoom
	for _, turn in ipairs({0, 30, -30, 60, -60, 90, -90, 135, -135, 180}) do
		local dir = CFrame.Angles(0, math.rad(turn), 0) * look
		local side, room = Vector3.new(-dir.Z, 0, dir.X) * 0.7, ROOM
		for _, off in ipairs({Vector3.zero, side, -side}) do
			for _, y in ipairs({0.3, 1.2}) do
				local hit = workspace:Raycast(feet + off + Vector3.new(0, y, 0), dir * ROOM, rp)
				if hit then room = math.min(room, hit.Distance) end
			end
		end
		local to = Vector3.new(bomb.pos.X - feet.X, 0, bomb.pos.Z - feet.Z) -- the bomb's bars have gaps a ray fits through
		local ahead = to:Dot(dir)
		if ahead > 0 and (to - dir * ahead).Magnitude < Props.BOMB_HALF + 0.8 then room = math.min(room, math.max(0, ahead - Props.BOMB_HALF - 0.1)) end
		local floor = groundAt(feet + dir * REACH - Vector3.new(0, 1.5, 0), round.bots)
		if math.abs(floor.Y - feet.Y) > 0.9 then room = 0 end
		if not best or room > bestRoom + 0.05 then best, bestRoom = {dir, floor}, room end
		if room >= ROOM then break end
	end
	local floor = best[2]
	if bestRoom < ROOM then floor = Vector3.new(feet.X, floor.Y, feet.Z) + best[1] * math.clamp(bestRoom - 0.7, 0.9, REACH) end
	return CFrame.lookAt(floor, floor + best[1]) -- the lid on the far side
end

local function facing(m, char) -- the armed one's place, seen from where that defender is
	local base, root = m:GetAttribute("Base"), rootOf(char)
	local to = root and (base.Position - root.Position) * Vector3.new(1, 0, 1)
	return to and to.Magnitude > 0.2 and CFrame.lookAt(base.Position, base.Position + to) or base
end

local function defuserPlanted(bomb, at, by)
	local r = round
	r.planted = true; r.planting = nil
	r.deadline = os.clock() + CFG.Defuser
	if r.carrier then r.carrier:SetAttribute("HasDefuser", nil) end
	r.carrier = nil
	clearDropped()
	for _, b in ipairs(r.bombs) do b.plantPrompt:Destroy() end
	local m, base = Props.defuser(at, "Armed", CFG.Defuser)
	base:SetAttribute("Label", "D")
	base:SetAttribute("Armed",true)
	base:SetAttribute("VisibleTo","Attack")
	CS:AddTag(base, "HUDObjective")
	m.Parent = r.folder
	r.device = m
	setPhase("Planted", CFG.Defuser)
	event:FireAllClients("Planted", bomb.label)
	Sfx.Play("DefuserSet", base)
	if by then award(by, 100, "Defuser Planted") end

	-- disabling: a defender holds Interact on the planted defuser
	local pr = prompt(base, "DefuserDisable", "Destroy defuser", CFG.Disable)
	pr.MaxActivationDistance = 5 -- right beside it
	local hold
	local function stop(plr)
		if hold and hold.plr == plr then working(hold.char, nil); plr:SetAttribute("MatchBusy", nil); hold = nil end
	end
	pr.PromptButtonHoldBegan:Connect(function(plr)
		stop(plr) -- (pressed again right after letting go)
		if hold or round ~= r or r.over or not r.living[plr] or not isUp(plr.Character) or plr:GetAttribute("MatchRole") ~= "Defense" then return end
		local root=rootOf(plr.Character)
		if not root or (root.Position-base.Position).Magnitude>5.5 then return end
		local params=RaycastParams.new()
		params.FilterDescendantsInstances={plr.Character,m}
		params.RespectCanCollide=true
		if workspace:Raycast(root.Position,base.Position-root.Position,params) then return end
		base:SetAttribute("VisibleTo",nil)
		hold = {plr = plr, t0 = os.clock(), char = plr.Character}
		working(hold.char, "Disable", facing(m, plr.Character))
		plr:SetAttribute("MatchBusy", true) -- (nobody is told: the attackers have to hear it or see it)
	end)
	pr.PromptButtonHoldEnded:Connect(function(plr) -- Triggered can arrive just after
		local h = hold
		task.delay(0.15, function() if hold == h then stop(plr) end end)
	end)
	pr.Triggered:Connect(function(plr)
		if not hold or hold.plr ~= plr or round ~= r or r.over or not r.living[plr] then return end
		local root = rootOf(plr.Character)
		if not root or not isUp(plr.Character) or hold.char~=plr.Character or (root.Position-base.Position).Magnitude>5.5
			or os.clock()-hold.t0 < CFG.Disable-.15 then return end
		stop(plr)
		r.disabled = true; m:SetAttribute("State", "Dead")
		award(plr, 100, "Defuser Disabled")
	end)
	r.stopDisable = stop
end

local function buildBombs(site)
	local r = round
	r.bombs = {}
	for _, b in ipairs(site.bombs) do
		local m, core = Props.bomb(b.at, b.label) -- its back to the wall, the control box to the room
		core:SetAttribute("Label", b.label)
		core:SetAttribute("VisibleTo", "Defense") -- revealed to attackers on discovery
		core:SetAttribute("ZonePos", b.zone.Position)
		CS:AddTag(core, "HUDObjective")
		local pr = prompt(core, "DefuserPlant", "Plant defuser", CFG.Plant)
		pr.MaxActivationDistance = 80 -- anywhere in the room: the carrier's own screen puts it in front of them (MatchClient)
		local bomb = {label = b.label, pos = b.pos, model = m, core = core, plantPrompt = pr}
		pr.PromptButtonHoldBegan:Connect(function(plr)
			local root = rootOf(plr.Character)
			if round == r then r.stopPlant(plr) end -- (pressed again right after letting go)
			if round ~= r or r.over or r.planting or r.planted or MS:GetAttribute("Phase") ~= "Action" then return end
			if r.carrier ~= plr or not r.living[plr] or not isUp(plr.Character) or not root or not Maps.inZone(b, root.Position) then return end
			r.planting = {plr = plr, t0 = os.clock(), char = plr.Character, at = caseSpot(plr.Character, b)}
			working(plr.Character, "Plant", r.planting.at)
			plr:SetAttribute("MatchBusy", true)
		end)
		pr.PromptButtonHoldEnded:Connect(function(plr)
			local pl = r.planting
			task.delay(0.15, function() if round == r and r.planting == pl then r.stopPlant(plr) end end)
		end)
		pr.Triggered:Connect(function(plr)
			local pl, root = r.planting, rootOf(plr.Character)
			if round ~= r or r.over or not pl or pl.plr ~= plr or not root or not r.living[plr] then return end
			if os.clock() - pl.t0 < CFG.Plant * 0.9 then return end
			defuserPlanted(bomb, pl.at, plr)
			r.planting = pl; r.stopPlant(plr) -- (after it: the case on the floor is there before the one in their hands goes)
		end)
		m.Parent = r.folder
		table.insert(r.bombs, bomb)
	end
	task.spawn(function() -- the carrier is told which bomb's room they're in
		local told
		while round == r and not r.over and not r.planted do
			local plr = typeof(r.carrier) == "Instance" and r.carrier:IsA("Player") and r.carrier or nil
			local root = plr and r.living[plr] and rootOf(plr.Character)
			local at
			for _, b in ipairs(root and site.bombs or {}) do if not at and Maps.inZone(b, root.Position) then at = b.label end end
			if told and told ~= plr then told:SetAttribute("PlantAt", nil) end
			told = plr
			if plr and plr:GetAttribute("PlantAt") ~= at then plr:SetAttribute("PlantAt", at) end
			task.wait(0.1)
		end
		if told then told:SetAttribute("PlantAt", nil) end
	end)
	function r.stopPlant(plr)
		if r.planting and r.planting.plr == plr then
			working(r.planting.char, nil); r.planting = nil; plr:SetAttribute("MatchBusy", nil)
		end
	end
end

-- ===== down but not out (what happens to them: Downed) =====
local function living(role) -- characters still in the round, on their feet or not
	local t = {}
	for p in pairs(round.living) do if p:GetAttribute("MatchRole") == role and isAlive(p.Character) then table.insert(t, p.Character) end end
	for _, b in ipairs(round.sideBots[role]) do if isAlive(b) then table.insert(t, b) end end
	return t
end
local function roleOfChar(char)
	local p = Players:GetPlayerFromCharacter(char)
	if p then return p:GetAttribute("MatchRole") end
	return char:GetAttribute("Side")
end
-- nobody of a side left standing: those on the floor are out too, and that's the round. Once it's planted the attackers don't need to
local function checkStanding()
	local r = round
	if not r or r.over then return end
	for _, role in ipairs({"Attack", "Defense"}) do
		local up, down = 0, {}
		for _, c in ipairs(living(role)) do if isUp(c) then up += 1 else table.insert(down, c) end end
		if up == 0 and not (role == "Attack" and r.planted) then for _, c in ipairs(down) do Downed.kill(c) end end
	end
end
function Downed.can(char)
	local r, phase, role = round, MS:GetAttribute("Phase"), roleOfChar(char)
	if not r or r.over or phase ~= "Action" and phase ~= "Planted" or role ~= "Attack" and role ~= "Defense" then return false end
	local mine, others = false, 0
	for _, c in ipairs(living(role)) do if c == char then mine = true elseif isUp(c) then others += 1 end end
	return mine and (others > 0 or role == "Attack" and r.planted == true)
end
local function botStops(bot) -- whatever it was in the middle of
	local r = round
	if r.botDisable and r.botDisable.bot == bot then working(bot, nil); r.botDisable = nil end
	if r.botPlant and r.botPlant.bot == bot then working(bot, nil); r.botPlant = nil; r.planting = nil end
	if r.carrier == bot then dropDefuser(rootOf(bot).Position) end
end
function Downed.onDown(char)
	local r, plr = round, Players:GetPlayerFromCharacter(char)
	Downed.stop(char)
	if plr then
		r.stopPlant(plr)
		if r.stopDisable then r.stopDisable(plr) end
		if r.carrier == plr then dropDefuser(rootOf(char).Position) end
		char:SetAttribute("Lean", 0)
		if _G.SetStance then _G.SetStance(plr, "Prone") end
		plr:SetAttribute("MatchBusy", true); plr:SetAttribute("Downed", true)
	else
		botStops(char)
		char:SetAttribute("Stance", "Prone")
		Bots.busy(char, true)
		Downed.hold(char) -- they lie still
	end
	local pr = prompt(rootOf(char), "RevivePrompt", "Revive", Downed.REVIVE)
	pr.PromptButtonHoldBegan:Connect(function(who)
		local c = who.Character
		if c and Downed.medicOf(char) == c then Downed.stop(c) end -- (pressed again right after letting go)
		if round ~= r or r.over or not r.living[who] or c == char or not isUp(c) or who:GetAttribute("MatchBusy") then return end
		if who:GetAttribute("MatchRole") ~= roleOfChar(char) or not Downed.close(char, c) or not Reach(c, char) then return end
		if Downed.begin(char, c) then who:SetAttribute("MatchBusy", true) end
	end)
	pr.PromptButtonHoldEnded:Connect(function(who)
		local medic, t0 = Downed.medicOf(char)
		task.delay(0.15, function()
			local m, t = Downed.medicOf(char)
			if m and m == medic and t == t0 and m == who.Character then Downed.stop(m) end
		end)
	end)
	pr.Triggered:Connect(function(who)
		local medic, t0 = Downed.medicOf(char)
		if not medic or medic ~= who.Character or r.over or os.clock() - t0 < Downed.REVIVE * 0.9 then return end
		Downed.up(char)
		award(who, 50, "Teammate Revived")
	end)
	local hum = humOf(char)
	local by = Players:GetPlayerByUserId(hum:GetAttribute("LastHitBy") or 0)
	if by and by:GetAttribute("MatchRole") ~= roleOfChar(char) then award(by, 50, "Enemy Injured") end
	publishRosters()
end
function Downed.onStop(medic) -- hands free again
	local plr = Players:GetPlayerFromCharacter(medic)
	if plr then plr:SetAttribute("MatchBusy", plr:GetAttribute("Downed") or nil) else Bots.busy(medic, false) end
end
function Downed.onEnd(char, revived)
	local root, plr = rootOf(char), Players:GetPlayerFromCharacter(char)
	local at = root and root:FindFirstChild("PromptAtt")
	if at then at:Destroy() end
	if plr then plr:SetAttribute("Downed", nil); plr:SetAttribute("MatchBusy", nil)
	elseif revived then char:SetAttribute("Stance", nil); Bots.busy(char, false) end
	if round then publishRosters() end
end

-- ===== deaths =====
local function playerOut(plr)
	local r = round
	if not r or not r.living[plr] then return end
	r.living[plr] = nil
	if plr.Character then Downed.stop(plr.Character) end
	r.stopPlant(plr)
	if r.stopDisable then r.stopDisable(plr) end
	plr:SetAttribute("MatchBusy", nil); plr:SetAttribute("Downed", nil)
	if r.carrier == plr then
		local root = rootOf(plr.Character)
		dropDefuser(root and root.Position or r.attackSpot)
	end
	publishRosters()
	checkStanding()
end
local function botOut(bot)
	local r = round
	if not r then return end
	Downed.stop(bot)
	botStops(bot)
	publishRosters()
	checkStanding()
end

-- ===== spawning =====
-- Attackers scout with their drones first: until the last seconds of the preparation their bodies wait far below the map, where nobody
-- can see or hit them, and they can't leave the drone's view (the player attribute DroneLock, CameraClient)
local DEPLOY = 5 -- seconds before the action phase that the attackers appear at their spawns (an estimate)
local BELOW = Vector3.new(0, -120, 0)
local function reserve(char, plr)
	round.reserve[char] = {at = char:GetPivot(), plr = plr}
	char:SetAttribute("Reserve", true) -- (NameTags)
	char:PivotTo(char:GetPivot() + BELOW)
end
local function deploy(r)
	for char, w in pairs(r.reserve) do
		r.reserve[char] = nil
		if char.Parent then char:PivotTo(w.at); char:SetAttribute("Reserve", nil) end
	end
end
local function spawnPlayer(plr, cf, frozen, droneAt) -- droneAt: where their first drone starts (none: beside them)
	plr:SetAttribute("MatchFrozen", frozen or nil); plr:SetAttribute("DroneLock", nil)
	plr:SetAttribute("MatchBusy", nil); plr:SetAttribute("HasDefuser", nil); plr:SetAttribute("Downed", nil)
	plr:LoadCharacter()
	local char = plr.Character
	local hum = char and char:WaitForChild("Humanoid", 5)
	local root = char and char:WaitForChild("HumanoidRootPart", 5)
	if not hum or not root or not round or not plr.Parent then return end
	task.wait() -- let the engine finish its own spawn placement first
	local floor = groundAt(cf.Position)
	char:PivotTo(CFrame.new(floor + Vector3.new(0, 3.1, 0)) * cf.Rotation)
	root.Anchored = frozen == true
	event:FireClient(plr, "Face", cf.LookVector) -- the first-person camera keeps its old direction otherwise
	round.living[plr] = true
	match.participants[plr] = plr:GetAttribute("HUDTeam")
	hum.Died:Connect(function() if plr.Character == char then playerOut(plr) end end)
	local room = MS:GetAttribute("Room")
	if frozen and plr:GetAttribute("MatchRole") == "Attack" and (room == "Custom" or room == "Ranked")
		and MS:GetAttribute("Phase") == "Prep" then
		reserve(char, plr)
		plr:SetAttribute("DroneLock", true)
		local drone = _G.Gadgets.prepDrone(plr, droneAt and droneAt.Position or floor, (droneAt or cf).Rotation)
		if drone then plr.ReplicationFocus = drone end -- (the map streams in round the drone, not round a body under the ground)
	end
end
local function spawnPlayers(list, spotOf, frozen) -- spotOf(player, number in the list) -> where they start
	local left = 0
	for i, p in ipairs(list) do
		left += 1
		local cf, droneAt = spotOf(p, i)
		task.spawn(function()
			local ok, err = pcall(spawnPlayer, p, cf, frozen, droneAt)
			if not ok then warn("MatchServer: spawn failed: " .. tostring(err)) end
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 10 do task.wait(0.1) end
end
local function spawnBots(role, count, spots, from) -- from: how many players already stand on those spots
	local team = teamOf(role)
	for i = 1, count do
		local cf = spots[(from + i - 1) % #spots + 1]
		local bot = _G.MechRange.dummy()
		bot.Name = (role == "Attack" and "Attacker " or "Defender ") .. i
		bot:SetAttribute("HUDTeam", team); bot:SetAttribute("Side", role)
		bot:PivotTo(CFrame.new(groundAt(cf.Position) + Vector3.new(0, 3, 0)) * cf.Rotation)
		bot.Parent = round.folder
		Bots.add(bot, role)
		if role == "Attack" then reserve(bot) end
		table.insert(round.bots, bot); table.insert(round.sideBots[role], bot)
		humOf(bot).Died:Connect(function()
			botOut(bot)
			task.delay(5, function() bot:Destroy() end) -- out of the way until then (MechanicsServer)
		end)
	end
end

-- ===== what the bots are up to =====
local rng = Random.new()
local function pick(range) return rng:NextNumber(range[1], range[2]) end
local function nearestBot(list, pos)
	local best, bestD
	for _, b in ipairs(list) do
		if isUp(b) then
			local d = (rootOf(b).Position - pos).Magnitude
			if not bestD or d < bestD then best, bestD = b, d end
		end
	end
	return best
end
local function eyeLevel(pos) return pos + Vector3.new(0, 3, 0) end

-- where a bot stands to plant: in front of the bomb, on the side away from its wall
local function plantSpot(bomb)
	return bomb.pos + bomb.model:GetAttribute("Base").LookVector * 3.2
end

-- a teammate on the floor near enough: one bot goes over and helps. Returns the bots that are doing that
local HELP = 60 -- studs
local function botMedics(r, role, spare) -- spare(bot) -> it has something better to do
	local on = {}
	r.medics = r.medics or {}
	for c in pairs(table.clone(r.medics)) do if not isAlive(c) or isUp(c) then r.medics[c] = nil end end
	local taken = {}
	for _, m in pairs(r.medics) do taken[m] = true end
	for _, c in ipairs(living(role)) do
		if isUp(c) then continue end
		local m, medic = r.medics[c], Downed.medicOf(c)
		if medic and medic ~= m then r.medics[c] = nil; continue end -- somebody else has it
		if m and (not isUp(m) or spare(m)) then m = nil end
		if not m then
			local at, best = rootOf(c).Position, HELP
			for _, b in ipairs(r.sideBots[role]) do
				local d = isUp(b) and not taken[b] and not spare(b) and (rootOf(b).Position - at).Magnitude
				if d and d < best then m, best = b, d end
			end
			r.medics[c] = m
			if m then taken[m] = true end
		end
		if m then
			on[m] = true
			if not medic then
				local at = (rootOf(c).CFrame * CFrame.new(0, 0, 0.6)).Position -- beside the body, not the head
				Bots.goal(m, at, 2.6, eyeLevel(at))
				if Bots.there(m) and not Bots.fighting(m) and Reach(m, c) and Downed.begin(c, m, true) then Bots.busy(m, true, at) end
			end
		end
	end
	return on
end

-- attackers: walk to the site one after another, the defuser last. After the plant they guard it.
local function botAttackers(r)
	local now = os.clock()
	if not r.botSpots then
		r.botSpots, r.botGo = {}, {}
		for i, b in ipairs(r.sideBots.Attack) do
			r.botSpots[b] = r.site.defend[(i - 1) % #r.site.defend + 1].Position
			r.botGo[b] = now + CFG.BotSetOff[1] + (CFG.BotSetOff[2] - CFG.BotSetOff[1]) * (i - 1) / math.max(1, #r.sideBots.Attack - 1)
		end
		r.botBomb = r.bombs[rng:NextInteger(1, #r.bombs)]
		if not r.carrier and not r.dropped then giveDefuser(r.sideBots.Attack[#r.sideBots.Attack]) end -- (a player has it if there is one)
	end
	local bp = r.botPlant
	if bp and now - bp.t0 >= CFG.Plant then
		r.botPlant = nil; r.planting = nil
		defuserPlanted(bp.bomb, bp.at, nil)
		Bots.busy(bp.bot, false); working(bp.bot, nil)
	end
	local fetcher = r.dropped and not r.planted and nearestBot(r.sideBots.Attack, r.dropped.PrimaryPart.Position)
	local helping = botMedics(r, "Attack", function(b) return b == fetcher and now >= r.botGo[b] or r.botPlant ~= nil and r.botPlant.bot == b end)
	for _, b in ipairs(r.sideBots.Attack) do
		if isUp(b) and not helping[b] and now >= r.botGo[b] and not (r.botPlant and r.botPlant.bot == b) then
			if r.planted then
				Bots.goal(b, r.botSpots[b], 2, eyeLevel(r.device.PrimaryPart.Position))
			elseif b == fetcher then
				local at = r.dropped.PrimaryPart.Position
				Bots.goal(b, at, 3.5, eyeLevel(at))
				if Bots.there(b) then giveDefuser(b) end
			elseif b == r.carrier then
				Bots.goal(b, plantSpot(r.botBomb), 1.8, eyeLevel(r.botBomb.pos))
				if Bots.there(b) and not r.planting then
					r.planting = {plr = b}
					r.botPlant = {bot = b, bomb = r.botBomb, t0 = now, at = caseSpot(b, r.botBomb)}
					working(b, "Plant", r.botPlant.at)
					Bots.busy(b, true, r.botPlant.at.Position)
					event:FireAllClients("BotPlanting", r.botBomb.label)
				end
			else
				Bots.goal(b, r.botSpots[b], 2, eyeLevel(r.botBomb.pos))
			end
		end
	end
end

-- defenders: hold posts around the bombs and change them now and then. Once it's planted the nearest one goes
-- to disable it and the others watch it.
local function botDefenders(r)
	local now, posts = os.clock(), r.site.defend
	if not r.botPost then
		r.botPost, r.botMove = {}, {}
		for i, b in ipairs(r.sideBots.Defense) do r.botPost[b] = (i - 1) % #posts + 1; r.botMove[b] = now + pick(CFG.BotMoveSpot) end
	end
	local device = r.planted and r.device.PrimaryPart.Position
	local bd = r.botDisable
	if bd and now - bd.t0 >= CFG.Disable then
		r.botDisable = nil; r.disabled = true; r.device:SetAttribute("State", "Dead")
		working(bd.bot, nil); Bots.busy(bd.bot, false)
		return
	end
	if device and not (r.botRunner and isUp(r.botRunner)) then r.botRunner = nearestBot(r.sideBots.Defense, device) end
	local helping = botMedics(r, "Defense", function(b) return device ~= nil and b == r.botRunner end)
	for _, b in ipairs(r.sideBots.Defense) do
		if isUp(b) and not helping[b] then
			if device and b == r.botRunner then
				Bots.goal(b, device, 2.6, eyeLevel(device), r.deadline - now < 20) -- short of time: stops for nobody
				if not r.botDisable and Bots.there(b) then
					r.botDisable = {bot = b, t0 = now}
					working(b, "Disable", facing(r.device, b))
					Bots.busy(b, true, device)
				end
			else
				if now >= r.botMove[b] then
					r.botMove[b] = now + pick(CFG.BotMoveSpot)
					local used, free = {}, {}
					for o, i in pairs(r.botPost) do if isAlive(o) then used[i] = true end end
					for i = 1, #posts do if not used[i] then table.insert(free, i) end end
					if #free > 0 then r.botPost[b] = free[rng:NextInteger(1, #free)] end
				end
				local cf = posts[r.botPost[b]]
				Bots.goal(b, cf.Position, 2, eyeLevel(device or cf.Position + cf.LookVector * 10))
			end
		end
	end
end

-- ===== a round =====
local function runClock(r, seconds, tick)
	r.deadline = os.clock() + seconds
	while match and not match.stop do
		local left = math.max(0, r.deadline - os.clock())
		MS:SetAttribute("TimeLeft", left)
		if tick(left) then return end
		task.wait(0.1)
	end
end

local function clearBodies() -- nobody stands around while loadouts are picked
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		p.Character = nil
		if c then c:Destroy() end
	end
end
-- Before each round both teams vote, at the same time, for one operator the other side can't play until the teams change sides
local function banRound(r)
	local side = MS:GetAttribute("BlueRole")
	if match.banSide ~= side then match.banSide, match.banned = side, {}; MS:SetAttribute("Banned", nil) end
	for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("PickBan", nil) end
	MS:SetAttribute("NewBans", nil)
	local count = 0
	for _, team in ipairs(TEAMS) do count = math.max(count, #(match.banned[team] or {})) end
	if not CFG.Bans or count >= CFG.BansPerHalf then return end
	setPhase("Ban", CFG.Ban)
	setPool(0); publishRosters()
	local all
	runClock(r, CFG.Ban, function(left)
		local waiting = false
		for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("MatchRole") and not p:GetAttribute("PickBan") then waiting = true end end
		all = not waiting and (all or os.clock()) or nil
		return left <= 0 or all ~= nil and os.clock() - all > 2
	end)
	local new = {}
	for _, team in ipairs(TEAMS) do
		local votes, best, most = {}, {}, 0
		for _, p in ipairs(teamPlayers(team)) do local id = p:GetAttribute("PickBan"); if id and id ~= "None" then votes[id] = (votes[id] or 0) + 1; most = math.max(most, votes[id]) end end
		for id, n in pairs(votes) do if n == most then table.insert(best, id) end end
		match.banned[team] = match.banned[team] or {}
		if #best > 0 then local id = best[math.random(#best)]; table.insert(match.banned[team], id); table.insert(new, id) end
	end
	if match.stop or #new == 0 then return end
	local list = {}
	for _, team in ipairs(TEAMS) do for _, id in ipairs(match.banned[team]) do table.insert(list, id) end end
	MS:SetAttribute("NewBans", table.concat(new, ",")); MS:SetAttribute("Banned", table.concat(list, ","))
	runClock(r, 3, function(left) return left <= 0 end) -- long enough to read who's out
end
local function names(list) local t = {}; for i, e in ipairs(list) do t[i] = e.name end return table.concat(t, "|") end
-- the site most defenders asked for. Nobody asked: the next one in turn
local function chooseSite()
	local sites = match.map.sites
	local turn = (match.round - 1) % #sites + 1
	if CFG.Site == "Random" then return sites[math.random(#sites)] end
	if CFG.Site == "Turn" then return sites[turn] end
	local votes, best = {}, nil
	for _, p in ipairs(teamPlayers(teamOf("Defense"))) do
		local v = p:GetAttribute("PickSite")
		if v and sites[v] then votes[v] = (votes[v] or 0) + 1 end
	end
	for i = 0, #sites - 1 do
		local n = (turn - 1 + i) % #sites + 1
		if votes[n] and (not best or votes[n] > votes[best]) then best = n end
	end
	return sites[best or turn]
end

local function playRound()
	match.round += 1
	MS:SetAttribute("Round", match.round)
	MS:SetAttribute("BlueRole", Rules.blueRole(match.round))
	MS:SetAttribute("WinScore", Rules.target(match.score.Blue, match.score.Orange))
	for _, p in ipairs(Players:GetPlayers()) do
		local team = p:GetAttribute("HUDTeam")
		p:SetAttribute("MatchRole", team and roleOf(team) or nil)
		for _, a in ipairs({"PickSite", "PickSpawn", "PickPage", "Ready"}) do p:SetAttribute(a, nil) end
	end
	local folder = Instance.new("Folder"); folder.Name = "MatchRound"; folder.Parent = workspace
	round = {folder = folder, living = {}, reserve = {}, bots = {}, sideBots = {Attack = {}, Defense = {}}, bombs = {}, attackSpot = match.map.attack[1].Position, stopPlant = function() end}
	local r = round
	if _G.FinalKillcam then _G.FinalKillcam.reset() end
	clearBodies()
	_G.MechRange.reset(false) -- walls, windows, barricades, gadgets and wall cameras back to new; no practice dummies

	banRound(r)
	if match.stop then return end
	-- choosing loadouts, a spawn or a site
	setPhase("Pick", CFG.Pick)
	setPool(0)
	publishRosters()
	local allReadyAt
	runClock(r, CFG.Pick, function(left)
		if left <= 0 then return true end
		for _, role in ipairs({"Attack", "Defense"}) do MS:SetAttribute("PickBots" .. role, Rules.botsFor(#teamPlayers(teamOf(role)))) end -- for the loading screen
		local waiting, playing = false, false
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("MatchRole") then playing = true; waiting = waiting or not p:GetAttribute("Ready") end
		end
		if not playing or waiting then allReadyAt = nil; return false end
		allReadyAt = allReadyAt or os.clock()
		return os.clock() - allReadyAt >= 4 -- let the last player see the loading screen (Lineup) within the pick clock
	end)
	if match.stop then return end

	local site = chooseSite()
	r.site = site
	buildBombs(site)
	local attackers, defenders = teamPlayers(teamOf("Attack")), teamPlayers(teamOf("Defense"))
	for _, list in ipairs({attackers, defenders}) do
		for _, p in ipairs(list) do if _G.TestGround then _G.TestGround.matchKit(p, p:GetAttribute("MatchRole")) end end -- handed out as they spawn
	end
	-- each attacker starts where they chose; the others and the bots go with the first choice, or anywhere
	local spawns, main = match.map.spawns, nil
	for _, p in ipairs(attackers) do main = main or spawns[p:GetAttribute("PickSpawn") or 0] end
	main = main or spawns[math.random(#spawns)]
	r.attackSpot = main.at[1].Position
	setPhase("Prep", CFG.Prep)
	spawnBots("Attack", Rules.botsFor(#attackers), match.map.botAttack or main.at, match.map.botAttack and 0 or #attackers)
	spawnBots("Defense", Rules.botsFor(#defenders), site.defend, #defenders)
	local used = {}
	spawnPlayers(attackers, function(p)
		local at = spawns[p:GetAttribute("PickSpawn") or 0] or main
		used[at] = (used[at] or 0) + 1
		local n = (used[at] - 1) % #at.at + 1
		return at.at[n], at.drones and at.drones[n]
	end, true)
	spawnPlayers(defenders, function(_, i) return site.defend[(i - 1) % #site.defend + 1] end, false)
	setPool(CFG.Reinforcements)
	publishRosters()
	local list = {}
	for _, p in ipairs(attackers) do if r.living[p] then table.insert(list, p) end end
	if #list > 0 then giveDefuser(list[math.random(#list)]) end
	event:FireAllClients("RoundStart", match.round)
	for _, b in ipairs(r.sideBots.Defense) do Bots.release(b) end
	Bots.run(function() return round == r and not r.over end, function(team)
		local foes = {}
		if MS:GetAttribute("Phase") ~= "Prep" then
			for p in pairs(r.living) do if p:GetAttribute("HUDTeam") ~= team and isUp(p.Character) then table.insert(foes, p.Character) end end -- (they leave the ones on the floor alone)
			for _, b in ipairs(r.bots) do if b:GetAttribute("HUDTeam") ~= team and isUp(b) then table.insert(foes, b) end end
		end
		return foes
	end)

	local lastLook = 0
	local function discover()
		if os.clock()-lastLook < .2 then return end
		lastLook=os.clock()
		local function check(part,eye,source)
			if not part:GetAttribute("VisibleTo") then return false end
			local delta=part.Position-eye.Position
			if delta.Magnitude>65 or (delta.Magnitude>6 and eye.LookVector:Dot(delta.Unit)<.35) then return false end
			local params=RaycastParams.new()
			params.FilterDescendantsInstances={source}
			local hit=workspace:Raycast(eye.Position,delta,params)
			if hit and not hit.Instance:IsDescendantOf(part.Parent) then return false end
			part:SetAttribute("VisibleTo",nil)
			return true
		end
		local function look(cf,source)
			if r.device then check(r.device.PrimaryPart,cf,source)
			else
				for _,bomb in ipairs(r.bombs) do
					if check(bomb.core,cf,source) then -- one found gives away the site: both are marked for the whole team
						for _,b in ipairs(r.bombs) do b.core:SetAttribute("VisibleTo",nil) end
						return
					end
				end
			end
		end
		local role=r.device and "Defense" or "Attack"
		for p in pairs(r.living) do
			local char=p.Character
			if p:GetAttribute("MatchRole")==role and isUp(char) and char:FindFirstChild("Head") then look(char.Head.CFrame,char) end
		end
		if not r.device then
			for _,m in ipairs(CS:GetTagged("ObsCam")) do
				if m:GetAttribute("Gadget")=="Drone" and m.PrimaryPart and m:IsDescendantOf(workspace) and not m:GetAttribute("Disabled") and not m:GetAttribute("Dead") then look(m.PrimaryPart.CFrame,m) end
			end
		end
	end
	runClock(r, CFG.Prep, function(left)
		discover()
		if left <= DEPLOY then deploy(r) end
		return left <= 0 or countAlive("Attack") == 0 or countAlive("Defense") == 0
	end)
	if match.stop then return end

	deploy(r)
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("DroneLock", nil); p.ReplicationFocus = nil
		if p:GetAttribute("MatchFrozen") then
			local root = rootOf(p.Character)
			if root then root.Anchored = false end
			p:SetAttribute("MatchFrozen", nil)
		end
	end
	setPhase("Action", CFG.Action)
	event:FireAllClients("ActionStart")
	for _, b in ipairs(r.sideBots.Attack) do Bots.release(b) end

	local winRole, reason
	runClock(r, CFG.Action, function(left)
		discover()
		if #r.sideBots.Attack > 0 then botAttackers(r) end
		if #r.sideBots.Defense > 0 then botDefenders(r) end
		winRole, reason = Rules.winner({
			planted = r.planted, disabled = r.disabled, planting = r.planting ~= nil,
			timeLeft = r.planted and r.deadline - os.clock() or left,
			attackers = countAlive("Attack"), defenders = countAlive("Defense"),
		})
		return winRole ~= nil
	end)
	if match.stop then return end

	r.over = true
	MS:SetAttribute("CaseDropped",nil)
	Downed.clear()
	for p in pairs(r.living) do r.stopPlant(p); if r.stopDisable then r.stopDisable(p) end end
	if r.botPlant then working(r.botPlant.bot, nil); r.botPlant = nil end
	if r.botDisable then working(r.botDisable.bot, nil); r.botDisable = nil end
	for _, d in ipairs(folder:GetDescendants()) do if d:IsA("ProximityPrompt") then d:Destroy() end end
	local winTeam = teamOf(winRole)
	match.score[winTeam] += 1
	MS:SetAttribute("RoundWinners", (MS:GetAttribute("RoundWinners") or "") .. winTeam:sub(1, 1))
	MS:SetAttribute("BlueScore", match.score.Blue); MS:SetAttribute("OrangeScore", match.score.Orange)
	setPhase("RoundEnd", 0)
	MS:SetAttribute("Status", string.upper(reason))
	if winRole == "Defense" then -- the bomb goes off when the defenders hold it (looks only, no damage)
		local bomb = r.bombs[math.random(#r.bombs)]
		local at = bomb.pos + Vector3.new(0, 2, 0)
		bomb.model:Destroy()
		Sfx.Play("FragExplode", at)
		event:FireAllClients("BombExploded", at)
	end
	event:FireAllClients("RoundEnd", winTeam, reason)
	local last = _G.FinalKillcam
	if not last or not last.ready() then task.wait(CFG.RoundEnd); return end
	-- the result first, then the round's last kill on every screen. Nobody moves or shoots meanwhile
	task.wait(CFG.RoundEndBanner)
	while not last.settled() do task.wait(0.1) end
	if match.stop then return end
	local held = {}
	for p in pairs(r.living) do
		local root, hum = rootOf(p.Character), humOf(p.Character)
		if root and hum and hum.Health > 0 then
			hum:UnequipTools(); root.Anchored = true
			p:SetAttribute("MatchFrozen", true)
			held[p] = root
		end
	end
	last.play()
	task.wait(last.LENGTH)
	for p, root in pairs(held) do
		if root.Parent then root.Anchored = false end
		p:SetAttribute("MatchFrozen", nil)
	end
	task.wait(0.4)
end

local function endRound()
	if not round then return end
	round.over = true
	for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("DroneLock", nil); p.ReplicationFocus = nil end
	Downed.clear()
	round.folder:Destroy()
	Bots.clear()
	round = nil
end

-- ===== a match =====
local placeholders = {} -- the map's own HUDObjective markers, hidden while real bombs are out
local PLAYER = {"HUDTeam", "MatchRole", "HasDefuser", "PlantAt", "MatchFrozen", "DroneLock", "MatchBusy", "Downed", "PickSite", "PickSpawn", "PickPage", "PickBan", "Ready"}
local function playing() return #teamPlayers("Blue") + #teamPlayers("Orange") end
local function watchTeams(m) -- everybody gone: over. Ranked: a team that stays away loses
	local gone = {Blue = 0, Orange = 0}
	while match == m and not m.stop do
		if playing() == 0 then m.stop = true; m.empty = true; return end
		if m.options.ranked then
			for _, team in ipairs(TEAMS) do
				gone[team] = #teamPlayers(team) == 0 and gone[team] + 1 or 0
				if gone[team] >= FORFEIT then m.forfeit = Rules.other(team); m.stop = true; return end
			end
		end
		task.wait(1)
	end
end
local function runMatch(settings, options)
	MS:SetAttribute("CaseDropped",nil)
	Rules.apply(settings)
	match = {round = 0, score = {Blue = 0, Orange = 0}, map = Maps.load(), options = options, participants = {}}
	local m = match
	Players.CharacterAutoLoads = false -- one life per round
	Fair.reset() -- nobody starts with reverse friendly fire
	placeholders = CS:GetTagged("HUDObjective")
	for _, p in ipairs(placeholders) do CS:RemoveTag(p, "HUDObjective") end
	for _, p in ipairs(Players:GetPlayers()) do
		for _, stat in ipairs({"MatchKills", "MatchDeaths", "MatchAssists", "MatchPoints"}) do p:SetAttribute(stat, 0) end
	end
	MS:SetAttribute("RoundWinners", "")
	MS:SetAttribute("BoardMode", options and options.ranked and "RANKED" or "CUSTOM")
	local sides = {}
	for i = 1, CFG.Rounds + (CFG.Overtime and 3 or 0) do
		sides[i] = Rules.blueRole(i):sub(1, 1)
	end
	MS:SetAttribute("RoundSides", table.concat(sides))
	MS:SetAttribute("BlueScore", 0); MS:SetAttribute("OrangeScore", 0)
	MS:SetAttribute("FriendlyFire", CFG.FriendlyFire)
	MS:SetAttribute("Sites", CFG.Site == "Vote" and names(m.map.sites) or nil)
	MS:SetAttribute("Spawns", names(m.map.spawns))
	MS:SetAttribute("Banned", nil)
	setPhase(CFG.Bans and "Ban" or "Pick", CFG.Bans and CFG.Ban or CFG.Pick)
	MS:SetAttribute("Mode", "Match")
	task.spawn(watchTeams, m)

	local winner
	while not m.stop and not winner do
		playRound()
		endRound()
		winner = Rules.matchWinner(m.score.Blue, m.score.Orange)
	end
	winner = m.forfeit or winner
	if winner and not m.empty then
		if options.onComplete and not m.stop then options.onComplete(winner, m.participants) end
		MS:SetAttribute("WinScore", nil)
		setPhase("MatchEnd", 0)
		event:FireAllClients("MatchEnd", winner, m.score.Blue, m.score.Orange, m.forfeit ~= nil)
		local best, most -- the match's best player: the winners' highest score (everybody's after a draw)
		for _, p in ipairs(Players:GetPlayers()) do
			local points = p:GetAttribute("MatchPoints") or 0
			if p:GetAttribute("HUDTeam") and (winner == "Draw" or p:GetAttribute("HUDTeam") == winner) and points > 0 and (not most or points > most) then best, most = p, points end
		end
		if best then
			event:FireAllClients("MVP", {name = best.DisplayName, id = best.UserId, side = best:GetAttribute("MatchRole"), op = best:GetAttribute("Operator"), gun = best:GetAttribute("TestPrimary"),
				points = most, kills = best:GetAttribute("MatchKills") or 0, deaths = best:GetAttribute("MatchDeaths") or 0, assists = best:GetAttribute("MatchAssists") or 0})
		end
		task.wait(CFG.MatchEnd)
	end
	return {winner = winner, blue = m.score.Blue, orange = m.score.Orange, forfeit = m.forfeit ~= nil}
end
local function backToTraining(settings, options)
	endRound()
	match = nil
	Rules.apply(nil)
	for _, p in ipairs(Players:GetPlayers()) do for _, a in ipairs(PLAYER) do p:SetAttribute(a, nil) end end
	MS:SetAttribute("Mode", "Training"); MS:SetAttribute("Phase", "Action"); MS:SetAttribute("Status", "")
	MS:SetAttribute("BlueScore", 0); MS:SetAttribute("OrangeScore", 0)
	for _, p in ipairs(placeholders) do if p.Parent then CS:AddTag(p, "HUDObjective") end end
	placeholders = {}
	event:FireAllClients("Training")
	clearBodies()
	if options.stay then return end -- the lobby is on their screens: nobody needs a body
	_G.MechRange.reset(true)
	Players.CharacterAutoLoads = true
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(function() p:LoadCharacter() end) end
end

while not _G.MechRange do task.wait(0.1) end -- MechanicsServer has set up the range
local running = false
function _G.StartMatch(settings, options) -- returns when it's over: {winner = "Blue" / "Orange" / "Draw" / nil (stopped), blue, orange, forfeit}
	if running then return nil end
	running = true
	options = options or {}
	local ok, result = pcall(runMatch, settings, options)
	if not ok then warn("MatchServer: match stopped: " .. tostring(result)); result = {broken = true} end
	local fine, err = pcall(backToTraining, settings, options)
	if not fine then warn("MatchServer: " .. tostring(err)) end
	running = false
	return result
end
function _G.StopMatch() if match then match.stop = true end end

-- what a player asks for while loadouts are picked. Only a vote or a wish: playRound decides
do
	local pick = Instance.new("RemoteEvent"); pick.Name = "MatchPick"; pick.Parent = remotes
	pick.OnServerEvent:Connect(function(plr, what, n)
		if not match then return end
		local role = plr:GetAttribute("MatchRole")
		if what == "Drop" then -- the defuser put down for somebody else to take
			local root = rootOf(plr.Character)
			if round and round.carrier == plr and root and isUp(plr.Character) and MS:GetAttribute("Phase") == "Action" and not plr:GetAttribute("MatchBusy") then dropDefuser(root.Position) end
			return
		elseif what == "Ban" and MS:GetAttribute("Phase") == "Ban" and role then
			local op = type(n) == "string" and Loadouts.ById[n]
			if n == "None" or op and op.Ability and op.Side ~= role and not Loadouts.Banned(n) then plr:SetAttribute("PickBan", n) end
			return
		end
		if MS:GetAttribute("Phase") ~= "Pick" then return end
		if what == "Site" and role == "Defense" and CFG.Site == "Vote" and match.map.sites[n] then plr:SetAttribute("PickSite", n)
		elseif what == "Spawn" and role == "Attack" and match.map.spawns[n] then plr:SetAttribute("PickSpawn", n)
		elseif what == "Ready" and role then plr:SetAttribute("Ready", true)
		elseif what == "Page" and role and table.find({"LOCATIONS", "OPERATORS", "LOADOUT"}, n) then plr:SetAttribute("PickPage", n) -- what your team sees you doing
		elseif what == "Wait" then plr:SetAttribute("Ready", nil) end
	end)
end

-- how far up or down each player looks, for whoever watches them (MatchClient); and their ping, for the scoreboard
do
	local look = Instance.new("UnreliableRemoteEvent"); look.Name = "Look"; look.Parent = remotes
	look.OnServerEvent:Connect(function(plr, pitch)
		if match and type(pitch) == "number" and pitch == pitch then plr:SetAttribute("LookPitch", math.floor(math.clamp(pitch, -90, 90) + 0.5)) end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			if match then for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("Ping", math.floor(p:GetNetworkPing() * 1000 + 0.5)) end end
		end
	end)
end

-- the defending team shares one pool of reinforcements (MechanicsServer refuses holds when it's empty)
panelLocked.Event:Connect(function(plr)
	if not match or plr:GetAttribute("MatchRole") ~= "Defense" then return end
	setPool(math.max(0, (MS:GetAttribute("TeamReinforcements") or 0) - 1))
end)

Players.PlayerRemoving:Connect(function(plr) if round then playerOut(plr) end end)
Players.PlayerAdded:Connect(function(plr) -- somebody (back) while it's on: in from the next round
	if not match then return end
	plr:SetAttribute("MatchKills", plr:GetAttribute("MatchKills") or 0); plr:SetAttribute("MatchDeaths", plr:GetAttribute("MatchDeaths") or 0)
	if match.options.assign then plr:SetAttribute("HUDTeam", match.options.assign(plr)) end
end)

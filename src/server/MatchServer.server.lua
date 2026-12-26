-- Bomb mode: teams, rounds, scores, the two bombs and the attackers' defuser.
-- Starts from the MATCH pedestal at the spawn; until then the place stays in Training (no timer, respawns on).
-- Rules and times: MatchRules. Bomb sites and spawns: MatchMap. Models: MatchProps.
--
-- What other scripts read:
--   ReplicatedStorage.HUD.MatchState  Mode ("Training" / "Match"), Phase (Prep / Action / Planted / RoundEnd /
--     MatchEnd), Round, TimeLeft, Status, BlueScore, OrangeScore, BlueRole, TeamReinforcements, and one
--     Slot1-5 per team (Alive, Empty, UserId)
--   player attributes  HUDTeam, MatchRole, HasDefuser, MatchFrozen (attackers during prep: can't move or use
--     anything but drones), MatchBusy (planting / disabling: can't move)
--   MechRemotes.Match  one-off events for the client's banners and effects (MatchClient)
-- A team with no players gets a few bots, so one person can try both sides. They shoot back; attacking bots
-- carry, plant and pick up the defuser, defending bots hold the site and go to disable it. How they see, aim
-- and walk is in MatchBots; how good they are is Rules.BOT.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local CS = game:GetService("CollectionService")
local Rules = require(script.Parent:WaitForChild("MatchRules"))
local Maps = require(script.Parent:WaitForChild("MatchMap"))
local Props = require(script.Parent:WaitForChild("MatchProps"))
local Bots = require(script.Parent:WaitForChild("MatchBots"))
local Sfx = require(RS:WaitForChild("Sfx"))
local CFG = Rules.CFG
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local Score = RS.HUD:WaitForChild("Score")
local remotes = RS:WaitForChild("MechRemotes")
local event = remotes:FindFirstChild("Match")
if not event then event = Instance.new("RemoteEvent"); event.Name = "Match"; event.Parent = remotes end

local TEAMS = {"Blue", "Orange"}
local PROMPT_REACH = 9
local match           -- nil in Training; else {bots = bool, round, score = {Blue, Orange}, map}
local round           -- the running round, see playRound
local startPrompt

-- ===== small helpers =====
local function humOf(char) return char and char:FindFirstChildOfClass("Humanoid") end
local function rootOf(char) return char and char:FindFirstChild("HumanoidRootPart") end
local function isAlive(char) local h = humOf(char); return h ~= nil and h.Health > 0 and char.Parent ~= nil end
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
	MS:SetAttribute("Status", Rules.status(phase, match.score.Blue, match.score.Orange, CFG.WinScore))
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
		for _, p in ipairs(teamPlayers(team)) do table.insert(list, {id = p.UserId, alive = round ~= nil and round.living[p] == true}) end
		if round and round.botTeam == team then
			for _, b in ipairs(round.bots) do table.insert(list, {id = 0, alive = isAlive(b)}) end
		end
		local folder = MS:FindFirstChild(team)
		for i = 1, 5 do
			local s = folder and folder:FindFirstChild("Slot" .. i)
			if s then
				local e = list[i]
				s:SetAttribute("Empty", e == nil); s:SetAttribute("Alive", e ~= nil and e.alive)
				s:SetAttribute("UserId", e and e.id or 0); s:SetAttribute("Unknown", false)
			end
		end
	end
end
local function countAlive(role)
	local team, n = teamOf(role), 0
	for p in pairs(round.living) do if p:GetAttribute("HUDTeam") == team then n += 1 end end
	if round.botTeam == team then for _, b in ipairs(round.bots) do if isAlive(b) then n += 1 end end end
	return n
end

-- ===== the defuser =====
local function clearDropped()
	if round.dropped then round.dropped:Destroy(); round.dropped = nil end
end
local function giveDefuser(who) -- a player, or a bot's model
	clearDropped()
	round.carrier = who
	who:SetAttribute("HasDefuser", true) -- (everyone sees the pack on their back: OperatorClient)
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
		if round and round.dropped == m and round.living[plr] and plr:GetAttribute("MatchRole") == "Attack" then giveDefuser(plr) end
	end)
	m.Parent = round.folder
	round.dropped = m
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
	CS:AddTag(base, "HUDObjective")
	m.Parent = r.folder
	r.device = m
	setPhase("Planted", CFG.Defuser)
	event:FireAllClients("Planted", bomb.label)
	Sfx.Play("DefuserSet", base)
	if by then Score:FireClient(by, 100, "Defuser Planted") end

	-- disabling: a defender holds Interact on the planted defuser
	local pr = prompt(base, "DefuserDisable", "Disable defuser", CFG.Disable)
	pr.MaxActivationDistance = 5 -- right beside it
	local hold
	local function stop(plr)
		if hold and hold.plr == plr then working(hold.char, nil); plr:SetAttribute("MatchBusy", nil); hold = nil end
	end
	pr.PromptButtonHoldBegan:Connect(function(plr)
		if hold or round ~= r or r.over or not r.living[plr] or plr:GetAttribute("MatchRole") ~= "Defense" then return end
		hold = {plr = plr, t0 = os.clock(), char = plr.Character}
		working(hold.char, "Disable", facing(m, plr.Character))
		plr:SetAttribute("MatchBusy", true)
		event:FireAllClients("Disabling")
	end)
	pr.PromptButtonHoldEnded:Connect(function(plr) task.delay(0.15, stop, plr) end) -- Triggered can arrive just after
	pr.Triggered:Connect(function(plr)
		if not hold or hold.plr ~= plr or round ~= r or r.over or not r.living[plr] then return end
		if os.clock() - hold.t0 < CFG.Disable * 0.9 then return end
		stop(plr)
		r.disabled = true; m:SetAttribute("State", "Dead")
		Score:FireClient(plr, 100, "Defuser Disabled")
	end)
	r.stopDisable = stop

	task.spawn(function() -- beeps quicken as it gets close
		while round == r and not r.over do
			Sfx.Play("DefuserBeep", base)
			task.wait(math.clamp((r.deadline - os.clock()) / CFG.Defuser, 0.2, 1))
		end
	end)
end

local function buildBombs(site)
	local r = round
	r.bombs = {}
	for _, b in ipairs(site.bombs) do
		-- the control box faces the middle of the room
		local mid = Vector3.new(b.zone.Position.X, b.pos.Y, b.zone.Position.Z)
		local cf = (mid - b.pos).Magnitude > 0.5 and CFrame.lookAt(b.pos, mid) or CFrame.new(b.pos)
		local m, core = Props.bomb(cf, b.label)
		core:SetAttribute("Label", b.label)
		core:SetAttribute("VisibleTo", "Defense") -- attackers find out where the bombs are when prep ends
		core:SetAttribute("ZonePos", b.zone.Position); core:SetAttribute("ZoneSize", b.size)
		CS:AddTag(core, "HUDObjective")
		local pr = prompt(core, "DefuserPlant", "Plant defuser", CFG.Plant)
		local bomb = {label = b.label, pos = b.pos, model = m, core = core, plantPrompt = pr}
		pr.PromptButtonHoldBegan:Connect(function(plr)
			local root = rootOf(plr.Character)
			if round ~= r or r.over or r.planting or r.planted or MS:GetAttribute("Phase") ~= "Action" then return end
			if r.carrier ~= plr or not r.living[plr] or not root or not Maps.inZone(b, root.Position) then return end
			r.planting = {plr = plr, t0 = os.clock(), char = plr.Character, at = caseSpot(plr.Character, b)}
			working(plr.Character, "Plant", r.planting.at)
			plr:SetAttribute("MatchBusy", true)
		end)
		pr.PromptButtonHoldEnded:Connect(function(plr)
			task.delay(0.15, function() if round == r then r.stopPlant(plr) end end)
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
	function r.stopPlant(plr)
		if r.planting and r.planting.plr == plr then
			working(r.planting.char, nil); r.planting = nil; plr:SetAttribute("MatchBusy", nil)
		end
	end
end

-- ===== deaths =====
local function playerOut(plr)
	local r = round
	if not r or not r.living[plr] then return end
	r.living[plr] = nil
	r.stopPlant(plr)
	if r.stopDisable then r.stopDisable(plr) end
	plr:SetAttribute("MatchBusy", nil)
	if r.carrier == plr then
		local root = rootOf(plr.Character)
		dropDefuser(root and root.Position or r.attackSpot)
	end
	publishRosters()
end
local function botOut(bot)
	local r = round
	if not r then return end
	if r.botDisable and r.botDisable.bot == bot then working(bot, nil); r.botDisable = nil end
	if r.botPlant and r.botPlant.bot == bot then working(bot, nil); r.botPlant = nil; r.planting = nil end
	if r.carrier == bot then dropDefuser(rootOf(bot).Position) end
	publishRosters()
end

-- ===== spawning =====
local function spawnPlayer(plr, cf, frozen)
	plr:SetAttribute("MatchFrozen", frozen or nil)
	plr:SetAttribute("MatchBusy", nil); plr:SetAttribute("HasDefuser", nil)
	plr:LoadCharacter()
	local char = plr.Character
	local hum = char and char:WaitForChild("Humanoid", 5)
	local root = char and char:WaitForChild("HumanoidRootPart", 5)
	if not hum or not root or not round then return end
	task.wait() -- let the engine finish its own spawn placement first
	char:PivotTo(CFrame.new(groundAt(cf.Position) + Vector3.new(0, 3.1, 0)) * cf.Rotation)
	root.Anchored = frozen == true
	event:FireClient(plr, "Face", cf.LookVector) -- the first-person camera keeps its old direction otherwise
	round.living[plr] = true
	hum.Died:Connect(function() if plr.Character == char then playerOut(plr) end end)
end
local function spawnTeam(team, spots, frozen)
	local list, left = teamPlayers(team), 0
	for i, p in ipairs(list) do
		left += 1
		task.spawn(function()
			local ok, err = pcall(spawnPlayer, p, spots[(i - 1) % #spots + 1], frozen)
			if not ok then warn("MatchServer: spawn failed: " .. tostring(err)) end
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 10 do task.wait(0.1) end
end
local function spawnBots(team, spots)
	round.botTeam = team
	for i = 1, CFG.Bots do
		local cf = spots[(i - 1) % #spots + 1]
		local bot = _G.MechRange.dummy()
		bot.Name = (roleOf(team) == "Attack" and "Attacker " or "Defender ") .. i
		bot:SetAttribute("HUDTeam", team); bot:SetAttribute("Side", roleOf(team))
		bot:PivotTo(CFrame.new(groundAt(cf.Position) + Vector3.new(0, 3, 0)) * cf.Rotation)
		bot.Parent = round.folder
		Bots.add(bot, roleOf(team))
		table.insert(round.bots, bot)
		humOf(bot).Died:Connect(function()
			botOut(bot)
			task.delay(5, function() bot:Destroy() end) -- out of the way until then (MechanicsServer)
		end)
	end
end

-- ===== what the bots are up to =====
local rng = Random.new()
local function pick(range) return rng:NextNumber(range[1], range[2]) end
local function nearestBot(r, pos)
	local best, bestD
	for _, b in ipairs(r.bots) do
		if isAlive(b) then
			local d = (rootOf(b).Position - pos).Magnitude
			if not bestD or d < bestD then best, bestD = b, d end
		end
	end
	return best
end
local function eyeLevel(pos) return pos + Vector3.new(0, 3, 0) end

-- where a bot stands to plant: beside the bomb, on the side that faces the middle of its room
local function plantSpot(bomb)
	local mid = bomb.core:GetAttribute("ZonePos")
	local dir = Vector3.new(mid.X - bomb.pos.X, 0, mid.Z - bomb.pos.Z)
	return bomb.pos + (dir.Magnitude > 0.5 and dir.Unit or Vector3.xAxis) * 3.2
end

-- attackers: walk to the site one after another, the defuser last. After the plant they guard it.
local function botAttackers(r)
	local now = os.clock()
	if not r.botSpots then
		r.botSpots, r.botGo = {}, {}
		for i, b in ipairs(r.bots) do
			r.botSpots[b] = r.site.defend[(i - 1) % #r.site.defend + 1].Position
			r.botGo[b] = now + CFG.BotSetOff[1] + (CFG.BotSetOff[2] - CFG.BotSetOff[1]) * (i - 1) / math.max(1, #r.bots - 1)
		end
		r.botBomb = r.bombs[rng:NextInteger(1, #r.bombs)]
		giveDefuser(r.bots[#r.bots])
	end
	local bp = r.botPlant
	if bp and now - bp.t0 >= CFG.Plant then
		r.botPlant = nil; r.planting = nil
		defuserPlanted(bp.bomb, bp.at, nil)
		Bots.busy(bp.bot, false); working(bp.bot, nil)
	end
	local fetcher = r.dropped and not r.planted and nearestBot(r, r.dropped.PrimaryPart.Position)
	for _, b in ipairs(r.bots) do
		if isAlive(b) and now >= r.botGo[b] and not (r.botPlant and r.botPlant.bot == b) then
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
		for i, b in ipairs(r.bots) do r.botPost[b] = (i - 1) % #posts + 1; r.botMove[b] = now + pick(CFG.BotMoveSpot) end
	end
	local device = r.planted and r.device.PrimaryPart.Position
	local bd = r.botDisable
	if bd and now - bd.t0 >= CFG.Disable then
		r.botDisable = nil; r.disabled = true; r.device:SetAttribute("State", "Dead")
		working(bd.bot, nil); Bots.busy(bd.bot, false)
		return
	end
	if device and not (r.botRunner and isAlive(r.botRunner)) then r.botRunner = nearestBot(r, device) end
	for _, b in ipairs(r.bots) do
		if isAlive(b) then
			if device and b == r.botRunner then
				Bots.goal(b, device, 2.6, eyeLevel(device), r.deadline - now < 20) -- short of time: stops for nobody
				if not r.botDisable and Bots.there(b) then
					r.botDisable = {bot = b, t0 = now}
					working(b, "Disable", facing(r.device, b))
					Bots.busy(b, true, device)
					event:FireAllClients("Disabling")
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

local function playRound()
	match.round += 1
	MS:SetAttribute("Round", match.round)
	MS:SetAttribute("BlueRole", Rules.blueRole(match.round, match.bots and CFG.SwapEveryVsBots or CFG.SwapEvery))
	for _, p in ipairs(Players:GetPlayers()) do
		if not p:GetAttribute("HUDTeam") then -- joined since the last round
			p:SetAttribute("HUDTeam", Rules.pickTeam(#teamPlayers("Blue"), #teamPlayers("Orange")))
		end
		p:SetAttribute("MatchRole", roleOf(p:GetAttribute("HUDTeam")))
		if _G.TestGround then _G.TestGround.matchKit(p, p:GetAttribute("MatchRole")) end -- what they picked for this side, handed out as they spawn
	end
	local site = match.map.sites[(match.round - 1) % #match.map.sites + 1]
	local folder = Instance.new("Folder"); folder.Name = "MatchRound"; folder.Parent = workspace
	round = {folder = folder, site = site, living = {}, bots = {}, attackSpot = match.map.attack[1].Position}
	local r = round
	_G.MechRange.reset(false) -- walls, windows, barricades, gadgets and wall cameras back to new; no practice dummies
	buildBombs(site)

	local attackTeam, defendTeam = teamOf("Attack"), teamOf("Defense")
	local humanAttack, humanDefend = #teamPlayers(attackTeam) > 0, #teamPlayers(defendTeam) > 0
	setPhase("Prep", CFG.Prep)
	if not humanAttack then spawnBots(attackTeam, match.map.botAttack or match.map.attack) end
	if not humanDefend then spawnBots(defendTeam, site.defend) end
	spawnTeam(attackTeam, match.map.attack, true)
	spawnTeam(defendTeam, site.defend, false)
	setPool(CFG.Reinforcements)
	publishRosters()
	if humanAttack then
		local list = {}
		for _, p in ipairs(teamPlayers(attackTeam)) do if r.living[p] then table.insert(list, p) end end
		if #list > 0 then giveDefuser(list[math.random(#list)]) end
	end
	event:FireAllClients("RoundStart", match.round)
	if not humanDefend then for _, b in ipairs(r.bots) do Bots.release(b) end end
	Bots.run(function() return round == r and not r.over end, function(team)
		local list = {}
		if MS:GetAttribute("Phase") ~= "Prep" then
			for p in pairs(r.living) do if p:GetAttribute("HUDTeam") ~= team and p.Character then table.insert(list, p.Character) end end
		end
		return list
	end)

	runClock(r, humanDefend and CFG.Prep or CFG.PrepAttackVsBots, function(left)
		return left <= 0 or countAlive("Attack") == 0 or countAlive("Defense") == 0
	end)
	if match.stop then return end
	for _, b in ipairs(r.bombs) do b.core:SetAttribute("VisibleTo", nil) end
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("MatchFrozen") then
			local root = rootOf(p.Character)
			if root then root.Anchored = false end
			p:SetAttribute("MatchFrozen", nil)
		end
	end
	setPhase("Action", CFG.Action)
	event:FireAllClients("ActionStart")
	if not humanAttack then for _, b in ipairs(r.bots) do Bots.release(b) end end

	local winRole, reason
	runClock(r, CFG.Action, function(left)
		if not humanAttack then botAttackers(r) end
		if not humanDefend then botDefenders(r) end
		winRole, reason = Rules.winner({
			planted = r.planted, disabled = r.disabled, planting = r.planting ~= nil,
			timeLeft = r.planted and r.deadline - os.clock() or left,
			attackers = countAlive("Attack"), defenders = countAlive("Defense"),
		})
		return winRole ~= nil
	end)
	if match.stop then return end

	r.over = true
	for p in pairs(r.living) do r.stopPlant(p); if r.stopDisable then r.stopDisable(p) end end
	if r.botPlant then working(r.botPlant.bot, nil); r.botPlant = nil end
	if r.botDisable then working(r.botDisable.bot, nil); r.botDisable = nil end
	for _, d in ipairs(folder:GetDescendants()) do if d:IsA("ProximityPrompt") then d:Destroy() end end
	local winTeam = teamOf(winRole)
	match.score[winTeam] += 1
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
	task.wait(CFG.RoundEnd)
end

local function endRound()
	if not round then return end
	round.over = true
	round.folder:Destroy()
	Bots.clear()
	round = nil
end

-- ===== a match =====
local placeholders = {} -- the map's own HUDObjective markers, hidden while real bombs are out
local function runMatch()
	local list = Players:GetPlayers()
	match = {round = 0, score = {Blue = 0, Orange = 0}, map = Maps.load(), bots = #list < 2}
	for i, p in ipairs(list) do p:SetAttribute("HUDTeam", i % 2 == 1 and "Blue" or "Orange") end
	Players.CharacterAutoLoads = false -- one life per round
	startPrompt.ActionText = "End match"; startPrompt.HoldDuration = 1.5
	placeholders = CS:GetTagged("HUDObjective")
	for _, p in ipairs(placeholders) do CS:RemoveTag(p, "HUDObjective") end
	MS:SetAttribute("BlueScore", 0); MS:SetAttribute("OrangeScore", 0); MS:SetAttribute("WinScore", CFG.WinScore)
	setPhase("Prep", CFG.Prep)
	MS:SetAttribute("Mode", "Match")

	while not match.stop and #Players:GetPlayers() > 0 do
		playRound()
		endRound()
		if match.score.Blue >= CFG.WinScore or match.score.Orange >= CFG.WinScore then break end
	end
	if not match.stop and #Players:GetPlayers() > 0 then
		setPhase("MatchEnd", 0)
		event:FireAllClients("MatchEnd", match.score.Blue > match.score.Orange and "Blue" or "Orange", match.score.Blue, match.score.Orange)
		task.wait(CFG.MatchEnd)
	end
end
local function backToTraining()
	endRound()
	match = nil
	MS:SetAttribute("Mode", "Training"); MS:SetAttribute("Phase", "Action"); MS:SetAttribute("Status", "")
	MS:SetAttribute("BlueScore", 0); MS:SetAttribute("OrangeScore", 0)
	for _, p in ipairs(placeholders) do if p.Parent then CS:AddTag(p, "HUDObjective") end end
	placeholders = {}
	_G.MechRange.reset(true)
	Players.CharacterAutoLoads = true
	event:FireAllClients("Training")
	for _, p in ipairs(Players:GetPlayers()) do
		for _, a in ipairs({"HUDTeam", "MatchRole", "HasDefuser", "MatchFrozen", "MatchBusy"}) do p:SetAttribute(a, nil) end
		task.spawn(function() p:LoadCharacter() end)
	end
	startPrompt.ActionText = "Start bomb match"; startPrompt.HoldDuration = 0.8
end

-- ===== the pedestal that starts and ends a match =====
while not _G.MechRange do task.wait(0.1) end -- MechanicsServer has set up the range
do
	local m = Instance.new("Model"); m.Name = "MatchControls"
	local post = Instance.new("Part"); post.Name = "Pedestal"; post.Anchored = true
	post.Size = Vector3.new(2, 3.5, 2); post.Position = Vector3.new(-10, 1.75, 52)
	post.Color = Color3.fromRGB(44, 46, 50); post.Material = Enum.Material.Metal; post.Parent = m
	local top = Instance.new("Part"); top.Name = "Button"; top.Anchored = true
	top.Size = Vector3.new(1.4, 0.3, 1.4); top.Position = Vector3.new(-10, 3.65, 52)
	top.Color = Color3.fromRGB(230, 228, 220); top.Material = Enum.Material.SmoothPlastic; top.Parent = m
	Props.bomb(CFrame.lookAt(Vector3.new(-15, 0, 51), Vector3.new(0, 0, 58)), "Display").Parent = m -- one to look at (does nothing)
	startPrompt = prompt(top, "MatchStart", "Start bomb match", 0.8)
	CS:RemoveTag(startPrompt, "MatchPrompt")
	startPrompt.MaxActivationDistance = 9
	local sign = Instance.new("BillboardGui"); sign.Name = "Sign"; sign.Size = UDim2.fromScale(5, 0.9)
	sign.StudsOffset = Vector3.new(0, 2.2, 0); sign.LightInfluence = 0; sign.MaxDistance = 60; sign.Parent = top
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundColor3 = Color3.fromRGB(16, 16, 18)
	t.BackgroundTransparency = 0.35; t.TextColor3 = Color3.fromRGB(245, 245, 240); t.TextScaled = true
	t.Font = Enum.Font.GothamMedium; t.Text = "Bomb match (hold F)"; t.Parent = sign
	m.Parent = workspace
end
local running = false
local function startMatch()
	if running then return end
	running = true
	local ok, err = pcall(runMatch)
	if not ok then warn("MatchServer: match stopped: " .. tostring(err)) end
	backToTraining()
	running = false
end
startPrompt.Triggered:Connect(function() if match then match.stop = true else startMatch() end end)
_G.StartMatch = startMatch -- Play on the main menu (TestGround)

-- the defending team shares one pool of reinforcements (MechanicsServer refuses holds when it's empty)
PPS.PromptTriggered:Connect(function(pr, plr)
	if not match or pr.Name ~= "ReinforcePrompt" or plr:GetAttribute("MatchRole") ~= "Defense" then return end
	setPool(math.max(0, (MS:GetAttribute("TeamReinforcements") or 0) - 1))
end)

Players.PlayerRemoving:Connect(function(plr) if round then playerOut(plr) end end)

-- The testing ground: Clear House, a drill apart from live bomb matches (MatchServer), in Umbra Observatory (Modes.HOME).
-- You start on the selection menu (TestMenu: side, operator, loadout) and only enter once you deploy. The house
-- then has to be cleared of targets, one floor at a time; when it's empty the drill starts again.
-- The drill only runs while MatchState.Mode is "Training" and this isn't a server for matches (MatchState.Room). A match closes the
-- menu. Before each round it opens again for the side you're on (Phase "Pick", TestMenu sends "Pick"), then MatchServer asks for
-- everyone's kit here (matchKit): what they last picked for that side, with a limited number of each.
-- Player attributes: InMenu, TestSide, Operator, TestPrimary, TestSecondary, Kit ("Frag,Claymore"), Att_<gun> ("Holo,FlashHider,VGrip,None,Dune,None,Bomb"). Drill state: MatchState HouseFloor /
-- HouseLeft / HouseTotal / HouseEnds. Targets are tagged HouseTarget (TestGroundClient draws their markers).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local L = require(RS:WaitForChild("Loadouts"))
local GunCfg = require(RS:WaitForChild("Guns"):WaitForChild("Config"))
local Gd = require(RS:WaitForChild("Guns"):WaitForChild("Gadgets"))
local Attach = require(RS.Guns:WaitForChild("Models")).Attach
local remotes = RS:WaitForChild("MechRemotes")
local Travel = require(script.Parent:WaitForChild("Travel"))
local MatchMap = require(script.Parent:WaitForChild("MatchMap"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remote = Instance.new("RemoteEvent"); remote.Name = "TestMenu"; remote.Parent = remotes

local DRILL_TIME = 60 * 60 -- seconds; starts again when it runs out
local AGAIN = 6            -- seconds between clearing the house and the next run
-- Floors in order. Spots are {x, z, facing in degrees}.
local UMBRA = {
	-- Lobby, Boot Room, Kitchen, Dining Hall, Archive, Mirror Workshop, Optics Lab, Loading Bay
	{name = "FIRST FLOOR", y = 0, spots = {{4, 44.3, 23}, {-33.5, -39.5, 23}, {-56, -24.5, 214}, {-65, -2, 270}, {-66.5, 32.5, 281}, {55, 13, 113}, {58, 43, 281}, {70, -23, 259}}},
	-- Director's Office, Chart Room, Hidden Study, Long Gallery, Telescope Deck, Dormitory, Control Room, Signal Room
	{name = "SECOND FLOOR", y = 10, spots = {{-62, -3.5, 202}, {-42.5, -41, 259}, {-29, 20.5, 34}, {1, 36.8, 349}, {-14, 1, 326}, {-6.9, -36.5, 248}, {44.5, 41.5, 326}, {53.5, 14.5, 135}}},
	-- Boiler Room, Cistern, Filter Room, Battery Vault, Sea Cave, Long Drain
	{name = "BASEMENT", y = -10, spots = {{-44, 19, 281}, {-6.9, 34, 315}, {22, 31, 135}, {46, 17.5, 79}, {68.5, -8, 270}, {5.5, -42.5, 281}}},
}

local function training() return MS:GetAttribute("Mode") ~= "Match" end
local function room() return MS:GetAttribute("Room") ~= nil end -- a custom game's or a ranked match's server: no drill, only the menu

-- ===== the drill =====
local run = 0         -- goes up every time targets are cleared away or a drill starts
local floorNo, targets = 0, {}
local function clearTargets()
	run += 1; floorNo = 0
	for _, t in ipairs(targets) do t:Destroy() end
	targets = {}
	for _, a in ipairs({"HouseFloor", "HouseLeft", "HouseTotal", "HouseEnds"}) do MS:SetAttribute(a, nil) end
end
local rangeActive = false
local function rangeTargets()
	local generation = run
	local function spawnTarget(i)
		if run ~= generation then return end
		local d = _G.MechRange.dummy()
		d.Name = "Target"
		d:PivotTo(CFrame.new(600+(i-2.5)*7,3,-16.25*({1,2,3,6})[i])*CFrame.Angles(0,math.pi,0))
		targets[i] = d
		d.Parent = workspace
		CS:AddTag(d,"RangeTarget")
		d.Humanoid.Died:Once(function()
			CS:RemoveTag(d,"RangeTarget")
			task.delay(1.5,function()
				d:Destroy()
				spawnTarget(i)
			end)
		end)
	end
	for i=1,4 do spawnTarget(i) end
end
local startDrill
local function nextFloor()
	floorNo += 1
	local f = UMBRA[floorNo]
	local mine = run
	if not f then
		MS:SetAttribute("HouseFloor", "CLEAR")
		task.delay(AGAIN, function()
			if run ~= mine then return end
			_G.MechRange.reset(true)
			startDrill()
		end)
		return
	end
	local left = #f.spots
	MS:SetAttribute("HouseTotal", left); MS:SetAttribute("HouseLeft", left); MS:SetAttribute("HouseFloor", f.name)
	for _, s in ipairs(f.spots) do
		local d = _G.MechRange.dummy()
		d.Name = "Target"
		d:PivotTo(CFrame.new(s[1], f.y + 3, s[2]) * CFrame.Angles(0, math.rad(s[3]), 0))
		d.Parent = workspace
		CS:AddTag(d, "HouseTarget")
		table.insert(targets, d)
		d.Humanoid.Died:Connect(function()
			if run ~= mine then return end
			CS:RemoveTag(d, "HouseTarget")
			task.delay(5, function() d:Destroy() end) -- out of the way until then (MechanicsServer)
			left -= 1
			MS:SetAttribute("HouseLeft", left)
			if left == 0 then nextFloor() end
		end)
	end
end
function startDrill()
	clearTargets()
	if not training() or room() then return end
	if rangeActive then rangeTargets(); return end
	MS:SetAttribute("HouseEnds", workspace:GetServerTimeNow() + DRILL_TIME)
	local mine = run
	task.delay(DRILL_TIME, function() if run == mine then startDrill() end end)
	nextFloor()
end

-- ===== kit =====
local chosen = {} -- plr -> loadout from L.Check
local bySide = {} -- plr -> {Attack = the last one picked for that side, Defense = ...}
-- Kept between games: Loadouts.Clean has the shape. The menu sends what changed; it's written a few seconds later and when they leave.
-- Only the changes are written, over what's stored, so a failed load can never wipe a save.
local okStore, store = pcall(function() return game:GetService("DataStoreService"):GetDataStore("Loadouts1") end)
local saved, edits, writing = {}, {}, {} -- plr -> everything kept / what isn't written yet / being written
local saveRemote = Instance.new("RemoteEvent"); saveRemote.Name = "SaveLoadout"; saveRemote.Parent = remotes
local savedCall = Instance.new("RemoteFunction"); savedCall.Name = "SavedLoadout"; savedCall.Parent = remotes
local function merge(into, new) for _, part in ipairs({"Last", "Ops", "Guns"}) do into[part] = into[part] or {}; for k, v in pairs(new[part]) do into[part][k] = v end end return into end
local function write(plr)
	while writing[plr] do task.wait(0.1) end
	local e = edits[plr]
	if not e or not okStore then return end
	edits[plr], writing[plr] = nil, true
	for try = 1, 3 do
		local ok, err = pcall(function() store:UpdateAsync("u" .. plr.UserId, function(old) return merge(type(old) == "table" and old or {}, e) end) end)
		if ok then break elseif try == 3 then warn("Loadout save failed", err) else task.wait(try) end
	end
	writing[plr] = nil
end
local function fetch(plr)
	local data
	if okStore then
		for try = 1, 2 do
			local ok, got = pcall(function() return store:GetAsync("u" .. plr.UserId) end)
			if ok then data = got; break elseif try == 2 then warn("Loadout load failed", got) else task.wait(1) end
		end
	end
	if not plr.Parent then return end
	saved[plr] = merge(L.Clean(data), edits[plr] or L.Clean())
	bySide[plr] = bySide[plr] or {}
	for _, side in ipairs(L.Sides) do if saved[plr].Last[side] and not bySide[plr][side] then bySide[plr][side] = L.Remember(saved[plr], side) end end
end
savedCall.OnServerInvoke = function(plr)
	for _ = 1, 100 do if saved[plr] or not plr.Parent then break end task.wait(0.1) end
	return saved[plr]
end
local heard = {}
saveRemote.OnServerEvent:Connect(function(plr, t)
	if heard[plr] and os.clock() - heard[plr] < 0.5 then return end
	heard[plr] = os.clock()
	local new = L.Clean(t)
	if not (next(new.Last) or next(new.Ops) or next(new.Guns)) then return end
	if saved[plr] then merge(saved[plr], new) end
	local waiting = edits[plr] ~= nil
	edits[plr] = merge(edits[plr] or {}, new)
	if not waiting then task.delay(6, write, plr) end -- (Roblox allows one write to the same save every 6 s)
end)
_G.SaveLoadouts = function(list) -- Travel, before it sends them to another server; comes back once they're written
	local left = #list
	for _, p in ipairs(list) do task.spawn(function() write(p); left -= 1 end) end
	while left > 0 do task.wait() end
end
game:BindToClose(function()
	for p in pairs(edits) do task.spawn(write, p) end
	while next(writing) do task.wait() end
end)
local inRound = {} -- plr -> loadout for this round of a match
local function kitOf(plr) if training() then return chosen[plr] end return inRound[plr] end
local function carry(plr, kit) -- what every script reads
	plr:SetAttribute("InRange",kit.Range or nil)
	plr:SetAttribute("TestSide", kit.Side); plr:SetAttribute("Operator", kit.Operator)
	for gun, on in pairs(kit.Attach) do plr:SetAttribute("Att_" .. gun, Attach.Pack(on)) end -- attachments and skins (Guns/Attachments), before the guns: they're made ready as soon as the next line arrives
	plr:SetAttribute("TestPrimary", kit.Primary); plr:SetAttribute("TestSecondary", kit.Secondary)
	plr:SetAttribute("Kit", table.concat(kit.Gadgets, ","))
end
local function hold(plr, on) -- kept still while the menu is up
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = on end
end
-- a gun that isn't in everyone's pack: the kept tool if there is one, otherwise a bare one. The gun you see is drawn on
-- each player's own screen (GunClient, OperatorClient), so the tool only has to say which gun it is.
local function gunTool(id)
	local kept = L.Tool[id] and ServerStorage:FindFirstChild(L.Tool[id])
	if kept then return kept:Clone() end
	local t = Instance.new("Tool"); t.Name = GunCfg.Guns[id].Name; t.CanBeDropped = false; t:SetAttribute("GunId", id)
	local h = Instance.new("Part"); h.Name = "Handle"; h.Size = Vector3.new(0.2, 0.2, 0.2); h.Transparency = 1
	h.CanCollide = false; h.CanQuery = false; h.CanTouch = false; h.Massless = true; h.Parent = t
	return t
end
-- hands out what was picked: the pack every character spawns with has the full kit in it
local function applyKit(plr, char)
	local kit = kitOf(plr)
	if not kit then return end
	local pack = plr:WaitForChild("Backpack", 5)
	if not pack or plr.Character ~= char then return end
	for i = 1, 20 do -- the pack fills a moment after the character appears
		if pack:FindFirstChildOfClass("Tool") then break end
		task.wait(0.05)
	end
	task.wait()
	if kitOf(plr) ~= kit or plr.Character ~= char then return end
	local op = L.ById[kit.Operator]
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and not char:GetAttribute("OperatorReady") then
		hum.MaxHealth, hum.Health = op.HP, op.HP
		char:SetAttribute("AbilityUses", op.Charges)
		char:SetAttribute("OperatorReady", op.Id)
	end
	local allowed, has = {[kit.Primary] = true, [kit.Secondary] = true}, {}
	for _, where in ipairs({pack, char}) do
		for _, t in ipairs(where:GetChildren()) do
			local gun = t:IsA("Tool") and t:GetAttribute("GunId")
			if gun and (not allowed[gun] or has[gun]) then t:Destroy()
			elseif gun then has[gun] = true
			elseif t:IsA("Tool") and t.Name == "Breach Charge" and not table.find(kit.Gadgets, "Breach") then t:Destroy() end
		end
	end
	for gun in pairs(allowed) do if not has[gun] then gunTool(gun).Parent = pack end end
	for _, where in ipairs({pack, char}) do
		for _, t in ipairs(where:GetChildren()) do if t:IsA("Tool") and allowed[t:GetAttribute("GunId")] then Attach.Mark(t, plr) end end
	end
	for g in pairs(L.GadgetInfo) do
		local n = training() and -1 or L.MatchCount[g] or Gd.INFO[g].count
		plr:SetAttribute(L.CountAttr(g), table.find(kit.Gadgets, g) and n or 0)
	end
end
local function place(plr, char)
	if not training() or room() then return end
	local map,kit = MatchMap.load(),chosen[plr]
	local at = map.attack
	if kit and kit.Range then
		at = {CFrame.new(600,0,0)}
	elseif kit and kit.Side=="Defense" then
		at = (map.sites[kit.Location] or map.sites[1]).defend
	elseif kit and map.spawns[kit.Location] then
		at = map.spawns[kit.Location].at
	end
	local cf = at[math.random(#at)]
	task.wait() -- let the engine finish its own spawn placement first
	if not char.Parent then return end
	char:PivotTo(cf * CFrame.new(0, 3.1, 0))
	remotes:WaitForChild("Match"):FireClient(plr, "Face", cf.LookVector) -- (as MatchServer does)
end
local function onCharacter(plr, char)
	char:WaitForChild("HumanoidRootPart", 10)
	if not plr:GetAttribute("InMenu") then place(plr, char); applyKit(plr, char)
	elseif chosen[plr] then place(plr, char); hold(plr, true)
	else plr.Character = nil; char:Destroy() end -- still on the menus: nobody stands about in somebody else's house
end
local function onPlayer(plr)
	if training() then plr:SetAttribute("InMenu", true) end
	task.spawn(fetch, plr)
	plr.CharacterAdded:Connect(function(char) onCharacter(plr, char) end)
	if plr.Character then task.spawn(onCharacter, plr, plr.Character) end
end

-- Siege lets attackers change operator until the preparation phase is nearly over. Their body is still waiting out of sight then
local function canSwap(plr)
	local char = plr.Character
	return plr:GetAttribute("DroneLock") == true and char ~= nil and char:GetAttribute("Reserve") == true and (MS:GetAttribute("TimeLeft") or 0) > 6
end
local function refit(plr) -- everything out of their hands and pack, and the new operator's kit in
	local char, pack = plr.Character, plr:FindFirstChild("Backpack")
	if not pack then return end
	for _, where in ipairs({pack, char}) do for _, t in ipairs(where:GetChildren()) do if t:IsA("Tool") then t:Destroy() end end end
	for _, t in ipairs(game:GetService("StarterPack"):GetChildren()) do t:Clone().Parent = pack end
	char:SetAttribute("OperatorReady", nil)
	task.spawn(applyKit, plr, char)
end
-- ===== the menu =====
local lastAsk = {}
remote.OnServerEvent:Connect(function(plr, what, choice)
	if lastAsk[plr] and os.clock() - lastAsk[plr] < 0.3 then return end
	lastAsk[plr] = os.clock()
	if not training() then
		local swap = MS:GetAttribute("Phase") == "Prep" and canSwap(plr) -- an attacker changing their mind while the drones are out
		local kit = what == "Pick" and (MS:GetAttribute("Phase") == "Pick" or swap) and L.Check(choice)
		if kit and kit.Side == plr:GetAttribute("MatchRole") and not L.Banned(kit.Operator) then
			bySide[plr] = bySide[plr] or {}; bySide[plr][kit.Side] = kit
			if swap then inRound[plr] = kit; carry(plr, kit); refit(plr) end
			-- Share the validated choice only with teammates during selection.
			for _, mate in ipairs(Players:GetPlayers()) do
				if mate:GetAttribute("MatchRole") == kit.Side then
					remotes.MatchPick:FireClient(mate, plr, kit.Operator, kit.Primary, kit.Secondary, kit.Gadgets)
				end
			end
		end
		return
	end
	if room() then return end
	if what == "Practice" then -- Clear House, but somebody else is here: a server of their own
		if #Players:GetPlayers() < 2 or not Travel.can() or plr:GetAttribute("Travelling") or plr:GetAttribute("Queue") then return end
		local message = choice==true and "Opening the shooting range" or "Opening your own house"
		Travel.note(plr, message)
		local id = Travel.reserve({kind = "House", range = choice==true})
		if id then Travel.send({plr}, {reserved = id}, message) else Travel.note(plr, "Couldn't open one. Try again in a moment.") end
	elseif what == "Open" then
		if plr:GetAttribute("InMenu") then return end
		plr:SetAttribute("InMenu", true); hold(plr, true)
	elseif what == "Close" then -- back without changing anything (only once you've been in)
		if not chosen[plr] or not plr:GetAttribute("InMenu") then return end
		plr:SetAttribute("InMenu", nil); hold(plr, false)
	elseif what == "Deploy" then
		local kit = L.Check(choice)
		if not kit or not plr:GetAttribute("InMenu") then return end
		kit.Range = choice.Range==true
		kit.Location = type(choice.Location)=="number" and table.find({1,2,3,4},choice.Location) or 1
		if rangeActive ~= kit.Range then clearTargets(); rangeActive = kit.Range end
		chosen[plr] = kit
		bySide[plr] = bySide[plr] or {}; bySide[plr][kit.Side] = kit
		carry(plr, kit)
		plr:SetAttribute("InMenu", nil)
		if floorNo == 0 and #targets==0 then startDrill() end
		plr:LoadCharacter()
	end
end)

while not _G.MechRange do task.wait(0.1) end -- MechanicsServer has set up the range
local function matchKit(plr, side) -- MatchServer, at the start of each round
	local last, mine = chosen[plr] or {}, bySide[plr] or {}
	if mine[side] and L.Banned(mine[side].Operator) then mine[side] = nil end -- (then they go in as a Recruit)
	inRound[plr] = mine[side] or L.Check({Side = side, Primary = last.Primary, Secondary = last.Secondary, Attach = last.Attach}) -- never picked for this side: the first two gadgets
	carry(plr, inRound[plr])
end
local kind = Travel.here().kind
if kind == "House" then
	MS:SetAttribute("RangeArrival", Travel.here().range==true)
	MS:SetAttribute("Practice", true)
end
_G.TestGround = {restart = startDrill, matchKit = matchKit}
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p) chosen[p], lastAsk[p], bySide[p], inRound[p] = nil, nil, nil, nil; write(p); saved[p], heard[p] = nil, nil end)

-- a live match takes over the map and the players; the testing ground comes back when it ends
MS:GetAttributeChangedSignal("Room"):Connect(function()
	if not training() then return end
	clearTargets()
	if room() then for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("InMenu", true) end
	elseif next(chosen) then startDrill() end
end)
MS:GetAttributeChangedSignal("Mode"):Connect(function()
	if training() then
		for _, p in ipairs(Players:GetPlayers()) do
			local kit = chosen[p]
			if room() then p:SetAttribute("InMenu", true)
			elseif kit then carry(p, kit) else p:SetAttribute("TestSide", nil); p:SetAttribute("InMenu", true) end -- (nil: joined during the match)
		end
		table.clear(inRound)
		startDrill()
	else
		clearTargets()
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("InMenu") then p:SetAttribute("InMenu", nil); hold(p, false) end
		end
	end
end)

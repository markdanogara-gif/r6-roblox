-- The testing ground: Testing map 1 played like a clear-the-house drill, apart from live bomb matches (MatchServer).
-- You start on the selection menu (TestMenu: side, operator, loadout) and only enter once you deploy. The house
-- then has to be cleared of targets, one floor at a time; when it's empty the drill starts again.
-- The drill only runs while MatchState.Mode is "Training" and this isn't a server for matches (MatchState.Room). A match closes the
-- menu. Before each round it opens again for the side you're on (Phase "Pick", TestMenu sends "Pick"), then MatchServer asks for
-- everyone's kit here (matchKit): what they last picked for that side, with a limited number of each.
-- Player attributes: InMenu, TestSide, Operator, TestPrimary, TestSecondary, Kit ("Frag,Claymore"), Att_<gun> ("Holo,FlashHider,VGrip,None"). Drill state: MatchState HouseFloor /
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
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remote = Instance.new("RemoteEvent"); remote.Name = "TestMenu"; remote.Parent = remotes

local DRILL_TIME = 60 * 60 -- seconds; starts again when it runs out
local AGAIN = 6            -- seconds between clearing the house and the next run
-- {x, z, way it faces in degrees}: 0 = towards the back of the house (-Z)
local FLOORS = {
	{name = "FIRST FLOOR", y = 0, spots = {{-13, -23, 200}, {-4, -23, 150}, {-5, -36, 180}, {-13, -37, 210}, {4, -37, 190}, {13, -36, 160}, {12, -23, 100}}},
	{name = "SECOND FLOOR", y = 10, spots = {{12, -36, 200}, {3, -37, 230}, {4, -23, 270}, {-4, -24, 260}, {-13, -23, 300}, {-11, -36, 200}}},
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
local startDrill
local function nextFloor()
	floorNo += 1
	local f = FLOORS[floorNo]
	local mine = run
	if not f then
		MS:SetAttribute("HouseFloor", "CLEAR")
		task.delay(AGAIN, function() if run == mine then startDrill() end end)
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
	MS:SetAttribute("HouseEnds", workspace:GetServerTimeNow() + DRILL_TIME)
	local mine = run
	task.delay(DRILL_TIME, function() if run == mine then startDrill() end end)
	nextFloor()
end

-- ===== kit =====
local chosen = {} -- plr -> loadout from L.Check
local bySide = {} -- plr -> {Attack = the last one picked for that side, Defense = ...}
local inRound = {} -- plr -> loadout for this round of a match
local function kitOf(plr) if training() then return chosen[plr] end return inRound[plr] end
local function carry(plr, kit) -- what every script reads
	plr:SetAttribute("TestSide", kit.Side); plr:SetAttribute("Operator", kit.Operator)
	plr:SetAttribute("TestPrimary", kit.Primary); plr:SetAttribute("TestSecondary", kit.Secondary)
	for gun, on in pairs(kit.Attach) do plr:SetAttribute("Att_" .. gun, Attach.Pack(on)) end -- attachments (Guns/Attachments)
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
		char:SetAttribute("OperatorMove", op.Move)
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
local function onCharacter(plr, char)
	char:WaitForChild("HumanoidRootPart", 10)
	if not plr:GetAttribute("InMenu") then applyKit(plr, char)
	elseif chosen[plr] then hold(plr, true)
	else plr.Character = nil; char:Destroy() end -- still on the menus: nobody stands about in somebody else's house
end
local function onPlayer(plr)
	if training() then plr:SetAttribute("InMenu", true) end
	plr.CharacterAdded:Connect(function(char) onCharacter(plr, char) end)
	if plr.Character then task.spawn(onCharacter, plr, plr.Character) end
end

-- ===== the menu =====
local lastAsk = {}
remote.OnServerEvent:Connect(function(plr, what, choice)
	if lastAsk[plr] and os.clock() - lastAsk[plr] < 0.3 then return end
	lastAsk[plr] = os.clock()
	if not training() then
		local kit = what == "Pick" and MS:GetAttribute("Phase") == "Pick" and L.Check(choice)
		if kit and kit.Side == plr:GetAttribute("MatchRole") then
			bySide[plr] = bySide[plr] or {}; bySide[plr][kit.Side] = kit
		end
		return
	end
	if room() then return end
	if what == "Practice" then -- Clear House, but somebody else is here: a server of their own
		if #Players:GetPlayers() < 2 or not Travel.can() or plr:GetAttribute("Travelling") or plr:GetAttribute("Queue") then return end
		Travel.note(plr, "Opening your own house")
		local id = Travel.reserve({kind = "House"})
		if id then Travel.send({plr}, {reserved = id}, "Opening your own house") else Travel.note(plr, "Couldn't open one. Try again in a moment.") end
	elseif what == "Open" then
		if plr:GetAttribute("InMenu") then return end
		plr:SetAttribute("InMenu", true); hold(plr, true)
	elseif what == "Close" then -- back without changing anything (only once you've been in)
		if not chosen[plr] or not plr:GetAttribute("InMenu") then return end
		plr:SetAttribute("InMenu", nil); hold(plr, false)
	elseif what == "Deploy" then
		local kit = L.Check(choice)
		if not kit or not plr:GetAttribute("InMenu") then return end
		chosen[plr] = kit
		bySide[plr] = bySide[plr] or {}; bySide[plr][kit.Side] = kit
		carry(plr, kit)
		plr:SetAttribute("InMenu", nil)
		if floorNo == 0 then startDrill() end
		plr:LoadCharacter()
	end
end)

while not _G.MechRange do task.wait(0.1) end -- MechanicsServer has set up the range
local function matchKit(plr, side) -- MatchServer, at the start of each round
	local last, mine = chosen[plr] or {}, bySide[plr] or {}
	inRound[plr] = mine[side] or L.Check({Side = side, Primary = last.Primary, Secondary = last.Secondary, Attach = last.Attach}) -- never picked for this side: the first two gadgets
	carry(plr, inRound[plr])
end
if Travel.here().kind == "House" then MS:SetAttribute("Practice", true) end -- straight to the loadout menu (MainMenu)
_G.TestGround = {restart = startDrill, matchKit = matchKit} -- the Reset pedestal starts the drill again too
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p) chosen[p], lastAsk[p], bySide[p], inRound[p] = nil, nil, nil, nil end)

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

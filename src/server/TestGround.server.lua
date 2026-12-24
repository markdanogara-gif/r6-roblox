-- The testing ground: Testing map 1 played like a clear-the-house drill, apart from live bomb matches (MatchServer).
-- You start on the selection menu (TestMenu: side, operator, loadout) and only enter once you deploy. The house
-- then has to be cleared of targets, one floor at a time; when it's empty the drill starts again.
-- Only runs while MatchState.Mode is "Training"; a match closes the menu and hands everyone the full kit as before.
-- Player attributes: InMenu, TestSide, Operator, TestSecondary, Kit ("Frag,Claymore"). Drill state: MatchState HouseFloor /
-- HouseLeft / HouseTotal / HouseEnds. Targets are tagged HouseTarget (TestGroundClient draws their markers).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local L = require(RS:WaitForChild("Loadouts"))
local remotes = RS:WaitForChild("MechRemotes")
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
			for _, p in ipairs(d:GetChildren()) do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.Color = Color3.fromRGB(120, 40, 40); p.CanCollide = false end
			end
			task.delay(1.5, function() d:Destroy() end)
			left -= 1
			MS:SetAttribute("HouseLeft", left)
			if left == 0 then nextFloor() end
		end)
	end
end
function startDrill()
	clearTargets()
	if not training() then return end
	MS:SetAttribute("HouseEnds", workspace:GetServerTimeNow() + DRILL_TIME)
	local mine = run
	task.delay(DRILL_TIME, function() if run == mine then startDrill() end end)
	nextFloor()
end

-- ===== kit =====
local chosen = {} -- plr -> loadout from L.Check
local function hold(plr, on) -- kept still while the menu is up
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = on end
end
-- hands out what was picked: the pack every character spawns with has the full kit in it
local function applyKit(plr, char)
	local kit = chosen[plr]
	if not kit or not training() then return end
	local pack = plr:WaitForChild("Backpack", 5)
	if not pack or plr.Character ~= char then return end
	for i = 1, 20 do -- the pack fills a moment after the character appears
		if pack:FindFirstChildOfClass("Tool") then break end
		task.wait(0.05)
	end
	task.wait()
	if chosen[plr] ~= kit or not training() or plr.Character ~= char then return end
	local allowed = {[kit.Primary] = true, [kit.Secondary] = true}
	for _, where in ipairs({pack, char}) do
		for _, t in ipairs(where:GetChildren()) do
			local gun = t:IsA("Tool") and t:GetAttribute("GunId")
			if gun and not allowed[gun] then t:Destroy()
			elseif t:IsA("Tool") and t.Name == "Breach Charge" and not table.find(kit.Gadgets, "Breach") then t:Destroy() end
		end
	end
	local extra = L.Tool[kit.Secondary] and ServerStorage:FindFirstChild(L.Tool[kit.Secondary])
	if extra then extra:Clone().Parent = pack end
	for g in pairs(L.GadgetInfo) do plr:SetAttribute(L.CountAttr(g), table.find(kit.Gadgets, g) and -1 or 0) end
end
local function onCharacter(plr, char)
	char:WaitForChild("HumanoidRootPart", 10)
	if plr:GetAttribute("InMenu") then hold(plr, true) else applyKit(plr, char) end
end
local function onPlayer(plr)
	if training() then plr:SetAttribute("InMenu", true) end
	plr.CharacterAdded:Connect(function(char) onCharacter(plr, char) end)
	if plr.Character then task.spawn(onCharacter, plr, plr.Character) end
end

-- ===== the menu =====
local lastAsk = {}
remote.OnServerEvent:Connect(function(plr, what, choice)
	if not training() then return end
	if lastAsk[plr] and os.clock() - lastAsk[plr] < 0.3 then return end
	lastAsk[plr] = os.clock()
	if what == "Open" then
		if plr:GetAttribute("InMenu") then return end
		plr:SetAttribute("InMenu", true); hold(plr, true)
	elseif what == "Close" then -- back without changing anything (only once you've been in)
		if not chosen[plr] or not plr:GetAttribute("InMenu") then return end
		plr:SetAttribute("InMenu", nil); hold(plr, false)
	elseif what == "Deploy" then
		local kit = L.Check(choice)
		if not kit or not plr:GetAttribute("InMenu") then return end
		if L.Tool[kit.Secondary] and not ServerStorage:FindFirstChild(L.Tool[kit.Secondary]) then kit.Secondary = L.Secondary[1] end
		chosen[plr] = kit
		plr:SetAttribute("TestSide", kit.Side); plr:SetAttribute("Operator", kit.Operator)
		plr:SetAttribute("TestSecondary", kit.Secondary)
		plr:SetAttribute("Kit", table.concat(kit.Gadgets, ","))
		plr:SetAttribute("InMenu", nil)
		if floorNo == 0 then startDrill() end
		plr:LoadCharacter()
	end
end)

while not _G.MechRange do task.wait(0.1) end -- MechanicsServer has set up the range
_G.TestGround = {restart = startDrill} -- the Reset pedestal starts the drill again too
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p) chosen[p], lastAsk[p] = nil, nil end)

-- a live match takes over the map and the players; the testing ground comes back when it ends
MS:GetAttributeChangedSignal("Mode"):Connect(function()
	if training() then
		for _, p in ipairs(Players:GetPlayers()) do
			local kit = chosen[p]
			if kit then p:SetAttribute("Kit", table.concat(kit.Gadgets, ","))
			else p:SetAttribute("InMenu", true) end -- joined during the match
		end
		startDrill()
	else
		clearTargets()
		for _, p in ipairs(Players:GetPlayers()) do
			p:SetAttribute("InMenu", nil); hold(p, false)
			p:SetAttribute("Kit", nil)
			for g in pairs(L.GadgetInfo) do -- the match kit isn't counted by these (frags and flashbangs are)
				local a = L.CountAttr(g)
				if a:sub(1, 4) == "Has_" then p:SetAttribute(a, nil) end
			end
		end
	end
end)

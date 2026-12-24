-- Loadout + weapon switching (replaces Roblox's default backpack bar):
--   Primary (1) = assault rifle, Secondary (2) = SMG 11 (or what was picked on the selection menu), mouse wheel cycles between the two guns.
--   Breach (3) = take out the breach charge; once one is placed, Breach (3) or Detonate (4) blows it.
-- Keys come from the Binds module, so they follow the Settings > Controls rebinds.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Binds = require(RS:WaitForChild("Binds"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer

task.spawn(function() -- the core GUI may not be ready the first time
	for _ = 1, 20 do
		if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end) then break end
		task.wait(0.5)
	end
end)

local GUNS = {"Ridgeback", "Hornet"}
local MatchState = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local function pickedGuns() -- the testing ground's loadout; matches always use the standard pair
	GUNS[2] = MatchState:GetAttribute("Mode") ~= "Match" and plr:GetAttribute("TestSecondary") or "Hornet"
end
pickedGuns()
plr:GetAttributeChangedSignal("TestSecondary"):Connect(pickedGuns)
MatchState:GetAttributeChangedSignal("Mode"):Connect(pickedGuns)
local CHARGE = "Breach Charge"
local function findTool(match)
	for _, where in ipairs({plr.Character, plr:FindFirstChild("Backpack")}) do
		if where then
			for _, t in ipairs(where:GetChildren()) do
				if t:IsA("Tool") and match(t) then return t end
			end
		end
	end
end
local function gunTool(id) return findTool(function(t) return t:GetAttribute("GunId") == id end) end
local function equip(t)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not t or not hum or hum.Health <= 0 or t.Parent == char then return end
	hum:EquipTool(t)
end
local function currentGun()
	local t = plr.Character and plr.Character:FindFirstChildOfClass("Tool")
	local id = t and t:GetAttribute("GunId")
	for i, g in ipairs(GUNS) do if g == id then return i end end
end
local function blocked() return _G.MechMenuOpen == true or plr:GetAttribute("MatchFrozen") == true or plr:GetAttribute("MatchBusy") == true end
plr:GetAttributeChangedSignal("MatchFrozen"):Connect(function() -- prep phase over: rifle out
	if not plr:GetAttribute("MatchFrozen") and plr:GetAttribute("MatchRole") then equip(gunTool(GUNS[1])) end
end)
task.spawn(function() -- defenders aren't held in prep: rifle out as soon as the round starts
	remotes:WaitForChild("Match").OnClientEvent:Connect(function(what)
		if what ~= "RoundStart" or plr:GetAttribute("MatchRole") ~= "Defense" then return end
		task.wait(0.3)
		if not currentGun() then equip(gunTool(GUNS[1])) end
	end)
end)
plr.CharacterAdded:Connect(function(char) -- into the testing ground: rifle out
	if MatchState:GetAttribute("Mode") == "Match" then return end
	for _ = 1, 30 do
		task.wait(0.1)
		if plr.Character ~= char or plr:GetAttribute("InMenu") or MatchState:GetAttribute("Mode") == "Match" then return end
		if gunTool(GUNS[1]) and gunTool(GUNS[2]) then break end
	end
	if plr:GetAttribute("TestSide") and not currentGun() then equip(gunTool(GUNS[1])) end
end)
local Sfx = require(RS:WaitForChild("Sfx"))
local function detonate()
	Sfx.Play("BreachClick", plr.Character and plr.Character:FindFirstChild("Head")) -- the blast itself comes from the server
	remotes.Detonate:FireServer()
end

UIS.InputBegan:Connect(function(i, gp)
	if gp or blocked() then return end
	if Binds.is(i, "Primary") then equip(gunTool(GUNS[1]))
	elseif Binds.is(i, "Secondary") then equip(gunTool(GUNS[2]))
	elseif Binds.is(i, "Breach") then
		if plr:GetAttribute("ChargePlanted") then detonate()
		else equip(findTool(function(t) return t.Name == CHARGE end)) end
	elseif Binds.is(i, "Detonate") then
		if plr:GetAttribute("ChargePlanted") then detonate() end
	end
end)
UIS.InputChanged:Connect(function(i, gp)
	if gp or blocked() or i.UserInputType ~= Enum.UserInputType.MouseWheel then return end
	local cur = currentGun() or 0
	local n = #GUNS
	local nxt = (i.Position.Z < 0) and (cur % n) + 1 or ((cur - 2) % n) + 1
	if cur == 0 then nxt = 1 end
	equip(gunTool(GUNS[nxt]))
end)

-- Loadout + weapon switching (replaces Roblox's default backpack bar):
--   Primary (1) and Secondary (2) = what was picked on the selection menu, mouse wheel cycles between the two guns.
--   The breach charge's key (3) takes it out; once one is placed, the same key or Detonate (4) blows it. A thrown nitro
--   cell goes off the same way. Other gadgets: GadgetClient (placed) and GrenadeClient (thrown).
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
		if pcall(function() for _, c in ipairs({"Backpack", "Health"}) do StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType[c], false) end end) then break end
		task.wait(0.5)
	end
end)

local L = require(RS:WaitForChild("Loadouts"))
local GUNS = {"Ridgeback", "Hornet"}
local MatchState = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local function pickedGuns() -- what was picked on the selection menu
	GUNS[1] = plr:GetAttribute("TestPrimary") or "Ridgeback"
	GUNS[2] = plr:GetAttribute("TestSecondary") or "Hornet"
end
pickedGuns()
for _, a in ipairs({"TestPrimary", "TestSecondary"}) do plr:GetAttributeChangedSignal(a):Connect(pickedGuns) end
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
	if not t or not hum or hum.Health <= 0 or t.Parent == char or _G.GunFlipping then return end
	hum:EquipTool(t)
end
local function currentGun()
	local t = plr.Character and plr.Character:FindFirstChildOfClass("Tool")
	local id = t and t:GetAttribute("GunId")
	for i, g in ipairs(GUNS) do if g == id then return i end end
end
local function blocked() return _G.MechMenuOpen == true or _G.GadgetBusy == true or plr:GetAttribute("MatchFrozen") == true or plr:GetAttribute("MatchBusy") == true end
plr:GetAttributeChangedSignal("MatchFrozen"):Connect(function() -- prep phase over: rifle out
	if not plr:GetAttribute("MatchFrozen") and plr:GetAttribute("MatchRole") then equip(gunTool(GUNS[1])) end
end)
plr:GetAttributeChangedSignal("Downed"):Connect(function() -- back up: rifle out
	if plr:GetAttribute("Downed") or not plr:GetAttribute("MatchRole") then return end
	task.wait(0.5)
	if not blocked() and not currentGun() then equip(gunTool(GUNS[1])) end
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
local function alive() local h = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid"); return h ~= nil and h.Health > 0 end
local function detonate()
	if not alive() then return end
	Sfx.Play("BreachClick", plr.Character and plr.Character:FindFirstChild("Head")) -- the blast itself comes from the server
	remotes.Detonate:FireServer()
end
local function setOffC4() -- a nitro cell you've thrown (GadgetServer); with none out, its key throws one (GrenadeClient)
	if not plr:GetAttribute("C4Planted") or not alive() then return end
	Sfx.Play("BreachClick", plr.Character and plr.Character:FindFirstChild("Head"))
	remotes:WaitForChild("Gadget"):FireServer("C4")
end

UIS.InputBegan:Connect(function(i, gp)
	if Binds.blocked(i, gp) or blocked() then return end
	if Binds.is(i, "Swap") then equip(gunTool(GUNS[currentGun() == 1 and 2 or 1]))
	elseif Binds.is(i, "Primary") then equip(gunTool(GUNS[1]))
	elseif Binds.is(i, "Secondary") then equip(gunTool(GUNS[2]))
	elseif L.BindFor(plr, "Breach") and Binds.is(i, L.BindFor(plr, "Breach")) then
		if plr:GetAttribute("ChargePlanted") then detonate()
		elseif plr:GetAttribute("Has_Breach") == 0 then if _G.GadgetNote then _G.GadgetNote("NONE LEFT") end
		else equip(findTool(function(t) return t.Name == CHARGE end)) end
	elseif L.BindFor(plr, "C4") and Binds.is(i, L.BindFor(plr, "C4")) then
		setOffC4()
	elseif Binds.is(i, "Detonate") then
		if plr:GetAttribute("ChargePlanted") then detonate() else setOffC4() end
	end
end)
UIS.InputChanged:Connect(function(i, gp)
	if gp or blocked() or i.UserInputType ~= Enum.UserInputType.MouseWheel or Binds.look("MouseScroll")==0 then return end
	local cur = currentGun() or 0
	local n = #GUNS
	local nxt = (i.Position.Z < 0) and (cur % n) + 1 or ((cur - 2) % n) + 1
	if cur == 0 then nxt = 1 end
	equip(gunTool(GUNS[nxt]))
end)

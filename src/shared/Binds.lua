-- Rebindable controls. Every script asks this module instead of checking keys directly.
-- A binding is a KeyCode name ("R", "LeftShift", "Three") or a mouse button UserInputType name
-- ("MouseButton1/2/3"). Player attribute "Bind_<Action>" overrides the default; the Settings menu
-- sets it and the server saves it with the other settings (DataStore, once the place is published).
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")

local B = {}
B.List = { -- action, label, default (shown in Settings in this order)
	{"Fire", "Fire / set up gadget (hold)", "MouseButton1"},
	{"Aim", "Aim down sights", "MouseButton2"},
	{"Reload", "Reload", "R"},
	{"Ability", "Operator ability", "MouseButton3"},
	{"FireMode", "Fire mode", "B"},
	{"Inspect", "Inspect weapon", "I"},
	{"Primary", "Primary weapon", "One"},
	{"Secondary", "Secondary weapon", "Two"},
	{"Breach", "Placed gadget (take out / detonate)", "Three"},
	{"Detonate", "Detonate", "Four"},
	{"Grenade", "Grenade (hold, release) / scan", "X"},
	{"Flash", "Flashbang / second gadget", "G"},
	{"Interact", "Interact (hold)", "F"},
	{"LeanLeft", "Lean left", "Q"},
	{"LeanRight", "Lean right", "E"},
	{"Crouch", "Crouch", "C"},
	{"Prone", "Prone", "LeftControl"},
	{"Melee", "Melee", "V"},
	{"Sprint", "Sprint (tap) / drone boost (hold)", "LeftShift"},
	{"SlowWalk", "Slow walk (hold)", "LeftAlt"},
	{"Vault", "Vault / rappel (hold) / drone hop", "Space"},
	{"Ping", "Ping", "Z"},
	{"Message", "Quick messages (hold)", "H"},
	{"DropDefuser", "Put the defuser down", "Eight"},
	{"Drone", "Cameras / drones", "Five"},
	{"DroneThrow", "Throw a drone (attackers)", "Six"},
	{"Cursor", "Free cursor", "M"},
	{"TestMenu", "Switch operator (Clear House, Shooting Range, attackers' preparation)", "Seven"},
	{"TargetPing", "Show / hide target markers (testing ground)", "Tab"},
	{"Settings", "Settings menu", "P"},
}
B.Default = {}
for _, e in ipairs(B.List) do B.Default[e[1]] = e[3] end

local function plr() return Players.LocalPlayer end
function B.get(action)
	if action == "Place" then action = "Fire" end -- keyboard and mouse keep the fire binding
	local p = plr()
	local v = p and p:GetAttribute("Bind_" .. action)
	return (type(v) == "string" and v ~= "") and v or B.Default[action]
end
-- One physical button per row. Shared actions stay together when a row moves.
B.PadList = {
	{"Fire", "Fire", "ButtonR2"},
	{"Aim", "Aim down sights", "ButtonL2"},
	{"Ability", "Operator ability / Recruit's second gadget", "ButtonR1"},
	{"Gadget", "Secondary gadget / detonate", "ButtonL1"},
	{"Swap", "Switch weapon / scan on cameras", "ButtonY"},
	{"Interact", "Tap reload / hold interact or place gadget", "ButtonX"},
	{"Vault", "Vault / rappel / drone hop", "ButtonA"},
	{"Crouch", "Tap crouch / hold prone / exit camera", "ButtonB"},
	{"Sprint", "Sprint / aim + lean left / drone boost", "ButtonL3"},
	{"Melee", "Melee / aim + lean right", "ButtonR3"},
	{"Ping", "Tap ping / hold scoreboard", "DPadUp"},
	{"Drone", "Open or close observation tools", "DPadDown"},
	{"DroneThrow", "Deploy drone / next camera", "DPadRight"},
	{"FireMode", "Tap fire mode / hold settings / previous camera", "DPadLeft"},
}
B.PadDefault, B.PadButtons = {}, {}
for _, row in ipairs(B.PadList) do
	B.PadDefault[row[1]] = row[3]
	B.PadButtons[row[3]] = true
end
local aliases = {Place="Interact", Reload="Interact", LeanLeft="Sprint", LeanRight="Melee", Prone="Crouch",
	Primary="Swap", Secondary="Swap", Settings="FireMode", Scoreboard="Ping", Detonate="Gadget",
	Scan="Swap", PreviousView="FireMode", NextView="DroneThrow", ExitView="Crouch"}
local function slot(action)
	if action == "Grenade" or action == "Flash" or action == "Breach" then
		local L = require(script.Parent.Loadouts) -- a Recruit's second gadget is where the others have their ability
		local kit = L.Kit(plr())
		if kit[2] and L.Keys(kit)[kit[2]] == action then return "Ability" end
		return "Gadget"
	end
	return aliases[action] or action
end
function B.pad(action)
	local id = slot(action)
	if not B.PadDefault[id] then return nil end
	if id == "Fire" then return "ButtonR2" end
	if plr():GetAttribute("Pad_" .. id) == "ButtonR2" then return B.PadDefault[id] end
	local key = plr():GetAttribute("Pad_" .. id)
	return B.PadButtons[key] and key or B.PadDefault[id]
end
function B.padCode(action)
	local name = B.pad(action)
	return name and Enum.KeyCode[name]
end
function B.gamepad(input)
	return input ~= nil and (input.UserInputType == Enum.UserInputType.Gamepad1
		or (input.UserInputType == Enum.UserInputType.Keyboard and B.PadButtons[input.KeyCode.Name] == true))
end
function B.usingPad()
	return UIS.PreferredInput == Enum.PreferredInput.Gamepad
end
local gui = game:GetService("GuiService")
function B.blocked(input, processed)
	if not B.gamepad(input) then return processed end
	-- Roblox also processes A for jumping and the stick clicks for its camera.
	return gui.MenuIsOpen or UIS:GetFocusedTextBox() ~= nil or gui.SelectedObject ~= nil
		or (_G.MechMenuOpen and not _G.CamsOpen) or B.capturing
end
local pressed = {}
function B.padDown(action)
	local code = B.padCode(action)
	return code ~= nil and (pressed[code] == true or (UIS.GamepadEnabled and UIS:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, code)))
end
local sticks = {}
if game:GetService("RunService"):IsClient() then
	UIS.InputBegan:Connect(function(i)
		if B.gamepad(i) then pressed[i.KeyCode] = true end
	end)
	UIS.InputChanged:Connect(function(i)
		if B.gamepad(i) and (i.KeyCode == Enum.KeyCode.Thumbstick1 or i.KeyCode == Enum.KeyCode.Thumbstick2) then
			local v = Vector2.new(i.Position.X, i.Position.Y)
			sticks[i.KeyCode] = (i.KeyCode == Enum.KeyCode.Thumbstick2 or v.Magnitude > 0.15) and v or Vector2.zero
		end
	end)
	UIS.InputEnded:Connect(function(i) if B.gamepad(i) then sticks[i.KeyCode], pressed[i.KeyCode] = nil, nil end end)
	UIS.GamepadDisconnected:Connect(function() table.clear(sticks); table.clear(pressed) end)
	UIS.WindowFocusReleased:Connect(function() table.clear(sticks); table.clear(pressed) end)
end
function B.stick(right)
	return sticks[right and Enum.KeyCode.Thumbstick2 or Enum.KeyCode.Thumbstick1] or Vector2.zero
end
function B.forward()
	return UIS:IsKeyDown(Enum.KeyCode.W) or B.stick().Y > 0.45
end
-- Each press resolves exactly once. Cancelled inputs never count as taps.
B.Board = Instance.new("BindableEvent")
B.HoldTime = 0.32
function B.tapHold(input, tap, hold, release)
	local done, held = false, false
	local conn
	conn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
		local state = input.UserInputState
		if state ~= Enum.UserInputState.End and state ~= Enum.UserInputState.Cancel then return end
		conn:Disconnect()
		done = true
		if held then
			if release then release() end
		elseif state == Enum.UserInputState.End and not B.blocked(input) then tap() end
	end)
	task.delay(B.HoldTime, function()
		if done or B.blocked(input) then return end
		held = true
		hold()
	end)
end
-- does this InputObject trigger the action?
function B.is(input, action)
	if _G.AbilityHeld and input.KeyCode==Enum.KeyCode.ButtonX and input.UserInputState==Enum.UserInputState.Begin then return false end
	if not action then return false end
	if B.gamepad(input) then
		if input.KeyCode ~= B.padCode(action) then return false end
		if input.UserInputState == Enum.UserInputState.Begin then
			if B.blocked(input) then return false end
			if _G.CamsOpen and not (action == "Drone" or action == "ExitView" or action == "PreviousView"
				or action == "NextView" or action == "Scan" or action == "Ping" or action == "Ability") then return false end
		end
		if action == "LeanLeft" or action == "LeanRight" then return B.down("Aim") end
		if action == "Sprint" or action == "Melee" then return not B.down("Aim") end
		return action ~= "Primary" and action ~= "Secondary"
	end
	local b = B.get(action)
	if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name == b end
	return input.UserInputType.Name == b
end
-- is the action's key/button held right now?
function B.down(action)
	if not B.capturing and B.padDown(action) then return true end
	return B.keyboardDown(action)
end
function B.keyboardDown(action)
	if UIS:GetFocusedTextBox() then return false end
	local b = B.get(action)
	if b:sub(1, 11) == "MouseButton" then
		local ok, t = pcall(function() return Enum.UserInputType[b] end)
		return ok and UIS:IsMouseButtonPressed(t)
	end
	local ok, k = pcall(function() return Enum.KeyCode[b] end)
	return ok and UIS:IsKeyDown(k)
end
function B.keyCode(action) -- KeyCode or nil for mouse buttons
	local ok, k = pcall(function() return Enum.KeyCode[B.get(action)] end)
	return ok and k or nil
end
local SHORT = {MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB", LeftShift = "SHIFT", RightShift = "RSHIFT",
	LeftControl = "CTRL", RightControl = "RCTRL", LeftAlt = "ALT", RightAlt = "RALT", Space = "SPACE",
	One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
	-- long key names, kept short enough for the HUD's key badges
	Return = "ENTER", Backspace = "BKSP", CapsLock = "CAPS", PageUp = "PGUP", PageDown = "PGDN", Insert = "INS", Delete = "DEL",
	LeftBracket = "[", RightBracket = "]", BackSlash = "\\", Slash = "/", Comma = ",", Period = ".", Semicolon = ";", Quote = "'",
	Minus = "-", Equals = "=", Backquote = "`"}
local padNames = {ButtonA="A", ButtonB="B", ButtonX="X", ButtonY="Y", ButtonL1="LB", ButtonR1="RB",
	ButtonL2="LT", ButtonR2="RT", ButtonL3="LS", ButtonR3="RS", DPadUp="↑", DPadDown="↓", DPadLeft="←", DPadRight="→"}
function B.padLabel(action)
	local key = B.pad(action)
	if not key then return nil end
	if UIS:GetStringForKeyCode(Enum.KeyCode.ButtonA) ~= "ButtonCross" then return padNames[key] end
	local native = UIS:GetStringForKeyCode(Enum.KeyCode[key])
	return ({ButtonCross="×", ButtonCircle="○", ButtonSquare="□", ButtonTriangle="△",
		ButtonL1="L1", ButtonR1="R1", ButtonL2="L2", ButtonR2="R2", ButtonL3="L3", ButtonR3="R3"})[native]
		or padNames[key]
end
function B.label(action, keyboard)
	if not keyboard and B.usingPad() then
		local pad = B.padLabel(action)
		if pad then return pad end
	end
	local b = B.get(action)
	return SHORT[b] or b:gsub("^Keypad", "KP"):upper():sub(1, 6)
end
-- valid binding name? (server uses this to validate saved binds)
function B.valid(name)
	if name == "T" or type(name) ~= "string" or #name > 24 or B.PadButtons[name] then return false end
	if name == "MouseButton1" or name == "MouseButton2" or name == "MouseButton3" then return true end
	local ok, k = pcall(function() return Enum.KeyCode[name] end)
	return ok and k ~= nil and k ~= Enum.KeyCode.Unknown
end
-- Defaults, UI bounds and server validation share the same units.
B.LookOptions = {}
for _,device in ipairs({"Mouse","Pad"}) do
	local pad = device=="Pad"
	local function option(key,default,lo,hi)
		B.LookOptions[device..key] = {lo,hi,default}
	end
	option("X",pad and 60 or 6,1,100)
	option("Y",pad and 30 or 6,1,100)
	option("Invert",0,0,1)
	option("Custom",0,0,1)
	option("ADS",70,1,200)
	option("ADS1",33,1,200)
	option("ADS15",42,1,200)
	option("ADS25",50,1,200)
end
B.LookOptions.MouseDrone = {1,100,20}
B.LookOptions.PadDrone = {1,100,20}
B.LookOptions.PadObservation = {1,100,20}
B.LookOptions.PadDeadZone = {0,50,15}
B.LookOptions.PadCurve = {0,1,1}
B.LookOptions.MouseScroll = {0,1,1}
-- volumes, in percent: lowest, highest, default (Settings, MenuAudio; saved with the rest)
B.Volumes = {MasterVolume = {0,100,100}, MenuMusic = {0,100,60}, MenuSfx = {0,100,70}}
-- the crosshair's colour (Settings > Game, GunClient): {name, colour}, the first is the default
B.Crosshairs = {{"White", Color3.new(1, 1, 1)}, {"Green", Color3.fromRGB(96, 240, 120)}, {"Cyan", Color3.fromRGB(80, 226, 255)}, {"Yellow", Color3.fromRGB(255, 226, 74)}, {"Orange", Color3.fromRGB(255, 150, 50)}, {"Pink", Color3.fromRGB(255, 110, 200)}}
-- what a ping can say it's on: the client works out which, the server only passes these on
B.PingWords = {"DRONE", "CAMERA", "GADGET", "REINFORCED", "BARRICADE", "HATCH", "SOFT WALL", "BOMB"}
local legacy = {MouseX={"SensX",6},MouseY={"SensY",6},MouseADS={"AdsSens",100}}
function B.look(key)
	local p = plr()
	local v = p:GetAttribute(key)
	if v~=nil then return v end
	local old = legacy[key]
	local saved = old and p:GetAttribute(old[1])
	if saved then return math.max(1,math.round(saved*old[2])) end
	return B.LookOptions[key][3]
end
function B.lookStick()
	local v = sticks[Enum.KeyCode.Thumbstick2] or Vector2.zero
	local dead = B.look("PadDeadZone")/100
	if v.Magnitude<=dead then return Vector2.zero end
	local amount = (math.min(v.Magnitude,1)-dead)/(1-dead)
	if B.look("PadCurve")==1 then amount *= amount end
	return v.Unit*amount
end
-- Roblox sensitivity 1. At 800 DPI, mouse 10 took 20 cm per turn.
local mouseStep = math.rad(360 * 2.54 / (800 * 20 * 10))
local padYaw = math.rad(5 * 360 / (16.8 * 10))
B.PitchLimit = 1.39
local padPitch = 2 * B.PitchLimit / (1.6 * 10) -- full travel at vertical 10
local speedAt50 = {["1"] = 20/22.5, ["25"] = 20/55}
function B.lookDelta(mouse,stick,dt,aim,scope,zoom)
	local function ads(device)
		if aim==0 then return 1 end
		local key = B.look(device.."Custom")==1 and scope or ""
		-- Keep the original FOV scaling for the unmeasured 1.5x.
		local scale = speedAt50[scope] or zoom/2
		return 1+(B.look(device.."ADS"..key)/50*scale-1)*aim
	end
	local x,y = 0,0
	if mouse.X~=0 or mouse.Y~=0 then
		local m = mouseStep*ads("Mouse")
		x = mouse.X*B.look("MouseX")*m
		y = mouse.Y*B.look("MouseY")*m*(B.look("MouseInvert")==1 and -1 or 1)
	end
	if stick.Magnitude>0 then
		local m = math.min(dt,.1)*ads("Pad")
		x += stick.X*B.look("PadX")*padYaw*m
		y -= stick.Y*B.look("PadY")*padPitch*m*(B.look("PadInvert")==1 and -1 or 1)
	end
	return x,y
end
return B

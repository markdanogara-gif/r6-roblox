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
	{"Ability", "Operator ability", "G"},
	{"FireMode", "Fire mode", "B"},
	{"Inspect", "Inspect weapon", "I"},
	{"Primary", "Primary weapon", "One"},
	{"Secondary", "Secondary weapon", "Two"},
	{"Breach", "Placed gadget (take out / detonate)", "Three"},
	{"Detonate", "Detonate", "Four"},
	{"Grenade", "Grenade (hold, release) / scan", "X"},
	{"Flash", "Flashbang / second gadget", "MouseButton3"},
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
	{"Drone", "Cameras / drones", "Five"},
	{"DroneThrow", "Throw a drone (attackers)", "Six"},
	{"Cursor", "Free cursor", "M"},
	{"TestMenu", "Side / loadout menu (testing ground)", "L"},
	{"TargetPing", "Show / hide target markers (testing ground)", "T"},
	{"Settings", "Settings menu", "P"},
}
B.Default = {}
for _, e in ipairs(B.List) do B.Default[e[1]] = e[3] end

local function plr() return Players.LocalPlayer end
function B.get(action)
	local p = plr()
	local v = p and p:GetAttribute("Bind_" .. action)
	return (type(v) == "string" and v ~= "") and v or B.Default[action]
end
-- does this InputObject trigger the action?
function B.is(input, action)
	local b = B.get(action)
	if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name == b end
	return input.UserInputType.Name == b
end
-- is the action's key/button held right now?
function B.down(action)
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
function B.label(action) local b = B.get(action); return SHORT[b] or b:gsub("^Keypad", "KP"):upper():sub(1, 6) end
-- valid binding name? (server uses this to validate saved binds)
function B.valid(name)
	if type(name) ~= "string" or #name > 24 then return false end
	if name == "MouseButton1" or name == "MouseButton2" or name == "MouseButton3" then return true end
	local ok, k = pcall(function() return Enum.KeyCode[name] end)
	return ok and k ~= nil and k ~= Enum.KeyCode.Unknown
end
return B

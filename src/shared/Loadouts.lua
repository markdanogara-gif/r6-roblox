-- What can be picked on the selection menu (TestMenu) before entering the testing ground, and what the server
-- (TestGround) accepts. To add an operator, a gun or a gadget, add it here.
local L = {}
L.Sides = {"Attack", "Defense"}
L.SideName = {Attack = "ATTACKERS", Defense = "DEFENDERS"}
L.SideText = {Attack = "Break in and clear the house.", Defense = "Reinforce, barricade and hold the house."}
L.SideColor = {Attack = Color3.fromRGB(232, 92, 44), Defense = Color3.fromRGB(44, 120, 214)}

-- one placeholder operator a side for now
L.Operators = {
	Attack = {{Id = "Recruit", Name = "RECRUIT", Unit = "ATTACKERS", Specialties = "BREACH\nFRONT LINE", Difficulty = 1, Speed = 2, Health = 2}},
	Defense = {{Id = "Recruit", Name = "RECRUIT", Unit = "DEFENDERS", Specialties = "ANCHOR\nSUPPORT", Difficulty = 1, Speed = 2, Health = 2}},
}
-- guns: ids in Guns/Config. Tool = where a gun that isn't in everyone's pack is kept (ServerStorage)
L.Primary = {"Ridgeback"}
L.Secondary = {"Hornet", "Warden"}
L.Tool = {Warden = "OldWardenP9"}
L.GunInfo = {
	Ridgeback = {Destruction = "Medium", Control = 2, Attachments = {"RED DOT SIGHT", "MUZZLE BRAKE"}},
	Hornet = {Destruction = "Low", Control = 4, Attachments = {"HOLO SIGHT", "FOLDING STOCK"}},
	Warden = {Destruction = "Low", Control = 1, Attachments = {"IRON SIGHTS"}},
}
-- gadgets by side. Defenders' stay blank until Mark introduces them
L.Gadgets = {Attack = {"Breach", "Frag", "Flash"}, Defense = {}}
L.GadgetSlots = 2
L.GadgetInfo = {
	Breach = {"BREACH CHARGE", "Sticks to walls and hatches and blows them open when you set it off."},
	Frag = {"FRAG GRENADE", "Hold it to cook it, let go to throw. Explodes on a timer."},
	Flash = {"FLASHBANG", "Blinds and deafens anyone looking at it when it goes off."},
}

local function pick(list, want) return table.find(list, want) and want or list[1] end
-- turns whatever a client sent into a loadout that's allowed (or nil if it isn't a side)
function L.Check(c)
	if type(c) ~= "table" or not table.find(L.Sides, c.Side) then return nil end
	local out = {Side = c.Side, Primary = pick(L.Primary, c.Primary), Secondary = pick(L.Secondary, c.Secondary), Gadgets = {}}
	out.Operator = L.Operators[c.Side][1].Id
	for _, o in ipairs(L.Operators[c.Side]) do if o.Id == c.Operator then out.Operator = o.Id end end
	local all = L.Gadgets[c.Side]
	local wanted = type(c.Gadgets) == "table" and c.Gadgets or {}
	for i = 1, L.GadgetSlots do
		local g = wanted[i]
		if type(g) == "string" and table.find(all, g) and not table.find(out.Gadgets, g) then table.insert(out.Gadgets, g) end
	end
	for _, g in ipairs(all) do -- fill what's missing
		if #out.Gadgets < L.GadgetSlots and not table.find(out.Gadgets, g) then table.insert(out.Gadgets, g) end
	end
	return out
end

-- Recruit's emblem, on a 40 x 40 canvas: a plain helmet with goggles. rect(x, y, w, h, color, cornerRadius)
function L.RecruitEmblem(rect, col, dark)
	rect(8, 5, 24, 19, col, 10); rect(6, 17, 28, 7, col, 2)
	rect(9, 21, 22, 14, col, 5)
	rect(10, 17, 20, 8, dark, 3); rect(12, 19, 7, 4, col, 2); rect(21, 19, 7, 4, col, 2)
	rect(15, 29, 10, 2, dark, 1); rect(4, 19, 3, 4, col, 1); rect(33, 19, 3, 4, col, 1)
end
return L

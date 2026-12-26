-- What can be picked on the selection menu (TestMenu) before entering the testing ground, and what the server
-- (TestGround) accepts. To add an operator, a gun or a gadget, add it here.
local L = {}
local Attach -- Guns/Attachments: what can go on each gun (fetched when first needed)
local function attach()
	Attach = Attach or require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("Models")).Attach
	return Attach
end
L.Sides = {"Attack", "Defense"}
-- what a player is right now: "Attack", "Defense" or nil (hasn't picked). Only defenders put up barricades and reinforce, only
-- attackers use ropes and drones, in a match and in the testing ground (Mark)
function L.Role(plr) return plr:GetAttribute("MatchRole") or plr:GetAttribute("TestSide") end
function L.OnRope(plr) return plr:GetAttribute("Rappelling") == true or plr.Character ~= nil and plr.Character:GetAttribute("Rope") ~= nil end
function L.CanFortify(plr) return L.Role(plr) == "Defense" and not L.OnRope(plr) end
L.SideName = {Attack = "ATTACKERS", Defense = "DEFENDERS"}
L.SideText = {Attack = "Break in and clear the house.", Defense = "Reinforce, barricade and hold the house."}
L.SideColor = {Attack = Color3.fromRGB(232, 92, 44), Defense = Color3.fromRGB(44, 120, 214)}

-- one placeholder operator a side for now
L.Operators = {
	Attack = {{Id = "Recruit", Name = "RECRUIT", Unit = "ATTACKERS", Specialties = "BREACH\nFRONT LINE", Difficulty = 1, Speed = 2, Health = 2}},
	Defense = {{Id = "Recruit", Name = "RECRUIT", Unit = "DEFENDERS", Specialties = "ANCHOR\nSUPPORT", Difficulty = 1, Speed = 2, Health = 2}},
}
-- guns: ids in Guns/Config. Tool = where a gun that isn't in everyone's pack is kept (ServerStorage)
L.Primary = {"M4", "R4C", "AK12", "F2", "M590A1", "TCSG12", "Ridgeback"} -- one recruit a side for now, so both sides get them all
L.Secondary = {"Hornet", "Warden"}
L.Tool = {Warden = "OldWardenP9"}
L.GunInfo = {
	Ridgeback = {Destruction = "Medium", Control = 2},
	M4 = {Destruction = "Medium", Control = 2},
	R4C = {Destruction = "Medium", Control = 3},
	AK12 = {Destruction = "Medium", Control = 4},
	F2 = {Destruction = "Medium", Control = 4},
	M590A1 = {Destruction = "High", Control = 2},
	TCSG12 = {Destruction = "High", Control = 3},
	Hornet = {Destruction = "Low", Control = 4},
	Warden = {Destruction = "Low", Control = 1},
}
-- gadgets by side: models and numbers in Guns/Gadgets, Guns/Grenade and Guns/BreachCharge
L.Gadgets = {
	Attack = {"Breach", "Frag", "Flash", "Smoke", "HardBreach", "Claymore", "EMP"},
	Defense = {"Shield", "C4", "Impact", "Wire", "Alarm", "BPCam"},
}
L.GadgetSlots = 2
L.GadgetInfo = {
	Breach = {"BREACH CHARGE", "Sticks to walls and hatches and blows them open when you set it off."},
	Frag = {"FRAG GRENADE", "Hold it to cook it, let go to throw. Explodes on a timer."},
	Flash = {"FLASHBANG", "Blinds and deafens anyone looking at it when it goes off."},
	Smoke = {"SMOKE GRENADE", "Pours out a thick cloud you can't see through for 12 seconds."},
	HardBreach = {"HARD BREACH CHARGE", "Burns a hole you can vault through in reinforced walls. Goes off by itself."},
	Claymore = {"CLAYMORE", "Stands on the floor and explodes when a defender crosses its lasers."},
	EMP = {"IMPACT EMP GRENADE", "Goes off where it lands and switches off defender electronics for 9 seconds, even through walls."},
	Shield = {"DEPLOYABLE SHIELD", "Bulletproof cover with viewing slits. Explosives destroy it."},
	C4 = {"NITRO CELL", "Throw it, it sticks where it lands, then set it off when you like."},
	Impact = {"IMPACT GRENADE", "Explodes on contact. Opens soft walls and hatches."},
	Wire = {"BARBED WIRE", "Slows attackers to half speed and rattles when they move. Two hits clear it."},
	Alarm = {"PROXIMITY ALARM", "Sticks where you throw it and beeps when an attacker comes within 3 metres."},
	BPCam = {"BULLETPROOF CAMERA", "An extra camera. The front stops bullets and it sees through smoke."},
}

-- ===== which key a gadget is on =====
-- Grenades are on Grenade (X), a flashbang on Flash (middle mouse), things you place on Breach (3). If both of
-- your gadgets want the same key, the second one takes Flash.
local PLACED = {Breach = true, HardBreach = true, Claymore = true, Shield = true, C4 = true, Wire = true, Alarm = true, BPCam = true}
L.FULL = {"Frag", "Flash", "Breach"} -- until something has been picked
function L.Keys(kit)
	local keys, taken = {}, {}
	for _, g in ipairs(kit) do
		local want = g == "Flash" and "Flash" or PLACED[g] and "Breach" or "Grenade"
		if taken[want] then want = "Flash" end
		keys[g] = want; taken[want] = true
	end
	return keys
end
function L.Kit(plr) -- what this player carries now (attribute Kit, set by TestGround)
	local k = plr:GetAttribute("Kit")
	return type(k) == "string" and (k == "" and {} or string.split(k, ",")) or L.FULL
end
function L.BindFor(plr, gadget) return L.Keys(L.Kit(plr))[gadget] end -- an action name for Binds, or nil if they don't carry it
function L.CountAttr(gadget) -- the player attribute with how many are left (-1 = endless)
	return gadget == "Frag" and "HUD_Gadget" or gadget == "Flash" and "HUD_Special" or "Has_" .. gadget
end

-- how many you get each round of a live match (the testing ground is endless). The rest: count in Guns/Gadgets
L.MatchCount = {Frag = 2, Flash = 2, Breach = 3}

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
	local want = type(c.Attach) == "table" and c.Attach or {} -- {gun id = {Sight =, Barrel =, Grip =, Under =}}
	out.Attach = {}
	for _, gun in ipairs({out.Primary, out.Secondary}) do out.Attach[gun] = attach().Check(gun, c.Side, want[gun]) end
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

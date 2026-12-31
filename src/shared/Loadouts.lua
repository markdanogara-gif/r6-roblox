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

-- Each operator carries one signature ability and one ordinary gadget. A Recruit has no ability and carries two gadgets instead.
local function op(id, speed, ability, description, charges, delay)
	return {Id=id, Name=string.upper(id), Speed=speed, Health=4-speed, Ability=ability, Gadgets=1,
		Description=description, Charges=charges, Cooldown=delay}
end
local function recruit(id)
	return {Id=id, Name="RECRUIT", Icon="Recruit", Speed=2, Health=2, Gadgets=2, Charges=0, Cooldown=0,
		Description="No ability. Two gadgets instead, and the widest choice of weapons."}
end
-- Mark, 31 December: only the operators he asked for stay, and a Recruit on each side. Ids are kept in saved careers: don't reuse them.
L.Operators = {
	Attack = {
		recruit("RecruitAttack"),
		op("Titch", 2, "LASER DRONE", "Deploy two laser drones. Fire on your feed. One shot recharges every 3 seconds.", 2, 3),
		op("Flare",2,"DAZZLE SHIELD","Flash nearby enemies and guard your front for 4 seconds. Firing lowers the shield.",4,7),
		op("Kiln",2,"EXOTHERMIC CHARGE","Mount on any solid surface. Press again to breach destructible material.",3,4),
		op("Kestrel",3,"BREACH ROUND","Fire a delayed breaching round into a soft surface.",2,3),
		op("Crag",1,"BREACH HAMMER","Smash nearby soft walls, floors, hatches and barricades.",20,1),
		op("Ferrous",1,"NULL LANCE","Launch a pulse that switches off defender electronics where it lands.",3,6),
		op("Morrow",2,"FOG LANE","Lay a line of smoke ahead of you to cross open ground.",2,12),
		op("Tern",3,"ECHO TAP","Tap a surface. Defenders moving behind it are pinged for your team.",5,7),
		op("Quarry",1,"SEAM CHARGE","Cut a tall slot in a soft wall with three small blasts.",3,5),
	},
	Defense = {
		recruit("RecruitDefense"),
		op("Fume",2,"REMOTE GAS","Stick a gas canister to a surface. Press again to release gas.",3,5),
		op("Static",1,"SIGNAL DENIAL","Place a jammer to stop drones and block nearby electronic breaches.",4,2),
		op("Relay",1,"MEDICAL LINK","Aim toward a teammate to revive or heal over time. Aim away to self-heal.",3,8),
		op("Dynamo",3,"LIVE CIRCUIT","Energise a reinforcement to destroy attached breach charges and shock attackers.",4,2),
		op("Wren",2,"LISTENING POST","Stand a receiver on the floor. It pings attackers who hurry past in its sight.",2,3),
		op("Bracken",2,"BELL SNARE","Set a snare on the floor. It slows attackers and rings when they cross it.",3,2),
		op("Cobalt",3,"DAZE PUCK","Set a puck on the floor. It goes off in the face of the first attacker near it.",3,3),
		op("Holt",1,"SPARE PLATES","Hand armour to teammates around you. Each of you gains 20 health.",1,1),
	},
}
L.Arsenal = { -- everything a side can have; which operator gets what is below
	Attack = {Primary={"M4","R4C","AK12","F2","M590A1","L85","AUG","G36C","SR25","M249"}, Secondary={"Warden","ITA12"}},
	Defense = {Primary={"MP7","MP5","P90","VSN","M590A1","TCSG12","Ridgeback","UMP","EVO","Vector","C416"}, Secondary={"Warden","Hornet"}},
}
L.Secondary = {"Hornet","Warden","ITA12"} -- HUD classification only
local primaries = {Ferrous={"L85","M590A1"}, Morrow={"AUG","SR25"}, Tern={"G36C","R4C"}, Quarry={"M249","AK12"},
	Wren={"UMP","MP5"}, Bracken={"EVO","M590A1"}, Cobalt={"Vector","MP7"}, Holt={"C416","TCSG12"},
	Titch={"F2"}, Flare={"M4"}, Kiln={"AK12"}, Kestrel={"R4C"}, Crag={"M590A1"}, RecruitAttack={"M4","R4C","AK12","F2"},
	Fume={"M590A1"}, Static={"MP5","M590A1"}, Dynamo={"MP7"}, Relay={"P90","MP5"}, RecruitDefense={"VSN","TCSG12","Ridgeback"}}
local secondary = {Kiln={"Warden","ITA12"}, Fume={"Hornet"}, Static={"Hornet"}} -- the SMG 11 is these two's alone; everybody else has the pistol
-- the gadgets each attacker can choose from (Mark, 31 December); whoever isn't here has all of their side's
local gadgets = {Titch={"Smoke","Claymore"}, Flare={"Breach","Smoke"}, Kiln={"Flash","Claymore"}, Kestrel={"Breach","Claymore"}, Crag={"Frag","Flash"},
	Ferrous={"Breach","Claymore"}, Morrow={"Flash","HardBreach"}, Tern={"Claymore","EMP"}, Quarry={"Frag","Smoke"},
	Wren={"BPCam","Impact"}, Bracken={"C4","Shield"}, Cobalt={"Wire","Alarm"}, Holt={"Shield","BPCam"}}
-- Mark's standing movement times over 15 metres, converted to studs/second.
local distance = 15 * 3.25
L.SpeedTiers = {
	{Walk = distance / 5.5, Sprint = distance / 3.6},
	{Walk = distance / 5.0, Sprint = distance / 3.3},
	{Walk = distance / 4.5, Sprint = distance / 3.0},
}
L.ById = {}
for side, roster in pairs(L.Operators) do
	for _, o in ipairs(roster) do
		o.Side, o.HP = side, ({100,110,125})[o.Health]
		o.Primaries = assert(primaries[o.Id])
		o.Primary = o.Primaries[1]
		o.Secondaries = secondary[o.Id] or {"Warden"}
		L.ById[o.Id] = o
	end
end
L.Tool = {Warden = "OldWardenP9"}
L.GunInfo = {
	L85 = {Destruction="Medium",Control=2}, AUG = {Destruction="Medium",Control=3}, G36C = {Destruction="Medium",Control=3}, C416 = {Destruction="Medium",Control=3},
	SR25 = {Destruction="Medium",Control=2}, M249 = {Destruction="Medium",Control=4}, UMP = {Destruction="Low",Control=1}, EVO = {Destruction="Low",Control=4}, Vector = {Destruction="Low",Control=2},
	P90 = {Destruction="Low",Control=3}, MP7 = {Destruction="Low",Control=3}, MP5 = {Destruction="Low",Control=2}, VSN = {Destruction="Low",Control=2},
	Ridgeback = {Destruction = "Medium", Control = 2},
	M4 = {Destruction = "Medium", Control = 2},
	R4C = {Destruction = "Medium", Control = 3},
	AK12 = {Destruction = "Medium", Control = 4},
	F2 = {Destruction = "Medium", Control = 4},
	M590A1 = {Destruction = "High", Control = 2},
	ITA12 = {Destruction = "High", Control = 3},
	TCSG12 = {Destruction = "High", Control = 3},
	Hornet = {Destruction = "Low", Control = 4},
	Warden = {Destruction = "Low", Control = 1},
}
for id, about in pairs({ -- one line for the gun page
	L85 = "Hits hard, fires slowly and leans gently to one side.", AUG = "Balanced bullpup with a sharp first kick.",
	G36C = "Light carbine that wanders if you hold the trigger.", C416 = "Short carbine for defenders who like long corridors.",
	SR25 = "One careful round at a time, and two are usually enough.", M249 = "A hundred rounds on a belt. Slow to raise, slower to reload.",
	UMP = "Slow, heavy and very easy to keep on target.", EVO = "Forty rounds gone in two seconds. Stay close.",
	Vector = "The fastest gun here, with very little climb and a small magazine.",
	P90 = "Bullpup submachine gun with a big magazine. For holding a corridor.", MP7 = "Compact and fast firing. Hard to beat up close.",
	MP5 = "Steady submachine gun with a forgiving recoil.", VSN = "Slower submachine gun that hits harder and stays on target.",
	Ridgeback = "All-round assault rifle for medium range.", M4 = "Dependable carbine, easy to control at medium to long range.",
	R4C = "Short assault rifle with a high rate of fire, for medium to long range.", AK12 = "Hard-hitting assault rifle that climbs if you hold it down.",
	F2 = "The fastest assault rifle, and the hardest to keep still.", M590A1 = "Pump shotgun. Opens soft walls and ends fights in the same room.",
	TCSG12 = "Magazine-fed shotgun that fires slugs, for longer sightlines.", ITA12 = "Short pump shotgun for the hip holster. Makes its own doors.",
	Hornet = "Machine pistol. Empties itself in a moment, so make it count.", Warden = "Quiet, steady sidearm for when the main gun runs dry.",
}) do L.GunInfo[id].About = about end
-- gadgets by side: models and numbers in Guns/Gadgets, Guns/Grenade and Guns/BreachCharge
L.Gadgets = {
	Attack = {"Breach", "Frag", "Flash", "Smoke", "HardBreach", "Claymore", "EMP"},
	Defense = {"Shield", "C4", "Impact", "Wire", "Alarm", "BPCam"},
}
for side, roster in pairs(L.Operators) do for _, o in ipairs(roster) do o.GadgetList = gadgets[o.Id] or L.Gadgets[side] end end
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
-- Grenades are on Grenade (X), a flashbang on Flash (G), things you place on Breach (3). If both of
-- your gadgets want the same key, the second one takes Flash.
local PLACED = {Breach = true, HardBreach = true, Claymore = true, Shield = true, C4 = true, Wire = true, Alarm = true, BPCam = true}
L.FULL = {} -- until something has been picked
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
	local out = {Side = c.Side, Gadgets = {}}
	out.Operator = L.Operators[c.Side][1].Id
	for _, o in ipairs(L.Operators[c.Side]) do if o.Id == c.Operator then out.Operator = o.Id end end
	local who = L.ById[out.Operator]
	out.Primary = pick(who.Primaries, c.Primary)
	out.Secondary = pick(who.Secondaries, c.Secondary)
	local all = who.GadgetList
	local wanted = type(c.Gadgets) == "table" and c.Gadgets or {}
	for i = 1, who.Gadgets do
		local g = wanted[i]
		if type(g) == "string" and table.find(all, g) and not table.find(out.Gadgets, g) then table.insert(out.Gadgets, g) end
	end
	for _, g in ipairs(all) do -- fill what's missing
		if #out.Gadgets < who.Gadgets and not table.find(out.Gadgets, g) then table.insert(out.Gadgets, g) end
	end
	local want = type(c.Attach) == "table" and c.Attach or {} -- {gun id = {Sight =, Barrel =, Grip =, Under =}}
	out.Attach = {}
	for _, gun in ipairs({out.Primary, out.Secondary}) do out.Attach[gun] = attach().Check(gun, c.Side, want[gun]) end
	return out
end

-- ===== what's kept between games (Mark, 31 December: loadout changes always save) =====
-- {Last = {Attack = operator, Defense = operator}, Ops = {operator = "gun,sidearm,gadget,gadget"}, Guns = {gun = A.Pack's text}}
-- L.Clean takes anything (a client's message, an old save) and leaves only what still exists, so removing a gun or an operator is safe.
function L.Banned(id) -- banned for this half (MatchState.Banned, written by MatchServer)
	local ms = game:GetService("ReplicatedStorage").HUD.MatchState
	return ms:GetAttribute("Mode") == "Match" and string.find("," .. (ms:GetAttribute("Banned") or "") .. ",", "," .. tostring(id) .. ",", 1, true) ~= nil
end
function L.Clean(t)
	local out = {Last = {}, Ops = {}, Guns = {}}
	if type(t) ~= "table" then return out end
	local function each(name, f) if type(t[name]) == "table" then for k, v in pairs(t[name]) do if type(k) == "string" and type(v) == "string" and #v < 200 then f(k, v) end end end end
	each("Last", function(side, id) if L.ById[id] and L.ById[id].Side == side then out.Last[side] = id end end)
	each("Ops", function(id, v) if L.ById[id] then out.Ops[id] = v end end)
	each("Guns", function(gun, v) if L.GunInfo[gun] then local k = attach().Check(gun, "Attack", attach().Unpack(v)); local d = attach().Check(gun, "Defense", attach().Unpack(v))
		out.Guns[gun] = attach().Pack(k) == v and v or attach().Pack(d) end end)
	return out
end
function L.Remember(saved, side, id) -- the loadout kept for an operator (nil: the last one played on that side)
	id = id or saved.Last[side]
	local t, want, on = string.split(id and saved.Ops[id] or "", ","), {}, {}
	for i = 3, #t do table.insert(want, t[i]) end
	for gun, v in pairs(saved.Guns) do on[gun] = attach().Unpack(v) end
	return L.Check({Side = side, Operator = id, Primary = t[1], Secondary = t[2], Gadgets = want, Attach = on})
end
function L.Note(kit) return kit.Primary .. "," .. kit.Secondary .. "," .. table.concat(kit.Gadgets, ",") end

-- Recruit's emblem, on a 40 x 40 canvas: a plain helmet with goggles. rect(x, y, w, h, color, cornerRadius)
function L.RecruitEmblem(rect, col, dark)
	rect(8, 5, 24, 19, col, 10); rect(6, 17, 28, 7, col, 2)
	rect(9, 21, 22, 14, col, 5)
	rect(10, 17, 20, 8, dark, 3); rect(12, 19, 7, 4, col, 2); rect(21, 19, 7, 4, col, 2)
	rect(15, 29, 10, 2, dark, 1); rect(4, 19, 3, 4, col, 1); rect(33, 19, 3, 4, col, 1)
end
return L

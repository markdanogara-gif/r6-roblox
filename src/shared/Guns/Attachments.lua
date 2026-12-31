-- Weapon attachments, like Siege's: a sight, a barrel, a grip and an under barrel for each gun. This file has what there is, what
-- each does, which gun and side can use it, where it sits on each gun, and the building of it onto a gun model.
-- What a player has on a gun is in their attribute Att_<gun id> ("Holo,FlashHider,VGrip,None,Dune,None,Bomb": the last three are A.Looks), set by TestGround on the server.
--   A.Kit(plr, gun)     -> {Sight = , Barrel = , Grip = , Under = }
--   A.Config(plr, gun)  -> the gun's entry in Guns/Config with its attachments' effects worked in (server and client use the same)
--   A.Spec(plr, gun)    -> the gun's entry in Guns/Models with the sight line, muzzle and left hand where they are now
--   A.Dress(model, list, gun, kit, polished) -> puts the pieces on (Models.Build does this when it's given a kit)
-- To add a sight: model it in tools/models/attach.py, then one entry in A.Items. Every gun that takes that class of sight gets it.
local Skin = require(script.Parent:WaitForChild("Skin"))
local C = require(script.Parent:WaitForChild("Config"))
local V, CF = Vector3.new, CFrame.new
local RED = Color3.fromRGB(255, 52, 40)
local PALE = Color3.fromRGB(255, 244, 236)
local A = {}
local Specs -- Guns/Models' table, handed over by it

A.Slots = {"Sight", "Barrel", "Grip", "Under"}
A.Looks = {"Skin", "Paint", "Charm"} -- only for show: the gun's skin, the attachments' skin and what hangs off it. "None" = as it was made
A.LookName = {Skin = "WEAPON SKIN", Paint = "ATTACHMENT SKIN", Charm = "CHARM"}
A.SlotName = {Sight = "SIGHT", Barrel = "BARREL", Grip = "GRIP", Under = "UNDER BARREL"}

-- ===== what each does =====
-- Published by Ubisoft (Y9S1 notes, still current): iron sights 10% and 1x sights 5% faster aiming, laser 10%, vertical grip 20%
-- less climb, angled grip 20% faster reloads, horizontal grip 5% faster on your feet; suppressors cost no damage since Y7S3.
-- From the Rainbow Six wiki: muzzle brake 45% less kick on the first shot and 45% quicker back on target, compensator 35% less
-- sideways recoil, extended barrel 15 to 20% less damage lost with distance, suppressed shots heard from about 30 m.
-- Ubisoft gives no figure for the flash hider: 10% less climb is an estimate.
-- Trade-offs Mark asked for (Dec 26), the sizes are estimates: the extended barrel adds 8% damage (no gun needs a shot fewer to the
-- chest for it) and kicks more, the angled and horizontal grips give up some recoil control for what they do.
-- Damage = share of the damage per shot, Ads = faster aiming, Up / Side = recoil kept, First = first shot's kick kept, Settle = how fast the view comes back,
-- Flash = size of the muzzle flash (0.35 is an estimate), Reload = faster reloads, Move = faster walking, Falloff = share of the damage lost with distance that's still lost.
-- Sights: Lens = middle of the glass from the mount, Glass = its size, Round, Mark = the reticle (A.Marks), Eye = how far the glass is
-- from your eye when aiming, Zoom. Mesh = the piece's name in the Attach skin. Long = how far a barrel piece reaches forward.
A.Items = {
	Iron = {Slot = "Sight", Name = "IRON SIGHTS", Text = "+10% aiming speed", Class = "Iron", Ads = 0.10, Eye = 1.0},
	RedDot = {Slot = "Sight", Name = "RED DOT", Text = "1x. +5% aiming speed", Class = "Sight", Ads = 0.05, Mesh = "RedDot",
		Lens = V(0, .172, 0), Glass = V(.194, .194, .004), Round = true, Mark = "Dot", Eye = 0.95},
	Reflex = {Slot = "Sight", Name = "REFLEX", Text = "1x. +5% aiming speed", Class = "Sight", Ads = 0.05, Mesh = "Reflex",
		Lens = V(0, .176, -.108), Glass = V(.184, .156, .004), Mark = "Chevron", Eye = 1.0},
	Holo = {Slot = "Sight", Name = "HOLO", Text = "1x. +5% aiming speed", Class = "Sight", Ads = 0.05, Mesh = "Holo",
		Lens = V(0, .262, -.03), Glass = V(.198, .134, .004), Mark = "Holo", Eye = 0.88},
	Scope15 = {Slot = "Sight", Name = "RING 1.5X", Text = "1.5x", Class = "Magnified", Zoom = 1.5, Mesh = "Bore15",
		Lens = V(0,.212,.044), Glass = V(.18,.18,.004), Round = true, Mark = "Circle", Eye = .54},
	Scope = {Slot = "Sight", Name = "ACOG 2.5X", Text = "2.5x", Class = "Magnified", Zoom = 2.5, Mesh = "Bore25",
		Lens = V(0, .212, .044), Glass = V(.17, .17, .004), Round = true, Mark = "Cross", Eye = 0.72},

	FlashHider = {Slot = "Barrel", Name = "FLASH HIDER", Text = "-10% vertical recoil", Up = 0.9, Flash = 0.35, Mesh = "FlashHider", Long = .30},
	Compensator = {Slot = "Barrel", Name = "COMPENSATOR", Text = "-35% horizontal recoil", Side = 0.65, Mesh = "Compensator", Long = .302},
	MuzzleBrake = {Slot = "Barrel", Name = "MUZZLE BRAKE", Text = "-45% first shot recoil, settles 45% sooner", First = 0.55, Settle = 1 / 0.55, Mesh = "MuzzleBrake", Long = .332},
	Suppressor = {Slot = "Barrel", Name = "SUPPRESSOR", Text = "Quiet. No flash or bullet trails", Quiet = true, Mesh = "Suppressor", Long = .796},
	Extended = {Slot = "Barrel", Name = "EXTENDED BARREL", Text = "+8% damage, 17% less lost at range. +15% recoil", Damage = 1.08, Falloff = 0.825, Up = 1.15, Side = 1.15, Mesh = "Extended", Long = .533},

	VGrip = {Slot = "Grip", Name = "VERTICAL GRIP", Text = "-20% vertical recoil", Up = 0.8, Mesh = "VGrip", Pose = "Hold", Hand = CF(0, -.15, -.08)},
	AGrip = {Slot = "Grip", Name = "ANGLED GRIP", Text = "+20% reload speed. +8% vertical recoil", Reload = 0.2, Up = 1.08, Mesh = "AGrip", Pose = "Support", Hand = CF(-.02, -.135, -.02) * CFrame.Angles(math.rad(30), 0, 0)},
	HGrip = {Slot = "Grip", Name = "HORIZONTAL GRIP", Text = "+5% movement speed. +10% horizontal recoil", Move = 0.05, Side = 1.1, Mesh = "HGrip", Pose = "Support", Hand = CF(-.02, -.045, .02)},

	Laser = {Slot = "Under", Name = "LASER", Text = "+10% aiming speed. Others see the dot", Ads = 0.10, Mesh = "Laser"},
	None = {Name = "NONE", Text = "Nothing fitted"},
}
-- charms, our own: pieces {shape, size, where from the ring, colour, material, turned}, hung from the gun's left side
local rgb = Color3.fromRGB
local METAL, SMOOTH, NEON = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Neon
A.Charms = {
	Eclipse = {Name = "ECLIPSE", Parts = {
		{"Disc", V(.03, .19, .19), V(0, -.17, 0), rgb(214, 168, 70), METAL}, {"Disc", V(.036, .15, .15), V(0, -.165, .012), rgb(18, 16, 26), SMOOTH},
		{"Ball", V(.03, .03, .03), V(-.012, -.235, -.07), rgb(255, 236, 180), NEON}}},
	Bomb = {Name = "LITTLE BOMB", Parts = {
		{"Ball", V(.17, .17, .17), V(0, -.18, 0), rgb(34, 36, 42), SMOOTH}, {"Block", V(.06, .04, .06), V(0, -.095, 0), rgb(120, 122, 128), METAL},
		{"Block", V(.014, .06, .014), V(0, -.06, .012), rgb(196, 172, 120), SMOOTH, 20}, {"Ball", V(.032, .032, .032), V(0, -.032, .022), rgb(255, 120, 30), NEON},
		{"Block", V(.03, .05, .05), V(-.075, -.18, 0), rgb(214, 44, 40), SMOOTH}}},
	Dice = {Name = "LUCKY SIX", Parts = {
		{"Block", V(.14, .14, .14), V(0, -.15, 0), rgb(196, 34, 38), SMOOTH, 12},
		{"Block", V(.01, .026, .026), V(-.068, -.11, -.034), rgb(245, 244, 238), SMOOTH, 12}, {"Block", V(.01, .026, .026), V(-.068, -.15, -.043), rgb(245, 244, 238), SMOOTH, 12},
		{"Block", V(.01, .026, .026), V(-.068, -.19, -.051), rgb(245, 244, 238), SMOOTH, 12}, {"Block", V(.01, .026, .026), V(-.068, -.11, .051), rgb(245, 244, 238), SMOOTH, 12},
		{"Block", V(.01, .026, .026), V(-.068, -.15, .043), rgb(245, 244, 238), SMOOTH, 12}, {"Block", V(.01, .026, .026), V(-.068, -.19, .034), rgb(245, 244, 238), SMOOTH, 12}}},
	Duck = {Name = "BATH DUCK", Parts = {
		{"Ball", V(.13, .13, .13), V(0, -.19, .02), rgb(250, 204, 46), SMOOTH}, {"Ball", V(.095, .095, .095), V(0, -.105, -.035), rgb(250, 204, 46), SMOOTH},
		{"Block", V(.05, .02, .05), V(0, -.11, -.09), rgb(240, 120, 30), SMOOTH}, {"Ball", V(.02, .02, .02), V(-.042, -.09, -.055), rgb(20, 20, 22), SMOOTH},
		{"Ball", V(.02, .02, .02), V(.042, -.09, -.055), rgb(20, 20, 22), SMOOTH}, {"Block", V(.07, .04, .04), V(0, -.165, .085), rgb(250, 204, 46), SMOOTH, -30}}},
}
A.CharmOrder = {"Eclipse", "Bomb", "Dice", "Duck"}
function A.LookChoices(slot)
	local list = {"None"}
	for _, id in ipairs(slot == "Charm" and A.CharmOrder or Skin.PaintOrder) do table.insert(list, id) end
	return list
end
function A.LookOf(slot, id) return slot == "Charm" and A.Charms[id] or slot ~= "Charm" and Skin.Paints[id] or nil end
function A.Charm(id) -- the charm's parts and where they go from its ring
	local out = {}
	local function part(shape, size, at, color, material, turn)
		local p = Instance.new("Part"); p.Name = "AtCharm"; p.Shape = shape == "Ball" and Enum.PartType.Ball or shape == "Disc" and Enum.PartType.Cylinder or Enum.PartType.Block
		p.Size = size; p.Color = color; p.Material = material; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
		table.insert(out, {p, CF(at) * CFrame.Angles(math.rad(turn or 0), 0, 0)})
	end
	for _, d in ipairs(A.Charms[id].Parts) do part(table.unpack(d)) end
	part("Block", V(.01, .05, .01), V(0, -.02, 0), rgb(150, 150, 156), METAL) -- the cord, and the ring it hangs from
	part("Ball", V(.03, .03, .03), V(0, .008, 0), rgb(176, 176, 182), METAL)
	return out
end
local SIGHTS = {"Iron", "RedDot", "Reflex", "Holo"}
local ALL = {"FlashHider", "Compensator", "MuzzleBrake", "Suppressor", "Extended", "None"}
local GRIPS = {"HGrip", "VGrip", "AGrip"}

-- ===== what goes on which gun, and where =====
-- Magnified: "Attack" = attackers only (Ubisoft, Y10S3: defenders' automatic guns have no magnified sights, slug shotguns keep them).
-- Sight = the top of the rail under the sight. Irons = where the rear and front iron sights stand on that rail, or nil when the
-- gun's own are used. Muzzle = where a barrel piece starts. Grip = the underside of the rail. Under = the laser's foot (its own up is away from the gun).
-- Rails = extra rail pieces: {piece, where, when: a slot, or "Optic" for any sight but iron}. Bare = a muzzle with nothing on it needs its cap.
local function side(x, y, z) return CF(x, y, z) * CFrame.Angles(0, 0, math.rad(-90)) end -- on the right side
local function below(y, z) return CF(0, y, z) * CFrame.Angles(0, 0, math.pi) end
A.Guns = {
	Ridgeback = {Magnified = "Attack", Barrel = ALL, Grip = GRIPS, Default = {"Reflex", "MuzzleBrake", "HGrip", "None"},
		Sight = V(0, .512, -.36), Irons = {.12, -1.87}, Muzzle = V(0, .285, -2.40), Bare = true, GripAt = V(0, .105, -1.55), UnderAt = side(.18, .285, -1.72),
		Rails = {{"RailShort", below(.165, -1.55), "Grip"}, {"RailShort", side(.12, .285, -1.72), "Under"}}},
	M4 = {Magnified = "Attack", Barrel = ALL, Grip = GRIPS, Default = {"Holo", "FlashHider", "VGrip", "None"},
		Sight = V(0, .489, -.36), Irons = {.04, -1.62}, Muzzle = V(0, .322, -2.07), Bare = true, GripAt = V(0, .17, -1.05), UnderAt = side(.152, .322, -1.48)},
	R4C = {Magnified = "Attack", Barrel = ALL, Grip = GRIPS, Default = {"Holo", "FlashHider", "HGrip", "None"},
		Sight = V(0, .489, -.36), Irons = {.04, -1.32}, Muzzle = V(0, .322, -1.535), Bare = true, GripAt = V(0, .168, -1.16), UnderAt = side(.158, .322, -1.25)},
	AK12 = {Magnified = "Attack", Barrel = ALL, Grip = GRIPS, Default = {"RedDot", "MuzzleBrake", "HGrip", "None"},
		Sight = V(0, .502, -.42), Irons = {.07, -1.52}, Muzzle = V(0, .224, -2.636), Bare = true, GripAt = V(0, .084, -1.32), UnderAt = side(.154, .254, -1.58)},
	F2 = {Magnified = "Attack", Barrel = ALL, Grip = GRIPS, Default = {"RedDot", "FlashHider", "VGrip", "None"},
		Sight = V(0, .73, -.5), Irons = {-.30, -.73}, Muzzle = V(0, .287, -1.566), Bare = true, GripAt = V(0, .072, -.92), UnderAt = side(.135, .192, -.92),
		Rails = {{"RailShort", below(.128, -.92), "Grip", V(1, 1, .75)}, {"RailShort", side(.078, .192, -.92), "Under", V(1, 1, .75)}}},
	M590A1 = {Default = {"Iron", "None", "None", "None"},
		Sight = V(0, .393, -.565), UnderAt = side(.108, .2, -2.28), Rails = {{"RailShort", side(.048, .2, -2.28), "Under", V(1, 1, .75)}}},
	ITA12 = {Default = {"Iron", "None", "None", "None"}, Sight = V(0, .386, -.42), UnderAt = side(.06, .135, -1.74), Small = .9},
	TCSG12 = {Magnified = "Both", Barrel = {"Suppressor", "None"}, Grip = GRIPS, Default = {"Iron", "None", "HGrip", "None"},
		Sight = V(0, .608, -.36), Muzzle = V(0, .432, -1.852), Fat = 1.25, GripAt = V(0, .127, -1.2), UnderAt = side(.179, .325, -1.48),
		Rails = {{"RailLong", CF(0, .548, -.36), "Optic"}}},
	P90 = {Barrel=ALL, Default={"RedDot","None","None","None"}, Sight=V(0,.606,-.42), Irons={-.206,-.737}, Muzzle=V(0,.235,-.969), UnderAt=side(.13,.16,-.66)},
	MP7 = {Barrel=ALL, Default={"RedDot","None","None","None"}, Sight=V(0,.502,-.29), Irons={.12,-.92}, Muzzle=V(0,.283,-1.27), UnderAt=side(.12,.2,-.78)},
	MP5 = {Barrel=ALL, Default={"Holo","None","None","None"}, Sight=V(0,.502,-.29), Irons={.12,-1.53}, Muzzle=V(0,.283,-1.85), UnderAt=side(.12,.2,-1.24)},
	VSN = {Barrel=ALL, Default={"Reflex","None","None","None"}, Sight=V(0,.502,-.29), Irons={.12,-1.69}, Muzzle=V(0,.283,-2.03), UnderAt=side(.12,.2,-1.4)},
	L85 = {Magnified="Attack", Barrel=ALL, Grip=GRIPS, Default={"Reflex","FlashHider","VGrip","None"}, Sight=V(0,.527,-.02), Irons={.46,-.25}, Muzzle=V(0,.355,-1.467), Bare=true, GripAt=V(0,.164,-.86), UnderAt=side(.146,.269,-1.0)},
	AUG = {Magnified="Attack", Barrel=ALL, Default={"Scope15","FlashHider","None","None"}, Sight=V(0,.587,-.2), Irons={.06,-.52}, Muzzle=V(0,.36,-1.745), Bare=true, UnderAt=side(.062,.35,-.86)},
	G36C = {Magnified="Attack", Barrel=ALL, Grip=GRIPS, Default={"Holo","FlashHider","AGrip","None"}, Sight=V(0,.587,-.5), Irons={-.12,-1.02}, Muzzle=V(0,.265,-1.783), Bare=true, GripAt=V(0,.069,-1.25), UnderAt=side(.15,.269,-1.42)},
	C416 = {Magnified="Attack", Barrel=ALL, Grip=GRIPS, Default={"RedDot","FlashHider","VGrip","None"}, Sight=V(0,.489,-.36), Irons={.04,-1.28}, Muzzle=V(0,.322,-1.511), Bare=true, GripAt=V(0,.17,-1.0), UnderAt=side(.152,.322,-1.18)},
	SR25 = {Magnified="Attack", Barrel=ALL, Grip=GRIPS, Default={"Scope","MuzzleBrake","VGrip","None"}, Sight=V(0,.489,-.36), Irons={.04,-1.92}, Muzzle=V(0,.322,-2.411), Bare=true, GripAt=V(0,.17,-1.2), UnderAt=side(.152,.322,-1.75)},
	M249 = {Magnified="Attack", Barrel=ALL, Grip=GRIPS, Default={"Holo","Compensator","VGrip","None"}, Sight=V(0,.52,-.24), Irons={.06,-.48}, Muzzle=V(0,.365,-2.316), Bare=true, GripAt=V(0,.001,-.98), UnderAt=side(.158,.312,-1.25)},
	UMP = {Barrel=ALL, Grip=GRIPS, Default={"Holo","FlashHider","VGrip","None"}, Sight=V(0,.543,-.62), Irons={-.4,-.89}, Muzzle=V(0,.302,-1.729), Bare=true, GripAt=V(0,.132,-1.25), UnderAt=side(.155,.309,-1.34)},
	EVO = {Barrel=ALL, Grip=GRIPS, Default={"RedDot","FlashHider","AGrip","None"}, Sight=V(0,.535,-.36), Irons={.06,-1.17}, Muzzle=V(0,.316,-2.058), Bare=true, GripAt=V(0,.164,-1.12), UnderAt=side(.119,.326,-1.4)},
	Vector = {Barrel=ALL, Default={"Reflex","FlashHider","None","None"}, Sight=V(0,.525,-.4), Irons={.1,-1.36}, Muzzle=V(0,.245,-1.592), Bare=true, UnderAt=side(.111,.24,-1.25)},
	Hornet = {Magnified = "Attack", Barrel = ALL, Grip = GRIPS, Strap = true, Default = {"Holo", "None", "HGrip", "None"}, -- Strap: the horizontal grip is the hand strap it has
		Sight = V(0, .465, -.24), Irons = {.10, -.53}, Muzzle = V(0, .30, -1.13), Fat = 1.05, GripAt = V(0, .035, -.70), UnderAt = side(.112, .27, -.66)},
	Warden = {Sights = {"Iron"}, Barrel = {"Suppressor", "MuzzleBrake", "None"}, Default = {"Iron", "None", "None", "None"},
		Muzzle = V(0, .31, -.755), Fat = .85, UnderAt = below(.118, -.56), Small = .85},
}

-- everything this gun can have in a slot, for that side
function A.Choices(gun, slot, team)
	local e = A.Guns[gun]
	if not e then return {"None"} end
	if slot == "Sight" then
		local list = table.clone(e.Sights or SIGHTS)
		if e.Magnified == "Both" or e.Magnified == "Attack" and team == "Attack" then table.insert(list, "Scope15"); table.insert(list, "Scope") end
		return list
	end
	if slot == "Under" then return {"None", "Laser"} end
	return e[slot] or {"None"}
end
-- whatever was asked for -> a kit this gun and side may have
function A.Check(gun, team, want)
	local e, kit = A.Guns[gun], {}
	want = type(want) == "table" and want or {}
	for i, slot in ipairs(A.Slots) do
		local ok = A.Choices(gun, slot, team)
		kit[slot] = table.find(ok, want[slot]) and want[slot] or e and table.find(ok, e.Default[i]) and e.Default[i] or ok[1]
	end
	for _, slot in ipairs(A.Looks) do kit[slot] = A.LookOf(slot, want[slot]) and want[slot] or "None" end
	return kit
end
local function fitted(kit) return kit.Sight .. "," .. kit.Barrel .. "," .. kit.Grip .. "," .. kit.Under end -- what changes how it shoots
function A.Pack(kit) return fitted(kit) .. "," .. (kit.Skin or "None") .. "," .. (kit.Paint or "None") .. "," .. (kit.Charm or "None") end
function A.Unpack(text) -- (what comes out still has to go through A.Check)
	local t, want = string.split(text, ","), {}
	for i, slot in ipairs(A.Slots) do want[slot] = t[i] end
	for i, slot in ipairs(A.Looks) do want[slot] = t[#A.Slots + i] end
	return want
end
local kits = {} -- the same table every time for the same text
function A.Kit(plr, gun)
	if not A.Guns[gun] then return nil end
	local text = plr and plr:GetAttribute("Att_" .. gun)
	if type(text) ~= "string" then text = "" end
	local key = gun .. ":" .. text
	if not kits[key] then
		kits[key] = A.Check(gun, "Attack", A.Unpack(text)) -- (the server has already checked it for the side)
	end
	return kits[key], key
end

-- ===== the gun with it all on =====
local configs, specs = {}, {}
function A.Config(plr, gun) return A.ConfigOf(gun, (A.Kit(plr, gun))) end
function A.ConfigOf(gun, kit)
	local base = C.Guns[gun]
	if not kit then return base end
	local key = gun .. ":" .. fitted(kit)
	if configs[key] then return configs[key] end
	local g = table.clone(base)
	local ads, up, across, reload, first = 0, 1, 1, 0, 1
	for _, slot in ipairs(A.Slots) do
		local x = A.Items[kit[slot]]
		ads += x.Ads or 0; up *= x.Up or 1; across *= x.Side or 1; reload += x.Reload or 0; first *= x.First or 1
		if x.Settle then g.Settle = x.Settle end
		if x.Damage then g.Damage = math.floor(base.Damage * x.Damage + 0.5) end
		if x.Move then g.Move = 1 + x.Move end
		if x.Falloff then g.FalloffMin = 1 - (1 - base.FalloffMin) * x.Falloff end
		if x.Quiet then g.Quiet = true end
	end
	g.AdsTime = base.AdsTime / (1 + ads)
	for _, k in ipairs({"ReloadTac", "ReloadEmpty", "ReloadStart", "ReloadShell", "ReloadEnd", "ReloadRack"}) do
		if base[k] then g[k] = base[k] / (1 + reload) end
	end
	if up ~= 1 or across ~= 1 or first ~= 1 then
		g.recoil = {}
		for i, r in ipairs(base.recoil) do
			local k = i == 1 and first or 1
			g.recoil[i] = {r[1] * up * k, r[2] * across * k}
		end
		if first ~= 1 and base.recoilLoop == 1 then -- held down, a semi-automatic goes round its list again: only the first shot is eased
			for _, r in ipairs(base.recoil) do table.insert(g.recoil, {r[1] * up, r[2] * across}) end
			g.recoilLoop = #base.recoil + 1
		end
	end
	local sight = A.Items[kit.Sight]
	if sight.Eye and not (kit.Sight == "Iron" and not A.Guns[gun].Irons) then g.EyeDist = sight.Eye end
	if sight.Zoom then
		g.AdsFov = math.deg(2 * math.atan(math.tan(math.rad(C.Shared.HipFov / 2)) / sight.Zoom))
		g.AdsSens = g.AdsFov / base.AdsFov -- the mouse feels the same on the bigger picture
	end
	configs[key] = g
	return g
end
local IRON = V(0, .165, 0) -- the middle of the rear iron sight's ring, over the rail
local function sightAt(gun, kit) -- where the eye lines up
	local e, x = A.Guns[gun], A.Items[kit.Sight]
	if x.Lens then return e.Sight + x.Lens end
	return e.Irons and V(0, e.Sight.Y, e.Irons[1]) + IRON or Specs[gun].Sight
end
local function barrelScale(e) return e.Fat or 1 end
function A.Spec(plr, gun) return A.SpecOf(gun, (A.Kit(plr, gun))) end
function A.SpecOf(gun, kit)
	if not kit or not A.Guns[gun] then return Specs[gun] end
	local key = gun .. ":" .. fitted(kit)
	if specs[key] then return specs[key] end
	local e, s = A.Guns[gun], table.clone(Specs[gun])
	s.Sight = sightAt(gun, kit)
	local b = A.Items[kit.Barrel]
	if e.Muzzle and b.Long then s.Muzzle = e.Muzzle - V(0, 0, b.Long * barrelScale(e)) elseif e.Bare then s.Muzzle = e.Muzzle - V(0, 0, .11) end
	local p = A.Items[kit.Grip]
	if e.GripAt and p.Mesh and not (e.Strap and kit.Grip == "HGrip") then s.LeftPose = p.Pose; s.LeftHand = CF(e.GripAt) * p.Hand end
	specs[key] = s
	return s
end

-- ===== reticles =====
-- drawn on the glass and moved about by AttachClient. put(x, y, w, h, colour, round) in thousandths of a stud from the aim point
local INK = Color3.fromRGB(12, 12, 14)
A.Marks = {
	Circle = function(put,ring) ring(24.5,1.35,RED); put(0,0,1.9,1.9,RED,true) end,
	Dot = function(put) put(0, 0, 7, 7, RED, true) end,
	Holo = function(put, ring) -- a pale ring with four ticks outside it and a dot, as in Mark's picture
		ring(25, 1.5, PALE); put(0, 0, 2.6, 2.6, PALE, true)
		for _, s in ipairs({1, -1}) do put(s * 16.5, 0, 5, 1.5, PALE); put(0, s * 16.5, 1.5, 5, PALE) end
	end,
	Plus = function(put) -- four ticks round a dot (Settings: any 1x sight can have it)
		put(0, 0, 2.2, 2.2, RED, true)
		for _, s in ipairs({1, -1}) do put(s * 10, 0, 11, 1.4, RED); put(0, s * 10, 1.4, 11, RED) end
	end,
	Chevron = function(put) for i = 0, 9 do put(i * 1.5, i * 2.2, 3.4, 3.4, RED, true); put(-i * 1.5, i * 2.2, 3.4, 3.4, RED, true) end end, -- its point is the aim point
	Cross = function(put)
		for _, side in ipairs({-1,1}) do
			for i=0,6 do put(side*i*.55,i*.85,1.6,1.6,RED,true) end
		end
		put(0,15,.95,16,RED)
		put(0,10,11,1,RED)
		put(0,20,7,1,RED)
		put(0,54,.95,62,INK)
	end,
}
local PX = 4 -- pixels to a thousandth of a stud
-- draws a mark. own = {colour, size (1 = as made), clear (0 solid), shape}: the player's choices (Interface). A scope's black post stays black
function A.DrawMark(mid, item, own)
	local x, k, clear = A.Items[item], own.size or 1, own.clear or 0
	mid:ClearAllChildren()
	local function put(px, py, w, h, color, round)
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(.5, .5); f.BorderSizePixel = 0; f.BackgroundColor3 = color ~= INK and own.colour or color
		f.Position = UDim2.fromOffset(px * PX * k, py * PX * k); f.Size = UDim2.fromOffset(math.max(1, w * PX * k), math.max(1, h * PX * k)); f.BackgroundTransparency = clear; f.Parent = mid
		if round then Instance.new("UICorner", f).CornerRadius = UDim.new(.5, 0) end
		return f
	end
	A.Marks[not x.Zoom and own.shape or x.Mark](put, function(size, thick, color)
		local f = put(0, 0, size, size, color, true); f.BackgroundTransparency = 1
		local s = Instance.new("UIStroke"); s.Thickness = math.max(1, thick * PX * k); s.Color = own.colour or color; s.Transparency = clear; s.Parent = f
	end)
end
local function reticle(part, item)
	local x = A.Items[item]
	local g = Instance.new("SurfaceGui")
	g.Name = "Reticle"; g.Face = Enum.NormalId.Back; g.LightInfluence = 0; g.Brightness = 2; g.ClipsDescendants = true
	g.CanvasSize = Vector2.new(math.round(x.Glass.X * 1000 * PX), math.round(x.Glass.Y * 1000 * PX)); g.Parent = part
	local mid = Instance.new("Frame"); mid.Name = "Aim"; mid.BackgroundTransparency = 1; mid.Size = UDim2.fromOffset(0, 0); mid.Position = UDim2.fromScale(.5, .5); mid.Parent = g
	part:SetAttribute("Sight", item)
	A.DrawMark(mid, item, {}) -- (AttachClient redraws it the way its player has it)
end

-- ===== putting it on the model =====
-- simple shapes until the meshes are ready: {size, middle from the mount}
local STAND = {
	RedDot = {V(.2, .26, .3), V(0, .14, 0)}, Reflex = {V(.2, .07, .3), V(0, .035, 0)}, Holo = {V(.26, .15, .3), V(0, .075, 0)}, Bore15 = {V(.1,.1,.2),V(0,.05,-.08)}, Bore25 = {V(.1,.1,.3),V(0,.05,-.1)},
	IronRear = {V(.12, .11, .05), V(0, .055, 0)}, IronFront = {V(.012, .165, .03), V(0, .0825, 0)}, Tip = {V(.09, .09, .11), V(0, 0, -.055)},
	FlashHider = {V(.1, .1, .3), V(0, 0, -.15)}, Compensator = {V(.12, .12, .3), V(0, 0, -.15)}, MuzzleBrake = {V(.15, .13, .33), V(0, 0, -.165)},
	Suppressor = {V(.15, .15, .79), V(0, 0, -.395)}, Extended = {V(.09, .09, .53), V(0, 0, -.265)}, VGrip = {V(.12, .46, .12), V(0, -.22, 0)},
	AGrip = {V(.11, .16, .45), V(0, -.09, 0)}, HGrip = {V(.12, .06, .5), V(0, -.01, 0)}, Laser = {V(.12, .11, .3), V(0, .05, 0)},
	RailShort = {V(.13, .06, .42), V(0, .03, 0)}, RailLong = {V(.13, .06, .84), V(0, .03, 0)},
}
local function meshOf(piece, polished, look) -- (until the paint's on, the plain ones)
	local s = look ~= "Attach" and Skin.Get(look) or Skin.Get("Attach", polished)
	return s and s[piece]
end
function A.Piece(item, paint) -- one attachment by itself, for the menus: a part to clone (nil while it's being made)
	local x = A.Items[item]
	return x and meshOf(x.Mesh or item == "Iron" and "IronRear", false, Skin.Name("Attach", paint))
end
local function own(p, name)
	p.Name = name; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
	return p
end
local function gone(slot, gun, kit) -- is what the gun was modelled with in this slot taken off?
	local e = A.Guns[gun]
	if slot == "Optic" then return true end
	if slot == "Irons" then return (kit.Sight == "Iron") == (e.Irons ~= nil) end -- folded ones make way for raised ones; a gun's own make way for a sight
	if slot == "Grip" then return not (e.Strap and kit.Grip == "HGrip") end
	return true
end
local BLOCKS = {SightBase = true, SightPostL = true, SightPostR = true, SightTop = true, SightTube = true, Foregrip = true, Handle = true, HandleBack = true, HandleFront = true, FrontPost = true,
	HoloMount = true, HoloBody = true, HoloButtons = true, HoloBattery = true, HoloSideL = true, HoloSideR = true, HoloHood = true, Brake = true} -- the same, on the simple stand-in guns
function A.Dress(model, list, gun, kit, polished)
	local e = A.Guns[gun]
	if not e or not kit then return end
	local base = Specs[gun]
	local optic = kit.Sight ~= "Iron" or e.Irons ~= nil
	for i = #list, 1, -1 do
		local name = list[i][1].Name
		local cut = string.match(name, "^Cut_(%a+)_")
		local off = cut and gone(cut, gun, kit)
		if not cut and optic then
			off = base.Keep and base.Keep[name] or BLOCKS[name] and not (gun == "F2" and name:sub(1, 6) == "Handle") -- (the F2's is part of the gun)
		end
		if off then list[i][1]:Destroy(); table.remove(list, i) end
	end
	local look = Skin.Name("Attach", kit.Paint)
	local function add(piece, at, k, name)
		k = k or V(1, 1, 1)
		local mesh, stand = meshOf(piece, polished, look), STAND[piece]
		local function make(m)
			local p, c
			if m then p, c = m.part:Clone(), m.c; p.Size = m.part.Size * k
			else
				p, c = Instance.new("Part"), stand[2]; p.Size = stand[1] * k
				p.Color = Color3.fromRGB(38, 40, 43); p.Material = Enum.Material.SmoothPlastic
			end
			p.Anchored = list[1] == nil or list[1][1].Anchored; p.CastShadow = not polished
			return own(p, name or "At" .. piece), c * k
		end
		local p, c = make(mesh)
		local entry = {p, at * CF(c)}
		p.Parent = model
		table.insert(list, entry)
		local size0, c0 = p.Size, c
		local function better() -- the mesh or its polish has arrived: swap it where it is (a smaller copy on an operator stays smaller)
			local m = meshOf(piece, polished, look)
			local old = entry[1]
			if not m or not old.Parent then return end
			local shrink = old.Size.X / size0.X
			local new, c1 = make(m)
			size0 = new.Size
			new.Size *= shrink; new.CastShadow = old.CastShadow; new.LocalTransparencyModifier = old.LocalTransparencyModifier
			new.CFrame = old.CFrame * CF((c1 - c0) * shrink)
			entry[2] = entry[2] * CF((c1 - c0) * shrink); c0 = c1
			new.Parent = old.Parent; entry[1] = new; old:Destroy()
		end
		if not mesh then Skin.OnReady("Attach", better) end
		if look ~= "Attach" then if not Skin.Get(look) then Skin.OnReady(look, better) end
		elseif polished and not Skin.Polished("Attach") then Skin.OnReady("Attach", better, true) end
	end
	local x = A.Items[kit.Sight]
	if x.Mesh then
		add(x.Mesh, CF(e.Sight))
		local glass = Instance.new("Part") -- a tint, not Glass: Roblox hides smoke and other see-through things behind that
		glass.Size = x.Round and V(.004, x.Glass.X, x.Glass.Y) or x.Glass; glass.Shape = x.Round and Enum.PartType.Cylinder or Enum.PartType.Block
		glass.Color = Color3.fromRGB(150, 190, 205); glass.Material = Enum.Material.SmoothPlastic; glass.Transparency = .94; glass.Anchored = list[1][1].Anchored; glass.CastShadow = false
		own(glass, "AtGlass").Parent = model
		local at = CF(e.Sight + x.Lens)
		table.insert(list, {glass, at * (x.Round and CFrame.Angles(0, math.rad(90), 0) or CF())})
		if polished then -- only the one looking through it sees the reticle
			local r = Instance.new("Part"); r.Size = x.Glass; r.Transparency = 1; r.Anchored = true; r.CastShadow = false
			own(r, "AtReticle"):SetAttribute("Round", x.Round == true); r.Parent = model
			reticle(r, kit.Sight)
			table.insert(list, {r, at * CF(0, 0, .006)})
		end
	elseif e.Irons then
		add("IronRear", CF(0, e.Sight.Y, e.Irons[1])); add("IronFront", CF(0, e.Sight.Y, e.Irons[2]))
	end
	local b = A.Items[kit.Barrel]
	local fat = barrelScale(e)
	if b.Flash then model:SetAttribute("FlashScale", b.Flash) end
	if b.Mesh and e.Muzzle then add(b.Mesh, CF(e.Muzzle), V(fat, fat, fat)) elseif e.Bare then add("Tip", CF(e.Muzzle)) end
	local p = A.Items[kit.Grip]
	if p.Mesh and e.GripAt and not (e.Strap and kit.Grip == "HGrip") then add(p.Mesh, CF(e.GripAt)) end
	if kit.Under == "Laser" then local s = e.Small or 1; add("Laser", e.UnderAt, V(s, s, s)) end
	if A.Charms[kit.Charm] then
		local ring = CF(e.CharmAt or V(-.13, .13, -.62))
		for _, c in ipairs(A.Charm(kit.Charm)) do
			c[1].Anchored = list[1] == nil or list[1][1].Anchored; c[1].Parent = model
			table.insert(list, {c[1], ring * c[2]})
		end
	end
	for _, r in ipairs(e.Rails or {}) do
		local when = r[3]
		if when == "Optic" and kit.Sight ~= "Iron" or when == "Grip" and e.GripAt or when == "Under" and kit.Under == "Laser" then add(r[1], r[2], r[4], "AtRail") end
	end
end

-- what a gun's tool has to say about its attachments, for the sound of its shots (GunSound) and their flash (GunClient); set by the server
function A.Mark(tool, plr)
	local b = A.Items[A.Kit(plr, tool:GetAttribute("GunId")).Barrel]
	tool:SetAttribute("Suppressed", b.Quiet or nil); tool:SetAttribute("FlashScale", b.Flash)
end

function A.Init(all) Specs = all end
return A

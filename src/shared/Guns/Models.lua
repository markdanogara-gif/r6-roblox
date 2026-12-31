-- Gun models. The real ones are textured meshes from Guns/Skin (made by tools/models/guns.py). The part lists below hold the
-- points the game uses, the see-through bits of the sights (Keep) and a simple stand-in until the mesh is ready. Origin = the firing hand's grip point.
-- -Z is forward (muzzle), +Y is up. Each part: {name, size, pos, rotXdeg, colour, material}
-- Points: Sight = where the eye lines up when aiming, Muzzle. RightHand / LeftHand = where the first-person hands
-- go (see Guns/Arms for what each LeftPose holds).

local M = {}
local RunService = game:GetService("RunService")
local Skin = require(script.Parent:WaitForChild("Skin"))
M.Attach = require(script.Parent:WaitForChild("Attachments"))
local COL = {
	metal = Color3.fromRGB(34, 36, 40),
	poly = Color3.fromRGB(56, 60, 64),
	tan = Color3.fromRGB(138, 118, 90),
	olive = Color3.fromRGB(78, 84, 62),
	steel = Color3.fromRGB(90, 94, 100),
	glass = Color3.fromRGB(120, 160, 170),
	dot = Color3.fromRGB(255, 50, 40),
	glow = Color3.fromRGB(230, 255, 120),
}
local V = Vector3.new
local MET, PLA, GLS, NEO = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Glass, Enum.Material.Neon

M.Specs = {
	Ridgeback = {
		parts = {
			{"Receiver", V(.28,.36,1.3), V(0,.25,-.35), 0, "metal", MET},
			{"Handguard", V(.27,.3,1.0), V(0,.26,-1.48), 0, "tan", PLA},
			{"GuardVent", V(.29,.08,.8), V(0,.3,-1.48), 0, "metal", MET},
			{"Barrel", V(.09,.09,.6), V(0,.28,-2.25), 0, "metal", MET},
			{"Brake", V(.15,.15,.22), V(0,.28,-2.62), 0, "steel", MET},
			{"Stock", V(.18,.3,.9), V(0,.18,.75), 0, "tan", PLA},
			{"StockTube", V(.12,.12,.5), V(0,.3,.3), 0, "metal", MET},
			{"ButtPad", V(.22,.48,.08), V(0,.12,1.22), 0, "metal", PLA},
			{"Grip", V(.16,.42,.22), V(0,-.1,.08), -15, "tan", PLA},
			{"TriggerGuard", V(.06,.04,.34), V(0,.02,-.14), 0, "metal", MET},
			{"Mag", V(.16,.56,.3), V(0,-.14,-.68), 12, "poly", PLA},
			{"Rail", V(.14,.05,1.4), V(0,.455,-.7), 0, "metal", MET},
			{"SightBase", V(.18,.08,.34), V(0,.52,-.36), 0, "metal", MET},
			{"SightPostL", V(.03,.22,.05), V(-.1,.66,-.46), 0, "metal", MET},
			{"SightPostR", V(.03,.22,.05), V(.1,.66,-.46), 0, "metal", MET},
			{"SightTop", V(.23,.03,.05), V(0,.785,-.46), 0, "metal", MET},
			{"SightLens", V(.17,.2,.01), V(0,.66,-.46), 0, "glass", GLS, 0.8},
			{"Dot", V(.018,.018,.005), V(0,.65,-.47), 0, "dot", NEO},
		},
		Sight = V(0,.65,-.46), Muzzle = V(0,.28,-2.75), LeftPose = "Support", LeftHand = CFrame.new(-.02,.15,-1.45), Mag = "Mag",
		Keep = {SightLens = true, Dot = true}, Port = V(.14,.3,-.45), Finish = {how = "Catch", pose = "Hold", hand = CFrame.new(-.2,.24,-.42)},
	},
	-- SMG 11: compact boxy machine pistol, mag through the grip, short threaded barrel,
	-- front hand strap, wire stock, top rail with a Holo A style sight (open hood, ring + dot).
	Hornet = {
		parts = {
			{"Receiver", V(.24,.3,1.0), V(0,.25,-.28), 0, "metal", MET},
			{"LowerFrame", V(.22,.06,.8), V(0,.07,-.32), 0, "poly", PLA},
			{"EjectPort", V(.01,.08,.24), V(.121,.31,-.36), 0, "steel", MET},
			{"BoltKnob", V(.06,.05,.06), V(0,.425,-.7), 0, "steel", MET},
			{"Grip", V(.15,.4,.22), V(0,-.12,.03), -6, "poly", PLA},
			{"Mag", V(.11,.62,.17), V(0,-.47,.06), -6, "metal", MET},
			{"TriggerGuard", V(.05,.035,.32), V(0,-.02,-.22), 0, "poly", PLA},
			{"GuardFront", V(.05,.14,.035), V(0,.04,-.37), 0, "poly", PLA},
			{"Trigger", V(.03,.09,.03), V(0,.03,-.17), 8, "steel", MET},
			{"Barrel", V(.09,.09,.26), V(0,.3,-.9), 0, "metal", MET},
			{"Thread", V(.11,.11,.1), V(0,.3,-1.08), 0, "steel", MET},
			{"StrapLoop", V(.2,.05,.05), V(0,.1,-.74), 0, "poly", PLA},
			{"Strap", V(.17,.26,.03), V(0,-.04,-.8), 0, "poly", PLA},
			{"StockHinge", V(.22,.08,.08), V(0,.3,.25), 0, "steel", MET},
			{"StockBarL", V(.03,.03,.72), V(-.085,.3,.6), 0, "steel", MET},
			{"StockBarR", V(.03,.03,.72), V(.085,.3,.6), 0, "steel", MET},
			{"StockBarLow", V(.03,.03,.6), V(0,.12,.66), 14, "steel", MET},
			{"ButtPlate", V(.22,.3,.05), V(0,.2,.97), 0, "metal", PLA},
			{"Rail", V(.12,.04,.92), V(0,.42,-.28), 0, "metal", MET},
			{"RailN1", V(.14,.02,.03), V(0,.445,.1), 0, "metal", MET},
			{"RailN2", V(.14,.02,.03), V(0,.445,.0), 0, "metal", MET},
			{"RailN3", V(.14,.02,.03), V(0,.445,-.5), 0, "metal", MET},
			{"RailN4", V(.14,.02,.03), V(0,.445,-.6), 0, "metal", MET},
			-- Holo A style sight
			{"HoloMount", V(.15,.06,.34), V(0,.47,-.27), 0, "metal", MET},
			{"HoloBody", V(.21,.09,.38), V(0,.545,-.27), 0, "poly", PLA},
			{"HoloButtons", V(.1,.03,.08), V(0,.6,-.1), 0, "steel", MET},
			{"HoloBattery", V(.05,.07,.14), V(.13,.545,-.32), 0, "metal", MET},
			{"HoloSideL", V(.03,.21,.26), V(-.095,.695,-.33), 0, "poly", PLA},
			{"HoloSideR", V(.03,.21,.26), V(.095,.695,-.33), 0, "poly", PLA},
			{"HoloHood", V(.22,.03,.28), V(0,.815,-.33), 0, "poly", PLA},
			{"HoloLens", V(.16,.2,.01), V(0,.695,-.45), 0, "glass", GLS, 0.85},
			{"Reticle", V(.14,.14,.005), V(0,.69,-.44), 0, "glow", PLA, 1},
		},
		Sight = V(0,.69,-.33), Muzzle = V(0,.3,-1.15), LeftPose = "Grip", LeftHand = CFrame.new(0,.02,-.88), Mag = "Mag",
		Finish = {how = "Pull", d = V(0,0,.16), pose = "Hold", hand = CFrame.new(-.06,.52,-.78)}, Port = V(.12,.31,-.36),
		Reticle = {part = "Reticle", color = Color3.fromRGB(255, 60, 50)},
		Keep = {HoloLens = true, Reticle = true},
	},
	-- ===== the Siege weapons (tools/models/siege.py) =====
	-- Moves = the mesh parts that move and how: d = furthest travel, or turn (degrees) about pivot. lock = stays back when empty.
	-- Finish = the end of an empty reload: Pull that part back and let go, or hit the bolt Catch; hand = where the left hand is for it.
	-- Port = where cases come out. MagTurn = the magazine rocks out about this point. Feed... = shells going into a tube.
	M4 = {
		parts = {
			{"Upper", V(.165,.22,.8), V(0,.33,-.25), 0, "olive", MET}, {"Lower", V(.15,.2,.75), V(0,.13,-.2), 0, "olive", MET},
			{"Handguard", V(.21,.21,1.06), V(0,.322,-1.2), 0, "metal", MET}, {"Barrel", V(.08,.08,.55), V(0,.322,-2.0), 0, "steel", MET},
			{"Stock", V(.15,.3,.75), V(0,.24,1.05), 0, "tan", PLA}, {"Tube", V(.1,.1,.5), V(0,.31,.5), 0, "metal", MET},
			{"Grip", V(.14,.42,.22), V(0,-.1,.08), -15, "tan", PLA}, {"Foregrip", V(.12,.4,.12), V(0,.02,-1.01), 0, "tan", PLA},
			{"Mag", V(.12,.6,.27), V(0,-.25,-.5), 10, "steel", MET}, {"Rail", V(.12,.06,2.0), V(0,.46,-.85), 0, "metal", MET},
			{"SightBase", V(.165,.11,.33), V(0,.54,-.36), 0, "tan", PLA},
			{"Lens", V(.17,.182,.008), V(0,.692,-.47), 0, "glass", GLS, 0.88}, {"Reticle", V(.12,.12,.005), V(0,.692,-.462), 0, "glow", PLA, 1},
		},
		Sight = V(0,.692,-.46), Muzzle = V(0,.322,-2.28), LeftPose = "Hold", LeftHand = CFrame.new(0,.06,-1.09), Mag = "Mag",
		Reticle = {part = "Reticle", color = Color3.fromRGB(255, 60, 50)}, Keep = {Lens = true, Reticle = true},
		Moves = {Bolt = {d = V(0,0,.3), lock = true}, Charge = {d = V(0,0,.3)}, Trigger = {pivot = V(0,.11,-.16), turn = 14}},
		Finish = {how = "Pull", part = "Charge", pose = "Hold", hand = CFrame.new(-.1,.5,.02)}, Port = V(.1,.35,-.43),
	},
	R4C = {
		parts = {
			{"Upper", V(.165,.22,.8), V(0,.33,-.25), 0, "metal", MET}, {"Lower", V(.15,.2,.75), V(0,.13,-.2), 0, "metal", MET},
			{"Handguard", V(.2,.2,.77), V(0,.322,-1.05), 0, "poly", PLA}, {"Barrel", V(.08,.08,.32), V(0,.322,-1.58), 0, "steel", MET},
			{"Stock", V(.13,.34,.7), V(0,.23,.83), 0, "poly", PLA}, {"Tube", V(.1,.1,.4), V(0,.31,.4), 0, "metal", MET},
			{"Grip", V(.14,.42,.22), V(0,-.1,.08), -15, "poly", PLA}, {"Mag", V(.12,.6,.27), V(0,-.25,-.5), 10, "steel", MET},
			{"Rail", V(.12,.06,1.6), V(0,.46,-.65), 0, "metal", MET}, {"SightBase", V(.165,.11,.33), V(0,.54,-.36), 0, "poly", PLA},
			{"Lens", V(.17,.182,.008), V(0,.692,-.47), 0, "glass", GLS, 0.88}, {"Reticle", V(.12,.12,.005), V(0,.692,-.462), 0, "glow", PLA, 1},
		},
		Sight = V(0,.692,-.46), Muzzle = V(0,.322,-1.75), LeftPose = "Support", LeftHand = CFrame.new(-.02,.21,-1.02), Mag = "Mag",
		Reticle = {part = "Reticle", color = Color3.fromRGB(255, 60, 50)}, Keep = {Lens = true, Reticle = true},
		Moves = {Bolt = {d = V(0,0,.3), lock = true}, Charge = {d = V(0,0,.3)}, Trigger = {pivot = V(0,.11,-.16), turn = 14}},
		Finish = {how = "Pull", part = "Charge", pose = "Hold", hand = CFrame.new(-.1,.5,.02)}, Port = V(.1,.35,-.43),
	},
	AK12 = {
		parts = {
			{"Receiver", V(.175,.33,1.15), V(0,.27,-.3), 0, "metal", MET}, {"Handguard", V(.19,.3,.92), V(0,.29,-1.32), 0, "poly", PLA},
			{"Barrel", V(.07,.07,1.05), V(0,.224,-2.3), 0, "steel", MET}, {"FrontSight", V(.05,.25,.08), V(0,.32,-2.4), 0, "metal", MET},
			{"Stock", V(.14,.3,.75), V(0,.23,.95), 0, "poly", PLA}, {"Tube", V(.11,.15,.35), V(0,.22,.45), 0, "metal", MET},
			{"Grip", V(.14,.42,.24), V(0,-.12,.1), -15, "poly", PLA}, {"Mag", V(.13,.75,.28), V(0,-.24,-.6), 14, "poly", PLA},
			{"Rail", V(.12,.06,1.85), V(0,.47,-.74), 0, "metal", MET}, {"SightTube", V(.2,.2,.3), V(0,.68,-.42), 0, "poly", PLA, 0.7},
			{"Dot", V(.014,.014,.004), V(0,.657,-.44), 0, "dot", NEO},
		},
		Sight = V(0,.657,-.42), Muzzle = V(0,.224,-2.83), LeftPose = "Support", LeftHand = CFrame.new(-.02,.1,-1.3), Mag = "Mag", Keep = {Dot = true},
		Moves = {Bolt = {d = V(0,0,.32)}, Trigger = {pivot = V(0,.12,-.16), turn = 14}}, MagTurn = {pivot = V(0,.11,-.71), deg = 26},
		Finish = {how = "Pull", part = "Bolt", pose = "Hold", hand = CFrame.new(-.22,.42,-.94)}, Port = V(.1,.34,-.66),
	},
	F2 = {
		parts = {
			{"Butt", V(.2,.45,1.1), V(0,.25,.95), 0, "poly", PLA}, {"Body", V(.18,.2,1.5), V(0,.2,-.4), 0, "poly", PLA},
			{"Handle", V(.11,.09,1.45), V(0,.62,-.4), 0, "metal", MET}, {"HandleBack", V(.11,.35,.14), V(0,.45,.3), 0, "metal", MET},
			{"HandleFront", V(.11,.35,.14), V(0,.45,-1.09), 0, "metal", MET}, {"Barrel", V(.07,.07,.6), V(0,.287,-1.45), 0, "steel", MET},
			{"Grip", V(.14,.42,.24), V(0,-.1,.08), -12, "poly", PLA}, {"Mag", V(.115,.6,.25), V(0,-.2,.64), 0, "steel", MET},
			{"SightTube", V(.2,.2,.3), V(0,.9,-.5), 0, "poly", PLA, 0.7}, {"Dot", V(.014,.014,.004), V(0,.885,-.52), 0, "dot", NEO},
		},
		Sight = V(0,.885,-.5), Muzzle = V(0,.287,-1.79), LeftPose = "Support", LeftHand = CFrame.new(-.02,.11,-.78), Mag = "Mag", Keep = {Dot = true},
		Moves = {Bolt = {d = V(0,0,.32)}, Charge = {d = V(0,0,.46)}, Trigger = {pivot = V(0,.12,-.19), turn = 14}},
		Finish = {how = "Pull", part = "Charge", pose = "Hold", hand = CFrame.new(-.1,.56,-.5)}, Port = V(.11,.3,.65),
	},
	M590A1 = {
		parts = {
			{"Receiver", V(.2,.26,.88), V(0,.2,-.41), 0, "metal", MET}, {"Barrel", V(.1,.1,2.22), V(0,.265,-1.95), 0, "metal", MET},
			{"Tube", V(.09,.09,2.1), V(0,.137,-1.9), 0, "metal", MET}, {"Pump", V(.185,.16,.88), V(0,.13,-1.75), 0, "poly", PLA},
			{"Wrist", V(.16,.22,.5), V(0,.06,.24), 24, "poly", PLA}, {"Stock", V(.165,.45,1.0), V(0,-.1,.93), 0, "poly", PLA},
			{"Rail", V(.12,.06,.57), V(0,.36,-.56), 0, "metal", MET}, {"RearSight", V(.07,.02,.03), V(0,.395,-.32), 0, "metal", MET},
			{"FrontSight", V(.016,.1,.03), V(0,.385,-3.03), 0, "metal", MET}, {"Shell", V(.09,.09,.3), V(0,0,0), 0, "dot", PLA},
		},
		Sight = V(0,.435,-.32), Muzzle = V(0,.265,-3.08), LeftPose = "Support", LeftHand = CFrame.new(-.02,.0,-1.5),
		RightHand = CFrame.new(0,.1,.2) * CFrame.Angles(math.rad(-42),0,0) * CFrame.new(0,.1,-.08),
		Moves = {Bolt = {d = V(0,0,.32)}, Pump = {d = V(0,0,.42)}, Trigger = {pivot = V(0,.08,-.17), turn = 14}},
		Port = V(.12,.26,-.6), Feed = CFrame.new(0,.05,-.58) * CFrame.Angles(math.rad(8),0,0), FeedPush = .3, FeedHand = CFrame.new(-.03,.0,.02) * CFrame.Angles(math.rad(-38),0,math.rad(12)),
	},
	TCSG12 = {
		parts = {
			{"Upper", V(.2,.35,1.03), V(0,.4,-.32), 0, "olive", MET}, {"Lower", V(.18,.3,.9), V(0,.12,-.25), 0, "tan", PLA},
			{"Handguard", V(.26,.33,.83), V(0,.34,-1.21), 0, "metal", MET}, {"Barrel", V(.11,.11,.25), V(0,.432,-1.73), 0, "metal", MET},
			{"Stock", V(.13,.5,1.2), V(0,.3,1.0), 0, "tan", PLA}, {"Grip", V(.14,.42,.24), V(0,-.1,.08), -15, "tan", PLA},
			{"Mag", V(.17,.75,.4), V(0,-.4,-.55), 14, "poly", PLA}, {"Handle", V(.09,.06,.75), V(0,.75,-.35), 0, "metal", MET},
			{"HandleBack", V(.09,.25,.12), V(0,.65,-.0), 0, "metal", MET}, {"HandleFront", V(.09,.25,.1), V(0,.65,-.77), 0, "metal", MET},
			{"FrontPost", V(.02,.3,.03), V(0,.63,-1.76), 0, "metal", MET},
		},
		Sight = V(0,.78,-.02), Muzzle = V(0,.432,-1.86), LeftPose = "Support", LeftHand = CFrame.new(-.02,.13,-1.2), Mag = "Mag",
		Moves = {Bolt = {d = V(0,0,.3), lock = true}, Trigger = {pivot = V(0,.11,-.19), turn = 14}},
		Finish = {how = "Catch", pose = "Hold", hand = CFrame.new(-.22,.22,-.41)}, Port = V(.12,.437,-.54),
	},
	Warden = {
		parts = {
			{"Slide", V(.16,.2,.86), V(0,.3,-.3), 0, "metal", MET},
			{"Frame", V(.15,.12,.76), V(0,.15,-.28), 0, "poly", PLA},
			{"Grip", V(.15,.5,.24), V(0,-.1,.04), -12, "poly", PLA},
			{"TriggerGuard", V(.05,.04,.26), V(0,.03,-.18), 0, "poly", PLA},
			{"Mag", V(.12,.1,.2), V(0,-.36,.08), -12, "metal", MET},
			{"Barrel", V(.07,.07,.06), V(0,.3,-.75), 0, "steel", MET},
			{"RearL", V(.035,.05,.04), V(-.045,.425,.08), 0, "metal", MET},
			{"RearR", V(.035,.05,.04), V(.045,.425,.08), 0, "metal", MET},
			{"Front", V(.025,.05,.03), V(0,.425,-.68), 0, "metal", MET},
			{"FrontDot", V(.012,.012,.005), V(0,.43,-.696), 0, "glow", NEO},
		},
		Sight = V(0,.43,.08), Muzzle = V(0,.3,-.8), LeftPose = "Hold", LeftHand = CFrame.new(-.05,-.04,-.05), Mag = "Mag",
		Keep = {FrontDot = true}, Port = V(.08,.36,-.28), Finish = {how = "Catch", pose = "Hold", hand = CFrame.new(-.09,.06,-.09)},
		Moves = {Slide = {d = V(0,0,.19), lock = true}, FrontDot = {d = V(0,0,.19), lock = true}, Front = {d = V(0,0,.19), lock = true}, RearL = {d = V(0,0,.19), lock = true}, RearR = {d = V(0,0,.19), lock = true}},
	},
}

M.Specs.ITA12 = { -- a short pump shotgun with no stock (tools/blender/ita12.py)
	parts = {
		{"Receiver", V(.19,.27,.98), V(0,.2,-.36), 0, "metal", MET}, {"Barrel", V(.13,.13,1.24), V(0,.275,-1.42), 0, "metal", MET},
		{"Tube", V(.11,.11,1.1), V(0,.135,-1.33), 0, "metal", MET}, {"Pump", V(.19,.2,.56), V(0,.12,-1.27), 0, "poly", PLA},
		{"Grip", V(.15,.5,.22), V(0,-.17,.1), -14, "poly", PLA}, {"Rail", V(.12,.04,.72), V(0,.365,-.4), 0, "metal", MET},
		{"RearSight", V(.07,.02,.03), V(0,.40,-.09), 0, "metal", MET}, {"FrontSight", V(.018,.1,.03), V(0,.39,-1.945), 0, "metal", MET},
		{"Shell", V(.09,.09,.28), V(0,0,0), 0, "dot", PLA},
	},
	Sight = V(0,.437,-.09), Muzzle = V(0,.275,-2.06), LeftPose = "Support", LeftHand = CFrame.new(-.02,-.02,-1.25),
	Moves = {Bolt = {d = V(0,0,.26)}, Pump = {d = V(0,0,.32)}, Trigger = {pivot = V(0,.06,-.17), turn = 14}},
	Port = V(.1,.27,-.47), Feed = CFrame.new(0,.03,-.52) * CFrame.Angles(math.rad(8),0,0), FeedPush = .28, FeedHand = CFrame.new(-.03,.0,.02) * CFrame.Angles(math.rad(-38),0,math.rad(12)),
	Mounts = {Rail = {.386, -.05, -.75}},
	Present = CFrame.new(-.05, .14, -.06) * CFrame.Angles(math.rad(14), math.rad(6), math.rad(-26)),
	PresentPort = CFrame.new(-.05, .12, -.10) * CFrame.Angles(math.rad(18), math.rad(3), math.rad(12)),
}
for id, tip in pairs({P90=-.969,MP7=-1.27,MP5=-1.85,VSN=-2.03}) do
	local short=id=="MP7" or id=="P90"
	local mag=short and .06 or -.61
	M.Specs[id]={
		parts={
			{"Receiver",V(.22,.33,.52-tip),V(0,.25,(tip+.24+.28)/2),0,"metal",MET},
			{"Grip",V(.16,.57,.21),V(0,-.198,.05),short and -7 or -18,"poly",PLA},
			{"Mag",V(.13,.69,.19),V(0,short and -.53 or -.44,mag),11,"steel",MET},
			{"Stock",V(.15,.1,.84),V(0,.23,.69),0,"metal",MET},
			{"Butt",V(.2,.54,.12),V(0,.02,1.1),0,"poly",PLA},
		},
		Sight=V(0,.667,.12),Muzzle=V(0,.283,tip),Port=V(.13,.27,-.25),
		LeftPose=short and "Grip" or "Support", LeftHand=short and CFrame.new(0,-.06,-.82) or CFrame.new(0,.095,-1.14),
		Mag="Mag",Moves={Charge={d=V(0,0,.21)}},
		Finish={how="Pull",part="Charge",pose="Hold",hand=CFrame.new(-.14,.36,id=="MP5" and -.73 or -.39)},
		Present=CFrame.new(-.05,.13,-.06)*CFrame.Angles(.26,.08,-.3),
		Mounts={Rail={.502,.22,-.86},Thread=V(0,.283,tip)}
	}
	if id=="P90" then
		local spec=M.Specs[id]
		spec.parts[3]={"Mag",V(.21,.13,1.27),V(0,.37,-.117),0,"steel",MET}
		spec.parts[4]={"Stock",V(.26,.64,.49),V(0,-.026,.735),0,"poly",PLA}
		spec.parts[5]={"Butt",V(.27,.65,.054),V(0,-.026,.987),0,"poly",PLA}
		spec.LeftHand=CFrame.new(0,-.1,-.66)
		spec.Sight,spec.Muzzle=V(0,.692,-.206),V(0,.235,tip)
		spec.Mounts={Rail={.606,-.16,-.78},Thread=spec.Muzzle}
		spec.Finish.hand=CFrame.new(-.16,.21,-.64)
		spec.TopFeed=true
	end
end

-- the guns of tools/models/arsenal.py, measured off the meshes. tip = the muzzle {height, z}, rail = {top of its teeth, back, front},
-- mag = {y, z, how long}, left = where the other hand holds it, charge = the handle's {x, y, z}, grip = {y, z, lean}, trigger = its pivot {y, z},
-- port = {y, z}, bolt = how far the bolt runs, sight = where the eye point sits along the rail; the bolt is pulled at the end of a reload from empty
for id, d in pairs({
	L85 = {tip={.355,-1.467}, rail={.527,.58,-.31}, mag={-.23,.50,.63}, left=CFrame.new(0,.13,-.86), charge=V(.13,.45,.43), grip={-.06,0,-19}, trigger={.19,-.27}, port={.374,.66}, back=1.42, sight=.1},
	AUG = {tip={.36,-1.745}, rail={.587,.11,-.58}, mag={-.15,.42,.64}, left=CFrame.new(0,.2,-.95), charge=V(-.15,.38,-.68), grip={-.09,0,-17}, trigger={.19,-.25}, port={.394,.53}, back=1.3, sight=-.12},
	G36C = {tip={.265,-1.783}, rail={.587,-.04,-1.09}, mag={-.29,-.57,.66}, left=CFrame.new(0,.08,-1.25), charge=V(-.14,.41,-.36), grip={-.15,.12,-27}, trigger={.04,-.12}, port={.286,-.48}, back=1.26, sight=-.36},
	C416 = {tip={.322,-1.511}, rail={.489,.144,-1.37}, mag={-.26,-.52,.62}, left=CFrame.new(0,.16,-1.0), charge=V(-.11,.425,.15), grip={-.12,.14,-15}, trigger={.11,-.16}, port={.35,-.43}, back=1.2, sight=-.36},
	SR25 = {tip={.322,-2.411}, rail={.489,.15,-2.03}, mag={-.13,-.52,.36}, left=CFrame.new(0,.16,-1.2), charge=V(-.11,.425,.17), grip={-.06,0,-21}, trigger={.11,-.17}, port={.35,-.47}, back=1.13, sight=-.36},
	M249 = {tip={.365,-2.316}, rail={.52,.12,-.54}, mag={-.05,-.48,.42}, left=CFrame.new(0,.02,-1.02), charge=V(.17,.235,-.42), grip={-.08,.08,-22}, trigger={.11,-.13}, port={.285,-.48}, back=1.1, sight=-.18},
	UMP = {tip={.302,-1.729}, rail={.543,-.34,-.95}, mag={-.35,-.8,.86}, left=CFrame.new(0,.12,-1.2), charge=V(-.16,.433,-.89), grip={-.11,0,-22}, trigger={.09,-.25}, port={.316,-.63}, back=1.28, sight=-.5},
	EVO = {tip={.316,-2.058}, rail={.535,.13,-1.23}, mag={-.13,-.58,.62}, left=CFrame.new(0,.15,-1.1), charge=V(-.14,.446,-.86), grip={0,.04,-28}, trigger={.17,-.2}, port={.374,-.37}, back=1.15, sight=-.36},
	Vector = {tip={.245,-1.592}, rail={.525,.17,-1.44}, mag={-.5,-.63,.85}, left=CFrame.new(0,.11,-1.15), charge=V(-.13,.224,-.87), grip={.085,-.01,-17}, trigger={.31,-.25}, port={.365,-.9}, back=1.15, sight=-.36},
}) do
	local tip = V(0, d.tip[1], d.tip[2])
	M.Specs[id] = {
		parts = {
			{"Receiver", V(.22,.33,.9), V(0,.24,-.12), 0, "metal", MET}, {"Barrel", V(.12,.12,-.5-d.tip[2]), V(0,d.tip[1],(d.tip[2]-.5)/2), 0, "metal", MET},
			{"Grip", V(.16,.55,.21), V(0,d.grip[1],d.grip[2]), d.grip[3], "poly", PLA}, {"Mag", V(id=="M249" and .3 or .13,d.mag[3],id=="M249" and .54 or .2), V(0,d.mag[1],d.mag[2]), id=="M249" and 0 or 8, "steel", MET},
			{"Stock", V(.15,.2,d.back-.3), V(0,.2,(d.back+.3)/2), 0, "poly", PLA}, {"Butt", V(.2,.5,.1), V(0,.08,d.back), 0, "poly", PLA},
		},
		Sight = V(0,d.rail[1]+.125,d.sight+.4), Muzzle = tip, Port = V(.13,d.port[1],d.port[2]),
		LeftPose = d.hold and "Grip" or "Support", LeftHand = d.left, Mag = "Mag", Moves = {Bolt = {d = V(0,0,.24), lock = true}, Charge = {d = V(0,0,.24)}, Trigger = {pivot = V(0,d.trigger[1],d.trigger[2]), turn = 14}},
		Finish = {how = "Pull", part = "Charge", pose = "Hold", hand = CFrame.new(d.charge)},
		Present = d.mag[2] > 0 and CFrame.new(-.08,.36,-.62) * CFrame.Angles(math.rad(22),math.rad(9),math.rad(-26)) or CFrame.new(-.05,.13,-.06) * CFrame.Angles(.26,.08,-.3),
		Mounts = {Rail = d.rail, Thread = tip},
	}
end

-- Where things bolt on, measured off the meshes: Rail = {height of the top of its teeth, back end, front end} of the top rail,
-- Thread = the barrel's own end under the muzzle device (nil: none is fitted). tools/models keeps these when a gun is remodelled.
for id, at in pairs({
	Ridgeback = {Rail = {.512, .22, -2.0}, Thread = V(0,.285,-2.40)}, Hornet = {Rail = {.465, .20, -.62}, Thread = V(0,.30,-1.13)},
	M4 = {Rail = {.489, .144, -1.71}, Thread = V(0,.322,-2.07)}, R4C = {Rail = {.489, .144, -1.42}, Thread = V(0,.322,-1.535)},
	AK12 = {Rail = {.502, .188, -1.66}, Thread = V(0,.224,-2.636)}, F2 = {Rail = {.73, -.233, -.795}, Thread = V(0,.287,-1.566)},
	M590A1 = {Rail = {.393, -.28, -.85}}, TCSG12 = {Rail = {.553, -.81, -1.62}}, Warden = {},
}) do M.Specs[id].Mounts = at end

for _, spec in pairs(M.Specs) do -- the firing hand goes round the Grip part
	for _, d in ipairs(spec.parts) do
		if d[1] == "Grip" then spec.RightHand = CFrame.new(d[3]) * CFrame.Angles(math.rad(d[4]), 0, 0) * CFrame.new(0, .1, -.08) end
	end
end

-- how a gun is held while its magazine is changed: near its ready position, tipped just far enough to see the well.
-- PresentBolt = the same while the bolt is worked at the end (left out: about half of Present)
local PRESENT = CFrame.new(-.05, .07, -.04) * CFrame.Angles(math.rad(15), math.rad(5), math.rad(-17))
for _, id in ipairs({"Ridgeback", "M4", "R4C", "AK12", "TCSG12"}) do M.Specs[id].Present = PRESENT end
M.Specs.F2.Present = CFrame.new(-.10, .42, -.88) * CFrame.Angles(math.rad(23), math.rad(10), math.rad(-27)) -- its magazine is behind the grip
M.Specs.Hornet.Present = CFrame.new(-.05, .20, -.10) * CFrame.Angles(math.rad(17), math.rad(7), math.rad(-18))
M.Specs.Warden.Present = CFrame.new(-.06, .16, -.08) * CFrame.Angles(math.rad(20), math.rad(8), math.rad(-16))
M.Specs.M590A1.Present = CFrame.new(-.05, .12, -.06) * CFrame.Angles(math.rad(14), math.rad(6), math.rad(-26))
M.Specs.M590A1.PresentPort = CFrame.new(-.05, .10, -.10) * CFrame.Angles(math.rad(18), math.rad(3), math.rad(12)) -- first shell in through the port

-- Optics are shrunk about their foot on the rail (so they stay mounted) to block less of the screen.
-- The Sight point moves with them, so ADS still lines the reticle up with the crosshair.
-- keep = parts whose size stays (tiny dots that would get too small), only their position moves.
local SIGHT_SCALE = 0.7
local function shrinkSight(spec, names, pivot, keep)
	local k = SIGHT_SCALE
	for _, d in ipairs(spec.parts) do
		if names[d[1]] then
			if not (keep and keep[d[1]]) then d[2] = d[2] * k end
			d[3] = pivot + (d[3] - pivot) * k
		end
	end
	spec.Sight = pivot + (spec.Sight - pivot) * k
end
shrinkSight(M.Specs.Ridgeback, {SightBase = true, SightPostL = true, SightPostR = true, SightTop = true,
	SightLens = true, Dot = true}, V(0, .48, -.36), {Dot = true})
shrinkSight(M.Specs.Hornet, {HoloMount = true, HoloBody = true, HoloButtons = true, HoloBattery = true, HoloSideL = true,
	HoloSideR = true, HoloHood = true, HoloLens = true, Reticle = true}, V(0, .44, -.27))

M.Attach.Init(M.Specs)

-- Returns {model, list of {part, offsetCFrame}}. anchored = true for the first-person viewmodel and pictures;
-- polished = the shiny first-person mesh. On the server it is always the simple version (OperatorClient hides it).
function M.Build(id, anchored, polished, kit) -- kit = its attachments (Guns/Attachments); without one, as it was modelled
	local spec = M.Specs[id]
	local model = Instance.new("Model"); model.Name = id
	local list = {}
	local look = Skin.Name(id, kit and kit.Skin) -- its skin; while that's being painted, the plain gun
	local skin = RunService:IsClient() and (Skin.Get(look, polished) or look ~= id and Skin.Get(id, polished))
	model:SetAttribute("Look", look)
	model:SetAttribute("Skinned", RunService:IsClient() and Skin.Get(look) ~= nil)
	model:SetAttribute("Polished", polished and skin and skin == Skin.Polished(look) or false)
	for name, e in pairs(skin or {}) do
		local p = e.part:Clone()
		p.Anchored = anchored; p.CastShadow = not anchored
		if name == "Shell" then p.Transparency = 1 end -- only seen on its way into the tube (GunClient)
		p.Parent = model
		table.insert(list, {p, CFrame.new(e.c)})
	end
	for _, d in ipairs(spec.parts) do
		if skin and not (spec.Keep and spec.Keep[d[1]]) then continue end
		local p = Instance.new("Part")
		p.Name = d[1]; p.Size = d[2]; p.Color = COL[d[5]]; p.Material = d[6]
		p.Transparency = d[1] == "Shell" and 1 or d[7] or 0
		p.Anchored = anchored; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Massless = true; p.CastShadow = not anchored
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		local off = CFrame.new(d[3]) * CFrame.Angles(math.rad(d[4]), 0, 0)
		p.Parent = model
		table.insert(list, {p, off})
	end
	-- holo reticle: a red ring with a centre dot, drawn on the face that looks back at the eye (+Z)
	local r = spec.Reticle and model:FindFirstChild(spec.Reticle.part)
	if r then
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back; g.LightInfluence = 0; g.Brightness = 2
		g.CanvasSize = Vector2.new(200, 200); g.Parent = r
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(.5, .5); ring.Position = UDim2.fromScale(.5, .5)
		ring.Size = UDim2.fromOffset(150, 150); ring.BackgroundTransparency = 1; ring.Parent = g
		Instance.new("UICorner", ring).CornerRadius = UDim.new(.5, 0)
		local st = Instance.new("UIStroke", ring); st.Thickness = 9; st.Color = spec.Reticle.color
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(.5, .5); dot.Position = UDim2.fromScale(.5, .5)
		dot.Size = UDim2.fromOffset(16, 16); dot.BorderSizePixel = 0
		dot.BackgroundColor3 = spec.Reticle.color; dot.Parent = g
		Instance.new("UICorner", dot).CornerRadius = UDim.new(.5, 0)
	end
	if kit then M.Attach.Dress(model, list, id, kit, polished) end
	return model, list
end

return M

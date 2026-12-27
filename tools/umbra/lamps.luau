-- Step 1 of lamps.py: writes Umbra's lamps and the parts light and eyes can't get through as JSON. lune run tools/umbra/lamps.luau out.json
local fs, serde, process, roblox = require("@lune/fs"), require("@lune/serde"), require("@lune/process"), require("@lune/roblox")
local map = roblox.deserializeModel(fs.readFile("maps/Umbra.rbxm"))[1]
local OPAQUE = {}
for _, n in { "Floor", "Wall", "FloorBase", "DoorHeader", "WindowHeader", "StubWall", "Roof", "DomePanel", "DeckFloor", "StairWall", "StairBase",
	"StairLanding", "StairRamp", "Ground", "Cliff" } do OPAQUE[n] = true end
local parts, lamps, names = {}, {}, {}
for n in OPAQUE do table.insert(names, n) end
table.sort(names)
for _, d in map.UmbraObservatory:GetDescendants() do
	if d:IsA("BasePart") and OPAQUE[d.Name] then
		-- not see-through, and it casts a shadow. What can be broken is in MechanicsRange, so it counts as open
		table.insert(parts, { wedge = d.ClassName == "WedgePart", solid = d.Transparency < 0.01 and d.CastShadow,
			cf = { d.CFrame:GetComponents() }, size = { d.Size.X, d.Size.Y, d.Size.Z } })
	elseif d:IsA("Light") and d.Shadows then
		local p = d.Parent
		local cf = if p:IsA("Attachment") then p.Parent.CFrame * p.CFrame else p.CFrame
		local spot = d:IsA("SpotLight")
		table.insert(lamps, { cf = { cf:GetComponents() }, range = d.Range, angle = spot and d.Angle or nil, face = spot and d.Face.Name or nil })
	end
end
fs.writeFile(process.args[1], serde.encode("json", { parts = parts, lamps = lamps, names = names }))

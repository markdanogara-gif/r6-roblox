-- What an operator wears that the others on his side don't: a head of his own and things on the chest, made by tools/models/kits.py.
-- build(parent, id, thick) -> {{part, joint, offset from it}} (nil while the meshes are still being built). Same joints as the operator,
-- ragdolls included. thick = how much wider each piece is drawn (Guns/Operator).
local Skin = require(script.Parent:WaitForChild("Skin"))
local function build(parent, id, thick)
	if not Skin.Suits[id] then return nil end
	local set = Skin.Get("Kit" .. id)
	if not set then return nil end
	local gear = {}
	for key, e in set do
		local kind = key:gsub("%d+$", "")
		local joint = kind == "Chest" and "Chest" or "Head"
		local p = e.part:Clone()
		p.Size *= thick[joint]
		if kind == "Glass" then p.Transparency = 0.62; p.Reflectance = 0.12; p.CastShadow = false end -- a clear visor
		p.Name = kind
		p.Parent = parent
		table.insert(gear, {p, joint, CFrame.new(e.c * thick[joint])})
	end
	return gear
end
return build

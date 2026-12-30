-- Umbra's Blender meshes exist only on clients. Use their authored dimensions on the server.
local kinds = {"Plant","FrameBlank","Bottle","Mug","Plate","Jars","Globe","Radio","Microscope",
	"Chair","Stool","Tools","FuseBox","Mirror","TableLamp","FloorLamp",
	"PaperStack","BookStack","OpenBook","ShelfA","ShelfB","WallShelf"}
local function setup(range)
	local scene = workspace:FindFirstChild("UmbraObservatory")
	local props = scene and scene:FindFirstChild("MeshProps")
	if not props then return end
	local folder = Instance.new("Folder")
	folder.Name = "BreakableProps"
	for _, kind in ipairs(kinds) do
		local prop = props.Props:FindFirstChild(kind)
		if not prop then continue end
		local lo, hi
		for _, module in ipairs(prop:GetChildren()) do
			if module.Name == "Spots" or kind == "Plant" and module.Name ~= "ceramic" then continue end
			local data = require(module)
			local a,b = data.centre - data.size/2, data.centre + data.size/2
			lo,hi = lo and lo:Min(a) or a, hi and hi:Max(b) or b
		end
		if not lo then continue end
		for i, spot in ipairs(require(prop.Spots)) do
			local scale = spot.scale or Vector3.one
			local part = Instance.new("Part")
			part.Name = kind
			part.Anchored, part.Locked, part.CastShadow = true,true,false
			part.Transparency, part.CanTouch, part.CanCollide = 1,false,false
			part.Size = (hi-lo)*scale
			part.CFrame = spot.frame * CFrame.new((lo+hi)*scale/2)
			part:SetAttribute("PropIndex", i)
			if kind=="ShelfA" or kind=="ShelfB" or kind=="WallShelf" then
				part:SetAttribute("Bookshelf",true)
				-- Stand proud of the simple wooden collider on either face.
				part.Size+=Vector3.new(.12,.12,.22)
			elseif spot.id then
				local fallback = scene.Hero:FindFirstChild(spot.id)
				if fallback then
					for _,body in fallback:GetDescendants() do
						if body:IsA("BasePart") then
							if body.CanCollide then
								body:SetAttribute("PropSolid",true)
							end
							if body:GetAttribute("PropSolid") then part.CanCollide=true end
							body.CanCollide,body.CanQuery=false,false
						end
					end
					part:SetAttribute("Fallback",spot.id)
				end
			end
			part:AddTag("BreakableProp")
			part.Parent = folder
		end
	end
	folder.Parent = range
end
return setup

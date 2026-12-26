--!native
-- Builds the Blender-made pieces, the framed charts and the painted surfaces from the data beside this module, so nothing has to be imported.
-- Runs on each player's own client. The simple part versions under Hero stay as collision, and stay visible if a mesh fails.
local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local ALPHABET = "@ALPHA@"
local BASE = #ALPHABET
local digit = {}
for i = 1, BASE do digit[string.byte(ALPHABET, i)] = i - 1 end

local FINISH = @FINISH@
local LOOK = @LOOK@
local ONE = Vector3.new(1, 1, 1)
-- lamps would throw their own shadow over the wall they light
local LIT = { Sconce = true, TableLamp = true, FloorLamp = true, Bulkhead = true, FlushPanel = true,
	Lantern = true, PostLantern = true, LancetAmber = true, LancetRed = true, LancetDark = true }

-- a finished copy takes far less memory than an editable one
local function settle(object)
	local content = Content.fromObject(object)
	local ok, result, packed = pcall(function() return AssetService:CreateDataModelContentAsync(content) end)
	if ok and result == Enum.CreateContentResult.Success then return packed, true end
	return content, false
end

-- timber and cloth pieces get our own fine grain and weave, laid on from the nearest side, instead of Roblox's coarse ones
local function buildMesh(data, studs)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then error("no mesh memory left") end
	local at = 1
	local s = data.verts
	local function read()
		local a, b = string.byte(s, at, at + 1)
		at += 2
		return digit[a] * BASE + digit[b]
	end
	local size, top = data.size, BASE * BASE - 1
	local ids = table.create(#s // 6)
	for i = 1, #s // 6 do
		local x, y, z = read(), read(), read()
		ids[i] = mesh:AddVertex(Vector3.new((x / top - 0.5) * size.X, (y / top - 0.5) * size.Y, (z / top - 0.5) * size.Z))
	end
	s, at = data.tris, 1
	for _ = 1, #s // 6 do
		local a, b, c = read(), read(), read()
		local face = mesh:AddTriangle(ids[a + 1], ids[b + 1], ids[c + 1])
		if studs then
			local p, q, r = mesh:GetPosition(ids[a + 1]), mesh:GetPosition(ids[b + 1]), mesh:GetPosition(ids[c + 1])
			local n = (q - p):Cross(r - p)
			local x, y, z = math.abs(n.X), math.abs(n.Y), math.abs(n.Z)
			local side = if x >= y and x >= z then 1 elseif y >= z then 2 else 3
			-- the grain runs along the longer way of that side
			local wide, tall = if side == 1 then size.Z else size.X, if side == 2 then size.Z else size.Y
			local uv = {}
			for i, v in { p, q, r } do
				local s, t = if side == 1 then v.Z else v.X, if side == 2 then v.Z else v.Y
				if tall > wide then s, t = t, s end
				uv[i] = mesh:AddUV(Vector2.new(s / studs, t / studs))
			end
			mesh:SetFaceUVs(face, uv)
		end
	end
	local content, small = settle(mesh)
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	if small then mesh:Destroy() end
	return part
end

local function buildImage(data)
	local w, h, s = data.w, data.h, data.data
	local pixels = buffer.create(w * h * 4)
	local palette, rgb = data.palette, data.rgb
	for i = 0, w * h - 1 do
		local v = digit[string.byte(s, i + 1)]
		if palette then
			buffer.writeu8(pixels, i * 4, palette[v * 3 + 1])
			buffer.writeu8(pixels, i * 4 + 1, palette[v * 3 + 2])
			buffer.writeu8(pixels, i * 4 + 2, palette[v * 3 + 3])
			buffer.writeu8(pixels, i * 4 + 3, 255)
		else
			buffer.writeu8(pixels, i * 4, rgb[1])
			buffer.writeu8(pixels, i * 4 + 1, rgb[2])
			buffer.writeu8(pixels, i * 4 + 2, rgb[3])
			buffer.writeu8(pixels, i * 4 + 3, v * 255 // (BASE - 1))
		end
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
	if not image then error("no image memory left") end
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
	return image
end

local function plainImage(value)
	local pixels = buffer.create(8 * 8 * 4)
	buffer.fill(pixels, 0, value)
	for i = 0, 63 do buffer.writeu8(pixels, i * 4 + 3, 255) end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(8, 8) })
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(8, 8), pixels)
	return image
end

local function buildCard(data)
	local maps = { TextureContent = Content.fromObject(buildImage(data)) }
	if data.rough then maps.RoughnessMapContent = Content.fromObject(plainImage(math.floor(data.rough * 255))) end
	local ok, decal = pcall(function() return AssetService:CreateDecalAsync(maps) end)
	if not ok then
		decal = Instance.new("Decal")
		decal.TextureContent = maps.TextureContent
	end
	decal.Face = Enum.NormalId.Back
	local card = Instance.new("Part")
	card.Anchored, card.CanCollide, card.CanQuery, card.CanTouch, card.CastShadow = true, false, false, false, false
	card.Transparency = 1
	decal.Parent = card
	return card
end

-- which painted surface covers which part: on its sides, its top and its underside, with how many studs one picture spans
local SIZE = { boards = 6.5, plaster = 9, softwall = 8, panel = 5, stone = 9, concrete = 12, tiles = 8 }
local CEILING = Color3.new(0.44, 0.45, 0.5)
local WHITE = Color3.new(1, 1, 1)
local WALLS = { Wall = true, StubWall = true, DoorHeader = true, WindowHeader = true, WindowSill = true }
-- cut stone that takes the colour of the part under it
local STONE = { Cladding = true, Plinth = true, Buttress = true, GatePost = true, RoofParapet = true, DeckStone = true, DeckPier = true, Parapet = true, PorchStone = true, RoofCornice = true, ButtressCap = true }
local FLOORS = { Floor = true, SoftFloor = true, FloorBase = true, StairRamp = true }
local function cover(part)
	local name, material = part.Name, part.Material
	if WALLS[name] then
		if material == Enum.Material.Plaster then return "plaster", nil, nil, true end
		if material == Enum.Material.Cobblestone then return "stone", nil, nil, true end
	elseif STONE[name] then
		return "stone", "stone", "stone", true
	elseif name == "DeckFloor" then
		return nil, "concrete", nil, true
	elseif name == "SoftWall" then
		return "softwall", nil, nil
	elseif name == "Road" then
		return nil, "stone", nil, true
	elseif FLOORS[name] then
		-- the underside of a floor is the ceiling below it
		if material == Enum.Material.WoodPlanks then return nil, "boards", "plaster" end
		if material == Enum.Material.Marble then return nil, "tiles", "plaster" end
		if material == Enum.Material.Slate or material == Enum.Material.Concrete then return nil, "concrete", "plaster" end
		return nil, nil, "plaster"
	elseif name == "Wainscot" then
		return "panel", nil, nil
	elseif name == "Roof" then
		return nil, nil, "plaster"
	elseif name == "Ground" then
		return nil, nil, "concrete"
	elseif name == "Pier" then
		return "stone", nil, nil
	elseif name == "CurvedStep" or name == "CurvedLanding" then
		return "boards", "boards", "boards"
	elseif name == "StairLanding" then
		return "concrete", "tiles", "plaster"
	elseif name == "StairWall" or name == "StairBase" then
		return "concrete", nil, nil
	end
	return nil, nil, nil
end

-- corners of each face, anticlockwise from outside, in halves of the part's size
local BLOCK = {
	{ { 1, -1, -1 }, { -1, -1, -1 }, { -1, 1, -1 }, { 1, 1, -1 } }, { { -1, -1, 1 }, { 1, -1, 1 }, { 1, 1, 1 }, { -1, 1, 1 } },
	{ { 1, -1, 1 }, { 1, -1, -1 }, { 1, 1, -1 }, { 1, 1, 1 } }, { { -1, -1, -1 }, { -1, -1, 1 }, { -1, 1, 1 }, { -1, 1, -1 } },
	{ { -1, 1, 1 }, { 1, 1, 1 }, { 1, 1, -1 }, { -1, 1, -1 } }, { { -1, -1, -1 }, { 1, -1, -1 }, { 1, -1, 1 }, { -1, -1, 1 } },
}
local WEDGE = {
	{ { 1, -1, -1 }, { -1, -1, -1 }, { -1, 1, 1 }, { 1, 1, 1 } }, { { -1, -1, 1 }, { 1, -1, 1 }, { 1, 1, 1 }, { -1, 1, 1 } },
	{ { 1, -1, 1 }, { 1, -1, -1 }, { 1, 1, 1 } }, { { -1, -1, -1 }, { -1, -1, 1 }, { -1, 1, 1 } },
	{ { -1, -1, -1 }, { 1, -1, -1 }, { 1, -1, 1 }, { -1, -1, 1 } },
}

-- averages every block of by x by pixels into one
local function smaller(pixels, size, by)
	if by == 1 then return pixels end
	local side = size // by
	local out = buffer.create(side * side * 4)
	for y = 0, side - 1 do
		for x = 0, side - 1 do
			for c = 0, 3 do
				local sum = 0
				for j = 0, by - 1 do
					for i = 0, by - 1 do sum += buffer.readu8(pixels, ((y * by + j) * size + x * by + i) * 4 + c) end
				end
				buffer.writeu8(out, (y * side + x) * 4 + c, sum // (by * by))
			end
		end
	end
	return out
end

-- paints one kind of surface and wraps it up for use on meshes
local function appearance(kind, rest)
	local Surfaces = require(script:WaitForChild("Surfaces"))
	local maps = {}
	-- these pictures must stay editable, and their memory allowance is small, so relief and gloss are kept smaller than colour
	local full = Surfaces.RES[kind]
	local shrink = { 1, if full == 512 or kind == "boards" then 1 else 2, 4 }
	for i, pixels in { Surfaces.paint(kind, rest) } do
		local side = full // shrink[i]
		local image = AssetService:CreateEditableImage({ Size = Vector2.new(side, side) })
		if not image then error("no image memory left") end
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(side, side), smaller(pixels, full, shrink[i]))
		maps[i] = Content.fromObject(image)
		rest()
	end
	local set = { ColorMap = maps[1], NormalMap = maps[2], RoughnessMap = maps[3] }
	-- brass is part metal, so lamps and the eclipse slide along it as highlights
	if kind == "metal" then set.MetalnessMap = Content.fromObject(plainImage(225)) end
	return AssetService:CreateSurfaceAppearanceAsync(set)
end

-- Lays thin skins over the walls, floors and ceilings, joined into one mesh for each stretch of the map so they cost little to draw.
-- Breakable walls each keep a skin of their own, so one can go without the others.
local function paintSurfaces(map, folder, rest, attempt)
	local Surfaces = require(script:WaitForChild("Surfaces"))
	local groups = {}
	local alone = 0
	local function put(kind, tint, corners, normal, own)
		local p, up = corners[1], math.abs(normal.Y) > 0.6
		local key = if own then "own" .. own else string.format("%s %d %d %d", tint:ToHex(), p.X // 56, p.Y // 10, p.Z // 56)
		groups[kind] = groups[kind] or {}
		local group = groups[kind][key]
		if not group then
			group = { tint = tint, faces = {} }
			groups[kind][key] = group
		end
		local studs = SIZE[kind]
		local right = if up then nil else Vector3.yAxis:Cross(normal).Unit
		local face = {}
		for i, c in corners do
			local uv = if up then Vector2.new(c.X / studs, c.Z / studs) else Vector2.new(c:Dot(right) / studs, -c.Y / studs)
			face[i] = { c + normal * 0.02, uv }
		end
		table.insert(group.faces, face)
	end
	for _, part in map:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local side, top, under, tinted = cover(part)
		if not (side or top or under) then continue end
		local shape = if part:IsA("WedgePart") then WEDGE elseif part:IsA("Part") and part.Shape == Enum.PartType.Block then BLOCK else nil
		if not shape then continue end
		local own = nil
		if part.Name == "SoftWall" then
			alone += 1
			own = alone
		end
		local half = part.Size / 2
		for _, corners in shape do
			local world = {}
			for i, c in corners do world[i] = part.CFrame:PointToWorldSpace(Vector3.new(c[1] * half.X, c[2] * half.Y, c[3] * half.Z)) end
			local cross = (world[2] - world[1]):Cross(world[3] - world[1])
			if cross.Magnitude < 0.05 then continue end
			local normal = cross.Unit
			if normal:Dot((world[1] + world[3]) / 2 - part.Position) < 0 then
				-- a mirrored part turns its corners the other way round
				normal = -normal
				local turned = {}
				for i = #world, 1, -1 do table.insert(turned, world[i]) end
				world = turned
			end
			if normal.Y > 0.6 then
				if top then put(top, if tinted then part.Color else WHITE, world, normal, own) end
			elseif normal.Y < -0.6 then
				if under then put(under, if tinted then part.Color else CEILING, world, normal, own) end
			elseif side then
				-- panelling takes the colour of the part under it, so it can be timber in one room and painted in the next
				put(side, if tinted or side == "panel" then part.Color else WHITE, world, normal, own)
			end
		end
		rest()
	end
	for _, kind in Surfaces.KINDS do
		if not groups[kind] then continue end
		attempt("surface " .. kind, function()
			local master = appearance(kind, rest)
			for _, group in groups[kind] do
				local low, high = group.faces[1][1][1], group.faces[1][1][1]
				for _, face in group.faces do
					for _, corner in face do low, high = low:Min(corner[1]), high:Max(corner[1]) end
				end
				local centre = (low + high) / 2
				local mesh = AssetService:CreateEditableMesh()
				if not mesh then error("no mesh memory left") end
				for _, face in group.faces do
					local v, t = {}, {}
					for i, corner in face do
						v[i] = mesh:AddVertex(corner[1] - centre)
						t[i] = mesh:AddUV(corner[2])
					end
					for i = 3, #face do
						mesh:SetFaceUVs(mesh:AddTriangle(v[1], v[i - 1], v[i]), { t[1], t[i - 1], t[i] })
					end
				end
				local content, small = settle(mesh)
				local skin = AssetService:CreateMeshPartAsync(content, {
					CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
				if small then mesh:Destroy() end
				skin.Name = "Surface_" .. kind
				skin.Anchored, skin.CanCollide, skin.CanQuery, skin.CanTouch, skin.CastShadow = true, false, false, false, false
				skin.CFrame = CFrame.new(centre)
				local look = master:Clone()
				look.Color = group.tint
				look.Parent = skin
				skin.Parent = folder
				rest()
			end
		end)
	end
end

return function()
	-- the most realistic lighting Studio has; these two can't be set from the live project file
	pcall(function() Lighting.LightingStyle = Enum.LightingStyle.Realistic end)
	pcall(function() Lighting.PrioritizeLightingQuality = true end)
	pcall(function() Lighting.ShadowSoftness = 0.35 end)
	-- the same look as the place file, set again here because a live update doesn't always carry it over
	for name, properties in LOOK do
		local target = if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
		if target then
			for property, value in properties do pcall(function() target[property] = value end) end
		end
	end
	-- no stars, sun, moon or built-in haze: the map brings its own painted sky
	Lighting.ClockTime = 0
	for _, haze in Lighting:GetChildren() do
		if haze:IsA("Atmosphere") then haze:Destroy() end
	end
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.StarCount, sky.CelestialBodiesShown = 0, false
	sky.Parent = Lighting
	local map = script.Parent
	local hero = map:WaitForChild("Hero")
	local folder = Instance.new("Folder")
	folder.Name = "BlenderProps"
	folder.Parent = map
	local player = game:GetService("Players").LocalPlayer
	local started, problem, slice = os.clock(), nil, os.clock()
	local function rest()
		-- never hold a frame for long while building: shorter still for somebody who is already playing
		if os.clock() - slice > (if player and player:GetAttribute("MatchRole") and player.Character then 0.004 else 0.02) then
			task.wait()
			slice = os.clock()
		end
	end
	local function attempt(name, work)
		local ok, err = pcall(work)
		if not ok then
			problem = name .. ": " .. tostring(err)
			warn("[Umbra models] " .. problem)
		end
	end
	local grain = {}
	for material, cover in { [Enum.Material.Wood] = { "timber", 3 }, [Enum.Material.Fabric] = { "weave", 1.2 },
		[Enum.Material.Foil] = { "metal", 4 } } do
		attempt(cover[1], function() grain[material] = { master = appearance(cover[1], rest), studs = cover[2] } end)
	end
	for _, prop in script:WaitForChild("Props"):GetChildren() do
		attempt(prop.Name, function()
			local made = {}
			for _, module in prop:GetChildren() do
				if module.Name == "Spots" then continue end
				local data = require(module)
				local look = FINISH[module.Name]
				local cover = grain[look[2]]
				local part = buildMesh(data, cover and cover.studs)
				if cover then
					local skin = cover.master:Clone()
					skin.Color = look[1]
					skin.Parent = part
				end
				part.Name = prop.Name .. "_" .. module.Name
				part.Color, part.Material = look[1], look[2]
				part.Transparency, part.Reflectance = look[3], look[4]
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
				-- paper, crumbs and glass are too small or thin for useful shadows
				part.CastShadow = not LIT[prop.Name] and math.max(data.size.X, data.size.Y, data.size.Z) > 0.8 and data.size.Y > 0.12 and look[3] == 0 and look[2] ~= Enum.Material.Neon
				table.insert(made, { part = part, data = data })
				rest()
			end
			for _, spot in require(prop:WaitForChild("Spots")) do
				local scale = spot.scale or ONE
				for _, m in made do
					local copy = m.part:Clone()
					copy.Size = m.data.size * scale
					copy.CFrame = spot.frame * CFrame.new(m.data.centre * scale)
					copy.Parent = folder
				end
				if spot.id then
					for _, old in hero:WaitForChild(spot.id):GetDescendants() do
						if old:IsA("BasePart") then old.Transparency = 1 end
					end
				end
				rest()
			end
		end)
	end
	for _, texture in script:WaitForChild("Textures"):GetChildren() do
		attempt(texture.Name, function()
			local card = buildCard(require(texture:WaitForChild("Image")))
			card.Name = "Card_" .. texture.Name
			for _, spot in require(texture:WaitForChild("Cards")) do
				local copy = card:Clone()
				copy.Size = Vector3.new(spot[2], spot[3], 0.05)
				copy.CFrame = spot[1] * CFrame.new(0, 0, -0.025)
				copy.Parent = folder
				rest()
			end
		end)
	end
	paintSurfaces(map, folder, rest, attempt)
	folder:SetAttribute("Problem", problem)
	folder:SetAttribute("Seconds", os.clock() - started)
	print(string.format("[Umbra models] %d pieces built in %.2f s", #folder:GetChildren(), os.clock() - started))
	return problem
end

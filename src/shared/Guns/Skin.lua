--!native
-- Builds the textured models (guns, gloves, sleeves, operators) on each player's own client from the text in Guns/Skins,
-- which tools/models makes in Blender. Nothing has to be imported. One after another in the background, a little each frame;
-- until one is ready (or if a client can't build meshes) the simple part-built versions show instead.
--   Skin.Get(name, shiny)  -> {Part = {part = MeshPart to clone, c = its middle, w = wrist}} or nil (then it starts loading)
--   Skin.OnReady(name, fn, shiny) -> fn() once it's there (at once if it already is)
-- shiny = the first-person set: real metal and polish for guns, matt cloth for gloves and sleeves. Left limbs and hands: "L" .. name of the right one.
-- A painted copy is "R4C@Dune": the same meshes with the colours of S.Paints laid over the picture. Until it's there you see it unpainted.
local AssetService = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local Skins = script.Parent:WaitForChild("Skins")
local Cuts = require(script.Parent:WaitForChild("AttachCuts"))
local S = {}
local ALPHABET = "#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[^_`abcdefghijklmnopqrstuvwxyz{|}~"
local BASE = #ALPHABET
local TOP = BASE * BASE - 1
local digit = {}
for i = 1, BASE do digit[string.byte(ALPHABET, i)] = i - 1 end
local MIRROR = {Hands = {"Grip", "Hold", "Support", "Open", "Press"}, SleeveAttack = {}, SleeveDefense = {},
	Attacker = {"UpperArm", "Forearm", "Thigh", "Shin", "Boot"}, Defender = {"UpperArm", "Forearm", "Thigh", "Shin", "Boot"}}
local SHINY = {Ridgeback = true, Hornet = true, Warden = true, M4 = true, R4C = true, AK12 = true, F2 = true, M590A1 = true, TCSG12 = true,
	L85 = true, AUG = true, G36C = true, C416 = true, SR25 = true, M249 = true, UMP = true, EVO = true, Vector = true}
local POLISHED = 2 -- how many guns stay polished at once (a main gun and a sidearm): each keeps about 10 MB of pictures in the limited editable memory
local ALWAYS = {Attach = true} -- polished once, straight after the simple look, and kept: every gun wears pieces of it
local CLOTH = {Hands = 0.85, SleeveAttack = 0.95, SleeveDefense = 0.95} -- how rough: without this they shine like plastic up close
local MATT = {Attacker = true, Defender = true} -- uniforms: cloth, not shiny plastic (their pictures have no roughness of their own)
local TINT = {SleeveAttack = Color3.fromRGB(165, 152, 134)} -- the sky turns its slate powder blue up close: darker and warmer brings back the jacket's colour

-- ===== weapon and attachment skins, our own patterns: a, b, c = colours, how = the pattern, at = how much of it is b (and c) =====
local rgb = Color3.fromRGB
S.Paints = {
	Dune = {Name = "DUNE", how = "Blots", a = rgb(188, 160, 114), b = rgb(116, 86, 56), c = rgb(222, 203, 164)},
	Moss = {Name = "MOSS", how = "Blots", a = rgb(98, 116, 66), b = rgb(48, 60, 38), c = rgb(150, 142, 96)},
	Frost = {Name = "FROST", how = "Shards", a = rgb(214, 224, 232), b = rgb(126, 150, 172), c = rgb(66, 84, 104)},
	Ember = {Name = "EMBER", how = "Veins", a = rgb(44, 40, 42), b = rgb(238, 98, 28), c = rgb(255, 190, 70)},
	Eclipse = {Name = "ECLIPSE", how = "Veins", a = rgb(52, 40, 92), b = rgb(154, 92, 226), c = rgb(248, 214, 130)},
	Signal = {Name = "SIGNAL", how = "Stripes", a = rgb(206, 44, 44), b = rgb(236, 234, 228), c = rgb(30, 32, 38)},
}
-- each operator's own uniform, laid over the side's picture ("Attacker@Titch"): a = jacket and vest, b = trousers, c = blots on both, mark = the coloured patches
S.Suits = {
	Titch = {a = rgb(58, 74, 96), b = rgb(92, 100, 108), mark = rgb(63, 127, 176)}, Flare = {a = rgb(70, 74, 80), b = rgb(96, 98, 100), mark = rgb(226, 168, 33)},
	Kiln = {a = rgb(96, 62, 42), b = rgb(74, 68, 62), mark = rgb(207, 90, 44)}, Kestrel = {a = rgb(66, 86, 90), b = rgb(150, 136, 108), mark = rgb(63, 151, 163)},
	Crag = {a = rgb(82, 90, 60), b = rgb(74, 72, 60), c = rgb(56, 62, 42), mark = rgb(127, 147, 80)}, Ferrous = {a = rgb(76, 82, 80), b = rgb(60, 64, 66), mark = rgb(107, 148, 64)},
	Morrow = {a = rgb(76, 90, 104), b = rgb(104, 114, 122), c = rgb(122, 136, 148), mark = rgb(93, 143, 184)}, Tern = {a = rgb(48, 66, 66), b = rgb(120, 116, 104), mark = rgb(35, 160, 147)},
	Quarry = {a = rgb(122, 96, 60), b = rgb(88, 82, 74), mark = rgb(201, 138, 46)}, Static = {a = rgb(68, 80, 90), b = rgb(82, 90, 98), mark = rgb(95, 169, 198)},
	Fume = {a = rgb(92, 94, 62), b = rgb(74, 74, 56), c = rgb(62, 66, 44), mark = rgb(179, 191, 58)}, Dynamo = {a = rgb(58, 60, 66), b = rgb(98, 92, 84), mark = rgb(224, 138, 30)},
	Relay = {a = rgb(112, 122, 130), b = rgb(76, 84, 92), mark = rgb(200, 50, 63)}, Wren = {a = rgb(122, 110, 76), b = rgb(108, 98, 78), c = rgb(92, 84, 56), mark = rgb(199, 154, 60)},
	Bracken = {a = rgb(82, 96, 58), b = rgb(96, 88, 62), c = rgb(56, 68, 42), mark = rgb(125, 163, 86)}, Cobalt = {a = rgb(50, 62, 90), b = rgb(72, 78, 92), mark = rgb(74, 116, 214)},
	Holt = {a = rgb(100, 88, 72), b = rgb(82, 74, 66), mark = rgb(176, 86, 63)},
}
S.PaintOrder = {"Dune", "Moss", "Frost", "Ember", "Eclipse", "Signal"}
local function split(name) -- "R4C@Dune" -> "R4C", "Dune"
	local base, paint = string.match(name, "^(.-)@(.+)$")
	return base or name, paint
end
function S.Name(what, paint) return paint and S.Paints[paint] and what .. "@" .. paint or what end
function S.PaintAt(paint, u, v) -- the pattern's colour at a place on the picture (0 to 1)
	local n = math.noise(u * 13, v * 13, 3.7)
	if paint.how == "Blots" then
		if n > 0.16 then return paint.b end
		return math.noise(u * 17, v * 17, 9.2) > 0.24 and paint.c or paint.a
	elseif paint.how == "Shards" then
		local x, y = math.floor(u * 46 + n * 3), math.floor(v * 46 - n * 3)
		local k = math.noise((x + y) * 0.23, (x - y) * 0.31, 5.1)
		return k > 0.3 and paint.c or k > 0.08 and paint.b or paint.a
	elseif paint.how == "Stripes" then
		local k = (u + v) * 13 % 1
		return k < 0.28 and paint.b or k < 0.36 and paint.c or paint.a
	end
	local k = math.abs(math.noise(u * 9, v * 9, 1.3) + 0.35 * n) -- veins: where the noise crosses nothing
	return k < 0.018 and paint.c or k < 0.055 and paint.b or paint.a
end

local slice = os.clock()
local me = game:GetService("Players").LocalPlayer
local function rest() -- a few milliseconds a frame: more on the menus, where nothing moves
	if os.clock() - slice > (if me and me:GetAttribute("InMenu") then 0.012 else 0.004) then task.wait(); slice = os.clock() end
end

-- a finished copy takes far less memory than an editable one
local function settle(object)
	local content = Content.fromObject(object)
	local ok, result, packed = pcall(function() return AssetService:CreateDataModelContentAsync(content) end)
	if ok and result == Enum.CreateContentResult.Success then return packed, true end
	return content, false
end

local function buildMesh(d, mirror)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then error("no mesh memory left") end
	local function reader(s)
		local at = 1
		return function()
			local a, b = string.byte(s, at, at + 1)
			at += 2
			return digit[a] * BASE + digit[b]
		end, #s // 2
	end
	local flip = if mirror then -1 else 1
	local size = d.size
	local read, n = reader(d.verts)
	local verts, uvs, normals = table.create(n // 3), table.create(n // 3), table.create(n // 3)
	for i = 1, n // 3 do
		local x, y, z = read() / TOP - 0.5, read() / TOP - 0.5, read() / TOP - 0.5
		verts[i] = mesh:AddVertex(Vector3.new(x * size.X * flip, y * size.Y, z * size.Z))
		if i % 64 == 0 then rest() end
	end
	read = reader(d.uvs)
	for i = 1, #verts do
		local u, v = read() / TOP, read() / TOP
		uvs[i] = mesh:AddUV(Vector2.new(u, v))
		if i % 64 == 0 then rest() end
	end
	read = reader(d.normals) -- packed onto an octahedron
	for i = 1, #verts do
		local x, y = read() / TOP * 2 - 1, read() / TOP * 2 - 1
		local z = 1 - math.abs(x) - math.abs(y)
		if z < 0 then x, y = (1 - math.abs(y)) * (if x >= 0 then 1 else -1), (1 - math.abs(x)) * (if y >= 0 then 1 else -1) end
		normals[i] = mesh:AddNormal(Vector3.new(x * flip, y, z).Unit)
		if i % 64 == 0 then rest() end
	end
	read, n = reader(d.tris)
	for i = 1, n // 3 do
		local a, b, c = read() + 1, read() + 1, read() + 1
		if mirror then b, c = c, b end
		local face = mesh:AddTriangle(verts[a], verts[b], verts[c])
		mesh:SetFaceUVs(face, {uvs[a], uvs[b], uvs[c]})
		mesh:SetFaceNormals(face, {normals[a], normals[b], normals[c]})
		if i % 32 == 0 then rest() end
	end
	local content, small = settle(mesh)
	local part = AssetService:CreateMeshPartAsync(content, {CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise})
	if small then mesh:Destroy() end
	return part
end

local function pieces(name) -- name1, name2... in order
	local list = {}
	while true do
		local m = Skins:FindFirstChild(name .. (#list + 1))
		if not m then return list end
		table.insert(list, require(m))
	end
end
local kept = {} -- the pictures behind the polish: they have to live as long as anything wears them
-- Seen in Studio: if nothing on screen wears a polish for a moment (your hands come off a shield and the gun isn't back yet), it's
-- plain white from then on. So a speck of each stays in view, too small and faint to see.
local specks = {} -- name -> part
local function speck(name, p)
	p = p:Clone(); p.Name = "PolishKeep"; p.Size = Vector3.new(0.02, 0.02, 0.02); p.Transparency = 0.98; p.CastShadow = false
	if next(specks) == nil then
		game:GetService("RunService"):BindToRenderStep("PolishKeep", Enum.RenderPriority.Last.Value, function()
			local cam = workspace.CurrentCamera
			local i = 0
			for _, s in pairs(specks) do
				i += 1
				if s.Parent ~= cam then s.Parent = cam end
				s.CFrame = cam.CFrame * CFrame.new(i * 0.03, 0, -4)
			end
		end)
	end
	specks[name] = p
end
local function image(w, h, pixels)
	local img = AssetService:CreateEditableImage({Size = Vector2.new(w, h)})
	if not img then error("no image memory left") end
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
	return img
end
local function picture(name) return require(RS:WaitForChild("Jpeg")).Decode(table.concat(pieces(name)), rest) end
local function channel(pixels, w, h, c) -- one colour of a picture as grey
	local out = buffer.create(w * h * 4)
	for i = 0, w * h * 4 - 4, 4 do
		local v = buffer.readu8(pixels, i + c)
		buffer.writeu32(out, i, v * 0x010101 + 0xFF000000)
		if i % 4096 == 0 then rest() end
	end
	return out
end

local USUAL = 70 -- how bright the plain metal and plastic are on our pictures (0 to 255): that becomes the paint's own colour
local function painted(w, h, pixels, paint, low) -- low = darker than this stays as it is; shading, wear and seams stay; black rubber and holes keep their colour
	local CELL = 4 -- the pattern's own pixels
	local row = table.create(w // CELL)
	for y = 0, h - 1 do
		if y % CELL == 0 then
			for x = 0, w // CELL - 1 do local c = S.PaintAt(paint, x * CELL / w, y / h); row[x + 1] = {c.R * 255, c.G * 255, c.B * 255} end
			rest()
		end
		for x = 0, w - 1 do
			local i = (y * w + x) * 4
			local r, g, b = buffer.readu8(pixels, i), buffer.readu8(pixels, i + 1), buffer.readu8(pixels, i + 2)
			local lum = r * 0.3 + g * 0.59 + b * 0.11
			local t = math.clamp((lum - low) / 22, 0, 1)
			if t > 0 then
				local c, k = row[x // CELL + 1], math.min(0.3 + 0.7 * lum / USUAL, 1.5)
				buffer.writeu8(pixels, i, math.min(255, r + (c[1] * k - r) * t))
				buffer.writeu8(pixels, i + 1, math.min(255, g + (c[2] * k - g) * t))
				buffer.writeu8(pixels, i + 2, math.min(255, b + (c[3] * k - b) * t))
			end
		end
	end
	return w, h, pixels
end
local plain = {} -- the two sides' pictures, kept once decoded: every operator's uniform starts from one
local function suited(base, suit)
	local e = plain[base]
	if not e then local w, h, pixels = picture(base .. "_Colour_"); e = {w, h, pixels}; plain[base] = e end
	local w, h = e[1], e[2]
	local pixels = buffer.create(w * h * 4); buffer.copy(pixels, 0, e[3])
	local a, b, c, mark = suit.a, suit.b, suit.c, suit.mark
	local ar, ag, ab, br, bg, bb, mr, mg, mb = a.R * 255, a.G * 255, a.B * 255, b.R * 255, b.G * 255, b.B * 255, mark.R * 255, mark.G * 255, mark.B * 255
	local cr, cg, cb = c and c.R * 255 or 0, c and c.G * 255 or 0, c and c.B * 255 or 0
	local CELL = 4
	local blot = table.create(w // CELL, false)
	for y = 0, h - 1 do
		if y % CELL == 0 then
			if c then for x = 0, w // CELL - 1 do blot[x + 1] = math.noise(x * CELL / w * 26, y / h * 26, 3.7) > 0.14 end end
			rest()
		end
		for x = 0, w - 1 do
			local i = (y * w + x) * 4
			local r, g, bl = buffer.readu8(pixels, i), buffer.readu8(pixels, i + 1), buffer.readu8(pixels, i + 2)
			local lum = r * 0.3 + g * 0.59 + bl * 0.11
			local nr, ng, nb, t
			if math.max(r, g, bl) - math.min(r, g, bl) > 72 then -- the side's own colour becomes his
				local k = math.min(lum / 105, 1.35)
				nr, ng, nb, t = mr * k, mg * k, mb * k, 1
			else
				t = math.clamp((lum - 26) / 22, 0, 1)
				local u = math.clamp((lum - 100) / 26, 0, 1) -- 0 = jacket, 1 = trousers
				local k = lum / (92 + 38 * u)
				if blot[x // CELL + 1] then nr, ng, nb = cr * k, cg * k, cb * k
				else nr, ng, nb = (ar + (br - ar) * u) * k, (ag + (bg - ag) * u) * k, (ab + (bb - ab) * u) * k end
			end
			if t > 0 then
				buffer.writeu8(pixels, i, math.min(255, r + (nr - r) * t))
				buffer.writeu8(pixels, i + 1, math.min(255, g + (ng - g) * t))
				buffer.writeu8(pixels, i + 2, math.min(255, bl + (nb - bl) * t))
			end
		end
	end
	return w, h, pixels
end
local function coloured(name) -- a gun's colour picture, with its paint on
	local base, paint = split(name)
	if not paint then return picture(base .. "_Colour_") end
	if S.Suits[paint] then return suited(base, S.Suits[paint]) end
	local w, h, pixels = picture(base .. "_Colour_")
	return painted(w, h, pixels, S.Paints[paint], base == "Attach" and 8 or 34) -- (the sights are nearly black: they're painted too)
end

local done, shiny, wanted, queue, waiting = {}, {}, {}, {}, {} -- queue: names, then jobs for later
local used, asked, shinyWaiting = {}, {}, {} -- polished guns: when last asked for, whether asked for, who waits
-- real metal and gloss; these pictures have to stay editable, which costs memory, so only what you hold gets them
local function polish(name, parts, img)
	local keep = {}
	local base = split(name) -- everything but the colours is the plain one's
	local ok, err = pcall(function()
		if not img then img = image(coloured(name)) end
		keep[1] = img
		local maps = {ColorMap = Content.fromObject(img)}
		if CLOTH[base] then
			local even = buffer.create(8 * 8 * 4)
			for i = 0, 252, 4 do buffer.writeu32(even, i, math.round(CLOTH[base] * 255) * 0x010101 + 0xFF000000) end
			keep[2] = image(8, 8, even); maps.RoughnessMap = Content.fromObject(keep[2])
			if Skins:FindFirstChild(base .. "_Normal_1") then -- the gloves' seams and weave, and how rough each part is (1.3 MB). Short of memory, they do without
				pcall(function() keep[3] = image(picture(base .. "_Normal_")); maps.NormalMap = Content.fromObject(keep[3]) end)
				pcall(function()
					local sw, sh, surface = picture(base .. "_Surface_")
					keep[4] = image(sw, sh, channel(surface, sw, sh, 0)); maps.RoughnessMap = Content.fromObject(keep[4])
				end)
			end
		else
			local sw, sh, surface = picture(base .. "_Surface_")
			keep[2] = image(sw, sh, channel(surface, sw, sh, 0)); maps.RoughnessMap = Content.fromObject(keep[2])
			keep[3] = image(sw, sh, channel(surface, sw, sh, 1)); maps.MetalnessMap = Content.fromObject(keep[3])
			if Skins:FindFirstChild(base .. "_Normal_1") then -- rounded edges, scratches and stamped marks. Short of memory, the gun does without
				local fine, relief = pcall(function() return image(picture(base .. "_Normal_")) end)
				if fine then keep[4] = relief; maps.NormalMap = Content.fromObject(relief) end
			end
		end
		local look = AssetService:CreateSurfaceAppearanceAsync(maps)
		if TINT[base] then look.Color = TINT[base] end
		local set = {}
		for key, e in pairs(parts) do
			local p = e.part:Clone(); look:Clone().Parent = p
			set[key] = {part = p, c = e.c, w = e.w}
		end
		shiny[name] = set
	end)
	if not ok then
		for i = SHINY[base] and 1 or 2, 4 do if keep[i] then keep[i]:Destroy() end end
		warn("Skin: " .. name .. " without polish: " .. tostring(err)); return
	end
	kept[name] = keep
	speck(name, (select(2, next(shiny[name]))).part)
	for _, fn in ipairs(shinyWaiting[name] or {}) do task.spawn(fn) end
	shinyWaiting[name] = nil
end
local function makeRoom(name) -- before one more gun is polished, the one unused for longest goes back to the simple look
	local n, old = 0, nil
	for k in pairs(kept) do
		local gun = SHINY[split(k)]
		if gun then n += 1 end
		if gun and k ~= name and (not old or used[k] < used[old]) then old = k end
	end
	if n < POLISHED or not old then return end
	shiny[old], asked[old] = nil, nil
	specks[old]:Destroy(); specks[old] = nil
	for _, img in pairs(kept[old]) do img:Destroy() end
	kept[old] = nil
end
local function repaint(name) -- a painted copy: the plain one has been made by now
	local base, paint = split(name)
	paint = S.Paints[paint] or S.Suits[paint]
	if not done[base] then error("the plain one is missing") end
	local parts, content = {}, nil
	if not (select(2, next(done[base]))).tint then
		local img = image(coloured(name))
		local small
		content, small = settle(img)
		if small then img:Destroy() end
	end
	for key, e in pairs(done[base]) do
		local p = e.part:Clone()
		if content then p.TextureContent = content
		elseif key == "Body" or key == "Pump" then p.Color = paint.a elseif key == "Mag" or key == "Charge" or key == "Accent" then p.Color = paint.b end
		parts[key] = {part = p, c = e.c, w = e.w, tint = e.tint}
	end
	done[name] = parts
	for _, fn in ipairs(waiting[name] or {}) do task.spawn(fn) end
	waiting[name] = nil
end
local function load(name)
	if string.find(name, "@", 1, true) then repaint(name); return end
	local parts, made = {}, {}
	for _, file in ipairs(pieces(name .. "_Mesh")) do
		for whole, all in pairs(file) do for key, d in pairs(Cuts.Split(name, whole, all, rest)) do
			made[key] = {tint=d.tint, part = buildMesh(d), c = d.c, w = d.w}
			if table.find(MIRROR[name] or {}, key) then
				local flip = Vector3.new(-1, 1, 1)
				made["L" .. key] = {part = buildMesh(d, true), c = d.c * flip, w = d.w and d.w * flip}
			end
		end end
	end
	local content, small, img
	if not (select(2,next(made))).tint then
		local w,h,pixels=picture(name .. "_Colour_")
		img=image(w,h,pixels)
		content,small=settle(img)
	end
	for key, e in pairs(made) do
		local p = e.part
		p.Name = key
		if content then p.TextureContent=content end
		p.Color=e.tint or Color3.new(1,1,1)
		p.Material=e.tint and Enum.Material.Metal or MATT[name] and Enum.Material.Fabric or Enum.Material.SmoothPlastic
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.Anchored = true
		parts[key] = e
	end
	done[name] = parts
	for _, fn in ipairs(waiting[name] or {}) do task.spawn(fn) end
	waiting[name] = nil
	if CLOTH[name] or ALWAYS[name] then return function() polish(name, parts, img) end end -- the simple look first, the polish once the rest is done
	if small then img:Destroy() end
end

local working = false
local function push(job, first)
	table.insert(queue, if first then 1 else #queue + 1, job)
	if working then return end
	working = true
	task.spawn(function()
		while #queue > 0 do
			local n = table.remove(queue, 1)
			if type(n) == "function" then
				local ok, err = pcall(n)
				if not ok then warn("Skin: " .. tostring(err)) end
				continue
			end
			local ok, more = pcall(load, n)
			if not ok then warn("Skin: simple " .. n .. " instead: " .. tostring(more))
			elseif more then table.insert(queue, more) end
		end
		working = false
	end)
end
local want
function want(name)
	if wanted[name] then return end
	wanted[name] = true
	want((split(name))) -- (a painted copy needs the plain one first)
	push(name, CLOTH[name] ~= nil) -- your own hands and sleeves jump the queue: every gun and gadget shows them
end

function S.Get(name, polished)
	want(name)
	if polished and SHINY[split(name)] then
		used[name] = os.clock()
		if not asked[name] then
			asked[name] = true
			push(function()
				if not done[name] then return end
				makeRoom(name); polish(name, done[name])
			end)
		end
	end
	return polished and shiny[name] or done[name]
end
function S.Polished(name) return shiny[name] end
function S.OnReady(name, fn, polished)
	if polished and string.find(name, "^Attach@") then polished = nil end -- painted attachments stay matt: only one set of them is polished
	if polished then
		S.Get(name, true)
		if shiny[name] then fn(); return end
		shinyWaiting[name] = shinyWaiting[name] or {}
		table.insert(shinyWaiting[name], fn)
		return
	end
	if done[name] then fn(); return end
	waiting[name] = waiting[name] or {}
	table.insert(waiting[name], fn)
	want(name)
end
return S

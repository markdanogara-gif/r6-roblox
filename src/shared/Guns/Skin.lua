--!native
-- Builds the textured models (guns, gloves, sleeves, operators) on each player's own client from the text in Guns/Skins,
-- which tools/models makes in Blender. Nothing has to be imported. One after another in the background, a little each frame;
-- until one is ready (or if a client can't build meshes) the simple part-built versions show instead.
--   Skin.Get(name, shiny)  -> {Part = {part = MeshPart to clone, c = its middle, w = wrist}} or nil (then it starts loading)
--   Skin.OnReady(name, fn, shiny) -> fn() once it's there (at once if it already is)
-- shiny = the first-person set: real metal and polish for guns, matt cloth for gloves and sleeves. Left limbs and hands: "L" .. name of the right one.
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
local SHINY = {Ridgeback = true, Hornet = true, Warden = true, M4 = true, R4C = true, AK12 = true, F2 = true, M590A1 = true, TCSG12 = true}
local POLISHED = 2 -- how many guns stay polished at once (a main gun and a sidearm): each keeps about 10 MB of pictures in the limited editable memory
local ALWAYS = {Attach = true} -- polished once, straight after the simple look, and kept: every gun wears pieces of it
local CLOTH = {Hands = 0.85, SleeveAttack = 0.95, SleeveDefense = 0.95} -- how rough: without this they shine like plastic up close
local TINT = {SleeveAttack = Color3.fromRGB(165, 152, 134)} -- the sky turns its slate powder blue up close: darker and warmer brings back the jacket's colour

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

local done, shiny, wanted, queue, waiting = {}, {}, {}, {}, {} -- queue: names, then jobs for later
local used, asked, shinyWaiting = {}, {}, {} -- polished guns: when last asked for, whether asked for, who waits
-- real metal and gloss; these pictures have to stay editable, which costs memory, so only what you hold gets them
local function polish(name, parts, img)
	local keep = {}
	local ok, err = pcall(function()
		if not img then img = image(picture(name .. "_Colour_")) end
		keep[1] = img
		local maps = {ColorMap = Content.fromObject(img)}
		if CLOTH[name] then
			local even = buffer.create(8 * 8 * 4)
			for i = 0, 252, 4 do buffer.writeu32(even, i, math.round(CLOTH[name] * 255) * 0x010101 + 0xFF000000) end
			keep[2] = image(8, 8, even); maps.RoughnessMap = Content.fromObject(keep[2])
			if Skins:FindFirstChild(name .. "_Normal_1") then -- the gloves' seams and weave, and how rough each part is (1.3 MB). Short of memory, they do without
				pcall(function() keep[3] = image(picture(name .. "_Normal_")); maps.NormalMap = Content.fromObject(keep[3]) end)
				pcall(function()
					local sw, sh, surface = picture(name .. "_Surface_")
					keep[4] = image(sw, sh, channel(surface, sw, sh, 0)); maps.RoughnessMap = Content.fromObject(keep[4])
				end)
			end
		else
			local sw, sh, surface = picture(name .. "_Surface_")
			keep[2] = image(sw, sh, channel(surface, sw, sh, 0)); maps.RoughnessMap = Content.fromObject(keep[2])
			keep[3] = image(sw, sh, channel(surface, sw, sh, 1)); maps.MetalnessMap = Content.fromObject(keep[3])
			if Skins:FindFirstChild(name .. "_Normal_1") then -- rounded edges, scratches and stamped marks. Short of memory, the gun does without
				local fine, relief = pcall(function() return image(picture(name .. "_Normal_")) end)
				if fine then keep[4] = relief; maps.NormalMap = Content.fromObject(relief) end
			end
		end
		local look = AssetService:CreateSurfaceAppearanceAsync(maps)
		if TINT[name] then look.Color = TINT[name] end
		local set = {}
		for key, e in pairs(parts) do
			local p = e.part:Clone(); look:Clone().Parent = p
			set[key] = {part = p, c = e.c, w = e.w}
		end
		shiny[name] = set
	end)
	if not ok then
		for i = SHINY[name] and 1 or 2, 4 do if keep[i] then keep[i]:Destroy() end end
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
		if SHINY[k] then n += 1 end
		if SHINY[k] and k ~= name and (not old or used[k] < used[old]) then old = k end
	end
	if n < POLISHED or not old then return end
	shiny[old], asked[old] = nil, nil
	specks[old]:Destroy(); specks[old] = nil
	for _, img in pairs(kept[old]) do img:Destroy() end
	kept[old] = nil
end
local function load(name)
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
		p.Material=e.tint and Enum.Material.Metal or Enum.Material.SmoothPlastic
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
local function want(name)
	if wanted[name] then return end
	wanted[name] = true
	push(name, CLOTH[name] ~= nil) -- your own hands and sleeves jump the queue: every gun and gadget shows them
end

function S.Get(name, polished)
	want(name)
	if polished and SHINY[name] then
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

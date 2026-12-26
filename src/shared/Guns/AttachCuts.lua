--!native
-- Takes the sights, muzzle device and foregrip a gun was modelled with off its mesh, so that attachments can go there instead.
-- Skin runs every gun mesh through Split as it loads: each closed shell (a mesh is many separate ones) that lies wholly inside one
-- of the boxes below becomes a part of its own, named Cut_<slot>. With nothing picked the parts are simply all drawn, so the gun
-- looks as it was modelled; Attachments.Dress removes the ones it replaces.
-- Boxes are {lowest corner, highest corner} in the gun's space (the space of Guns/Models). A new version of a gun mesh only needs
-- its boxes looked at again if its sight, muzzle or foregrip has moved.
local V = Vector3.new
local K = {}
K.Boxes = {
	Ridgeback = {Optic = {{V(-.3, .495, -.6), V(.3, .9, 0)}}, Irons = {{V(-.3, .49, -1.96), V(.3, .6, -1.78)}}, Barrel = {{V(-.3, .1, -3), V(.3, .5, -2.38)}},
		Grip = {{V(-.3, .05, -1.95), V(.3, .18, -1.73)}}},
	Hornet = {Optic = {{V(-.3, .455, -.46), V(.3, .9, 0)}}, Grip = {{V(-.3, -.4, -.9), V(.3, .06, -.76)}}},
	M4 = {Optic = {{V(-.3, .485, -.7), V(.3, .9, -.05)}}, Barrel = {{V(-.3, .2, -2.4), V(.3, .5, -2.06)}}, Under = {{V(-.3, .43, -1.75), V(.3, .7, -1.4)}},
		Grip = {{V(-.12, -.5, -1.2), V(.12, .2, -.85)}}},
	R4C = {Optic = {{V(-.3, .485, -.7), V(.3, .9, -.05)}}, Barrel = {{V(-.3, .2, -2.4), V(.3, .5, -1.53)}},
		Irons = {{V(-.3, .485, -1.5), V(.3, .6, -1.2)}, {V(-.3, .485, -.03), V(.3, .6, .2)}}},
	AK12 = {Optic = {{V(-.3, .485, -.8), V(.3, .95, -.2)}}, Irons = {{V(-.3, .49, -.1), V(.3, .6, .25)}}, Barrel = {{V(-.3, .1, -3), V(.3, .4, -2.62)}}},
	F2 = {Optic = {{V(-.3, .72, -.8), V(.3, 1.2, -.3)}}, Barrel = {{V(-.3, .1, -3), V(.3, .4, -1.56)}}},
	M590A1 = {Irons = {{V(-.3, .375, -.45), V(.3, .6, -.2)}}},
	TCSG12 = {Irons = {{V(-.3, .53, -1.0), V(.3, .95, .2)}, {V(-.3, .445, -1.86), V(.3, .95, -1.6)}}}, -- its carrying handle and front sight tower
}

local ALPHABET = "#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[^_`abcdefghijklmnopqrstuvwxyz{|}~"
local BASE = #ALPHABET
local TOP = BASE * BASE - 1
local digit = {}
for i = 1, BASE do digit[string.byte(ALPHABET, i)] = i - 1 end
local function two(n) local a = n // BASE; local b = n - a * BASE; return string.sub(ALPHABET, a + 1, a + 1) .. string.sub(ALPHABET, b + 1, b + 1) end

-- key, d = one part of a mesh file from Guns/Skins. Returns {name = d} with the shells sorted out. rest() is called now and then.
function K.Split(gun, key, d, rest)
	local boxes = K.Boxes[gun]
	if not boxes or string.sub(key, 1, 4) ~= "Body" then return {[key] = d} end
	local low, size = d.c - d.size / 2, d.size / TOP
	local function num(s, at) local a, b = string.byte(s, at, at + 1); return digit[a] * BASE + digit[b] end
	local n = #d.verts // 6
	local pos, up, weld = table.create(n), table.create(n), {}
	for i = 1, n do
		local at = i * 6 - 5
		pos[i] = low + Vector3.new(num(d.verts, at), num(d.verts, at + 2), num(d.verts, at + 4)) * size
		local name = string.sub(d.verts, at, at + 5) -- corners at the same place are one point of the shell
		weld[name] = weld[name] or i
		up[i] = weld[name]
		if i % 128 == 0 then rest() end
	end
	local function top(i) while up[i] ~= i do up[i] = up[up[i]]; i = up[i] end return i end
	local count = #d.tris // 6
	for i = 1, count do
		local at = i * 6 - 5
		local a = top(num(d.tris, at) + 1)
		up[top(num(d.tris, at + 2) + 1)] = a
		up[top(num(d.tris, at + 4) + 1)] = a
		if i % 128 == 0 then rest() end
	end
	local lo, hi = {}, {}
	for i = 1, n do
		local s, p = top(i), pos[i]
		lo[s] = lo[s] and lo[s]:Min(p) or p; hi[s] = hi[s] and hi[s]:Max(p) or p
		if i % 256 == 0 then rest() end
	end
	local owner, any = {}, false -- shell -> slot
	for s, a in pairs(lo) do
		for slot, list in pairs(boxes) do
			for _, box in ipairs(list) do
				if a:Min(box[1]) == box[1] and hi[s]:Max(box[2]) == box[2] then owner[s] = slot; any = true end
			end
		end
	end
	if not any then return {[key] = d} end
	local sorted = {} -- slot (or "" for the rest) -> triangles
	for i = 1, count do
		local slot = owner[top(num(d.tris, i * 6 - 5) + 1)] or ""
		sorted[slot] = sorted[slot] or {}
		table.insert(sorted[slot], i)
	end
	local out = {}
	for slot, tris in pairs(sorted) do -- written out again, each about its own middle
		local new, old, order = {}, {}, {}
		local a, b
		for k, i in ipairs(tris) do
			for c = 0, 2 do
				local v = num(d.tris, i * 6 - 5 + c * 2) + 1
				if not new[v] then
					table.insert(old, v); new[v] = #old - 1
					a = a and a:Min(pos[v]) or pos[v]; b = b and b:Max(pos[v]) or pos[v]
				end
				table.insert(order, two(new[v]))
			end
			if k % 64 == 0 then rest() end
		end
		local wide = (b - a):Max(Vector3.new(1e-4, 1e-4, 1e-4))
		local verts, uvs, normals = table.create(#old), table.create(#old), table.create(#old)
		for k, v in ipairs(old) do
			local p = (pos[v] - a) / wide * TOP
			verts[k] = two(math.round(p.X)) .. two(math.round(p.Y)) .. two(math.round(p.Z))
			uvs[k] = string.sub(d.uvs, v * 4 - 3, v * 4); normals[k] = string.sub(d.normals, v * 4 - 3, v * 4)
			if k % 64 == 0 then rest() end
		end
		out[slot == "" and key or "Cut_" .. slot .. "_" .. key] = {size = wide, c = a + wide / 2, w = d.w,
			verts = table.concat(verts), uvs = table.concat(uvs), normals = table.concat(normals), tris = table.concat(order)}
	end
	return out
end
return K

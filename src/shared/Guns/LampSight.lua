-- Fewer shadows to redraw, with the same picture. Umbra has 196 lamps that cast shadows, and with all of them on the computer redraws
-- the shadows of lamps behind walls and on other floors too. UmbraLamps (made by tools/umbra/lamps.py) says from which places anything
-- a lamp lights can be seen at all, with a few studs to spare; the other lamps are off on this player's screen until they can be seen.
--   local sight = LampSight.new(scene, data) -- nil when the map isn't the one the data was made for: then every lamp stays on
--   sight.look(position, now)                -- every frame, with where the view is from
--   sight.off()                              -- every lamp on again
local LampSight = {}
local LINGER = 0.5 -- seconds a lamp stays on once it's out of sight

local SIXTY_FOUR = {}
for i = 1, 64 do SIXTY_FOUR[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1 end
local function base64(text)
	local tail = string.sub(text, -2) == "==" and 2 or string.sub(text, -1) == "=" and 1 or 0
	local size = #text // 4 * 3 - tail
	local out = buffer.create(size)
	local at = 0
	for i = 1, #text, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local n = SIXTY_FOUR[a] * 262144 + SIXTY_FOUR[b] * 4096 + (SIXTY_FOUR[c] or 0) * 64 + (SIXTY_FOUR[d] or 0)
		buffer.writeu8(out, at, n // 65536)
		if at + 1 < size then buffer.writeu8(out, at + 1, n // 256 % 256) end
		if at + 2 < size then buffer.writeu8(out, at + 2, n % 256) end
		at += 3
	end
	return out
end
local function unpackLZ4(from, size)
	local out = buffer.create(size)
	local i, o, last = 0, 0, buffer.len(from)
	local function more(n) -- lengths of 15 and up go on in the next bytes
		if n == 15 then
			repeat
				local b = buffer.readu8(from, i)
				i += 1; n += b
			until b < 255
		end
		return n
	end
	while i < last do
		local token = buffer.readu8(from, i)
		i += 1
		local plain = more(token // 16)
		buffer.copy(out, o, from, i, plain)
		i += plain; o += plain
		if i >= last then break end
		local back = buffer.readu16(from, i)
		i += 2
		for _ = 1, more(token % 16) + 4 do -- one at a time: a copy may run into what it has just written
			buffer.writeu8(out, o, buffer.readu8(out, o - back))
			o += 1
		end
	end
	return out
end
-- one string of bits for each block of the grid, a bit for each lamp
local function open(grid, wide)
	local nx, ny, nz = grid.dims[1], grid.dims[2], grid.dims[3]
	local count = nx * ny * nz
	local raw = unpackLZ4(base64(grid.bits), count * wide)
	local bits = buffer.create(count * wide)
	for byte = 0, wide - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				local was = 0
				for z = 0, nz - 1 do -- each block is stored as the change from the one before it
					was = bit32.bxor(was, buffer.readu8(raw, (((byte * ny + y) * nx + x) * nz) + z))
					buffer.writeu8(bits, ((x * ny + y) * nz + z) * wide + byte, was)
				end
			end
		end
	end
	return {corner = grid.corner, size = grid.size, nx = nx, ny = ny, nz = nz, bits = bits}
end

local function key(p) return string.format("%d %d %d", math.floor(p.X * 4 + 0.5), math.floor(p.Y * 4 + 0.5), math.floor(p.Z * 4 + 0.5)) end

function LampSight.new(scene, data)
	local opaque, index, parts = {}, {}, 0
	for _, n in ipairs(data.opaque) do opaque[n] = true end
	for i, k in ipairs(data.lamps) do index[k] = i end
	local lights, found = {}, 0
	for _, d in ipairs(scene:GetDescendants()) do
		if d:IsA("Part") or d:IsA("WedgePart") then
			if opaque[d.Name] then parts += 1 end
		elseif d:IsA("Light") and d.Shadows then
			local p = d.Parent
			local i = index[key(p:IsA("Attachment") and p.WorldPosition or p.Position)]
			if i and not lights[i] then lights[i] = d; found += 1 end -- any other lamp is left alone
		end
	end
	if parts ~= data.parts or found ~= #data.lamps then
		warn(string.format("LampSight: the map has changed since tools/umbra/lamps.py was run (%d of %d walls and floors, %d of %d lamps), so every lamp stays on",
			parts, data.parts, found, #data.lamps))
		return nil
	end
	local wide = math.ceil(#data.lamps / 8)
	local grids = {}
	for _, g in ipairs(data.grids) do table.insert(grids, open(g, wide)) end

	local sight = {lit = #lights, count = #lights}
	local on, since = table.create(#lights, true), {} -- since[i]: when that lamp went out of sight
	local lastGrid, lastBlock, waiting = nil, nil, false
	local function set(i, v)
		if on[i] == v then return end
		on[i] = v
		sight.lit += v and 1 or -1
		lights[i].Enabled = v
	end
	function sight.off()
		for i in ipairs(lights) do set(i, true) end
		table.clear(since); lastGrid, lastBlock, waiting = nil, nil, false
	end
	function sight.look(at, now)
		local grid, block
		for _, g in ipairs(grids) do
			local p = (at - g.corner) / g.size
			local x, y, z = math.floor(p.X), math.floor(p.Y), math.floor(p.Z)
			if x >= 0 and y >= 0 and z >= 0 and x < g.nx and y < g.ny and z < g.nz then
				grid, block = g, (x * g.ny + y) * g.nz + z
				break
			end
		end
		if not grid then -- too far away to know
			if lastGrid then sight.off() end
			return
		end
		if grid == lastGrid and block == lastBlock and not waiting then return end
		lastGrid, lastBlock, waiting = grid, block, false
		for i in ipairs(lights) do
			if bit32.btest(buffer.readu8(grid.bits, block * wide + (i - 1) // 8), bit32.lshift(1, (i - 1) % 8)) then
				since[i] = nil
				set(i, true)
			elseif on[i] then
				since[i] = since[i] or now
				if now - since[i] >= LINGER then set(i, false) else waiting = true end
			end
		end
	end
	return sight
end
return LampSight

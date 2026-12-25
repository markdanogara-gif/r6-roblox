--!native
--!optimize 2
-- Reads an ordinary (baseline) JPEG held as base64 text: Jpeg.Decode(text, rest) -> width, height, RGBA buffer.
-- `rest` is called between rows of blocks so the caller can spread the work over a few frames.
local J = {}
local ZIG = {0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
	35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63}
local COS = {} -- COS[x * 8 + u + 1]
for x = 0, 7 do for u = 0, 7 do COS[x * 8 + u + 1] = math.cos((2 * x + 1) * u * math.pi / 16) / 2 * (u == 0 and math.sqrt(0.5) or 1) end end

local function fromBase64(s: string): (buffer, number)
	local val = table.create(256, 0)
	local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, 64 do val[string.byte(abc, i)] = i - 1 end
	local n = #s // 4 * 3
	local out = buffer.create(n + 8)
	local src, at = buffer.fromstring(s), 0
	for i = 0, #s - 4, 4 do
		local a, b = val[buffer.readu8(src, i)], val[buffer.readu8(src, i + 1)]
		local c, d = val[buffer.readu8(src, i + 2)] or 0, val[buffer.readu8(src, i + 3)] or 0
		local v = a * 262144 + b * 4096 + c * 64 + d
		buffer.writeu8(out, at, v // 65536); buffer.writeu8(out, at + 1, v // 256 % 256); buffer.writeu8(out, at + 2, v % 256)
		at += 3
	end
	return out, n
end

function J.Decode(text: string, rest: (() -> ())?): (number, number, buffer)
	local data, len = fromBase64(text)
	local function u16(p: number): number return buffer.readu8(data, p) * 256 + buffer.readu8(data, p + 1) end
	local quant, huff, comps, order = {}, {}, {}, {}
	local W, H, pos = 0, 0, 2
	-- ===== the headers =====
	while true do
		assert(pos < len and buffer.readu8(data, pos) == 0xFF, "not a JPEG")
		local mark, size = buffer.readu8(data, pos + 1), u16(pos + 2)
		local p, stop = pos + 4, pos + 2 + size
		if mark == 0xDB then
			while p < stop do
				local t = table.create(64, 0)
				local id = buffer.readu8(data, p) % 16
				for i = 1, 64 do t[i] = buffer.readu8(data, p + i) end
				quant[id] = t; p += 65
			end
		elseif mark == 0xC4 then
			while p < stop do
				local id, counts = buffer.readu8(data, p), p
				p += 17
				local look = table.create(65536, 0) -- the next 16 bits -> code length * 256 + symbol
				local at = 1
				for bits = 1, 16 do
					local fill = 2 ^ (16 - bits)
					for _ = 1, buffer.readu8(data, counts + bits) do
						local e = bits * 256 + buffer.readu8(data, p)
						p += 1
						for i = at, at + fill - 1 do look[i] = e end
						at += fill
					end
				end
				huff[id] = look
			end
		elseif mark == 0xC0 then
			H, W = u16(p + 1), u16(p + 3)
			for i = 0, buffer.readu8(data, p + 5) - 1 do
				local q = p + 6 + i * 3
				local hv = buffer.readu8(data, q + 1)
				comps[buffer.readu8(data, q)] = {h = hv // 16, v = hv % 16, q = buffer.readu8(data, q + 2), pred = 0}
			end
		elseif mark == 0xDA then
			for i = 0, buffer.readu8(data, p) - 1 do
				local c, t = comps[buffer.readu8(data, p + 1 + i * 2)], buffer.readu8(data, p + 2 + i * 2)
				c.dc, c.ac, c.quant = huff[t // 16], huff[16 + t % 16], quant[c.q]
				table.insert(order, c)
			end
			pos = stop
			break
		else
			assert(mark ~= 0xC2, "progressive JPEGs aren't read")
		end
		pos = stop
	end
	assert(#order == 3, "only colour pictures")
	local mh, mv = order[1].h, order[1].v
	local cols, rows = math.ceil(W / (8 * mh)), math.ceil(H / (8 * mv))
	for _, c in ipairs(order) do c.stride = cols * c.h * 8; c.px = buffer.create(c.stride * rows * c.v * 8) end

	-- ===== the picture =====
	local acc, have = 0, 0 -- bits read but not used yet
	local function need(n: number)
		while have < n do
			local b = 0
			if pos < len then
				b = buffer.readu8(data, pos)
				if b == 0xFF then
					if buffer.readu8(data, pos + 1) == 0 then pos += 2 else b = 0 end -- (a marker: the picture is over)
				else pos += 1 end
			end
			acc = acc * 256 + b; have += 8
		end
	end
	local function symbol(look: {number}): number
		need(16)
		local e = look[acc // 2 ^ (have - 16) + 1]
		have -= e // 256
		acc %= 2 ^ have
		return e % 256
	end
	local function value(n: number): number
		if n == 0 then return 0 end
		need(n)
		have -= n
		local v = acc // 2 ^ have
		acc %= 2 ^ have
		return if v < 2 ^ (n - 1) then v - 2 ^ n + 1 else v
	end
	local co, tmp = table.create(64, 0), table.create(64, 0)
	local cosines = COS
	local function block(c, x0: number, y0: number)
		local q: {number}, px: buffer, stride: number = c.quant, c.px, c.stride
		c.pred += value(symbol(c.dc))
		local dc = c.pred * q[1]
		local ac = c.ac
		local k, any = 1, false
		while k < 64 do
			local s = symbol(ac)
			local run, n = s // 16, s % 16
			if n == 0 then
				if run < 15 then break end
				k += 16
			else
				if not any then any = true; table.clear(co); for i = 1, 64 do co[i] = 0 end end
				k += run
				co[ZIG[k + 1] + 1] = value(n) * q[k + 1]
				k += 1
			end
		end
		if not any then -- one flat colour
			local v = math.clamp(math.round(dc / 8 + 128), 0, 255)
			for y = 0, 7 do buffer.fill(px, (y0 + y) * stride + x0, v, 8) end
			return
		end
		co[1] = dc
		for v = 0, 56, 8 do
			local a, b, d, e, f, g, h, i = co[v + 1], co[v + 2], co[v + 3], co[v + 4], co[v + 5], co[v + 6], co[v + 7], co[v + 8]
			for x = 0, 56, 8 do
				tmp[v + x // 8 + 1] = a * cosines[x + 1] + b * cosines[x + 2] + d * cosines[x + 3] + e * cosines[x + 4]
					+ f * cosines[x + 5] + g * cosines[x + 6] + h * cosines[x + 7] + i * cosines[x + 8]
			end
		end
		for x = 1, 8 do
			local a, b, d, e, f, g, h, i = tmp[x], tmp[x + 8], tmp[x + 16], tmp[x + 24], tmp[x + 32], tmp[x + 40], tmp[x + 48], tmp[x + 56]
			for y = 0, 7 do
				local o = y * 8
				local v = a * cosines[o + 1] + b * cosines[o + 2] + d * cosines[o + 3] + e * cosines[o + 4]
					+ f * cosines[o + 5] + g * cosines[o + 6] + h * cosines[o + 7] + i * cosines[o + 8]
				buffer.writeu8(px, (y0 + y) * stride + x0 + x - 1, math.clamp(math.round(v + 128), 0, 255))
			end
		end
	end
	for my = 0, rows - 1 do
		for mx = 0, cols - 1 do
			for _, c in order do
				for v = 0, c.v - 1 do for h = 0, c.h - 1 do block(c, (mx * c.h + h) * 8, (my * c.v + v) * 8) end end
			end
		end
		if rest then rest() end
	end

	-- ===== to red, green and blue =====
	local out = buffer.create(W * H * 4)
	local Y, Cb, Cr = order[1], order[2], order[3]
	local yp, bp, rp = Y.px, Cb.px, Cr.px
	local sx, sy = mh // Cb.h, mv // Cb.v
	for y = 0, H - 1 do
		local yo, co2, o = y * Y.stride, y // sy * Cb.stride, y * W * 4
		for x = 0, W - 1 do
			local l, i = buffer.readu8(yp, yo + x), co2 + x // sx
			local b, r = buffer.readu8(bp, i) - 128, buffer.readu8(rp, i) - 128
			buffer.writeu8(out, o, math.clamp(math.round(l + 1.402 * r), 0, 255))
			buffer.writeu8(out, o + 1, math.clamp(math.round(l - 0.344136 * b - 0.714136 * r), 0, 255))
			buffer.writeu8(out, o + 2, math.clamp(math.round(l + 1.772 * b), 0, 255))
			buffer.writeu8(out, o + 3, 255)
			o += 4
		end
		if rest and y % 32 == 31 then rest() end
	end
	return W, H, out
end
return J

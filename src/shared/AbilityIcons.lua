-- The unique abilities' pictures on the HUD, drawn from plain shapes on a 26 x 24 canvas: each is the thing itself, in one colour.
-- I.Draw(canvas, operator id, colour)
local I = {}
local DARK = Color3.fromRGB(16, 16, 16)
local function rect(c, x, y, w, h, col, turn, round, z)
	local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = col
	f.Position, f.Size, f.Rotation, f.ZIndex = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), turn or 0, z or 1; f.Parent = c
	if round then Instance.new("UICorner", f).CornerRadius = UDim.new(0, round) end
	return f
end
local function dot(c, x, y, d, col, z) return rect(c, x, y, d, d, col, nil, d, z) end
local function ring(c, x, y, d, col, th)
	local f = dot(c, x, y, d, col); f.BackgroundTransparency = 1
	local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = th or 2; s.Parent = f
end
local function bolt(c, x, y, col, z) -- 7 x 13
	rect(c, x + 3, y, 3, 7, col, 25, nil, z); rect(c, x, y + 5, 7, 2, col, nil, nil, z); rect(c, x + 1, y + 6, 3, 7, col, 25, nil, z)
end
I.Art = {
	Crag = function(c, k) rect(c, 12, 6, 3, 18, k, 38, 1); rect(c, 9, 0, 16, 9, k, 38, 1) end, -- the hammer
	Kiln = function(c, k) -- a square frame of charge strips with a cross in it
		for _, r in ipairs({{2, 0, 22, 4}, {2, 20, 22, 4}, {2, 0, 4, 24}, {20, 0, 4, 24}}) do rect(c, r[1], r[2], r[3], r[4], k, nil, 1) end
		rect(c, 3, 11, 20, 2, k, 45); rect(c, 3, 11, 20, 2, k, -45); dot(c, 9, 8, 8, k)
	end,
	Titch = function(c, k) -- the drone, with a spark off its front
		rect(c, 0, 10, 5, 14, k, nil, 2); rect(c, 21, 10, 5, 14, k, nil, 2); rect(c, 5, 13, 16, 8, k); dot(c, 11, 15, 4, DARK, 2); bolt(c, 10, -1, k)
	end,
	Flare = function(c, k) -- a tall shield with three rows of lamps
		rect(c, 4, 0, 18, 24, k, nil, 3); rect(c, 8, 3, 10, 4, DARK, nil, 1, 2)
		for y = 0, 2 do for x = 0, 2 do dot(c, 7 + x * 5, 10 + y * 4, 3, DARK, 2) end end
	end,
	Kestrel = function(c, k) -- a fat round for the launcher, spike first
		rect(c, 0, 8, 6, 9, k, nil, 1); rect(c, 7, 7, 11, 11, k, nil, 2); rect(c, 15, 8, 8, 8, k, 45, 1); rect(c, 22, 11, 4, 2, k); rect(c, 11, 7, 2, 11, DARK, nil, nil, 2)
	end,
	Ferrous = function(c, k) ring(c, 3, 2, 20, k, 2); bolt(c, 10, 5, k, 2) end, -- a pulse
	Morrow = function(c, k) dot(c, 0, 10, 11, k); dot(c, 6, 4, 14, k); dot(c, 15, 9, 11, k); rect(c, 4, 13, 18, 8, k, nil, 4) end, -- a bank of smoke
	Tern = function(c, k) -- a tap, and rings going out from it
		dot(c, 0, 9, 6, k)
		for i = 1, 3 do rect(c, 4 + i * 6, 12 - i * 3.5, 2.5, i * 7, k, nil, 2) end
	end,
	Quarry = function(c, k) for i = 0, 2 do rect(c, 7, i * 8.5, 12, 7, k, nil, 2); rect(c, 11, 2 + i * 8.5, 4, 3, DARK, nil, 1, 2) end end, -- three charges, one above the other
	Fume = function(c, k) -- a canister letting gas out
		rect(c, 2, 6, 11, 18, k, nil, 3); rect(c, 5, 2, 5, 5, k, nil, 1); rect(c, 2, 12, 11, 3, DARK, nil, nil, 2); dot(c, 14, 8, 7, k); dot(c, 18, 2, 8, k); dot(c, 19, 12, 5, k)
	end,
	Static = function(c, k) -- a box with two aerials, jamming
		rect(c, 6, 11, 14, 13, k, nil, 2); rect(c, 9, 2, 2, 10, k); rect(c, 15, 2, 2, 10, k); dot(c, 11, 15, 4, DARK, 2)
		for _, x in ipairs({0, 24}) do rect(c, x, 7, 2, 12, k, nil, 1) end
		for _, x in ipairs({3.3, 20.7}) do rect(c, x, 10, 2, 6, k, nil, 1) end
	end,
	Relay = function(c, k) rect(c, 2, 1, 22, 22, k, nil, 4); rect(c, 11, 5, 4, 14, DARK, nil, nil, 2); rect(c, 6, 10, 14, 4, DARK, nil, nil, 2) end, -- a medical kit
	Dynamo = function(c, k) -- a car battery
		rect(c, 1, 6, 24, 17, k, nil, 2); rect(c, 4, 2, 5, 5, k); rect(c, 17, 2, 5, 5, k); bolt(c, 10, 8, DARK, 2)
	end,
	Wren = function(c, k) -- a receiver on its legs
		rect(c, 12, 11, 2, 9, k); rect(c, 8, 14, 2, 10, k, 32); rect(c, 16, 14, 2, 10, k, -32); dot(c, 8, 2, 10, k); dot(c, 11, 5, 4, DARK, 2)
		rect(c, 2, 2, 2, 10, k, nil, 1); rect(c, 22, 2, 2, 10, k, nil, 1)
	end,
	Bracken = function(c, k) rect(c, 6, 4, 14, 14, k, nil, 6); rect(c, 6, 11, 14, 7, k); rect(c, 3, 17, 20, 3, k, nil, 1); dot(c, 11, 20, 4, k); rect(c, 12, 0, 2, 5, k) end, -- a bell
	Cobalt = function(c, k) -- a flat puck, about to go off
		rect(c, 3, 14, 20, 8, k, nil, 4); rect(c, 7, 16, 12, 2, DARK, nil, 1, 2); rect(c, 12, 2, 2, 8, k); rect(c, 5, 5, 2, 7, k, -40); rect(c, 19, 5, 2, 7, k, 40)
	end,
	Holt = function(c, k) -- a carrier with a plate in it
		rect(c, 4, 4, 18, 20, k, nil, 3); rect(c, 5, 0, 4, 7, k, nil, 1); rect(c, 17, 0, 4, 7, k, nil, 1); rect(c, 8, 9, 10, 11, DARK, nil, 2, 2); rect(c, 10, 11, 6, 7, k, nil, 1, 3)
	end,
}
I.Gauge = {Crag = true} -- a tool that wears down instead of being used up: it has a bar, everybody else a number
function I.Draw(c, id, col) if I.Art[id] then I.Art[id](c, col) end end
return I

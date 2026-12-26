-- The shotguns' crosshair: four arcs of a circle round a small diamond. The circle is the real pattern: at any
-- range every pellet lands inside it. GunClient sets its size from the same spread that it sends with the shot.
local R = {}
local HALF, STEPS, THICK = math.rad(19), 6, 2 -- each arc: degrees either side of its middle, straight bits it's made of, pixels

function R.New(gui)
	local holder = Instance.new("Frame"); holder.Name = "ShotReticle"; holder.BackgroundTransparency = 1; holder.Visible = false
	holder.AnchorPoint = Vector2.new(0.5, 0.5); holder.Position = UDim2.fromScale(0.5, 0.5); holder.Size = UDim2.fromOffset(2, 2)
	local bits, shown, tint = {}, nil, nil
	local function bar(z)
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0; f.ZIndex = z
		f.Parent = holder
		return f
	end
	for side = 0, 3 do
		for i = 1, STEPS do
			local a = side * math.pi / 2 - HALF + (i - 0.5) * 2 * HALF / STEPS
			local under, over = bar(1), bar(2) -- a faint dark edge, so it shows on white walls
			under.BackgroundColor3 = Color3.new(0, 0, 0); under.BackgroundTransparency = 0.65
			under.Rotation = math.deg(a) + 90; over.Rotation = under.Rotation
			table.insert(bits, {a = a, under = under, over = over})
		end
	end
	local under, dot = bar(1), bar(2)
	under.BackgroundColor3 = Color3.new(0, 0, 0); under.BackgroundTransparency = 0.65; under.Size = UDim2.fromOffset(6, 6)
	dot.Size = UDim2.fromOffset(4, 4)
	for _, f in ipairs({under, dot}) do f.Rotation = 45; f.Position = UDim2.fromScale(0.5, 0.5) end
	holder.Parent = gui

	-- r: the circle's radius in pixels
	return function(visible, r, color)
		holder.Visible = visible
		if not visible then return end
		r = math.max(r, 10)
		if not shown or math.abs(r - shown) > 0.25 then
			shown = r
			local len = 2 * r * math.tan(HALF / STEPS)
			for _, b in ipairs(bits) do
				local at = UDim2.new(0.5, math.cos(b.a) * r, 0.5, math.sin(b.a) * r)
				b.over.Position = at; b.over.Size = UDim2.fromOffset(len + 0.6, THICK)
				b.under.Position = at; b.under.Size = UDim2.fromOffset(len + 1.6, THICK + 2)
			end
		end
		if color ~= tint then
			tint = color
			for _, b in ipairs(bits) do b.over.BackgroundColor3 = color end
			dot.BackgroundColor3 = color
		end
	end
end

return R

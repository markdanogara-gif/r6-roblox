-- Draws the bullet holes. The server leaves an invisible square per hole (tag "BulletHole", attribute Look =
-- which picture); this puts the picture on it. The pictures are painted once by HoleArt and shared by every hole.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local AssetService = game:GetService("AssetService")
local Art = require(RS:WaitForChild("Guns"):WaitForChild("HoleArt"))

local pictures = {} -- Look -> Content, or false if this device can't make images
local function picture(i)
	if pictures[i] == nil then
		local ok, res = pcall(function()
			local img = AssetService:CreateEditableImage({Size = Vector2.new(Art.SIZE, Art.SIZE)})
			img:WritePixelsBuffer(Vector2.zero, Vector2.new(Art.SIZE, Art.SIZE), Art.paint(i))
			return Content.fromObject(img)
		end)
		if not ok then warn("HoleClient: plain bullet holes instead: " .. tostring(res)) end
		pictures[i] = ok and res or false
	end
	return pictures[i]
end
_G.HolePicture = picture -- WallClient: holes in floorboards

-- plain rings, for when pictures aren't available
local function plain(p)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; g.CanvasSize = Vector2.new(100, 100)
	for i, r in ipairs({{80, 150, 106, 66}, {62, 188, 170, 150}, {35, 12, 11, 11}}) do
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromOffset(r[1], r[1]); f.BackgroundColor3 = Color3.fromRGB(r[2], r[3], r[4]); f.BorderSizePixel = 0; f.ZIndex = i
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
		f.Parent = g
	end
	g.Parent = p
end

local function dress(p, look)
	-- Keep Studio's selection tool off the invisible decal carrier during play.
	p.Locked = true
	local pic = picture(look)
	if not pic then plain(p); return end
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Front
	d.ColorMapContent = pic
	d.Parent = p
end

-- ===== my own shots: drawn straight away, then swapped for the server's identical hole =====
local mine = {} -- shot number -> part
local function drop(seed, after)
	local p = mine[seed]
	if not p then return end
	mine[seed] = nil
	task.delay(after, p.Destroy, p)
end
local function draw(p)
	if not p:IsA("BasePart") then return end
	dress(p, p:GetAttribute("Look") or 1)
	local seed = p:GetAttribute("Shot")
	if seed then drop(seed, 0.3) end -- overlap while the new picture loads
end

_G.BulletHole = function(res, dir, seed)
	local part, n = res.Instance, res.Normal
	if not part.Anchored or part.Transparency > 0.9 or part:GetAttribute("GadgetPart") then return end
	if part:GetAttribute("Glass") then if _G.GlassHit then _G.GlassHit(part, res.Position, seed) end; return end
	for _, a in ipairs({"BarricadePlank", "Barricade"}) do if part:GetAttribute(a) then return end end
	local m = part:FindFirstAncestorOfClass("Model")
	if m and m:FindFirstChildOfClass("Humanoid") then return end
	local soft = part.Name == "Wallskin" or part:GetAttribute("SoftPanel")
	if not soft and (part:GetAttribute("Plank") or part:GetAttribute("SoftFloor")) then return end -- bare laths, floorboards: the server's own marks
	if part:GetAttribute("Reinforced") and not part:GetAttribute("SoftPanel") then return end -- steel: ReinforceClient draws the dent
	if soft then -- only the flat face of a wall, not the edge of a hole
		local s, l = part.Size, part.CFrame:VectorToObjectSpace(n)
		local thin = math.min(s.X, s.Y, s.Z)
		if math.abs(s.X == thin and l.X or s.Y == thin and l.Y or l.Z) < 0.9 then return end
	end
	local p = Instance.new("Part")
	p.Name = "BulletHole"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Transparency = 1
	local cf, size, look = Art.place(res.Position, n, dir, seed, not soft and part)
	p.Size = size; p.CFrame = cf
	dress(p, look)
	p.Parent = workspace
	mine[seed] = p
	task.delay(0.8, drop, seed, 0) -- the server never confirmed it (the wall opened there, say)
end

-- paint every picture before the first shot, and show each one tiny in front of the camera for a moment so it's loaded
task.spawn(function()
	local warm = {}
	for i = 1, Art.VARIANTS do
		local p = Instance.new("Part")
		p.Name = "BulletHole"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Transparency = 1; p.Size = Vector3.new(0.02, 0.02, 0.02)
		dress(p, i); p.Parent = workspace; warm[i] = p
		task.wait()
	end
	local till = os.clock() + 4
	while os.clock() < till do
		local cf = workspace.CurrentCamera.CFrame
		for i, p in ipairs(warm) do p.CFrame = cf * CFrame.new((i - #warm / 2) * 0.08, -1, -6) * CFrame.Angles(0, math.pi, 0) end
		task.wait()
	end
	for _, p in ipairs(warm) do p:Destroy() end
end)
CS:GetInstanceAddedSignal("BulletHole"):Connect(draw)
for _, p in ipairs(CS:GetTagged("BulletHole")) do draw(p) end

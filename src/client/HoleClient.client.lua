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

local function draw(p)
	if not p:IsA("BasePart") then return end
	local pic = picture(p:GetAttribute("Look") or 1)
	if not pic then plain(p); return end
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Front
	d.ColorMapContent = pic
	d.Parent = p
end
task.spawn(function() for i = 1, Art.VARIANTS do picture(i); task.wait() end end) -- painted before the first shot
CS:GetInstanceAddedSignal("BulletHole"):Connect(draw)
for _, p in ipairs(CS:GetTagged("BulletHole")) do draw(p) end

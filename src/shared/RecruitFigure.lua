-- The operator standing on the menus (TestMenu and MainMenu): the same one as in the game (Guns/Operator), rifle in hand.
-- F.New() -> ViewportFrame, tint(side, operator id, gun, kit): the caller places it; tint shows that side's operator, with the gun he's given.
local Guns = game:GetService("ReplicatedStorage"):WaitForChild("Guns")
local Skin = require(Guns:WaitForChild("Skin"))
local Operator = require(Guns:WaitForChild("Operator"))
local F = {}
local LOOK = {Attack = "Attacker", Defense = "Defender"}
function F.New()
	local figure = Instance.new("ViewportFrame"); figure.BackgroundTransparency = 1
	figure.Ambient = Color3.fromRGB(150, 156, 168); figure.LightColor = Color3.fromRGB(255, 244, 230); figure.LightDirection = Vector3.new(0.7, -1, 1)
	local cam = Instance.new("Camera"); cam.FieldOfView = 24; cam.Parent = figure; figure.CurrentCamera = cam
	cam.CFrame = CFrame.lookAt(Vector3.new(-4.6, 4.2, -13), Vector3.new(0, 2.85, 0))
	local side, o, op, gun, kit = "Attack", nil, nil, "Ridgeback", nil
	local heard = {}
	local draw
	local function listen(name) if not heard[name] then heard[name] = true; Skin.OnReady(name, function() draw() end) end end
	local disposed = false
	figure.Destroying:Connect(function() disposed = true end)
	function draw()
		if disposed then return end
		if o then Operator.Remove(o) end
		o = Operator.New(LOOK[side], figure, gun, kit)
		if o then Operator.Kit(o, op); Operator.Pose(o, CFrame.Angles(0, 0.12, 0), {move = Vector3.zero, phase = 0, aim = -0.12}) end
	end
	for _, name in ipairs({"Hands", "Ridgeback", "Attacker", "Defender"}) do listen(name) end
	return figure, function(s, who, weapon, on)
		weapon = weapon or "Ridgeback"
		if s == side and who == op and weapon == gun and on == kit then return end
		side, op, gun, kit = s, who, weapon, on
		draw()
		if who and Skin.Suits[who] then listen("Kit" .. who) end
		listen(weapon); if on and on.Skin then listen(Skin.Name(weapon, on.Skin)) end -- again once its mesh or its skin is there
	end
end
-- Shared 304 x 556 banner. The spectator view scales this same artwork down.
local L = require(Guns.Parent:WaitForChild("Loadouts"))
local rgb = Color3.fromRGB
local palette = {rgb(30,125,171),rgb(174,88,37),rgb(48,140,125),rgb(101,86,160),rgb(154,58,74)}
local font = Font.new("rbxasset://fonts/families/Oswald.json",Enum.FontWeight.SemiBold)
function F.Banner(parent, side, id, name, accent, status)
	local op = L.ById[id]
	local index = ((table.find(L.Operators[side] or {},op) or 1)-1) % #palette + 1
	local dark = rgb(13,19,28)
	local card = Instance.new("Frame")
	card.Name = "OperatorBanner"
	card.Size = UDim2.fromOffset(304,556)
	card.BorderSizePixel = 0
	card.BackgroundColor3 = dark
	card.Parent = parent
	local function line(x,y,w,h,str,size,bg)
		local t = Instance.new("TextLabel")
		t.Position = UDim2.fromOffset(x,y)
		t.Size = UDim2.fromOffset(w,h)
		t.BackgroundColor3 = bg or dark
		t.BackgroundTransparency = bg and 0 or 1
		t.BorderSizePixel = 0
		t.Text = str
		t.TextSize = size
		t.TextColor3 = Color3.new(1,1,1)
		t.FontFace = font
		t.TextTruncate = Enum.TextTruncate.AtEnd
		t.Parent = card
		return t
	end
	local art = line(0,0,304,470,"",1,Color3.new(1,1,1))
	local g = Instance.new("UIGradient",art)
	g.Rotation = 54
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,dark),ColorSequenceKeypoint.new(.48,op and palette[index] or rgb(46,59,75)),
		ColorSequenceKeypoint.new(.49,op and palette[index]:Lerp(dark,.35) or rgb(37,48,61)),ColorSequenceKeypoint.new(1,dark)})
	if op then
		local view,tint = F.New()
		tint(side)
		view.Size = UDim2.fromScale(1,1)
		view.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new((index-3)*1.45,4.65,-7.6),Vector3.new(0,4.02,0))
		view.Parent = art
		local fade = line(0,294,304,176,"",1,dark)
		local fog = Instance.new("UIGradient",fade)
		fog.Rotation = 90
		fog.Transparency = NumberSequence.new(1,0)
		require(Guns.Parent:WaitForChild("OperatorIcons")).Put(card,op,14,402,56)
		line(80,400,218,62,op.Name,38).TextXAlignment = Enum.TextXAlignment.Left
	else
		line(0,195,304,80,id=="Bot" and "BOT" or "SELECTING",30)
	end
	local strip = line(0,470,304,44,name,23,accent)
	strip.Font = Enum.Font.BuilderSansBold
	line(0,514,304,42,status,18).TextColor3 = rgb(196,213,226)
	return card
end
return F

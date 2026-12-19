-- In-game settings menu. P opens / closes it (the cursor is freed while it's open).
-- FOV: 60-100, applied straight away (GunClient reads the player's FOV attribute) and saved by the server.
-- Soft wall hit sound: test-map picker; each button previews a candidate and makes it the one used in game.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local remotes = RS:WaitForChild("MechRemotes")
local save = remotes:WaitForChild("SaveSettings")

local FOV_MIN, FOV_MAX, FOV_DEFAULT = 60, 100, 70
local SOFT_HIT = {131036980739699, 79898560742269, 85069950880846, 100725736694571, 117023348352622} -- same order as Destruction

local DARK, PANEL, ACCENT, TEXT = Color3.fromRGB(16,18,22), Color3.fromRGB(28,31,37), Color3.fromRGB(232,176,52), Color3.fromRGB(235,232,225)
local gui = Instance.new("ScreenGui"); gui.Name = "SettingsMenu"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.DisplayOrder = 50; gui.Enabled = false; gui.Parent = plr:WaitForChild("PlayerGui")
local function make(class, props, parent)
	local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o
end
local shade = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0,0,0), BackgroundTransparency = 0.45, BorderSizePixel = 0}, gui)
local panel = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(460, 260),
	BackgroundColor3 = PANEL, BorderSizePixel = 0}, shade)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, panel)
local function label(txt, pos, size, ts, align)
	return make("TextLabel", {BackgroundTransparency = 1, Position = pos, Size = size, Text = txt, TextColor3 = TEXT,
		Font = Enum.Font.GothamMedium, TextSize = ts or 16, TextXAlignment = align or Enum.TextXAlignment.Left}, panel)
end
label("SETTINGS", UDim2.fromOffset(20, 14), UDim2.fromOffset(300, 28), 22)
local close = make("TextButton", {Position = UDim2.new(1, -44, 0, 12), Size = UDim2.fromOffset(30, 30), Text = "X", TextColor3 = TEXT,
	Font = Enum.Font.GothamBold, TextSize = 16, BackgroundColor3 = DARK, BorderSizePixel = 0}, panel)

-- FOV slider
label("Field of view", UDim2.fromOffset(20, 64), UDim2.fromOffset(200, 24))
local valueLbl = label("", UDim2.new(1, -80, 0, 64), UDim2.fromOffset(60, 24), 16, Enum.TextXAlignment.Right)
local bar = make("Frame", {Position = UDim2.fromOffset(20, 98), Size = UDim2.new(1, -40, 0, 6), BackgroundColor3 = DARK, BorderSizePixel = 0}, panel)
local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0}, bar)
local knob = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16),
	BackgroundColor3 = TEXT, BorderSizePixel = 0}, bar)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
local hit = make("TextButton", {BackgroundTransparency = 1, Text = "", Position = UDim2.fromOffset(0, -10), Size = UDim2.new(1, 0, 0, 26)}, bar)

local fov = plr:GetAttribute("FOV") or FOV_DEFAULT
local function show(v)
	local k = (v - FOV_MIN) / (FOV_MAX - FOV_MIN)
	fill.Size = UDim2.fromScale(k, 1); knob.Position = UDim2.fromScale(k, 0.5); valueLbl.Text = tostring(v)
end
local function setFov(v, send)
	fov = math.clamp(math.floor(v + 0.5), FOV_MIN, FOV_MAX)
	show(fov)
	plr:SetAttribute("FOV", fov) -- applies at once on this client; the server copy is what gets saved
	if send then save:FireServer({FOV = fov}) end
end
show(fov)
plr:GetAttributeChangedSignal("FOV"):Connect(function() local v = plr:GetAttribute("FOV"); if v then fov = v; show(v) end end)

local dragging = false
local function dragTo(x)
	local k = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
	setFov(FOV_MIN + k * (FOV_MAX - FOV_MIN), false)
end
hit.MouseButton1Down:Connect(function(x) dragging = true; dragTo(x) end)
UIS.InputChanged:Connect(function(i)
	if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then dragTo(i.Position.X) end
end)
UIS.InputEnded:Connect(function(i)
	if dragging and i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false; save:FireServer({FOV = fov}) end
end)

-- soft wall hit sound picker (test map)
label("Soft wall hit sound (click to hear + use)", UDim2.fromOffset(20, 136), UDim2.fromOffset(400, 24))
local picked = 1
local btns = {}
local function refreshPick() for i, b in ipairs(btns) do b.BackgroundColor3 = (i == picked) and ACCENT or DARK; b.TextColor3 = (i == picked) and DARK or TEXT end end
for i, id in ipairs(SOFT_HIT) do
	local b = make("TextButton", {Position = UDim2.fromOffset(20 + (i - 1) * 84, 168), Size = UDim2.fromOffset(76, 36), Text = "Option " .. i,
		Font = Enum.Font.GothamMedium, TextSize = 14, BorderSizePixel = 0}, panel)
	btns[i] = b
	b.MouseButton1Click:Connect(function()
		picked = i; refreshPick()
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = 1; s.Parent = gui; s:Play()
		s.Ended:Connect(function() s:Destroy() end)
		save:FireServer({SoftHit = i})
	end)
end
refreshPick()
label("P to close", UDim2.fromOffset(20, 222), UDim2.fromOffset(300, 22), 13)

local function setOpen(open)
	gui.Enabled = open
	_G.MechMenuOpen = open
end
close.MouseButton1Click:Connect(function() setOpen(false) end)
UIS.InputBegan:Connect(function(i, gp)
	if i.KeyCode == Enum.KeyCode.P and not gp then setOpen(not gui.Enabled) end
end)

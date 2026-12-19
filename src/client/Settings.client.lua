-- In-game settings / dev menu. P opens and closes it (the cursor is freed while it's open).
-- Every slider sets a player attribute that the game reads live, and the server saves them
-- (MechanicsServer SETTING_RANGES; saving needs the place to be published).
--   FOV -> GunClient   WalkSpeed / SprintSpeed / LeanDist / LeanSpeed -> FPControls   GunBob -> GunClient
-- Sound row: previews the soft-wall BULLET impact candidates; clicking one also uses it in game (test map).
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local remotes = RS:WaitForChild("MechRemotes")
local save = remotes:WaitForChild("SaveSettings")

-- name, label, min, max, default, step
local SLIDERS = {
	{"FOV", "Field of view", 60, 100, 70, 1},
	{"WalkSpeed", "Walk speed (studs/s)", 4, 24, 12, 0.5},
	{"SprintSpeed", "Sprint speed (studs/s)", 6, 32, 18, 0.5},
	{"LeanDist", "Lean distance (studs)", 0.4, 2, 1.2, 0.05},
	{"LeanSpeed", "Lean speed (12 = 0.25 s)", 4, 30, 12, 1},
	{"GunBob", "Gun movement amount", 0, 2, 1, 0.05},
}
-- same order as D.SOFT_HIT_OPTIONS in Destruction (0 = current)
local SOFT_HIT = {
	[0] = {131036980739699, 1.0, 0.5, "Current"},
	{79898560742269, 1.0, 0.5, "1 Dry knock"},
	{100725736694571, 1.0, 0.5, "2 Heavy wood"},
	{93187250058836, 1.0, 0.45, "3 Sharp hit"},
	{6962153997, 0.85, 0.4, "4 Crack+debris"},
	{126645609816652, 1.7, 0.3, "5 Splinter"},
}

local DARK, PANEL, ACCENT, TEXT, DIM = Color3.fromRGB(16,18,22), Color3.fromRGB(28,31,37), Color3.fromRGB(232,176,52), Color3.fromRGB(235,232,225), Color3.fromRGB(150,150,150)
local gui = Instance.new("ScreenGui"); gui.Name = "SettingsMenu"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.DisplayOrder = 50; gui.Enabled = false; gui.Parent = plr:WaitForChild("PlayerGui")
local function make(class, props, parent)
	local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o
end
local shade = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0,0,0), BackgroundTransparency = 0.45, BorderSizePixel = 0}, gui)
local H = 110 + #SLIDERS * 54 + 120
local panel = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, H),
	BackgroundColor3 = PANEL, BorderSizePixel = 0}, shade)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, panel)
local function label(txt, x, y, w, ts, color, align)
	return make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 22), Text = txt,
		TextColor3 = color or TEXT, Font = Enum.Font.GothamMedium, TextSize = ts or 15, TextXAlignment = align or Enum.TextXAlignment.Left}, panel)
end
local function button(txt, x, y, w, h)
	return make("TextButton", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = txt, TextColor3 = TEXT,
		Font = Enum.Font.GothamMedium, TextSize = 13, BackgroundColor3 = DARK, BorderSizePixel = 0}, panel)
end
label("SETTINGS  ·  DEV TUNING", 20, 14, 400, 20)
local close = button("X", 516, 12, 30, 30)

local function fmt(v, step) return step >= 1 and tostring(math.floor(v + 0.5)) or string.format(step >= 0.1 and "%.1f" or "%.2f", v) end
local pendingSend = {}
local function send(k, v) pendingSend[k] = v end
task.spawn(function() -- batch slider changes into one save every 0.5 s
	while true do
		task.wait(0.5)
		if next(pendingSend) then local t = pendingSend; pendingSend = {}; save:FireServer(t) end
	end
end)

local sliders = {}
local dragging
for i, d in ipairs(SLIDERS) do
	local name, text, mn, mx, def, step = d[1], d[2], d[3], d[4], d[5], d[6]
	local y = 56 + (i - 1) * 54
	label(text, 20, y, 300)
	local val = label("", 440, y, 100, 15, ACCENT, Enum.TextXAlignment.Right)
	local bar = make("Frame", {Position = UDim2.fromOffset(20, y + 30), Size = UDim2.fromOffset(520, 6), BackgroundColor3 = DARK, BorderSizePixel = 0}, panel)
	local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0}, bar)
	local knob = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = TEXT, BorderSizePixel = 0}, bar)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
	local hit = make("TextButton", {BackgroundTransparency = 1, Text = "", Position = UDim2.fromOffset(0, -10), Size = UDim2.new(1, 0, 0, 26)}, bar)
	local s = {name = name, mn = mn, mx = mx, def = def, step = step, bar = bar}
	function s.show(v)
		local k = (v - mn) / (mx - mn)
		fill.Size = UDim2.fromScale(k, 1); knob.Position = UDim2.fromScale(k, 0.5); val.Text = fmt(v, step)
	end
	function s.set(v)
		v = math.clamp(math.floor(v / step + 0.5) * step, mn, mx)
		s.show(v)
		plr:SetAttribute(name, v) -- applies at once here; the server keeps and saves the same value
		send(name, v)
	end
	s.show(plr:GetAttribute(name) or def)
	plr:GetAttributeChangedSignal(name):Connect(function() local v = plr:GetAttribute(name); if v and dragging ~= s then s.show(v) end end)
	hit.MouseButton1Down:Connect(function(x) dragging = s; s.set(mn + math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1) * (mx - mn)) end)
	sliders[i] = s
end
UIS.InputChanged:Connect(function(i)
	if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
		local s = dragging
		s.set(s.mn + math.clamp((i.Position.X - s.bar.AbsolutePosition.X) / s.bar.AbsoluteSize.X, 0, 1) * (s.mx - s.mn))
	end
end)
UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil end end)

local ySound = 56 + #SLIDERS * 54 + 6
label("Soft wall BULLET hit sound (click to hear it and use it)", 20, ySound, 520)
local picked = 0
local btns = {}
local function refreshPick()
	for i, b in pairs(btns) do b.BackgroundColor3 = (i == picked) and ACCENT or DARK; b.TextColor3 = (i == picked) and DARK or TEXT end
end
for i = 0, #SOFT_HIT do
	local o = SOFT_HIT[i]
	local b = button(o[4], 20 + i * 87, ySound + 28, 82, 34)
	b.TextScaled = true
	btns[i] = b
	b.MouseButton1Click:Connect(function()
		picked = i; refreshPick()
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. o[1]; s.PlaybackSpeed = o[2]; s.Volume = o[3] * 2; s.Parent = gui; s:Play()
		s.Ended:Connect(function() s:Destroy() end)
		save:FireServer({SoftHit = i})
	end)
end
refreshPick()
local reset = button("Reset to defaults", 20, H - 44, 150, 30)
reset.MouseButton1Click:Connect(function() for _, s in ipairs(sliders) do s.set(s.def) end end)
label("P to close", 400, H - 40, 140, 13, DIM, Enum.TextXAlignment.Right)

local function setOpen(open) gui.Enabled = open; _G.MechMenuOpen = open end
close.MouseButton1Click:Connect(function() setOpen(false) end)
UIS.InputBegan:Connect(function(i, gp) if i.KeyCode == Enum.KeyCode.P and not gp then setOpen(not gui.Enabled) end end)

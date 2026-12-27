-- In-game settings / dev menu. P opens and closes it (the cursor is freed while it's open).
-- Every slider sets a player attribute that the game reads live, and the server saves them
-- (MechanicsServer SETTING_RANGES; saving needs the place to be published).
--   FOV -> GunClient   WalkSpeed / SprintSpeed / LeanDist / LeanSpeed -> FPControls   GunBob -> GunClient
-- Controls tab: horizontal / vertical / ADS sensitivity (SensX, SensY, AdsSens -> GunClient) and a
-- rebind button for every action in ReplicatedStorage.Binds (attr Bind_<Action>, saved by the server).
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local remotes = RS:WaitForChild("MechRemotes")
local save = remotes:WaitForChild("SaveSettings")
local Binds = require(RS:WaitForChild("Binds"))

-- name, label, min, max, default, step
local SLIDERS = {
	{"FOV", "Field of view", 60, 100, 70, 1},
	{"WalkSpeed", "Walk speed (studs/s)", 4, 24, 12, 0.5},
	{"SprintSpeed", "Sprint speed (studs/s)", 6, 32, 18, 0.5},
	{"LeanDist", "Lean distance (studs)", 0.4, 2, 1.2, 0.05},
	{"LeanSpeed", "Lean speed (12 = 0.22 s)", 4, 30, 12, 1},
	{"GunBob", "Gun movement amount", 0, 2, 1, 0.05},
}
local SENS = {
	{"SensX", "Horizontal sensitivity", 0.1, 3, 1, 0.05},
	{"SensY", "Vertical sensitivity", 0.1, 3, 1, 0.05},
	{"AdsSens", "ADS sensitivity (x hip)", 0.1, 2, 1, 0.05},
}
local DARK, PANEL, ACCENT, TEXT, DIM = Color3.fromRGB(16,18,22), Color3.fromRGB(28,31,37), Color3.fromRGB(232,176,52), Color3.fromRGB(235,232,225), Color3.fromRGB(150,150,150)
local gui = Instance.new("ScreenGui"); gui.Name = "SettingsMenu"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.DisplayOrder = 50; gui.Enabled = false; gui.Parent = plr:WaitForChild("PlayerGui")
local function make(class, props, parent)
	local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o
end
local shade = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0,0,0), BackgroundTransparency = 0.45, BorderSizePixel = 0}, gui)
local H = 110 + #SLIDERS * 54 + 160
local panel = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, H),
	BackgroundColor3 = PANEL, BorderSizePixel = 0}, shade)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, panel)
local scale = make("UIScale", {}, panel)
local function fit()
	scale.Scale = math.min(1, shade.AbsoluteSize.X / 580, shade.AbsoluteSize.Y / (H + 20))
end
shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
local function label(txt, x, y, w, ts, color, align, parent)
	return make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 22), Text = txt,
		TextColor3 = color or TEXT, Font = Enum.Font.GothamMedium, TextSize = ts or 15, TextXAlignment = align or Enum.TextXAlignment.Left}, parent or panel)
end
local function button(txt, x, y, w, h, parent)
	return make("TextButton", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = txt, TextColor3 = TEXT,
		Font = Enum.Font.GothamMedium, TextSize = 13, BackgroundColor3 = DARK, BorderSizePixel = 0}, parent or panel)
end
label("SETTINGS", 20, 14, 200, 20)
local close = button("X", 516, 12, 30, 30)
-- two pages: Game (dev tuning) and Controls (sensitivity + key binds)
local pages, tabs = {}, {}
local function page(name, x)
	local f = make("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40)}, panel)
	pages[name] = f
	tabs[name] = button(name, x, 12, 100, 30)
	return f
end
local gamePage = page("Game", 180)
local ctrlPage = page("Controls", 286)
local padPage = page("Controller", 392)
local capturing -- keyboard action and button
local function showPage(name)
	if name ~= "Controls" and capturing then capturing[2].Text = Binds.label(capturing[1], true); capturing = nil end
	for n, f in pairs(pages) do f.Visible = n == name; tabs[n].BackgroundColor3 = n == name and ACCENT or DARK; tabs[n].TextColor3 = n == name and DARK or TEXT end
end
for n, b in pairs(tabs) do b.Activated:Connect(function() showPage(n) end) end
showPage("Game")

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
local function addSlider(d, parent, y)
	local name, text, mn, mx, def, step = d[1], d[2], d[3], d[4], d[5], d[6]
	label(text, 20, y, 300, 15, nil, nil, parent)
	local val = label("", 440, y, 100, 15, ACCENT, Enum.TextXAlignment.Right, parent)
	local bar = make("Frame", {Position = UDim2.fromOffset(20, y + 30), Size = UDim2.fromOffset(520, 6), BackgroundColor3 = DARK, BorderSizePixel = 0}, parent)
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
	table.insert(sliders, s)
end
for i, d in ipairs(SLIDERS) do addSlider(d, gamePage, 16 + (i - 1) * 54) end
for i, d in ipairs(SENS) do addSlider(d, ctrlPage, 8 + (i - 1) * 54) end
UIS.InputChanged:Connect(function(i)
	if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
		local s = dragging
		s.set(s.mn + math.clamp((i.Position.X - s.bar.AbsolutePosition.X) / s.bar.AbsoluteSize.X, 0, 1) * (s.mx - s.mn))
	end
end)
UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil end end)

-- ===== key binds (Controls page) =====
local yBinds = 8 + #SENS * 54 + 4
label("Key binds (click, then press a key or mouse button; Esc cancels)", 20, yBinds, 520, 14, DIM, nil, ctrlPage)
-- Roblox can't read mouse side buttons (4/5) directly. Mapping them to a spare key (e.g. F13 / F14) in the
-- mouse's own software makes them bindable here like any key.
do
	local hint = label("Mouse side buttons: set them to a spare key (e.g. F13 / F14) in your mouse software, then bind that key.", 0, 0, 360, 12, DIM, nil, ctrlPage)
	hint.Position = UDim2.new(0, 180, 1, -46); hint.Size = UDim2.fromOffset(360, 34); hint.TextWrapped = true
end
local list = make("ScrollingFrame", {Position = UDim2.fromOffset(20, yBinds + 26), Size = UDim2.new(1, -40, 1, -(yBinds + 26) - 56),
	BackgroundColor3 = DARK, BackgroundTransparency = 0.4, BorderSizePixel = 0, ScrollBarThickness = 6,
	CanvasSize = UDim2.fromOffset(0, #Binds.List * 32 + 6)}, ctrlPage)
local bindBtns = {}
local function bindText(action) return Binds.label(action, true) end
local function refreshBinds()
	for action, b in pairs(bindBtns) do
		if not (capturing and capturing[1] == action) then
			b.Text = bindText(action)
			b.TextColor3 = (Binds.get(action) ~= Binds.Default[action]) and ACCENT or TEXT
		end
	end
end
for i, e in ipairs(Binds.List) do
	local action, text = e[1], e[2]
	local y = 4 + (i - 1) * 32
	label(text, 10, y + 3, 330, 14, nil, nil, list)
	local b = button("", 370, y, 130, 26, list)
	b.BackgroundColor3 = PANEL
	bindBtns[action] = b
	b.Activated:Connect(function()
		if capturing then return end
		capturing = {action, b}; b.Text = "press a key..."; b.TextColor3 = ACCENT
	end)
	plr:GetAttributeChangedSignal("Bind_" .. action):Connect(refreshBinds)
end
refreshBinds()
local function setBind(action, name)
	plr:SetAttribute("Bind_" .. action, name) -- applies at once; server validates and saves
	send("Bind_" .. action, name or false)
end
local resetBinds = button("Reset key binds", 20, 0, 150, 30, ctrlPage)
resetBinds.Position = UDim2.new(0, 20, 1, -44)
resetBinds.Activated:Connect(function() for _, e in ipairs(Binds.List) do setBind(e[1], nil) end; refreshBinds() end)

-- Each row owns one physical button. Reassigning a used button swaps the rows.
local GS = game:GetService("GuiService")
local CAS = game:GetService("ContextActionService")
local padHint = label("Choose an action, then press a button. Occupied buttons swap.", 20, 12, 525, 14, DIM, nil, padPage)
local padList = make("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0,
	Position = UDim2.fromOffset(20, 44), Size = UDim2.new(1, -40, 1, -144),
	CanvasSize = UDim2.fromOffset(0, #Binds.PadList * 34), ScrollBarThickness = 4}, padPage)
local padButtons, padCodes = {}, {}
for name in pairs(Binds.PadButtons) do table.insert(padCodes, Enum.KeyCode[name]) end
local padReset = button("Reset controller", 20, 0, 144, 30, padPage)
padReset.Position = UDim2.new(0, 20, 1, -44)
local cancelPad = button("Cancel", 180, 0, 100, 30, padPage)
cancelPad.Position = UDim2.new(0, 180, 1, -44)
local padCapture
local function drawPad()
	for id, b in pairs(padButtons) do
		b.Text = padCapture == id and "Press button" or Binds.padLabel(id)
		b.TextColor3 = (padCapture == id or Binds.pad(id) ~= Binds.PadDefault[id]) and ACCENT or TEXT
	end
	cancelPad.Visible = padCapture ~= nil
	padHint.Text = padCapture and "Press a controller button. Cancel with Esc or wait 8 seconds."
		or "Choose an action, then press a button. Occupied buttons swap."
end
local function writePad(id, key)
	local value = key ~= Binds.PadDefault[id] and key or nil
	plr:SetAttribute("Pad_" .. id, value)
	send("Pad_" .. id, value or false)
end
local function stopPad()
	if not padCapture then return end
	local old = padCapture
	padCapture = nil
	CAS:UnbindAction("CaptureControllerBind")
	if gui.Enabled and padPage.Visible and Binds.usingPad() then GS.SelectedObject = padButtons[old] end
	drawPad()
	task.defer(function() if not padCapture then Binds.capturing = false end end)
end
local function listenPad(id)
	if padCapture or capturing or not gui.Enabled then return end
	padCapture = id
	GS.SelectedObject = nil
	drawPad()
	local chosen
	CAS:BindActionAtPriority("CaptureControllerBind", function(_, state, input)
		if state == Enum.UserInputState.Begin and not chosen then
			chosen = input.KeyCode
			local new = chosen.Name
			for other in pairs(padButtons) do
				if other ~= id and Binds.pad(other) == new then writePad(other, Binds.pad(id)); break end
			end
			writePad(id, new)
		elseif chosen == input.KeyCode and (state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel) then
			task.defer(stopPad)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 100, table.unpack(padCodes))
	local token = {}
	Binds.capturing = token
	task.delay(8, function() if Binds.capturing == token then stopPad() end end)
end
for n, row in ipairs(Binds.PadList) do
	local id, y = row[1], (n - 1) * 34
	label(row[2], 4, y + 3, 374, 14, TEXT, nil, padList)
	local b = button("", 380, y, 124, 28, padList)
	padButtons[id] = b
	b.Activated:Connect(function() listenPad(id) end)
	plr:GetAttributeChangedSignal("Pad_" .. id):Connect(drawPad)
end
padReset.Activated:Connect(function()
	stopPad()
	for id in pairs(padButtons) do writePad(id, nil) end
	drawPad()
end)
cancelPad.Activated:Connect(stopPad)
padPage:GetPropertyChangedSignal("Visible"):Connect(function() if not padPage.Visible then stopPad() end end)
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(drawPad)
label("Left stick moves. Right stick looks. Click a stick while aiming to lean.", 20, 0, 520, 13, DIM, nil, padPage).Position = UDim2.new(0, 20, 1, -90)
drawPad()

-- in a custom game or a ranked match: the way out, and for a host the way to stop it
do
	local MS, lobby = RS:WaitForChild("HUD"):WaitForChild("MatchState"), RS:WaitForChild("LobbyState")
	local leave, stop = button("", 180, 0, 210, 30, gamePage), button("End the match", 400, 0, 140, 30, gamePage)
	leave.Position, stop.Position = UDim2.new(0, 180, 1, -84), UDim2.new(0, 400, 1, -84)
	local sure = 0
	local function draw()
		local match, ranked = MS:GetAttribute("Mode") == "Match", MS:GetAttribute("Room") == "Ranked"
		sure = 0
		leave.Visible = MS:GetAttribute("Room") ~= nil; stop.Visible = match and not ranked and lobby:GetAttribute("Host") == plr.UserId
		leave.Text = ranked and match and "Leave (counts as a loss)" or ranked and "Leave the match" or "Leave the lobby"
	end
	draw()
	for _, a in ipairs({"Mode", "Room"}) do MS:GetAttributeChangedSignal(a):Connect(draw) end
	lobby:GetAttributeChangedSignal("Host"):Connect(draw); gui:GetPropertyChangedSignal("Enabled"):Connect(draw)
	leave.Activated:Connect(function()
		if sure == 0 then sure = 1; leave.Text = "Sure? Click again"; return end
		remotes:WaitForChild(MS:GetAttribute("Room") == "Ranked" and "Ranked" or "Lobby"):FireServer("Leave")
		draw(); gui.Enabled = false; _G.MechMenuOpen = _G.TestMenuOpen == true
	end)
	stop.Activated:Connect(function() remotes:WaitForChild("Lobby"):FireServer("Stop"); gui.Enabled = false; _G.MechMenuOpen = _G.TestMenuOpen == true end)
end

local reset = button("Reset to defaults", 20, 0, 150, 30, gamePage)
reset.Position = UDim2.new(0, 20, 1, -44)
reset.Activated:Connect(function() for _, s in ipairs(sliders) do s.set(s.def) end end)
label(Binds.label("Settings", true) .. " to close", 400, H - 40, 140, 13, DIM, Enum.TextXAlignment.Right)

local previousSelection
local function setOpen(open)
	if open and not gui.Enabled then previousSelection = GS.SelectedObject end
	gui.Enabled = open
	_G.MechMenuOpen = open or _G.TestMenuOpen == true
	if open and Binds.usingPad() then
		showPage("Controller")
		GS.SelectedObject = padButtons.Fire
	elseif not open then
		stopPad()
		capturing = nil
		refreshBinds()
		if GS.SelectedObject and GS.SelectedObject:IsDescendantOf(panel) then
			GS.SelectedObject = previousSelection and previousSelection.Parent and previousSelection or nil
		end
	end
end
close.Activated:Connect(function() setOpen(false) end)
_G.OpenSettings = function() setOpen(true) end -- the gear on the selection menu
UIS.InputBegan:Connect(function(i, gp)
	if padCapture or Binds.capturing then
		if i.KeyCode == Enum.KeyCode.Escape then stopPad() end
		return
	end
	if Binds.gamepad(i) then
		if gui.Enabled and not GS.SelectedObject and Binds.usingPad() then GS.SelectedObject = tabs.Controller end
		if gui.Enabled and i.KeyCode == Enum.KeyCode.ButtonB then task.defer(setOpen, false)
		elseif not gui.Enabled and not _G.CamsOpen and i.KeyCode == Binds.padCode("Settings") and not GS.MenuIsOpen then
			local menu = _G.MechMenuOpen
			task.delay(Binds.HoldTime, function()
				if not gui.Enabled and not GS.MenuIsOpen and not _G.CamsOpen and menu == _G.MechMenuOpen
					and i.UserInputState ~= Enum.UserInputState.End and i.UserInputState ~= Enum.UserInputState.Cancel
					and Binds.padDown("Settings") then setOpen(true) end
			end)
		end
		return
	end
	if capturing then
		local name
		if i.UserInputType == Enum.UserInputType.Keyboard then
			if i.KeyCode == Enum.KeyCode.Escape then capturing = nil; refreshBinds(); return end
			name = i.KeyCode.Name
		elseif i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.MouseButton2
			or i.UserInputType == Enum.UserInputType.MouseButton3 then
			name = i.UserInputType.Name
		end
		if name and Binds.valid(name) then
			local action = capturing[1]
			task.defer(function() capturing = nil end) -- swallow this press (so a click doesn't reopen capture)
			setBind(action, name ~= Binds.Default[action] and name or nil)
			refreshBinds()
		end
		return
	end
	if Binds.is(i, "Settings") and not gp and not _G.CamsOpen then setOpen(not gui.Enabled) end
end)

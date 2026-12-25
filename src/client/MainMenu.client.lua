-- The game's main menu, the first thing you see when you join: the name, five tabs and one Play button over
-- Umbra Observatory. Kept bare on purpose (Mark: "as clean as possible").
--   Play goes to the gamemode picked in the box above it (MODES):
--     Bomb            starts a bomb match (TestMenu remote "Play" > TestGround > MatchServer)
--     Testing ground  hands over to the attacker / defender menu (TestMenu), whose MAIN MENU link comes back here
--   Operators, Locker, Shop  plain pages for now; Settings opens the settings panel
-- While it's up _G.MainMenuOpen is true and TestMenu stays shut. The picture is text in MenuPicture and Guns/MenuTile1 to 6, unpacked here.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local NAME, STAGE = "SIEGEBLOX", "Beta"
local WHITE, SOFT = Color3.fromRGB(246, 243, 238), Color3.fromRGB(211, 214, 223)
local NIGHT, LAMP, INK = Color3.fromRGB(11, 13, 20), Color3.fromRGB(255, 184, 77), Color3.fromRGB(26, 18, 6)
local FAM = "rbxasset://fonts/families/JosefinSans.json"
local FB, FS, FR = Font.new(FAM, Enum.FontWeight.Bold), Font.new(FAM, Enum.FontWeight.SemiBold), Font.new(FAM, Enum.FontWeight.Regular)

local open = false
local function setFlags(on) -- frees the cursor and rests the game's keys, like the other menus
	_G.MainMenuOpen = on; _G.TestMenuOpen = on; _G.MechMenuOpen = on
end
setFlags(true)

local gui = Instance.new("ScreenGui")
gui.Name = "MainMenu"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 46 -- over TestMenu, under Settings
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local back = Instance.new("Frame"); back.Size = UDim2.fromScale(1, 1); back.BackgroundColor3 = NIGHT; back.BorderSizePixel = 0
back.Active = true; back.ClipsDescendants = true; back.Parent = gui
gui.Parent = plr:WaitForChild("PlayerGui")

-- ===== the picture: fills the screen and keeps still =====
local view = Instance.new("Frame"); view.BackgroundTransparency = 1; view.AnchorPoint = Vector2.new(0.5, 0.5)
view.Position = UDim2.fromScale(0.5, 0.5); view.Parent = back
local cover = Instance.new("Frame"); cover.Size = UDim2.fromScale(1, 1); cover.BackgroundColor3 = NIGHT; cover.BorderSizePixel = 0
cover.ZIndex = 2; cover.Parent = back -- fades away once the picture is there, and stays as a tint on the plain pages
local function shade(y, h, rot)
	local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = NIGHT; f.ZIndex = 3
	f.Position = UDim2.fromScale(0, y); f.Size = UDim2.fromScale(1, h); f.Parent = back
	local g = Instance.new("UIGradient"); g.Rotation = rot; g.Transparency = NumberSequence.new(0.14, 1); g.Parent = f
end
shade(0, 0.2, 90); shade(0.7, 0.3, -90)

-- ===== layout (1080p design pixels, scaled to the screen) =====
local root = Instance.new("Frame"); root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5); root.ZIndex = 4; root.Parent = back
local scale = Instance.new("UIScale"); scale.Parent = root
local function resize()
	local v = cam.ViewportSize
	scale.Scale = math.max(math.min(v.Y / 1080, v.X / 1680), 0.01)
	root.Size = UDim2.fromOffset(v.X / scale.Scale, v.Y / scale.Scale)
	local w = math.max(v.X, v.Y * 16 / 9)
	view.Size = UDim2.fromOffset(w, w * 9 / 16)
end
resize(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
local function text(parent, str, size, font, color, pos)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, size * 1.2); t.Position = pos or UDim2.new(); t.Text = str; t.TextSize = size; t.FontFace = font
	t.TextColor3 = color; t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = parent
	return t
end
local function row(parent, pos, anchor, gap)
	local f = Instance.new("Frame"); f.BackgroundTransparency = 1; f.AutomaticSize = Enum.AutomaticSize.X
	f.AnchorPoint = anchor; f.Position = pos; f.Size = UDim2.fromOffset(0, 60); f.Parent = parent
	local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.Padding = UDim.new(0, gap)
	l.VerticalAlignment = Enum.VerticalAlignment.Center; l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = f
	return f
end
local function link(parent, str, order)
	local b = Instance.new("TextButton"); b.BackgroundTransparency = 1; b.AutoButtonColor = false; b.AutomaticSize = Enum.AutomaticSize.X
	b.Size = UDim2.fromOffset(0, 60); b.Text = str; b.TextSize = 32; b.FontFace = FS; b.TextColor3 = WHITE; b.LayoutOrder = order; b.Parent = parent
	b.MouseEnter:Connect(function() b.TextColor3 = LAMP end)
	b.MouseLeave:Connect(function() b.TextColor3 = b:GetAttribute("On") and LAMP or WHITE end)
	return b
end

local title = row(root, UDim2.fromOffset(96, 52), Vector2.zero, 22)
text(title, NAME, 58, FB, WHITE).LayoutOrder = 1
text(title, STAGE, 28, FR, SOFT).LayoutOrder = 2

local home = Instance.new("Frame"); home.BackgroundTransparency = 1; home.Size = UDim2.fromScale(1, 1); home.Parent = root
-- Play, and above it the gamemode with a list that opens upwards
local MODES = {{"Bomb", "5 v 5"}, {"Testing ground", "Practise on your own"}}
local mode = 1
local dock = Instance.new("Frame"); dock.BackgroundTransparency = 1; dock.AnchorPoint = Vector2.new(0, 1)
dock.Position = UDim2.new(0, 96, 1, -84); dock.Size = UDim2.fromOffset(400, 218); dock.Parent = home
local function slab(parent, y, h, color, tr)
	local b = Instance.new("TextButton"); b.AutoButtonColor = false; b.Text = ""; b.BorderSizePixel = 0; b.BackgroundColor3 = color
	b.BackgroundTransparency = tr; b.Position = UDim2.fromOffset(0, y); b.Size = UDim2.new(1, 0, 0, h); b.Parent = parent
	return b
end
local go = slab(dock, 78, 140, LAMP, 0); go.Text = "Play"; go.TextSize = 76; go.FontFace = FB; go.TextColor3 = INK
go.MouseEnter:Connect(function() go.BackgroundColor3 = Color3.fromRGB(255, 205, 128) end)
go.MouseLeave:Connect(function() go.BackgroundColor3 = LAMP end)
local picker = slab(dock, 0, 68, NIGHT, 0.18)
local picked = text(picker, MODES[1][1], 32, FS, WHITE, UDim2.fromOffset(26, 15))
local arrow = Instance.new("Frame"); arrow.BackgroundTransparency = 1; arrow.AnchorPoint = Vector2.new(0.5, 0.5); arrow.Position = UDim2.new(1, -38, 0.5, 0)
arrow.Size = UDim2.fromOffset(24, 24); arrow.Parent = picker
for _, s in ipairs({-1, 1}) do
	local l = Instance.new("Frame"); l.BorderSizePixel = 0; l.BackgroundColor3 = WHITE; l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.new(0.5, 4.5 * s, 0.5, 0); l.Size = UDim2.fromOffset(15, 3); l.Rotation = 45 * s; l.Parent = arrow
end
local list = Instance.new("Frame"); list.BackgroundTransparency = 1; list.AnchorPoint = Vector2.new(0, 1); list.Position = UDim2.fromOffset(0, -10)
list.Size = UDim2.new(1, 0, 0, #MODES * 86 - 2); list.Visible = false; list.Parent = dock
local choices = {}
local function unfold(on) list.Visible = on; arrow.Rotation = on and 180 or 0 end
local function pickMode(n)
	mode = n; picked.Text = MODES[n][1]
	for i, c in ipairs(choices) do c.TextColor3 = i == n and LAMP or WHITE end
	unfold(false)
end
for i, m in ipairs(MODES) do
	local b = slab(list, (i - 1) * 86, 84, NIGHT, 0.08)
	choices[i] = text(b, m[1], 32, FS, WHITE, UDim2.fromOffset(26, 10)); text(b, m[2], 23, FR, SOFT, UDim2.fromOffset(26, 47))
	b.MouseEnter:Connect(function() b.BackgroundColor3 = Color3.fromRGB(35, 40, 56) end); b.MouseLeave:Connect(function() b.BackgroundColor3 = NIGHT end)
	b.MouseButton1Click:Connect(function() pickMode(i) end)
end
pickMode(1)
picker.MouseButton1Click:Connect(function() unfold(not list.Visible) end)

-- the plain pages: a heading, a line and the Recruit
local page = Instance.new("Frame"); page.BackgroundTransparency = 1; page.Size = UDim2.fromScale(1, 1); page.Visible = false; page.Parent = root
local head = text(page, "", 110, FB, WHITE, UDim2.new(0, 96, 0.5, -90))
local line = text(page, "", 32, FR, SOFT, UDim2.new(0, 98, 0.5, 40))
local figure
local PAGES = {Operators = {"Recruit", "Plays both attack and defence."}, Locker = {"Locker", "Nothing in here yet."}, Shop = {"Shop", "Nothing for sale yet."}}

local tabs, buttons = row(root, UDim2.new(0.5, 0, 0, 56), Vector2.new(0.5, 0), 40), {}
local now
local function dim(tr) TweenService:Create(cover, TweenInfo.new(0.35), {BackgroundTransparency = tr}):Play() end
local pictured = false
local function show(name)
	now = name
	for n, b in pairs(buttons) do
		b:SetAttribute("On", n == name); b.TextColor3 = n == name and LAMP or WHITE; b.Line.Visible = n == name
	end
	unfold(false)
	local p = PAGES[name]
	home.Visible = p == nil; page.Visible = p ~= nil
	if p then
		head.Text, line.Text = p[1], p[2]
		if not figure then
			figure = require(RS:WaitForChild("RecruitFigure")).New()
			figure.AnchorPoint = Vector2.new(1, 1); figure.Position = UDim2.new(1, -140, 1, 0); figure.Size = UDim2.fromOffset(560, 912); figure.Parent = page
		end
	end
	if pictured then dim(p and 0.35 or 1) end
end
for i, name in ipairs({"Play", "Operators", "Locker", "Shop", "Settings"}) do
	local b = link(tabs, name, i)
	local l = Instance.new("Frame"); l.Name = "Line"; l.BorderSizePixel = 0; l.BackgroundColor3 = LAMP; l.AnchorPoint = Vector2.new(0, 1)
	l.Position = UDim2.fromScale(0, 1); l.Size = UDim2.new(1, 0, 0, 4); l.Visible = false; l.Parent = b
	if name == "Settings" then b.MouseButton1Click:Connect(function() if _G.OpenSettings then _G.OpenSettings() end end)
	else buttons[name] = b; b.MouseButton1Click:Connect(function() show(name) end) end
end
show("Play")
-- the top row starts below Roblox's own buttons, which keep their size when the menu shrinks
local function topRow()
	local y = math.max(52, GuiService:GetGuiInset().Y / scale.Scale + 4)
	title.Position = UDim2.fromOffset(96, y); tabs.Position = UDim2.new(0.5, 0, 0, y + 4)
end
topRow(); scale:GetPropertyChangedSignal("Scale"):Connect(topRow)

-- ===== Roblox's own chat and player list keep out of the way =====
local function coreGui(on)
	task.spawn(function()
		for _ = 1, 20 do
			if open == on then return end -- opened or closed again meanwhile
			if pcall(function() for _, c in ipairs({"Chat", "PlayerList"}) do StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType[c], on) end end) then return end
			task.wait(0.5)
		end
	end)
end

-- ===== open / close =====
local starting = 0
local function setOpen(on)
	if open == on then return end
	open = on; gui.Enabled = on
	setFlags(on)
	starting += 1; go.Text = "Play"
	coreGui(not on)
	if on then show("Play") end
	if _G.RefreshTestMenu then _G.RefreshTestMenu() end -- takes over, or gives way
end
_G.OpenMainMenu = function() setOpen(true) end

local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remote = RS:WaitForChild("MechRemotes"):WaitForChild("TestMenu")
local visited = false -- been let into the testing ground's own menu
local function play()
	if go.Text ~= "Play" then return end
	if MODES[mode][1] == "Testing ground" then visited = true; setOpen(false); return end
	starting += 1
	local mine = starting
	go.Text = "Starting"
	remote:FireServer("Play") -- the match closes this menu when it begins
	task.delay(8, function() if starting == mine then go.Text = "Play" end end)
end
go.MouseButton1Click:Connect(play)
UIS.InputBegan:Connect(function(i, gp)
	local set = plr.PlayerGui:FindFirstChild("SettingsMenu")
	if gp or not open or set and set.Enabled then return end
	if i.KeyCode == Enum.KeyCode.Return and now == "Play" then play()
	elseif i.KeyCode == Enum.KeyCode.Backspace then show("Play") end
end)
local function matchOn() return MS:GetAttribute("Mode") == "Match" end
MS:GetAttributeChangedSignal("Mode"):Connect(function() if matchOn() then visited = false; setOpen(false) end end)
plr:GetAttributeChangedSignal("InMenu"):Connect(function() -- back from a match without a loadout: here, not the side menu
	if plr:GetAttribute("InMenu") and not plr:GetAttribute("TestSide") and not visited then setOpen(true) end
end)
if matchOn() then open = true; setOpen(false) else setOpen(true) end

-- ===== unpack the picture =====
-- First a small quick copy, then the sharp one over it, a tile at a time (an editable image can be 1024 wide at most).
task.spawn(function()
	local t = os.clock()
	local function rest() if os.clock() - t > 0.01 then task.wait(); t = os.clock() end end
	local function tile(jpeg, x, y, w, h, z)
		local pw, ph, px = require(RS:WaitForChild("Jpeg")).Decode(jpeg, rest)
		local img = AssetService:CreateEditableImage({Size = Vector2.new(pw, ph)})
		if not img then error("no image memory left") end
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(pw, ph), px)
		local content = Content.fromObject(img)
		-- a finished copy leaves the editable memory to the guns
		local ok, result, packed = pcall(function() return AssetService:CreateDataModelContentAsync(content) end)
		local small = ok and result == Enum.CreateContentResult.Success
		local l = Instance.new("ImageLabel"); l.BackgroundTransparency = 1; l.BorderSizePixel = 0; l.ZIndex = z
		l.Position = UDim2.fromScale(x, y); l.Size = UDim2.fromScale(w, h); l.ImageContent = small and packed or content; l.Parent = view
		if small then img:Destroy() end
	end
	local ok, err = pcall(function()
		tile(require(RS:WaitForChild("MenuPicture")), 0, 0, 1, 1, 1)
		pictured = true
		dim(PAGES[now] and 0.35 or 1)
	end)
	if not ok then warn("MainMenu: no picture, plain night sky instead: " .. tostring(err)); return end
	ok, err = pcall(function()
		local guns = RS:WaitForChild("Guns")
		for i = 1, 6 do
			local file = guns:WaitForChild("MenuTile" .. i, 10)
			if not file then error("MenuTile" .. i .. " is missing") end
			local d = require(file)
			tile(d.jpeg, d.x / d.across, d.y / d.down, d.w / d.across, d.h / d.down, 1 + i)
		end
	end)
	if not ok then warn("MainMenu: the background stays soft: " .. tostring(err)) end
end)

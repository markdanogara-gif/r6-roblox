-- The game's main menu, the first thing you see when you join: a top bar with the name, the tabs and you, your squad,
-- and three cards over Umbra Observatory (Mark's design D, "B layout on the A background").
--   The big card is the gamemode Play starts (MODES). "Change gamemode" lists them all; the card beside it is the next one, a click swaps them:
--     Ranked        looks for a match with your squad (RankedServer); Play turns into Cancel meanwhile
--     Clear House   hands over to the attacker / defender menu (TestMenu), whose MAIN MENU link comes back here
--     Custom Games  create a lobby or type a friend's code (LobbyServer). In a lobby the Play tab is the lobby (LobbyPage)
--   Squad: you and up to four friends for ranked; a + asks somebody in this server or opens Roblox's own invite window
--   Career  your ranked record (CareerPage)
--   Operators, Locker, Shop  plain pages for now. The cogwheel in the top right corner opens the settings panel
-- While it's up _G.MainMenuOpen is true and TestMenu stays shut. The pictures are text in MenuPicture, Guns/MenuTile1 to 6 and
-- Guns/MenuCards, unpacked here.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local NAME = "DEFUSE OR DIE"
local WHITE, SOFT = Color3.fromRGB(246, 243, 238), Color3.fromRGB(211, 214, 223)
local NIGHT, LAMP, INK = Color3.fromRGB(11, 13, 20), Color3.fromRGB(255, 184, 77), Color3.fromRGB(26, 18, 6)
local EDGE, RED = Color3.fromRGB(62, 67, 84), Color3.fromRGB(154, 45, 38)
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
shade(0.6, 0.4, -90)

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
local function box(parent, class, pos, size, color, tr)
	local f = Instance.new(class); f.BorderSizePixel = 0; f.Position = pos; f.Size = size
	f.BackgroundColor3 = color or NIGHT; f.BackgroundTransparency = tr or 0
	if class == "TextButton" then f.Text = ""; f.AutoButtonColor = false end
	f.Parent = parent
	return f
end
-- Native thumbstick navigation draws a cursor even with a blank selection image.
-- Keep focus local to this screen, so other menus still get Roblox navigation.
local controls = {}
local focused
local function focus(button)
	if focused == button then return end
	if focused then controls[focused].leave() end
	focused = button
	if button then
		if _G.MenuSfx then _G.MenuSfx("Hover") end -- (the mouse's own sounds: MenuAudio)
		controls[button].enter()
	end
end

local function hover(button, enter, leave)
	button.Selectable = false
	controls[button] = {enter = enter, leave = leave}
	button.Destroying:Connect(function()
		if focused == button then focused = nil end
		controls[button] = nil
	end)
	button.MouseEnter:Connect(function()
		if not focused then enter() end
	end)
	button.MouseLeave:Connect(function()
		if focused ~= button then leave() end
	end)
end

local function activate(button, callback)
	controls[button].press = callback
	button.Activated:Connect(callback)
end

local function outline(f, color, th)
	local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = th; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = f
	return s
end
local function recruit(parent, pos, size) -- the recruit's face, as on the side menu
	local f = box(parent, "Frame", pos, UDim2.fromOffset(size, size), nil, 1)
	local k = size / 40
	require(RS:WaitForChild("Loadouts")).RecruitEmblem(function(x, y, w, h, col, r)
		local b = box(f, "Frame", UDim2.fromOffset(x * k, y * k), UDim2.fromOffset(w * k, h * k), col)
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r * k); c.Parent = b
	end, WHITE, NIGHT)
	return f
end

-- ===== top bar: the name, the tabs in the middle, you =====
local BAR, SIDE = 95, 62
local bar = box(root, "Frame", UDim2.new(), UDim2.new(1, 0, 0, BAR), NIGHT, 0.06)
box(bar, "Frame", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), EDGE)
local title = text(bar, NAME, 50, FB, WHITE, UDim2.fromOffset(SIDE, 19))
local COG = 78 -- the room the settings cogwheel takes in the corner, to the right of you
local you = text(bar, plr.DisplayName, 28, FS, WHITE, UDim2.new(1, -SIDE - 58 - COG, 0, 30)); you.AnchorPoint = Vector2.new(1, 0)
recruit(bar, UDim2.new(1, -SIDE - 44 - COG, 0, 24), 46)
local cog = box(bar, "TextButton", UDim2.new(1, -SIDE - 54, 0, 20), UDim2.fromOffset(54, 54), EDGE, 1); cog.Name = "Settings"
do
	box(bar, "Frame", UDim2.new(1, -SIDE - 68, 0, 28), UDim2.fromOffset(2, 38), EDGE)
	local function centred(w, h, color, turn, r)
		local f = box(cog, "Frame", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(w, h), color); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Rotation = turn
		local c = Instance.new("UICorner"); c.CornerRadius = r; c.Parent = f
		return f
	end
	local lit = {}
	for i = 0, 3 do table.insert(lit, centred(9, 38, WHITE, i * 45, UDim.new(0, 2))) end -- eight teeth
	table.insert(lit, centred(29, 29, WHITE, 0, UDim.new(1, 0)))
	centred(12, 12, NIGHT, 0, UDim.new(1, 0))
	hover(cog, function() for _, f in ipairs(lit) do f.BackgroundColor3 = LAMP end end,
		function() for _, f in ipairs(lit) do f.BackgroundColor3 = WHITE end end)
	activate(cog, function() if _G.OpenSettings then task.defer(_G.OpenSettings) end end) -- (deferred: the press that opens it isn't its own first one too)
end
-- Roblox's own buttons sit in the corner and keep their size when the menu shrinks: the name starts beside them
local function besideButtons() title.Position = UDim2.fromOffset(math.max(SIDE, GuiService.TopbarInset.Min.X / scale.Scale + 14), 19) end
besideButtons(); GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(besideButtons); scale:GetPropertyChangedSignal("Scale"):Connect(besideButtons)

local home = Instance.new("Frame"); home.BackgroundTransparency = 1; home.Size = UDim2.fromScale(1, 1); home.Parent = root

-- ===== squad: you, your friends in this server, and a + for each free place =====
local SQUAD = 5
local squad = box(home, "Frame", UDim2.new(1, -SIDE, 0, BAR + 41), UDim2.fromOffset(SQUAD * 86 - 10, 76), nil, 1); squad.AnchorPoint = Vector2.new(1, 0)
local note = box(home, "Frame", UDim2.new(1, -SIDE, 0, BAR + 130), UDim2.fromOffset(0, 36), NIGHT, 0.2); note.AnchorPoint = Vector2.new(1, 0)
note.AutomaticSize = Enum.AutomaticSize.X
local noteText = text(note, "Your squad of five", 23, FR, WHITE, UDim2.fromOffset(0, 5))
do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 13); p.PaddingRight = UDim.new(0, 13); p.Parent = note end
local rankedRemote, lobbyRemote = RS:WaitForChild("MechRemotes"):WaitForChild("Ranked"), RS.MechRemotes:WaitForChild("Lobby")
local lobbyState = RS:WaitForChild("LobbyState")
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")

-- a line across the bottom of the bar: what the server says, or a question with a button (a squad invite, a match to go back to)
local toast = box(root, "Frame", UDim2.new(0.5, 0, 0, BAR + 14), UDim2.fromOffset(0, 58), NIGHT, 0.05); toast.AnchorPoint = Vector2.new(0.5, 0); toast.ZIndex = 9
toast.AutomaticSize = Enum.AutomaticSize.X; toast.Visible = false; outline(toast, LAMP, 2)
do
	local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 22); p.PaddingRight = UDim.new(0, 10); p.Parent = toast
	local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, 14); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = toast
end
local toastText = text(toast, "", 25, FS, WHITE)
local toastN, asking = 0, false
local function say(str, seconds, actions) -- actions: {{name, what it does}, ...}
	if asking and not actions then return end -- a question stays until it's answered or times out
	toastN += 1; asking = actions ~= nil
	local mine = toastN
	toastText.Text = str; toast.Visible = true
	for _, c in ipairs(toast:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
	for i, a in ipairs(actions or {}) do
		local b = box(toast, "TextButton", UDim2.new(), UDim2.fromOffset(#a[1] * 13 + 34, 42), i == 1 and LAMP or EDGE); b.LayoutOrder = i
		b.Text = a[1]; b.TextSize = 23; b.FontFace = FS; b.TextColor3 = i == 1 and INK or WHITE
		local base = b.BackgroundColor3
		hover(b, function() b.BackgroundColor3 = i == 1 and Color3.fromRGB(255, 205, 128) or LAMP end,
			function() b.BackgroundColor3 = base end)
		activate(b, function() asking = false; toast.Visible = false; if a[2] then a[2]() end end)
	end
	task.delay(seconds or 6, function()
		if toastN ~= mine then return end
		asking = false
		toast.Visible = false
	end)
end
RS.MechRemotes:WaitForChild("Note").OnClientEvent:Connect(function(str) say(str, 8) end)

local function invite(data) -- Roblox's own window. data goes along with the invite and says where they should end up
	local ok, can = pcall(function() return SocialService:CanSendGameInviteAsync(plr) end)
	if ok and can and pcall(function()
		local options = Instance.new("ExperienceInviteOptions"); options.LaunchData = data
		SocialService:PromptGameInvite(plr, options)
	end) then return end
	say("Invites work once the game is published")
end
local people = box(home, "Frame", UDim2.new(1, -SIDE, 0, BAR + 176), UDim2.fromOffset(SQUAD * 86 - 10, 0), NIGHT, 0.06); people.AnchorPoint = Vector2.new(1, 0)
people.Visible = false; people.ZIndex = 5; outline(people, EDGE, 2)
local function mates(p) return p == plr or plr:GetAttribute("Squad") ~= nil and p:GetAttribute("Squad") == plr:GetAttribute("Squad") end
local function drawPeople() -- who a + can ask: the others in this server, and everybody else over Roblox
	for _, c in ipairs(people:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do if not mates(p) and #list < 7 then table.insert(list, {"Ask " .. p.DisplayName, function() rankedRemote:FireServer("Invite", p.UserId) end}) end end
	table.insert(list, {"Invite friends from Roblox", function() rankedRemote:FireServer("Outside"); invite("squad:" .. (plr:GetAttribute("Squad") or plr.UserId)) end})
	if plr:GetAttribute("Squad") then table.insert(list, {"Leave the squad", function() rankedRemote:FireServer("LeaveSquad") end}) end
	for i, e in ipairs(list) do
		local b = box(people, "TextButton", UDim2.fromOffset(6, 6 + (i - 1) * 52), UDim2.new(1, -12, 0, 46), EDGE, 0.5)
		local t = text(b, e[1], 23, FS, WHITE, UDim2.fromOffset(16, 9)); t.AutomaticSize = Enum.AutomaticSize.None; t.Size = UDim2.new(1, -30, 0, 28); t.TextTruncate = Enum.TextTruncate.AtEnd
		hover(b, function() t.TextColor3 = LAMP end,
			function() t.TextColor3 = WHITE end)
		activate(b, function() people.Visible = false; e[2]() end)
	end
	people.Size = UDim2.fromOffset(SQUAD * 86 - 10, 12 + #list * 52 - 6)
end
local function drawSquad()
	squad:ClearAllChildren()
	local there = {plr}
	for _, p in ipairs(Players:GetPlayers()) do if p ~= plr and mates(p) and #there < SQUAD then table.insert(there, p) end end
	noteText.Text = #there > 1 and "Your squad: " .. #there .. " of " .. SQUAD or "Your squad of five"
	for i = 1, SQUAD do
		local p = there[i]
		local b = box(squad, "TextButton", UDim2.fromOffset((i - 1) * 86, 0), UDim2.fromOffset(76, 76), i == 1 and RED or NIGHT, i == 1 and 0 or 0.15)
		local line = outline(b, i == 1 and LAMP or EDGE, 2)
		if i == 1 then recruit(b, UDim2.fromOffset(16, 16), 44)
		elseif p then
			local face = box(b, "ImageLabel", UDim2.new(), UDim2.fromScale(1, 1), nil, 1)
			face.Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=150&h=150"
		else
			box(b, "Frame", UDim2.fromOffset(30, 37), UDim2.fromOffset(16, 2), LAMP); box(b, "Frame", UDim2.fromOffset(37, 30), UDim2.fromOffset(2, 16), LAMP)
		end
		hover(b, function() line.Color = i == 1 and Color3.fromRGB(255, 205, 128) or LAMP end,
			function() line.Color = i == 1 and LAMP or EDGE end)
		activate(b, function() if not people.Visible then drawPeople() end; people.Visible = not people.Visible end)
	end
	if people.Visible then drawPeople() end
end
do
	local function hook(p) p:GetAttributeChangedSignal("Squad"):Connect(drawSquad) end
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	Players.PlayerAdded:Connect(function(p) hook(p); drawSquad() end)
	Players.PlayerRemoving:Connect(function() task.defer(drawSquad) end)
	drawSquad()
end

-- ===== the cards: the gamemode with Play, the next gamemode, the locker =====
local MODES = {{name = "Ranked", line = "5 v 5 on Umbra Observatory", art = "Bomb"}, {name = "Custom Games", line = "Your own lobby with friends", art = "Custom"},
	{name = "Clear House", line = "On your own in Umbra Observatory", art = "Testing"},
	{name = "Shooting Range", line = "Test weapons and attachments", art = "Testing"}}
local mode = 1
local cards = box(home, "Frame", UDim2.new(0, SIDE, 1, -42), UDim2.new(1, -SIDE * 2, 0, 290), nil, 1); cards.AnchorPoint = Vector2.new(0, 1)
local GAP = 20
local function card(class, x, w, h, titleSize)
	local b = box(cards, class, x, UDim2.new(w.X.Scale, w.X.Offset, 0, h), Color3.fromRGB(33, 37, 50)); b.AnchorPoint = Vector2.new(0, 1)
	local art = box(b, "ImageLabel", UDim2.new(), UDim2.fromScale(1, 1), nil, 1); art.ScaleType = Enum.ScaleType.Crop
	local dark = box(b, "Frame", UDim2.new(), UDim2.fromScale(1, 1), NIGHT); dark.ZIndex = 2 -- so the words read over any picture
	local g = Instance.new("UIGradient"); g.Rotation = -90; g.Transparency = NumberSequence.new(0.05, 0.85); g.Parent = dark
	local t = text(b, "", titleSize, FB, WHITE, UDim2.new(0, 28, 1, -58 - titleSize * 1.2)); t.ZIndex = 3
	local l = text(b, "", 24, FR, SOFT, UDim2.new(0, 28, 1, -54)); l.ZIndex = 3
	return b, art, t, l
end
local big, bigArt, bigName, bigLine = card("Frame", UDim2.fromScale(0, 1), UDim2.fromScale(0.425, 0), 290, 46)
outline(big, LAMP, 2)
local HALF = UDim2.new(0.2875, -GAP, 0, 0)
local other, otherArt, otherName, otherLine = card("TextButton", UDim2.new(0.425, GAP, 1, 0), HALF, 200, 38)
local locker, _, lockerName, lockerLine = card("TextButton", UDim2.new(0.7125, GAP, 1, 0), HALF, 200, 38)
lockerName.Text, lockerLine.Text = "Locker", "Guns and gadgets"
for _, b in ipairs({other, locker}) do
	local s = outline(b, EDGE, 2)
	hover(b, function() s.Color = LAMP end,
		function() s.Color = EDGE end)
end

local go = box(big, "TextButton", UDim2.new(1, -28, 1, -28), UDim2.fromOffset(290, 124), LAMP); go.AnchorPoint = Vector2.new(1, 1); go.ZIndex = 3
go.Text = "Play"; go.TextSize = 70; go.FontFace = FB; go.TextColor3 = INK
hover(go, function() go.BackgroundColor3 = Color3.fromRGB(255, 205, 128) end,
	function() go.BackgroundColor3 = LAMP end)

local picker = box(big, "TextButton", UDim2.fromOffset(28, 26), UDim2.fromOffset(330, 54), NIGHT, 0.12); picker.ZIndex = 3
local pickerLine = outline(picker, EDGE, 2)
hover(picker, function() pickerLine.Color = LAMP end,
	function() pickerLine.Color = EDGE end)
text(picker, "Change gamemode", 26, FS, WHITE, UDim2.fromOffset(18, 12))
local arrow = box(picker, "Frame", UDim2.new(1, -28, 0.5, 0), UDim2.fromOffset(24, 24), nil, 1); arrow.AnchorPoint = Vector2.new(0.5, 0.5)
for _, s in ipairs({-1, 1}) do
	local l = box(arrow, "Frame", UDim2.new(0.5, 4.5 * s, 0.5, 0), UDim2.fromOffset(15, 3), WHITE); l.AnchorPoint = Vector2.new(0.5, 0.5); l.Rotation = 45 * s
end
local list = box(big, "Frame", UDim2.fromOffset(0, -12), UDim2.fromOffset(400, #MODES * 86 - 2), nil, 1); list.AnchorPoint = Vector2.new(0, 1)
list.Visible = false; list.ZIndex = 4
local choices = {}
local function unfold(on)
	local selected = focused
	if not on and selected and selected:IsDescendantOf(list) then
		focus(picker)
	end
	list.Visible = on
	if on and selected == picker then focus(choices[mode].Parent) end
	arrow.Rotation = on and 180 or 0
end
local function hang() -- the pictures, once they're unpacked
	local m, nxt = MODES[mode], MODES[mode % #MODES + 1]
	if m.picture then bigArt.ImageContent = m.picture end
	if nxt.picture then otherArt.ImageContent = nxt.picture end
end
local function pickMode(n)
	mode = n
	local m, nxt = MODES[n], MODES[n % #MODES + 1]
	bigName.Text, bigLine.Text, otherName.Text, otherLine.Text = m.name, m.line, nxt.name, nxt.line
	hang()
	for i, c in ipairs(choices) do c.TextColor3 = i == n and LAMP or WHITE end
	unfold(false)
end
for i, m in ipairs(MODES) do
	local b = box(list, "TextButton", UDim2.fromOffset(0, (i - 1) * 86), UDim2.new(1, 0, 0, 84), NIGHT, 0.04)
	choices[i] = text(b, m.name, 32, FS, WHITE, UDim2.fromOffset(22, 10)); text(b, m.line, 23, FR, SOFT, UDim2.fromOffset(22, 47))
	hover(b, function() b.BackgroundColor3 = Color3.fromRGB(35, 40, 56) end,
		function() b.BackgroundColor3 = NIGHT end)
	activate(b, function() if not plr:GetAttribute("Queue") then pickMode(i) end end)
end
pickMode(1)
activate(picker, function() unfold(not list.Visible) end)
activate(other, function() if not plr:GetAttribute("Queue") then pickMode(mode % #MODES + 1) end end)

-- the SMG 11 on the locker card, side on
local function gunPicture()
	local old = locker:FindFirstChild("Gun")
	if old then old:Destroy() end
	local v = box(locker, "ViewportFrame", UDim2.new(1, -20, 0, 8), UDim2.fromOffset(290, 184), nil, 1); v.AnchorPoint = Vector2.new(1, 0); v.Name = "Gun"; v.ZIndex = 3
	v.Ambient = Color3.fromRGB(235, 240, 250); v.LightColor = Color3.fromRGB(255, 246, 232); v.LightDirection = Vector3.new(1, -0.8, -0.4) -- from the side it is seen from
	local model, parts = require(RS.Guns:WaitForChild("Models")).Build("Hornet", true)
	for _, e in ipairs(parts) do e[1].CFrame = e[2] end
	model.Parent = v
	local cf, size = model:GetBoundingBox()
	local c = Instance.new("Camera"); c.FieldOfView = 20; c.Parent = v; v.CurrentCamera = c
	local dir = Vector3.new(-1, 0.12, 0.12).Unit
	local need = math.max(size.Y, size.Z * 184 / 290) * 1.04
	c.CFrame = CFrame.lookAt(cf.Position + dir * (need / 2 / math.tan(math.rad(10)) + size.X / 2), cf.Position)
end
task.spawn(function() require(RS:WaitForChild("Guns"):WaitForChild("Skin")).OnReady("Hornet", gunPicture) end)

-- custom games before you're in one: create, or a friend's code
local custom = box(root, "Frame", UDim2.new(), UDim2.fromScale(1, 1), nil, 1); custom.Visible = false
do
	local f = box(custom, "Frame", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(980, 420), NIGHT, 0.08); f.AnchorPoint = Vector2.new(0.5, 0.5); outline(f, EDGE, 2)
	text(f, "Custom Games", 54, FB, WHITE, UDim2.fromOffset(44, 34)); text(f, "Up to ten players. You choose the teams and the rules.", 25, FR, SOFT, UDim2.fromOffset(46, 104))
	local make = box(f, "TextButton", UDim2.fromOffset(44, 180), UDim2.fromOffset(430, 130), LAMP); make.Text = "Create a lobby"; make.TextSize = 40; make.FontFace = FB; make.TextColor3 = INK
	hover(make, function() make.BackgroundColor3 = Color3.fromRGB(255, 205, 128) end,
		function() make.BackgroundColor3 = LAMP end)
	activate(make, function() lobbyRemote:FireServer("Create") end)
	text(f, "Join with a code", 27, FS, WHITE, UDim2.fromOffset(510, 180))
	local code = box(f, "TextBox", UDim2.fromOffset(510, 226), UDim2.fromOffset(270, 84), Color3.fromRGB(33, 37, 50))
	local codeLine = outline(code, EDGE, 2)
	hover(code, function() codeLine.Color = LAMP end, function() codeLine.Color = EDGE end)
	code.PlaceholderText = "ABC234"; code.Text = ""; code.TextSize = 44; code.FontFace = FB; code.TextColor3 = WHITE; code.PlaceholderColor3 = EDGE; code.ClearTextOnFocus = false
	code:GetPropertyChangedSignal("Text"):Connect(function() local t = code.Text:upper():gsub("[^%w]", ""):sub(1, 6); if t ~= code.Text then code.Text = t end end)
	local join = box(f, "TextButton", UDim2.fromOffset(796, 226), UDim2.fromOffset(140, 84), EDGE); join.Text = "Join"; join.TextSize = 32; join.FontFace = FB; join.TextColor3 = WHITE
	hover(join, function() join.TextColor3 = LAMP end, function() join.TextColor3 = WHITE end)
	local function go() if #code.Text > 0 then lobbyRemote:FireServer("Join", code.Text) end end
	activate(join, go); code.FocusLost:Connect(function(enter) if enter then go() end end)
	text(f, "Press Backspace to go back", 20, FR, SOFT, UDim2.fromOffset(46, 356))
end
-- ranked's own server: before the match starts, and after it
local waiting = box(root, "Frame", UDim2.new(), UDim2.fromScale(1, 1), nil, 1); waiting.Visible = false
local waitHead = text(waiting, "", 90, FB, WHITE, UDim2.fromScale(0.5, 0.36)); waitHead.AnchorPoint = Vector2.new(0.5, 0)
local waitLine = text(waiting, "", 34, FR, SOFT, UDim2.new(0.5, 0, 0.36, 124)); waitLine.AnchorPoint = Vector2.new(0.5, 0)
local result -- what the match did to your rank (RankedServer)
local function drawWaiting()
	if result then
		waitHead.Text = result.won and "Victory" or "Defeat"
		waitLine.Text = not result.saved and "Your result couldn't be saved" or result.rp and (result.change and (result.change >= 0 and "+" or "") .. result.change .. " RP   \u{00B7}   " or "You placed in ") .. require(RS:WaitForChild("Ranks")).name(result.rp)
			or "Placement match " .. result.placed .. " of 5 played"
		return
	end
	local w, load = MS:GetAttribute("Waiting"), plr:GetAttribute("MapLoad")
	waitHead.Text = "Match found"
	waitLine.Text = load and "Loading the map  " .. math.floor(load * 100) .. "%" or w and "Waiting for players  " .. w or "One moment"
end
MS:GetAttributeChangedSignal("Waiting"):Connect(drawWaiting); plr:GetAttributeChangedSignal("MapLoad"):Connect(drawWaiting)

-- your rank, under your name
do
	local rank = text(bar, "", 19, FS, LAMP, UDim2.new(1, -SIDE - 58 - COG, 0, 57)); rank.AnchorPoint = Vector2.new(1, 0)
	local function draw()
		local rp, placed = plr:GetAttribute("Rank"), plr:GetAttribute("Placed")
		rank.Text = rp and require(RS:WaitForChild("Ranks")).name(rp) or placed and "Placements " .. placed .. "/5" or ""
		you.Position = UDim2.new(1, -SIDE - 58 - COG, 0, rank.Text == "" and 30 or 22)
	end
	draw(); plr:GetAttributeChangedSignal("Rank"):Connect(draw); plr:GetAttributeChangedSignal("Placed"):Connect(draw)
end

-- the plain pages: a heading, a line and the Recruit
local page = Instance.new("Frame"); page.BackgroundTransparency = 1; page.Size = UDim2.fromScale(1, 1); page.Visible = false; page.Parent = root
local head = text(page, "", 110, FB, WHITE, UDim2.new(0, 96, 0.5, -90))
local line = text(page, "", 32, FR, SOFT, UDim2.new(0, 98, 0.5, 40))
local roster = box(page,"Frame",UDim2.fromOffset(68,165),UDim2.new(1,-136,0,765),NIGHT,1)
local loadouts = require(RS:WaitForChild("Loadouts"))
for column,side in ipairs(loadouts.Sides) do
	local pane = box(roster,"Frame",UDim2.fromScale((column-1)*0.5,0),UDim2.new(0.5,-18,1,0),NIGHT,0.15)
	local color = loadouts.SideColor[side]
	box(pane,"Frame",UDim2.new(),UDim2.new(1,0,0,6),color,0)
	text(pane,loadouts.SideName[side],36,FB,WHITE,UDim2.fromOffset(30,30))
	for i,o in ipairs(loadouts.Operators[side]) do
		local y=88+(i-1)*67
		require(RS:WaitForChild("OperatorIcons")).Put(pane,o,30,y,58)
		text(pane,o.Name,27,FB,WHITE,UDim2.fromOffset(104,y+1))
		text(pane,o.Ability or "TWO GADGETS",20,FS,LAMP,UDim2.fromOffset(270,y+6))
		text(pane,o.Description,18,FR,SOFT,UDim2.fromOffset(104,y+34))
		local about=text(pane,string.format("Speed %d   /   Armour %d   /   %d HP",o.Speed,o.Health,o.HP),18,FS,SOFT,UDim2.new(1,-26,0,y+7)); about.AnchorPoint=Vector2.new(1,0)
	end
end
local figure
local PAGES = {Operators = {"", ""}, Locker = {"Locker", "Nothing in here yet."}, Shop = {"Shop", "Nothing for sale yet."}}

local ui = {text = text, box = box, outline = outline, hover = hover, activate = activate, scale = scale, invite = invite, WHITE = WHITE, SOFT = SOFT, NIGHT = NIGHT, LAMP = LAMP, INK = INK, EDGE = EDGE,
	FB = FB, FS = FS, FR = FR, SIDE = SIDE, BAR = BAR}
local careerPage, lobbyPage = require(RS:WaitForChild("CareerPage")).New(ui, root), require(RS:WaitForChild("LobbyPage")).New(ui, root)

local buttons = {}
local tabOrder = {"Play", "Operators", "Career", "Locker", "Shop"}
local now
local function canNavigate()
	local settings = plr.PlayerGui:FindFirstChild("SettingsMenu")
	return open and not GuiService.MenuIsOpen and not (settings and settings.Enabled) and not UIS:GetFocusedTextBox()
end

-- Studio can start with a connected pad while PreferredInput still says mouse.
local padActive = UIS.GamepadEnabled or UIS.PreferredInput == Enum.PreferredInput.Gamepad
local function focusPage()
	if canNavigate() and padActive then
		focus(home.Visible and go or buttons[now == "Custom" and "Play" or now])
	end
end

local function usePad()
	padActive = true
	if not focused then focusPage() end
end
local function useMouse()
	padActive = false
	focus(nil)
end
UIS.GamepadConnected:Connect(usePad)
UIS.GamepadDisconnected:Connect(function()
	if not UIS.GamepadEnabled then useMouse() end
end)
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	if UIS.PreferredInput == Enum.PreferredInput.Gamepad then usePad() else useMouse() end
end)
local function dim(tr) TweenService:Create(cover, TweenInfo.new(0.35), {BackgroundTransparency = tr}):Play() end
local pictured = false
local function show(name)
	now = name
	for n, b in pairs(buttons) do
		local lit = n == name or n == "Play" and name == "Custom"
		b:SetAttribute("On", lit); b.TextColor3 = lit and LAMP or WHITE; b.Line.Visible = lit
	end
	people.Visible = false
	unfold(false)
	local p = PAGES[name]
	local inLobby, ranked = lobbyState:GetAttribute("Active") == true, MS:GetAttribute("Room") == "Ranked"
	local play = name == "Play" or name == "Custom"
	home.Visible = name == "Play" and not inLobby and not ranked; page.Visible = p ~= nil
	custom.Visible = name == "Custom" and not inLobby and not ranked
	waiting.Visible = play and ranked; drawWaiting()
	lobbyPage.show(play and inLobby and not ranked); careerPage.show(name == "Career")
	if p then
		head.Text, line.Text = p[1], p[2]
		roster.Visible = name == "Operators"
		if not figure and not roster.Visible then
			figure = require(RS:WaitForChild("RecruitFigure")).New()
			figure.AnchorPoint = Vector2.new(1, 1); figure.Position = UDim2.new(1, -140, 1, 0); figure.Size = UDim2.fromOffset(560, 912); figure.Parent = page
		end
		if figure then figure.Visible = not roster.Visible end
	end
	if pictured then dim(home.Visible and 1 or 0.35) end
	focusPage()
end
local tabs = box(bar, "Frame", UDim2.fromScale(0.5, 0), UDim2.new(0, 0, 1, 0), nil, 1); tabs.AnchorPoint = Vector2.new(0.5, 0); tabs.AutomaticSize = Enum.AutomaticSize.X
do local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = tabs end
for i, name in ipairs(tabOrder) do
	local b = box(tabs, "TextButton", UDim2.new(), UDim2.fromScale(0, 1), nil, 1); b.AutomaticSize = Enum.AutomaticSize.X; b.LayoutOrder = i
	b.Text = name; b.TextSize = 30; b.FontFace = FS; b.TextColor3 = WHITE
	hover(b, function() b.TextColor3 = LAMP end,
		function() b.TextColor3 = b:GetAttribute("On") and LAMP or WHITE end)
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 30); pad.PaddingRight = UDim.new(0, 30); pad.Parent = b
	local l = box(b, "Frame", UDim2.new(0, -30, 1, 0), UDim2.new(1, 60, 0, 6), LAMP); l.Name = "Line"; l.AnchorPoint = Vector2.new(0, 1); l.Visible = false
	buttons[name] = b
	activate(b, function() show(name) end)
end
activate(locker, function() show("Locker") end)
-- ===== whoever you last chose, standing on the right behind the cards =====
do
	local Loadouts, Lineup, Icons, Skin = require(RS:WaitForChild("Loadouts")), require(RS:WaitForChild("Lineup")), require(RS:WaitForChild("OperatorIcons")), require(RS:WaitForChild("Guns"):WaitForChild("Skin"))
	local Body = require(RS.Guns:WaitForChild("Operator"))
	local LOOK = {Attack = "Attacker", Defense = "Defender"}
	local glow = box(home, "Frame", UDim2.new(1, -20, 1, -42), UDim2.fromOffset(620, 860), INK); glow.AnchorPoint = Vector2.new(1, 1); glow.ZIndex = -1; glow.Name = "OperatorGlow"
	local shine = Instance.new("UIGradient"); shine.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.65), NumberSequenceKeypoint.new(1, 1)}); shine.Parent = glow
	local side = Instance.new("Frame"); side.Name = "OperatorEdge"; side.BorderSizePixel = 0; side.BackgroundColor3 = LAMP; side.AnchorPoint = Vector2.new(1, 1); side.Position = UDim2.new(1, -SIDE, 1, -262); side.Size = UDim2.fromOffset(4, 430); side.ZIndex = 0; side.Parent = home
	local fade = Instance.new("UIGradient"); fade.Rotation = -90; fade.Transparency = NumberSequence.new(0, 1); fade.Parent = side
	local stand = box(home, "ViewportFrame", UDim2.new(1, -SIDE - 20, 1, -46), UDim2.fromOffset(620, 800), nil, 1); stand.AnchorPoint = Vector2.new(1, 1); stand.Name = "MenuOperator"; stand.ZIndex = 0
	stand.Ambient = Color3.fromRGB(120, 128, 150); stand.LightColor = Color3.fromRGB(255, 232, 200); stand.LightDirection = Vector3.new(0.8, -0.9, 0.9)
	local eye = Instance.new("Camera"); eye.FieldOfView = 22; eye.CFrame = CFrame.lookAt(Vector3.new(-3.4, 3.7, -14.6), Vector3.new(0, 2.6, 0)); eye.Parent = stand; stand.CurrentCamera = eye
	local plate = box(home, "TextButton", UDim2.new(1, -SIDE - 880, 1, -352), UDim2.fromOffset(372, 104), NIGHT, 0.3); plate.AnchorPoint = Vector2.new(0, 1); plate.ZIndex = 1; plate.Name = "OperatorPlate"
	box(plate, "Frame", UDim2.new(), UDim2.new(0, 4, 1, 0), LAMP)
	local emblem = box(plate, "Frame", UDim2.fromOffset(12, 6), UDim2.fromOffset(92, 92), nil, 1)
	local name = text(plate, "", 46, FB, WHITE, UDim2.fromOffset(118, 6)); local power = text(plate, "", 24, FS, LAMP, UDim2.fromOffset(120, 53)); local role = text(plate, "", 20, FR, SOFT, UDim2.fromOffset(120, 78))
	hover(plate, function() name.TextColor3 = LAMP end, function() name.TextColor3 = WHITE end)
	activate(plate, function() show("Operators") end)
	local o, key, missing, t0 = nil, nil, 0, os.clock()
	local function draw()
		if not _G.MenuOperator then return end
		local s, id, gun, kit = _G.MenuOperator()
		local op = Loadouts.ById[id]
		if not op then return end
		gun = gun or op.Primaries[1]
		local now = s .. id .. gun
		for slot, v in pairs(kit or {}) do if type(v) == "string" then now ..= slot .. v end end -- (any order: at worst it's drawn once more)
		if now == key and (o or os.clock() < missing) then return end
		if now ~= key then
			key = now; name.Text = op.Name; power.Text = op.Ability or "TWO GADGETS"; role.Text = s == "Attack" and "Attacker" or "Defender"
			emblem:ClearAllChildren(); Icons.Put(emblem, op, 0, 0, 92)
			Skin.Get(gun)
		end
		missing = os.clock() + 0.5 -- meshes still on their way: again in a moment
		if o then Body.Remove(o); o = nil end
		o = Lineup.Figure(stand, 4, s, id, gun, kit)
	end
	local nextLook, nextDraw = 0, 0
	RunService.RenderStepped:Connect(function()
		if not open or not home.Visible then
			if o and not open then Body.Remove(o); o = nil end -- nobody kept while you play
			return
		end
		local t = os.clock()
		if t > nextLook then nextLook = t + 0.4; local ok, err = pcall(draw); if not ok then nextLook = t + 30; warn("MainMenu: no operator: " .. tostring(err)) end end
		if o and t > nextDraw then nextDraw = t + 1 / 30; Lineup.Stand(o, 4, t - t0) end
	end)
end
show("Play")
-- the name is as big as fits before the first tab
local function fitTitle()
	local room = root.Size.X.Offset / 2 - tabs.AbsoluteSize.X / scale.Scale / 2 - title.Position.X.Offset - 10 -- the first tab has 30 of its own space
	local size = math.clamp(math.floor(room / (#NAME * 0.62)), 16, 50) -- its letters are about 0.62 of their height wide
	title.TextSize = size; title.Size = UDim2.fromOffset(0, 60)
end
fitTitle()
for _, w in ipairs({{tabs, "AbsoluteSize"}, {title, "Position"}, {root, "Size"}}) do w[1]:GetPropertyChangedSignal(w[2]):Connect(fitTitle) end

-- ===== Roblox's own chat and player list keep out of the way =====
local function coreGui(on)
	task.spawn(function()
		for _ = 1, 20 do
			if open == on then return end -- opened or closed again meanwhile
			if pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, on)
			end) then return end
			task.wait(0.5)
		end
	end)
end

-- ===== open / close =====
local function setOpen(on)
	if open == on then return end
	if not on then focus(nil) end
	open = on; gui.Enabled = on
	setFlags(on)
	coreGui(not on)
	if on then show("Play") end
	if _G.RefreshTestMenu then _G.RefreshTestMenu() end -- takes over, or gives way
end
_G.OpenMainMenu = function() setOpen(true) end

local visited = MS:GetAttribute("Practice") == true -- been let into the testing ground's own menu (or this server is only for that)
local function matchOn() return MS:GetAttribute("Mode") == "Match" end
local function play()
	if plr:GetAttribute("Travelling") then return end
	if plr:GetAttribute("Queue") then rankedRemote:FireServer("Cancel"); return end
	local m = MODES[mode].name
	if m == "Ranked" then rankedRemote:FireServer("Queue")
	elseif m == "Custom Games" then show("Custom")
	elseif #Players:GetPlayers() > 1 and not RunService:IsStudio() then
		RS.MechRemotes:WaitForChild("TestMenu"):FireServer("Practice",m=="Shooting Range")
	else
		_G.PracticeChoice = m
		visited = true
		setOpen(false)
	end
end
activate(go, play)
do
	local range = box(cards, "TextButton", UDim2.new(.7125,GAP,0,0), UDim2.new(HALF.X.Scale,HALF.X.Offset,0,70), NIGHT,.08)
	range.Name="ShootingRange"
	range.Text="Shooting Range"
	range.TextSize=32
	range.FontFace=FB
	range.TextColor3=LAMP
	outline(range,LAMP,2)
	hover(range,function() range.BackgroundColor3=INK end,function() range.BackgroundColor3=NIGHT end)
	activate(range,function()
		if plr:GetAttribute("Queue") or plr:GetAttribute("Travelling") then return end
		pickMode(4)
		play()
	end)
end
-- looking for a match: how long already, and Play cancels it
local function searching()
	local since = plr:GetAttribute("Queue")
	go.Text = since and "Cancel" or "Play"; go.TextSize = since and 54 or 70
	if since then
		local s = math.max(0, math.floor(workspace:GetServerTimeNow() - since))
		bigLine.Text = string.format("Looking for a match  %d:%02d", s // 60, s % 60)
	else bigLine.Text = MODES[mode].line end
end
plr:GetAttributeChangedSignal("Queue"):Connect(function() if plr:GetAttribute("Queue") then pickMode(1) end; searching() end)
task.spawn(function() while true do task.wait(1); if plr:GetAttribute("Queue") then searching() end end end)
rankedRemote.OnClientEvent:Connect(function(what, a, b)
	if what == "Invite" then say(b .. " wants you in their squad", 30, {{"Join", function() rankedRemote:FireServer("Accept", a) end}, {"Not now"}})
	elseif what == "Result" then result = a; drawWaiting() end
end)
local function rejoin()
	if plr:GetAttribute("Rejoin") then say("Your ranked match is still going", 60, {{"Rejoin", function() rankedRemote:FireServer("Rejoin") end}, {"Not now"}}) end
end
plr:GetAttributeChangedSignal("Rejoin"):Connect(rejoin); rejoin()

local function visible(button)
	while button and button ~= gui do
		if button:IsA("GuiObject") and not button.Visible then return false end
		button = button.Parent
	end
	return button == gui
end

local function moveFocus(direction)
	usePad()
	if not visible(focused) then focusPage() end
	if not visible(focused) then return end
	local origin = focused.AbsolutePosition + focused.AbsoluteSize / 2
	local best, cost = nil, math.huge
	for button in pairs(controls) do
		if button ~= focused and visible(button) then
			local delta = button.AbsolutePosition + button.AbsoluteSize / 2 - origin
			local forward = delta:Dot(direction)
			if forward > 1 then
				-- Prefer the same row or column, but allow a move across a gap.
				local distance = forward + 2 * math.abs(delta:Cross(direction))
				if distance < cost then best, cost = button, distance end
			end
		end
	end
	if best then focus(best) end
end

local directions = {
	[Enum.KeyCode.DPadLeft] = -Vector2.xAxis, [Enum.KeyCode.DPadRight] = Vector2.xAxis,
	[Enum.KeyCode.DPadUp] = -Vector2.yAxis, [Enum.KeyCode.DPadDown] = Vector2.yAxis,
}
local stickDirection, nextStep
local function updateStick(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement and input.Delta.Magnitude > 0 and padActive and open then
		useMouse()
		return
	end
	if input.KeyCode ~= Enum.KeyCode.Thumbstick1 then return end
	local p = input.Position
	if p.Magnitude < 0.4 or not canNavigate() then
		stickDirection = nil
	elseif p.Magnitude >= 0.65 then
		local axis = math.abs(p.X) > math.abs(p.Y) and Vector2.new(math.sign(p.X), 0) or Vector2.new(0, -math.sign(p.Y))
		if axis ~= stickDirection then
			stickDirection, nextStep = axis, os.clock() + 0.4
			moveFocus(axis)
		end
	end
end
UIS.InputChanged:Connect(updateStick)
UIS.InputEnded:Connect(function(i)
	if i.KeyCode == Enum.KeyCode.Thumbstick1 then stickDirection = nil end
end)
RunService.Heartbeat:Connect(function()
	if not stickDirection then return end
	if not canNavigate() or not padActive then stickDirection = nil; return end
	if os.clock() >= nextStep then
		nextStep = os.clock() + 0.15
		moveFocus(stickDirection)
	end
end)

local function menuInput(i, gp)
	if not canNavigate() then return end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Keyboard then
		useMouse()
	end
	if i.KeyCode == Enum.KeyCode.Thumbstick1 then updateStick(i); return end
	if i.KeyCode == Enum.KeyCode.ButtonL1 or i.KeyCode == Enum.KeyCode.ButtonR1 then
		usePad()
		local current = table.find(tabOrder, now) or 1 -- Custom belongs to Play
		local step = i.KeyCode == Enum.KeyCode.ButtonL1 and -1 or 1
		local name = tabOrder[(current - 1 + step) % #tabOrder + 1]
		if _G.MenuSfx then _G.MenuSfx("Click") end
		controls[buttons[name]].press()
		return
	end
	if directions[i.KeyCode] then moveFocus(directions[i.KeyCode]); return end
	if i.KeyCode == Enum.KeyCode.ButtonA then
		usePad()
		if not visible(focused) then focusPage(); return end
		if _G.MenuSfx then _G.MenuSfx("Click") end
		if focused:IsA("TextBox") then focused:CaptureFocus() else controls[focused].press() end
		if not visible(focused) then focusPage() end
		return
	end
	if gp then return end
	if i.KeyCode == Enum.KeyCode.Return and now == "Play" and home.Visible then play()
	elseif i.KeyCode == Enum.KeyCode.Backspace then
		if _G.MenuSfx then _G.MenuSfx("Back") end
		show("Play")
	end
end

-- Studio may expose pad state before the viewport receives button events.
-- Hand off permanently on the first real press, ignoring a sampled duplicate.
local startupPoll
local sampled = {}
UIS.InputBegan:Connect(function(i, gp)
	if startupPoll and i.UserInputType == Enum.UserInputType.Gamepad1 then
		startupPoll:Disconnect()
		startupPoll = nil
		if sampled[i.KeyCode] then return end
	end
	menuInput(i, gp)
end)
if RunService:IsStudio() then
	startupPoll = RunService.Heartbeat:Connect(function()
		if not open or not UIS.GamepadEnabled then
			table.clear(sampled)
			return
		end
		for _, input in UIS:GetGamepadState(Enum.UserInputType.Gamepad1) do
			local key = input.KeyCode
			if key == Enum.KeyCode.Thumbstick1 then
				updateStick(input)
			elseif directions[key] or key == Enum.KeyCode.ButtonA
				or key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
				local down = input.UserInputState == Enum.UserInputState.Begin or input.Position.Z >= 0.5
				local pressed = down and sampled[key] == false
				sampled[key] = down
				if pressed then menuInput(input, false) end
			end
		end
	end)
end
-- which menu is up: none in a match, this one in a lobby and before you've been into the testing ground
local function settle()
	if matchOn() then visited = false; result = nil; setOpen(false)
	elseif MS:GetAttribute("Room") then if open then show("Play") else setOpen(true) end
	elseif open and (now == "Play" or now == "Custom") then show(now) end
end
MS:GetAttributeChangedSignal("Mode"):Connect(settle)
MS:GetAttributeChangedSignal("Room"):Connect(settle)
lobbyState:GetAttributeChangedSignal("Active"):Connect(settle)
MS:GetAttributeChangedSignal("Practice"):Connect(function() if MS:GetAttribute("Practice") and not matchOn() then visited = true; setOpen(false) end end)
plr:GetAttributeChangedSignal("InMenu"):Connect(function() -- back from a match without a loadout: here, not the side menu
	if plr:GetAttribute("InMenu") and (MS:GetAttribute("Room") or not plr:GetAttribute("TestSide") and not visited) then setOpen(true) end
end)
if matchOn() or visited then open = true; setOpen(false) else setOpen(true) end

-- ===== unpack the picture =====
-- First a small quick copy, then the sharp one over it, a tile at a time (an editable image can be 1024 wide at most).
task.spawn(function()
	local t = os.clock()
	local function rest() if os.clock() - t > 0.01 then task.wait(); t = os.clock() end end
	local function picture(jpeg)
		local pw, ph, px = require(RS:WaitForChild("Jpeg")).Decode(jpeg, rest)
		local img = AssetService:CreateEditableImage({Size = Vector2.new(pw, ph)})
		if not img then error("no image memory left") end
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(pw, ph), px)
		local content = Content.fromObject(img)
		-- a finished copy leaves the editable memory to the guns
		local ok, result, packed = pcall(function() return AssetService:CreateDataModelContentAsync(content) end)
		if ok and result == Enum.CreateContentResult.Success then return packed, img end
		return content
	end
	local function tile(jpeg, x, y, w, h, z)
		local content, spare = picture(jpeg)
		local l = Instance.new("ImageLabel"); l.BackgroundTransparency = 1; l.BorderSizePixel = 0; l.ZIndex = z
		l.Position = UDim2.fromScale(x, y); l.Size = UDim2.fromScale(w, h); l.ImageContent = content; l.Parent = view
		if spare then spare:Destroy() end
	end
	local ok, err = pcall(function()
		tile(require(RS:WaitForChild("MenuPicture")), 0, 0, 1, 1, 1)
		pictured = true
		dim(home.Visible and 1 or 0.35)
	end)
	if not ok then warn("MainMenu: no picture, plain night sky instead: " .. tostring(err)); return end
	ok, err = pcall(function()
		local file = RS:WaitForChild("Guns"):WaitForChild("MenuCards", 10)
		if not file then error("MenuCards is missing") end
		for _, m in ipairs(MODES) do
			local content, spare = picture(require(file)[m.art])
			m.picture = content
			hang()
			if spare then spare:Destroy() end
		end
	end)
	if not ok then warn("MainMenu: no pictures on the cards: " .. tostring(err)) end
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

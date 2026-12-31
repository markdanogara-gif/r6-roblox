-- Small things on your own screen: the view shaking near an explosion, a red arc towards whoever hit you, the quick message wheel
-- (hold Message, point, let go), putting the defuser down, and the operator bans before a round.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local plr, cam = Players.LocalPlayer, workspace.CurrentCamera
local remotes = RS:WaitForChild("MechRemotes")
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local U, Binds, Sfx = require(RS:WaitForChild("Interface")), require(RS:WaitForChild("Binds")), require(RS:WaitForChild("Sfx"))
local L, Icons = require(RS:WaitForChild("Loadouts")), require(RS:WaitForChild("OperatorIcons"))
local WHITE, DARK, RED = Color3.fromRGB(245, 245, 242), Color3.fromRGB(16, 19, 24), Color3.fromRGB(226, 46, 40)
local FB = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local FN = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.SemiBold)
local MID, LEFT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Left

local function screen(name, order)
	local g = Instance.new("ScreenGui"); g.Name = name; g.ResetOnSpawn = false; g.IgnoreGuiInset = true; g.DisplayOrder = order
	g.Parent = plr:WaitForChild("PlayerGui")
	local root = Instance.new("Frame"); root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0.5); root.Position = UDim2.fromScale(0.5, 0.5); root.Parent = g
	local scale = Instance.new("UIScale"); scale.Parent = root
	local function resize()
		local v = cam.ViewportSize
		scale.Scale = math.min(math.max(v.Y, 1) / 1080, math.max(v.X, 1) / 1500)
		root.Size = UDim2.fromOffset(v.X / scale.Scale, v.Y / scale.Scale)
	end
	resize(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	return g, root
end
local function box(parent, pos, w, h, color, tr, class)
	local f = Instance.new(class or "Frame"); f.BorderSizePixel = 0; f.Position = pos; f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color; f.BackgroundTransparency = tr or 0
	if class == "TextButton" then f.Text = ""; f.AutoButtonColor = false end
	f.Parent = parent
	return f
end
local function text(parent, str, size, pos, w, h, color, font, align)
	local t = box(parent, pos, w, h, WHITE, 1, "TextLabel")
	t.Text = str; t.TextSize = size; t.TextColor3 = color or WHITE; t.FontFace = font or FB; t.TextXAlignment = align or MID
	return t
end
local function corner(f, r) local c = Instance.new("UICorner"); c.CornerRadius = r and UDim.new(0, r) or UDim.new(1, 0); c.Parent = f; return f end

local hud, root = screen("MatchExtras", 4)
local function busy() return _G.CamsOpen or _G.KillcamOn or _G.TestMenuOpen or _G.MainMenuOpen or _G.SettingsOpen end

-- ===== screen shake: only what you see. The view is put back before anything reads it again, so aim never moves =====
do
	local amount, before, shaken = 0, nil, nil
	function Sfx.Loud(name, at)
		local d = (at - cam.CFrame.Position).Magnitude
		local k = math.clamp(1 - d / 65, 0, 1) ^ 1.6 * (name == "FlashBang" and 0.35 or 1)
		amount = math.min(1, math.max(amount, k))
	end
	local function undo()
		if before and cam.CFrame == shaken then cam.CFrame = before end
		before, shaken = nil, nil
	end
	RunService:BindToRenderStep("ShakeUndo", Enum.RenderPriority.First.Value, undo)
	RunService.Heartbeat:Connect(undo)
	RunService:BindToRenderStep("Shake", Enum.RenderPriority.Last.Value + 1, function(dt)
		if amount <= 0.01 then amount = 0; return end
		local k = amount * amount * U.Get("ScreenShake") / 100
		amount = math.max(0, amount - dt * 1.7)
		if k <= 0 or busy() then return end
		local t = os.clock() * 17
		before = cam.CFrame
		cam.CFrame = before * CFrame.Angles(math.rad(2.6) * k * math.noise(t, 0.3), math.rad(2.2) * k * math.noise(t, 7.3), math.rad(3.4) * k * math.noise(t, 13.7))
		shaken = cam.CFrame
	end)
end

-- ===== where a hit came from =====
do
	local arcs = {}
	local function from(hum)
		local by = Players:GetPlayerByUserId(hum:GetAttribute("LastHitBy") or 0)
		local char = by and by ~= plr and by.Character
		if not by then for _, b in ipairs(CS:GetTagged("MatchBot")) do if b.Name == hum:GetAttribute("LastHitName") then char = b end end end
		local r = char and char:FindFirstChild("HumanoidRootPart")
		return r and r.Position
	end
	local function add(at)
		for _, a in ipairs(arcs) do if (a.at - at).Magnitude < 6 then a.at, a.t = at, os.clock(); return end end
		local f = box(root, UDim2.fromScale(0.5, 0.5), 0, 0, WHITE, 1)
		local a = {f = f, at = at, t = os.clock(), bits = {}}
		for i = -4, 4 do -- a curve out of short straight pieces
			local turn = math.rad(i * 5)
			local b = box(f, UDim2.fromOffset(math.sin(turn) * 190, -math.cos(turn) * 190), 18, 9 - math.abs(i), RED, 0); b.AnchorPoint = Vector2.new(0.5, 0.5); b.Rotation = i * 5
			table.insert(a.bits, b)
		end
		table.insert(arcs, a)
	end
	local function hook(char)
		local hum = char:WaitForChild("Humanoid", 10)
		if not hum then return end
		local hp = hum.Health
		hum.HealthChanged:Connect(function(h)
			if h < hp - 0.5 and h > 0 then task.defer(function() local at = from(hum); if at then add(at) end end) end
			hp = h
		end)
	end
	plr.CharacterAdded:Connect(hook)
	if plr.Character then task.spawn(hook, plr.Character) end
	RunService.RenderStepped:Connect(function()
		for i = #arcs, 1, -1 do
			local a = arcs[i]
			local k = (os.clock() - a.t) / 1.4
			if k >= 1 or busy() then a.f:Destroy(); table.remove(arcs, i); continue end
			local d = cam.CFrame:VectorToObjectSpace(a.at - cam.CFrame.Position)
			a.f.Rotation = math.deg(math.atan2(d.X, -d.Z))
			for _, b in ipairs(a.bits) do b.BackgroundTransparency = 0.15 + 0.85 * math.clamp((k - 0.4) / 0.6, 0, 1) end
		end
	end)
end

-- ===== quick messages =====
do
	local quick = remotes:WaitForChild("QuickMessage")
	local feed = box(root, UDim2.new(0, 44, 0.5, 40), 460, 160, WHITE, 1)
	local lines = {}
	local function place() for i, f in ipairs(lines) do f.Position = UDim2.fromOffset(0, (i - 1) * 34) end end
	quick.OnClientEvent:Connect(function(who, n)
		local say = U.Messages[n]
		if not say or not who then return end
		local f = box(feed, UDim2.new(), 440, 30, DARK, 0.45); box(f, UDim2.new(), 4, 30, U.Colour("TeamColour") or Color3.fromRGB(60, 160, 240))
		text(f, (who == plr and "YOU" or string.upper(who.DisplayName)) .. ":  " .. say, 19, UDim2.fromOffset(16, 0), 420, 30, WHITE, FB, LEFT)
		table.insert(lines, f)
		if #lines > 4 then table.remove(lines, 1):Destroy() end
		place()
		task.delay(5, function() local i = table.find(lines, f); if i then table.remove(lines, i); f:Destroy(); place() end end)
	end)
	local wheel, freed, chosen
	local options = {}
	local R = 210
	local function close(send)
		if not wheel then return end
		wheel:Destroy(); wheel = nil
		if freed and not _G.TestMenuOpen and not _G.MainMenuOpen and not _G.CamsOpen then _G.MechMenuOpen = false end
		freed = nil
		if send and chosen then quick:FireServer(chosen) end
	end
	local function open()
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if wheel or _G.MechMenuOpen or busy() or not hum or hum.Health <= 0 or not (plr:GetAttribute("HUDTeam") or plr:GetAttribute("TestSide")) then return end
		_G.MechMenuOpen = true; freed = true; chosen = nil
		wheel = box(root, UDim2.fromScale(0.5, 0.5), 0, 0, WHITE, 1)
		text(wheel, "POINT, THEN LET GO", 17, UDim2.fromOffset(-120, -14), 240, 28, WHITE, FN)
		for i, say in ipairs(U.Messages) do
			local a = (i - 1) / #U.Messages * math.pi * 2
			local f = corner(box(wheel, UDim2.fromOffset(math.sin(a) * R * 1.25, -math.cos(a) * R * 0.85), 230, 50, DARK, 0.3), 6); f.AnchorPoint = Vector2.new(0.5, 0.5)
			text(f, say, 20, UDim2.new(), 230, 50)
			options[i] = f
		end
	end
	UIS.InputBegan:Connect(function(i, gp) if not gp and Binds.is(i, "Message") then open() end end)
	UIS.InputEnded:Connect(function(i) if wheel and Binds.is(i, "Message") then close(true) end end)
	UIS.WindowFocusReleased:Connect(function() close(false) end)
	RunService.RenderStepped:Connect(function()
		if not wheel then return end
		if busy() then close(false); return end
		local v, m = cam.ViewportSize, UIS:GetMouseLocation()
		local dx, dy = m.X - v.X / 2, m.Y - v.Y / 2
		chosen = nil
		if math.sqrt(dx * dx + dy * dy) > v.Y * 0.06 then chosen = math.floor(math.atan2(dx, -dy) / (math.pi * 2) * #U.Messages + 0.5) % #U.Messages + 1 end
		for i, f in ipairs(options) do
			local on = i == chosen
			f.BackgroundColor3 = on and WHITE or DARK; f.BackgroundTransparency = on and 0.05 or 0.3
			f:FindFirstChildOfClass("TextLabel").TextColor3 = on and DARK or WHITE
		end
	end)
	UIS.InputBegan:Connect(function(i, gp)
		if not gp and not _G.MechMenuOpen and Binds.is(i, "DropDefuser") and plr:GetAttribute("HasDefuser") then remotes.MatchPick:FireServer("Drop") end
	end)
end

-- ===== operator bans =====
do
	local gui, page = screen("OperatorBans", 44)
	gui.Enabled = false
	local back = box(page, UDim2.new(), 0, 0, Color3.fromRGB(20, 26, 44)); back.Size = UDim2.fromScale(1, 1); back.ZIndex = -2; back.Active = true
	do local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(Color3.fromRGB(150, 160, 190), Color3.fromRGB(70, 78, 100)); g.Parent = back end
	local body = box(page, UDim2.new(), 0, 0, WHITE, 1); body.Size = UDim2.fromScale(1, 1)
	local clock
	local function wanted() return MS:GetAttribute("Mode") == "Match" and MS:GetAttribute("Phase") == "Ban" and plr:GetAttribute("MatchRole") ~= nil and not _G.MainMenuOpen end
	local function draw()
		body:ClearAllChildren(); clock = nil
		if not gui.Enabled then return end
		local role = plr:GetAttribute("MatchRole")
		local other = role == "Attack" and "Defense" or "Attack"
		local done = MS:GetAttribute("NewBans")
		text(body, "OPERATOR BANS", 64, UDim2.new(0.5, -500, 0, 90), 1000, 76, WHITE, FN)
		clock = text(body, "", 48, UDim2.new(0.5, -100, 0, 30), 200, 60, WHITE, FN)
		text(body, done and "Out until the teams change sides" or "Vote for one of the other team's operators. Whoever gets most votes can't be played until the teams change sides.", 22, UDim2.new(0.5, -600, 0, 168), 1200, 30, WHITE, FB)
		local list = {}
		if done then for _, id in ipairs(string.split(done, ",")) do if L.ById[id] then table.insert(list, L.ById[id]) end end
		else for _, o in ipairs(L.Operators[other]) do if o.Ability then table.insert(list, o) end end end
		local size = 190
		local wide = done and #list or math.min(5, #list)
		for i, o in ipairs(list) do
			local row, col = (i - 1) // wide, (i - 1) % wide
			local inRow = math.min(wide, #list - row * wide)
			local out = not done and L.Banned(o.Id)
			local mine = plr:GetAttribute("PickBan") == o.Id
			local b = box(body, UDim2.new(0.5, (col - inRow / 2) * (size + 34) + 17, 0, 240 + row * (size + 84)), size, size, mine and RED or DARK, 0, "TextButton")
			local line = Instance.new("UIStroke"); line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; line.Color = mine and RED or WHITE; line.Thickness = mine and 6 or 2; line.Transparency = mine and 0 or 0.7; line.Parent = b
			Icons.Put(b, o, 0, 0, size)
			text(b, o.Name, 24, UDim2.fromOffset(-17, size + 8), size + 34, 30, WHITE, FN)
			if out or done then
				local veil = box(b, UDim2.new(), size, size, DARK, done and 0.55 or 0.3); veil.ZIndex = 4
				for _, turn in ipairs({45, -45}) do local x = box(b, UDim2.fromScale(0.5, 0.5), size * 0.8, 12, RED); x.AnchorPoint = Vector2.new(0.5, 0.5); x.Rotation = turn; x.ZIndex = 5 end
			else
				local n = 0
				for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("HUDTeam") == plr:GetAttribute("HUDTeam") and p:GetAttribute("PickBan") == o.Id then n += 1 end end
				for k = 1, n do local d = corner(box(b, UDim2.fromOffset(8 + (k - 1) * 20, 8), 14, 14, RED)); d.ZIndex = 4 end
				b.MouseEnter:Connect(function() line.Transparency = 0 end); b.MouseLeave:Connect(function() line.Transparency = mine and 0 or 0.7 end)
				b.Activated:Connect(function() remotes.MatchPick:FireServer("Ban", o.Id) end)
			end
		end
		if not done then
			local rows = math.ceil(#list / wide)
			local none = plr:GetAttribute("PickBan") == "None"
			local b = corner(box(body, UDim2.new(0.5, -120, 0, 250 + rows * (size + 84)), 240, 54, none and WHITE or DARK, none and 0 or 0.3, "TextButton"), 4)
			text(b, "NO BAN", 24, UDim2.new(), 240, 54, none and DARK or WHITE, FN)
			b.Activated:Connect(function() remotes.MatchPick:FireServer("Ban", "None") end)
		end
	end
	local function refresh()
		local on = wanted()
		if on ~= gui.Enabled then
			gui.Enabled = on
			if on then _G.MechMenuOpen = true
			elseif not _G.TestMenuOpen and not _G.MainMenuOpen and not _G.CamsOpen then _G.MechMenuOpen = false end
		end
		draw()
	end
	for _, a in ipairs({"Phase", "Mode", "NewBans"}) do MS:GetAttributeChangedSignal(a):Connect(refresh) end
	plr:GetAttributeChangedSignal("MatchRole"):Connect(refresh)
	local function watch(p) p:GetAttributeChangedSignal("PickBan"):Connect(function() if gui.Enabled then draw() end end) end
	Players.PlayerAdded:Connect(watch)
	for _, p in ipairs(Players:GetPlayers()) do watch(p) end
	RunService.Heartbeat:Connect(function()
		if gui.Enabled ~= wanted() then refresh() end
		if gui.Enabled then
			_G.MechMenuOpen = true
			if clock then clock.Text = MS:GetAttribute("NewBans") and "" or tostring(math.ceil(MS:GetAttribute("TimeLeft") or 0)) end
		end
	end)
	refresh()
end

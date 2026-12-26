-- A custom game's lobby on the main menu: two teams, the spectators, the settings and the host's buttons (MainMenu shows it while
-- ReplicatedStorage.LobbyState is Active). Draws what the server says and sends what's clicked (LobbyServer); the server decides.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Modes = require(RS:WaitForChild("Modes"))
local plr = Players.LocalPlayer
local M = {}

local BLUE, ORANGE = Color3.fromRGB(90, 160, 235), Color3.fromRGB(240, 140, 60)
local SIDES = {Blue = {"BLUE TEAM", BLUE, "Move to blue"}, Orange = {"ORANGE TEAM", ORANGE, "Move to orange"}, Spec = {"SPECTATORS", Color3.fromRGB(170, 176, 188), "Move to spectators"}}

-- ui: MainMenu's drawing helpers {text, box, outline, WHITE, SOFT, NIGHT, LAMP, INK, EDGE, FB, FS, FR, SIDE, BAR, invite(data)}
function M.New(ui, parent)
	local text, box, outline = ui.text, ui.box, ui.outline
	local state = RS:WaitForChild("LobbyState")
	local remote = RS:WaitForChild("MechRemotes"):WaitForChild("Lobby")
	local page = box(parent, "Frame", UDim2.new(), UDim2.fromScale(1, 1), nil, 1); page.Visible = false
	local body = box(page, "Frame", UDim2.new(), UDim2.fromScale(1, 1), nil, 1)
	local chosen -- the player whose little menu is out (host only)
	local TOP = ui.BAR + 24

	local function button(x, y, w, h, str, size, main, fn, on)
		local b = box(on or body, "TextButton", UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), main and ui.LAMP or ui.NIGHT, main and 0 or 0.1)
		b.Text = str; b.TextSize = size; b.FontFace = main and ui.FB or ui.FS; b.TextColor3 = main and ui.INK or ui.WHITE
		local line = outline(b, main and ui.LAMP or ui.EDGE, 2)
		b.MouseEnter:Connect(function() line.Color = ui.LAMP; if main then b.BackgroundColor3 = Color3.fromRGB(255, 205, 128) end end)
		b.MouseLeave:Connect(function() line.Color = main and ui.LAMP or ui.EDGE; if main then b.BackgroundColor3 = ui.LAMP end end)
		b.MouseButton1Click:Connect(fn)
		return b
	end
	local function cut(t, w) t.AutomaticSize = Enum.AutomaticSize.None; t.Size = UDim2.fromOffset(w, t.Size.Y.Offset); t.TextTruncate = Enum.TextTruncate.AtEnd; return t end

	local function draw()
		body:ClearAllChildren()
		if not page.Visible or not state:GetAttribute("Active") then return end
		local host = state:GetAttribute("Host") == plr.UserId
		local phase = state:GetAttribute("Phase")
		local rest = phase == "Lobby"
		local wide = workspace.CurrentCamera.ViewportSize.X / math.max(ui.scale.Scale, 0.01)
		local left = ui.SIDE

		text(body, "Custom Game", 54, ui.FB, ui.WHITE, UDim2.fromOffset(left, TOP))
		local code = state:GetAttribute("Code") or ""
		text(body, "Lobby code", 21, ui.FR, ui.SOFT, UDim2.fromOffset(left + 390, TOP + 6)); text(body, code, 38, ui.FB, ui.LAMP, UDim2.fromOffset(left + 390, TOP + 28))
		local n = #Players:GetPlayers()
		text(body, n .. " of " .. Modes.LOBBY_SIZE .. " players" .. (state:GetAttribute("Last") and "   \u{00B7}   Last match: " .. state:GetAttribute("Last") or ""), 23, ui.FR, ui.SOFT, UDim2.fromOffset(left, TOP + 66))

		-- teams
		local by = {Blue = {}, Orange = {}, Spec = {}}
		for _, p in ipairs(Players:GetPlayers()) do local s = by[p:GetAttribute("LobbyTeam")]; if s then table.insert(s, p) end end
		for _, l in pairs(by) do table.sort(l, function(a, b) return a.UserId < b.UserId end) end
		local function row(p, x, y, w, h)
			local me = p == plr
			local f = box(body, host and not me and "TextButton" or "Frame", UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), me and Color3.fromRGB(44, 50, 68) or ui.NIGHT, 0.12)
			local s = outline(f, chosen == p and ui.LAMP or ui.EDGE, chosen == p and 2 or 1)
			local face = box(f, "ImageLabel", UDim2.fromOffset(5, 5), UDim2.fromOffset(h - 10, h - 10), ui.EDGE, 0.4)
			face.Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=150&h=150"
			cut(text(f, p.DisplayName, h > 50 and 25 or 21, ui.FS, ui.WHITE, UDim2.fromOffset(h + 8, h / 2 - (h > 50 and 14 or 12))), w - h - 150)
			local tag = state:GetAttribute("Host") == p.UserId and "HOST" or phase == "Loading" and p:GetAttribute("MapReady") ~= state:GetAttribute("Set_Map") and "LOADING" or nil
			if tag then local t = text(f, tag, 17, ui.FB, ui.LAMP, UDim2.new(1, -16, 0.5, -10)); t.AnchorPoint = Vector2.new(1, 0) end
			if host and not me then
				f.MouseEnter:Connect(function() s.Color = ui.LAMP end); f.MouseLeave:Connect(function() s.Color = chosen == p and ui.LAMP or ui.EDGE end)
				f.MouseButton1Click:Connect(function() chosen = chosen ~= p and p or nil; draw() end)
			end
		end
		local W, y0 = 420, TOP + 116
		local mine = plr:GetAttribute("LobbyTeam")
		local function head(side, x, y, w, room)
			local d = SIDES[side]
			box(body, "Frame", UDim2.fromOffset(x, y), UDim2.fromOffset(w, 5), d[2])
			text(body, d[1], 26, ui.FB, d[2], UDim2.fromOffset(x, y + 14)); text(body, #by[side] .. (room and " / " .. room or ""), 22, ui.FR, ui.SOFT, UDim2.fromOffset(x + 210, y + 16))
			if rest and mine ~= side and not (room and #by[side] >= room) then button(x + w - 130, y + 11, 130, 36, side == "Spec" and "Watch" or "Join", 21, false, function() remote:FireServer("Team", side) end) end
		end
		for i, side in ipairs({"Blue", "Orange"}) do
			local x = left + (i - 1) * (W + 20)
			head(side, x, y0, W, Modes.TEAM_SIZE)
			for k = 1, Modes.TEAM_SIZE do
				local y = y0 + 56 + (k - 1) * 64
				local p = by[side][k]
				if p then row(p, x, y, W, 58) else
					local f = box(body, "Frame", UDim2.fromOffset(x, y), UDim2.fromOffset(W, 58), ui.NIGHT, 0.55); outline(f, ui.EDGE, 1).Transparency = 0.5
					text(f, "Open", 21, ui.FR, ui.SOFT, UDim2.fromOffset(66, 17)).TextTransparency = 0.4
				end
			end
		end
		local ys = y0 + 56 + Modes.TEAM_SIZE * 64 + 20
		head("Spec", left, ys, W * 2 + 20)
		if #by.Spec == 0 then text(body, "Nobody's watching", 21, ui.FR, ui.SOFT, UDim2.fromOffset(left, ys + 58)).TextTransparency = 0.4 end
		for i, p in ipairs(by.Spec) do row(p, left + ((i - 1) % 2) * (W + 20), ys + 56 + ((i - 1) // 2) * 48, W, 44) end

		-- the settings
		local sx, sw = math.max(left + W * 2 + 60, wide - ui.SIDE - 640), 640
		box(body, "Frame", UDim2.fromOffset(sx, y0), UDim2.fromOffset(sw, 5), ui.WHITE, 0.4)
		text(body, "MATCH SETTINGS", 26, ui.FB, ui.WHITE, UDim2.fromOffset(sx, y0 + 14))
		if not host then local t = text(body, "The host decides", 21, ui.FR, ui.SOFT, UDim2.fromOffset(sx + sw, y0 + 17)); t.AnchorPoint = Vector2.new(1, 0) end
		for i, s in ipairs(Modes.SETTINGS) do
			local key, y = s[1], y0 + 56 + (i - 1) * 42
			local f = box(body, "Frame", UDim2.fromOffset(sx, y), UDim2.fromOffset(sw, 39), ui.NIGHT, 0.2)
			text(f, s[2], 21, ui.FR, ui.SOFT, UDim2.fromOffset(14, 7))
			local value = state:GetAttribute("Set_" .. key)
			local v = text(f, Modes.label(key, value), 21, ui.FS, value ~= s[5] and ui.LAMP or ui.WHITE, UDim2.fromOffset(sw - 180, 7)); v.AnchorPoint = Vector2.new(0.5, 0)
			if host and rest then
				for _, d in ipairs({{-1, sw - 352, "<"}, {1, sw - 38, ">"}}) do
					button(d[2], 3, 32, 33, d[3], 22, false, function() remote:FireServer("Set", key, Modes.step(key, value, d[1])) end, f)
				end
			end
		end

		-- the bottom row
		local yb = 1080 - 92
		if host and rest then
			button(sx, yb, sw, 66, "Start match", 36, true, function() remote:FireServer("Start") end)
			button(left, yb, 220, 66, "Shuffle teams", 25, false, function() remote:FireServer("Shuffle") end)
		else
			local load = plr:GetAttribute("MapLoad")
			local str = phase == "Loading" and (load and "Loading the map  " .. math.floor(load * 100) .. "%" or "Waiting for everyone to load") or phase == "Match" and "Match in progress" or "Waiting for the host to start"
			local f = box(body, "Frame", UDim2.fromOffset(sx, yb), UDim2.fromOffset(sw, 66), ui.NIGHT, 0.2); outline(f, ui.EDGE, 2)
			local t = text(f, str, 28, ui.FS, ui.WHITE, UDim2.new(0.5, 0, 0, 16)); t.AnchorPoint = Vector2.new(0.5, 0)
		end
		button(left + 480, yb, 220, 66, "Invite friends", 25, false, function() ui.invite("lobby:" .. code) end)
		button(left + 240, yb, 220, 66, "Leave lobby", 25, false, function() remote:FireServer("Leave") end)

		-- what a host can do with somebody
		if chosen and (not host or chosen.Parent ~= Players) then chosen = nil end
		if chosen then
			local acts = {}
			if rest then for _, side in ipairs({"Blue", "Orange", "Spec"}) do if chosen:GetAttribute("LobbyTeam") ~= side then table.insert(acts, {SIDES[side][3], "Move", side}) end end end
			table.insert(acts, {"Make host", "Host"}); table.insert(acts, {"Remove from lobby", "Kick"})
			local f = box(body, "Frame", UDim2.fromOffset(left + W + 10 - 190, y0 + 90), UDim2.fromOffset(380, 66 + #acts * 58), ui.NIGHT); f.ZIndex = 5; outline(f, ui.LAMP, 2); f.Active = true
			cut(text(f, chosen.DisplayName, 27, ui.FB, ui.WHITE, UDim2.fromOffset(20, 15)), 290)
			button(334, 12, 34, 34, "X", 20, false, function() chosen = nil; draw() end, f)
			for i, a in ipairs(acts) do
				local who = chosen
				button(16, 60 + (i - 1) * 58, 348, 48, a[1], 23, false, function() chosen = nil; remote:FireServer(a[2], who.UserId, a[3]); draw() end, f)
			end
		end
	end

	local waiting = false
	local function soon() -- several changes at once: one drawing
		if waiting or not page.Visible then return end
		waiting = true
		task.defer(function() waiting = false; draw() end)
	end
	state.AttributeChanged:Connect(soon)
	local SHOWN = {LobbyTeam = true, MapReady = true, MapLoad = true}
	local function hook(p) p.AttributeChanged:Connect(function(a) if SHOWN[a] then soon() end end); soon() end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	Players.PlayerRemoving:Connect(function(p) if chosen == p then chosen = nil end; task.defer(soon) end)
	ui.scale:GetPropertyChangedSignal("Scale"):Connect(soon)

	return {show = function(on) page.Visible = on; chosen = nil; if on then draw() else body:ClearAllChildren() end end}
end

return M

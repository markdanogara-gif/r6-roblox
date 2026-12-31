-- The match loading screen, shown once you're READY: your team standing in the smoke with their operator, name and what they're
-- still doing, both teams' emblems, the score and the clock on top. Same for attackers and defenders. TestMenu fills it in.
--   local s = Lineup.New(parent, {edit = function, settings = function})
--   s.Show(on); s.Set(state); s.Clock(seconds); s.edit = the CHANGE YOUR LOADOUT button
-- state = {team = "Blue" / "Orange", side = "Attack" / "Defense", round, own, other = scores, foes = {true if ready, ...}, places = players per team,
--   mates = {{key, op = operator id or nil, gun, kit, name, status, self}, ...}}
local RS = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Guns = RS:WaitForChild("Guns")
local Skin = require(Guns:WaitForChild("Skin"))
local Operator = require(Guns:WaitForChild("Operator"))
local Loadouts = require(RS:WaitForChild("Loadouts"))
local Icons = require(RS:WaitForChild("OperatorIcons"))
local Binds = require(RS:WaitForChild("Binds"))
local M = {}
local rgb, V, CF, ANG = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local WHITE, DARK, DIM = rgb(245, 245, 242), rgb(12, 15, 21), rgb(200, 208, 216)
M.TEAM = {Blue = rgb(24, 128, 232), Orange = rgb(238, 98, 20)}
local FN = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.SemiBold)
local FB, FM = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold), Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local LEFT, MID, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

-- ===== pictures: the sky, and smoke whose brightness becomes how thick it is =====
local pictures, asked = {}, false
local waiting = {}
local function onPicture(label, name)
	if pictures[name] then label.ImageContent = pictures[name] else table.insert(waiting, {label, name}) end
end
local function make(name)
	local t = os.clock()
	local function rest() if os.clock() - t > 0.004 then task.wait(); t = os.clock() end end
	local w, h, px = require(RS:WaitForChild("Jpeg")).Decode(require(RS:WaitForChild("LineupPicture"))[name], rest)
	if name == "Smoke" then
		for i = 0, w * h - 1 do
			local a = buffer.readu8(px, i * 4)
			buffer.writeu32(px, i * 4, bit32.bor(0x00FFFFFF, bit32.lshift(a, 24))) -- white, and only as solid as it was bright
			if i % 4096 == 0 then rest() end
		end
	end
	local img = AssetService:CreateEditableImage({Size = Vector2.new(w, h)})
	if not img then error("no image memory left") end
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), px)
	local content = Content.fromObject(img)
	local ok, result, packed = pcall(function() return AssetService:CreateDataModelContentAsync(content) end)
	if ok and result == Enum.CreateContentResult.Success then img:Destroy(); content = packed end -- a finished copy leaves the memory to the guns
	pictures[name] = content
	for _, e in ipairs(waiting) do if e[2] == name and e[1].Parent then e[1].ImageContent = content end end
end
function M.Preload() -- while loadouts are picked, so it's there when it's needed
	if asked then return end
	asked = true
	task.spawn(function()
		for _, name in ipairs({"Sky", "Smoke"}) do
			local ok, err = pcall(make, name)
			if not ok then warn("Lineup: no picture " .. name .. ": " .. tostring(err)) end -- the plain gradient stays
		end
	end)
end

-- ===== how the five stand, left to right: gun = where it's held from the chest, free = the left hand when it's off the gun =====
local POSES = {
	{turn = -0.16, carry = CF(0.30, 0.36, -0.98) * ANG(-0.62, 0.95, 0.30)}, -- gun low across the body
	{turn = 0.20, carry = CF(0.62, 0.30, -0.80) * ANG(1.12, 0.10, -0.12), free = CF(-0.62, -0.38, -0.46) * ANG(-0.4, -0.9, 0.3)}, -- barrel up, thumb in the belt
	{turn = 0.0, salute = true},
	{turn = -0.10, carry = CF(0.28, 0.50, -0.92) * ANG(-0.35, 1.18, 0.12)}, -- flat across the chest
	{turn = -0.22, carry = CF(0.62, 0.78, -0.72) * ANG(2.35, 0.25, 0.0), free = CF(-0.74, -0.42, -0.30) * ANG(-0.6, -0.6, 0.2)}, -- over the shoulder
}
M.POSES = POSES
local SALUTE = {[1] = CF(0.34, 2.02, -0.52) * ANG(0.9, 1.15, 0.35), [-1] = CF(-0.98, -0.72, -0.10) * ANG(math.rad(-80), 0, 0)} -- from the chest
function M.Stand(o, n, t) -- poses figure o as number n, t seconds in: he breathes
	Operator.Kit(o, o.op) -- (his kit may still be on its way)
	if o.gunId then Operator.SetGun(o, o.gunId, o.kit) end -- (so may the gun: a plain stand-in till then)
	local p = POSES[(n - 1) % #POSES + 1]
	local breath = math.sin(t * 1.5 + n * 1.7)
	local s = {move = Vector3.zero, phase = 0, aim = -0.05 + 0.012 * breath, lean = 0.02 * math.sin(t * 0.55 + n)}
	if p.salute then
		local chest = o.joints and o.joints.chest or CF(0, 4.2, 0)
		s.held = {[1] = chest * SALUTE[1], [-1] = chest * SALUTE[-1]}
	else s.carry = p.carry * CF(0, 0.012 * breath, 0); s.free = p.free end
	Operator.Pose(o, ANG(0, p.turn, 0), s)
	if p.salute and not o.saluted then o.saluted = true; M.Stand(o, n, t) end -- (now the chest is known)
end
local LOOK = {Attack = "Attacker", Defense = "Defender"}
M.CAMERA = CFrame.lookAt(V(-0.9, 3.35, -15.2), V(0, 2.92, 0))
M.FOV = 24
function M.Figure(parent, n, side, op, gun, kit) -- nil until the meshes are ready
	if POSES[(n - 1) % #POSES + 1].salute then gun = nil end
	local o = Operator.New(LOOK[side], parent, gun, kit)
	if o then o.op = op; M.Stand(o, n, 0) end
	return o
end

function M.New(parent, on)
	local screen = {}
	local function box(p, x, y, w, h, color, tr, class)
		local f = Instance.new(class or "Frame")
		f.BorderSizePixel = 0; f.Position = UDim2.fromOffset(x, y); f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = color or WHITE; f.BackgroundTransparency = tr or 0
		if class == "TextButton" then f.Text = ""; f.Selectable = false; f.AutoButtonColor = false end
		f.Parent = p
		return f
	end
	local function text(p, str, size, x, y, w, h, color, font, align)
		local t = box(p, x, y, w, h, WHITE, 1, "TextLabel")
		t.Text = str; t.TextSize = size; t.TextColor3 = color or WHITE; t.FontFace = font or FB
		t.TextXAlignment = align or LEFT; t.TextYAlignment = Enum.TextYAlignment.Center
		return t
	end
	local function stroke(f, color, th, tr) local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = th; s.Transparency = tr or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = f; return s end
	local function fade(f, a, b, rot, seq) -- how see-through it is from one end to the other
		local g = Instance.new("UIGradient"); g.Rotation = rot or 0; g.Transparency = seq or NumberSequence.new(a, b); g.Parent = f; return g
	end

	local stage = Instance.new("Frame"); stage.Name = "Lineup"; stage.Size = UDim2.fromScale(1, 1); stage.BorderSizePixel = 0
	stage.BackgroundColor3 = rgb(40, 50, 66); stage.Visible = false; stage.ClipsDescendants = true; stage.ZIndex = 5; stage.Active = true; stage.Parent = parent
	local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(rgb(120, 126, 140), rgb(255, 255, 255)); g.Parent = stage -- until the picture's there
	local function image(name, z, tr, class)
		local i = Instance.new("ImageLabel"); i.BackgroundTransparency = 1; i.BorderSizePixel = 0; i.ImageTransparency = tr or 0; i.ZIndex = z; i.Name = name; i.Parent = stage
		onPicture(i, name); return i
	end
	local sky = image("Sky", 1); sky.AnchorPoint = Vector2.new(0.5, 0.5); sky.Position = UDim2.fromScale(0.5, 0.5); sky.Size = UDim2.fromScale(1, 1); sky.ScaleType = Enum.ScaleType.Crop
	-- smoke in layers that drift at their own speed, each drawn twice side by side so it never runs out: {height from, to, wide, speed, see-through, z}
	local layers = {}
	for i, d in ipairs({{0.02, 0.86, 1.5, 0.010, 0.62, 2}, {0.30, 1.02, 1.1, -0.017, 0.60, 2}, {0.60, 1.10, 1.3, 0.026, 0.72, 6}}) do
		local pair = {}
		for k = 1, 2 do
			local s = image("Smoke", d[6], d[5]); s.Size = UDim2.fromScale(d[3], d[2] - d[1]); s.ImageColor3 = i == 2 and rgb(168, 198, 220) or rgb(140, 160, 184)
			pair[k] = s
		end
		layers[i] = {pair = pair, d = d}
	end
	local function drift(t)
		for i, l in ipairs(layers) do
			local d = l.d
			local x = (t * d[4] + i * 0.37) % d[3]
			l.pair[1].Position = UDim2.fromScale(x - d[3], d[1]); l.pair[2].Position = UDim2.fromScale(x, d[1])
		end
	end
	drift(0)
	-- a low glow in the team's colour where the floor begins
	local glow = {}
	for i, d in ipairs({{0.80, 0.105, 1, 0.52}, {0.905, 0.095, 0.62, 1}}) do
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.Position = UDim2.fromScale(0, d[1]); f.Size = UDim2.fromScale(1, d[2]); f.ZIndex = 3; f.Parent = stage
		fade(f, d[3], d[4], 90); glow[i] = f
	end

	-- everything else: 1080p design pixels
	local root = Instance.new("Frame"); root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0.5); root.Position = UDim2.fromScale(0.5, 0.5); root.ZIndex = 5; root.Parent = stage
	local over = Instance.new("Frame"); over.BackgroundTransparency = 1; over.AnchorPoint = Vector2.new(0.5, 0.5); over.Position = UDim2.fromScale(0.5, 0.5); over.ZIndex = 7; over.Parent = stage -- in front of the last smoke
	local cam = workspace.CurrentCamera
	local s1, s2 = Instance.new("UIScale"), Instance.new("UIScale"); s1.Parent = root; s2.Parent = over
	local function resize()
		local v = cam.ViewportSize
		local k = math.min(math.max(v.Y, 1) / 1080, math.max(v.X, 1) / 1760)
		s1.Scale = k; s2.Scale = k
		root.Size = UDim2.fromOffset(v.X / k, v.Y / k); over.Size = root.Size
	end
	resize(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)

	-- top: score and clock in the middle, the emblems either side
	local top = box(over, 0, 0, 1200, 130, WHITE, 1); top.AnchorPoint = Vector2.new(0.5, 0); top.Position = UDim2.new(0.5, 0, 0, 64)
	local ownBox, foeBox = box(top, 418, 4, 112, 54), box(top, 670, 4, 112, 54)
	fade(ownBox, 0, 0, 0, NumberSequence.new({NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(0.4, 0), NumberSequenceKeypoint.new(1, 0)}))
	fade(foeBox, 0, 0, 0, NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0), NumberSequenceKeypoint.new(1, 0.65)}))
	local ownScore, foeScore = text(ownBox, "0", 46, 0, 0, 112, 54, WHITE, FN, MID), text(foeBox, "0", 46, 0, 0, 112, 54, WHITE, FN, MID)
	local ownRole, foeRole = text(top, "", 20, 418, 62, 112, 24, WHITE, FB, MID), text(top, "", 20, 670, 62, 112, 24, WHITE, FB, MID)
	local clock, round = text(top, "0:00", 42, 530, 0, 140, 46, WHITE, FN, MID), text(top, "ROUND 1", 18, 530, 44, 140, 22, WHITE, FB, MID)
	local ownIcons, foeIcons = box(top, 100, 0, 300, 60, WHITE, 1), box(top, 800, 0, 300, 60, WHITE, 1)
	local ownCount, foeCount = text(top, "", 18, 100, 62, 296, 24, DIM, FB, RIGHT), text(top, "", 18, 806, 62, 296, 24, DIM, FB, LEFT)
	-- change your loadout: a button with an arrow's point on its left
	local edit = box(over, 104, 226, 292, 48, DARK, 0.45, "TextButton"); local editLine = stroke(edit, WHITE, 2, 0.1)
	local editText = text(edit, "<   CHANGE YOUR LOADOUT", 23, 0, 0, 292, 48, WHITE, FN, MID)
	edit.MouseEnter:Connect(function() edit.BackgroundColor3 = WHITE; edit.BackgroundTransparency = 0; editText.TextColor3 = DARK end)
	edit.MouseLeave:Connect(function() edit.BackgroundColor3 = DARK; edit.BackgroundTransparency = 0.45; editText.TextColor3 = WHITE end)
	edit.Activated:Connect(on.edit)
	screen.edit = edit
	local teamName = text(over, "", 44, 104, 282, 500, 54, WHITE, FN)
	-- settings
	local gear = box(over, 0, 0, 70, 70, DARK, 0.35, "TextButton"); gear.AnchorPoint = Vector2.new(1, 0); gear.Position = UDim2.new(1, -56, 0, 56); stroke(gear, WHITE, 2, 0.1)
	local function round2(f) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f; return f end
	for i = 0, 3 do local t = box(gear, 31, 17, 8, 36, WHITE); t.Rotation = i * 45 end
	round2(box(gear, 21, 21, 28, 28, WHITE)); round2(box(gear, 29, 29, 12, 12, DARK))
	gear.Activated:Connect(on.settings)
	local key = round2(box(over, 0, 0, 26, 26, WHITE)); key.AnchorPoint = Vector2.new(0.5, 0.5); key.Position = UDim2.new(1, -126, 0, 122); text(key, "", 16, 0, 0, 26, 26, DARK, FB, MID).Name = "Key"

	-- ===== the team =====
	local STEP = 356
	local columns = {} -- one for each place; whoever stands in it can change
	local function column(i)
		local c = {n = i}
		c.view = Instance.new("ViewportFrame"); c.view.BackgroundTransparency = 1; c.view.Size = UDim2.fromOffset(620, 760); c.view.AnchorPoint = Vector2.new(0.5, 1); c.view.Parent = root
		c.view.Ambient = rgb(104, 114, 132); c.view.LightColor = rgb(226, 236, 250); c.view.LightDirection = V(0.75, -0.9, 0.75)
		local eye = Instance.new("Camera"); eye.FieldOfView = M.FOV; eye.CFrame = M.CAMERA; eye.Parent = c.view; c.view.CurrentCamera = eye
		c.shadow = box(root, 0, 0, 300, 26, Color3.new(0, 0, 0), 0.45); c.shadow.AnchorPoint = Vector2.new(0.5, 0.5); c.shadow.ZIndex = 0; round2(c.shadow)
		c.tag = box(over, 0, 0, 340, 96, WHITE, 1); c.tag.AnchorPoint = Vector2.new(0.5, 0)
		c.icon = box(c.tag, 0, 4, 84, 84, DARK)
		c.line = stroke(c.icon, WHITE, 3)
		c.name = text(c.tag, "", 40, 98, -4, 244, 44, WHITE, FN); c.status = text(c.tag, "", 21, 98, 40, 244, 24, DIM, FM); c.who = text(c.tag, "", 19, 98, 64, 244, 24, WHITE, FB)
		for _, t in ipairs({c.name, c.status, c.who}) do t.TextStrokeTransparency = 0.55; t.TextStrokeColor3 = Color3.new(0, 0, 0); t.TextTruncate = Enum.TextTruncate.AtEnd end
		columns[i] = c
		return c
	end
	local function draw(c) -- his figure, again when his operator, gun or place changes, or when a mesh arrives
		if c.o then Operator.Remove(c.o); c.o = nil end
		local m = c.mate
		if not m then return end
		c.o = M.Figure(c.view, c.n, screen.side, m.op, m.gun or "Ridgeback", m.kit)
		c.view.ImageColor3 = m.op and WHITE or rgb(26, 32, 42) -- nobody chosen yet: only an outline in the smoke
	end
	local listening = {}
	local function listen(name)
		if not name or listening[name] then return end
		listening[name] = true
		Skin.OnReady(name, function() if stage.Visible then for _, c in ipairs(columns) do if c.mate then draw(c) end end end end)
	end
	local function hourglass(p, k)
		box(p, 10 * k, 7 * k, 20 * k, 3 * k); box(p, 10 * k, 30 * k, 20 * k, 3 * k)
		for i = 0, 3 do box(p, (12 + i * 2) * k, (12 + i * 2) * k, (16 - i * 4) * k, 2 * k); box(p, (18 - i * 2) * k, (21 + i * 2) * k, (4 + i * 4) * k, 2 * k) end
	end
	function screen.Set(state)
		local sideChanged = screen.side ~= state.side
		screen.side = state.side
		local own, foe = M.TEAM[state.team], M.TEAM[state.team == "Blue" and "Orange" or "Blue"]
		ownBox.BackgroundColor3 = own; foeBox.BackgroundColor3 = foe; teamName.TextColor3 = own; teamName.Text = string.upper(state.team) .. " TEAM"
		for _, f in ipairs(glow) do f.BackgroundColor3 = own:Lerp(rgb(150, 110, 90), 0.25) end
		ownScore.Text = tostring(state.own); foeScore.Text = tostring(state.other)
		ownRole.Text = state.side == "Attack" and "ATK" or "DEF"; foeRole.Text = state.side == "Attack" and "DEF" or "ATK"
		round.Text = "ROUND " .. state.round
		local n = math.min(#state.mates, 5)
		ownCount.Text = #state.mates .. "/" .. state.places .. " PLAYERS"; foeCount.Text = #state.foes .. "/" .. state.places .. " PLAYERS"
		ownIcons:ClearAllChildren(); foeIcons:ClearAllChildren()
		local x = 296
		for i = n, 1, -1 do -- up to the score from the left; your own one bigger
			local m = state.mates[i]
			local size = m.self and 58 or 42
			x -= size
			local f = box(ownIcons, x, m.self and -2 or 10, size, size, DARK); stroke(f, WHITE, 2, m.self and 0 or 0.45)
			local op = m.op and Loadouts.ById[m.op]
			if op then Icons.Put(f, op, 0, 0, size) else hourglass(f, size / 40) end
			x -= 12
		end
		for i, ready in ipairs(state.foes) do -- who they've picked stays a secret
			if i > 5 then break end
			local f = box(foeIcons, 6 + (i - 1) * 54, 10, 42, 42, foe); stroke(f, WHITE, 2, 0.45)
			if ready then text(f, "?", 32, 0, 0, 42, 42, WHITE, FN, MID) else hourglass(f, 42 / 40) end
		end
		for i = 1, 5 do
			local m = state.mates[i]
			local c = columns[i] or m and column(i)
			if not c then continue end
			c.view.Visible = m ~= nil; c.tag.Visible = m ~= nil; c.shadow.Visible = m ~= nil
			if not m then c.mate = nil; draw(c); continue end
			local at = (i - (n + 1) / 2) * STEP
			c.view.Position = UDim2.new(0.5, at + 24, 1, 6); c.shadow.Position = UDim2.new(0.5, at + 24, 1, -36); c.tag.Position = UDim2.new(0.5, at + 6, 1, -346)
			local op = m.op and Loadouts.ById[m.op]
			c.name.Text = op and op.Name or "CHOOSING"; c.status.Text = m.status; c.who.Text = m.name
			c.status.TextColor3 = m.status == "Ready" and rgb(126, 224, 140) or DIM
			c.who.TextColor3 = m.self and own:Lerp(WHITE, 0.45) or WHITE
			local old = c.mate
			c.mate = m
			if sideChanged or not old or old.key ~= m.key or old.op ~= m.op or old.gun ~= m.gun then
				c.icon:ClearAllChildren(); c.line = stroke(c.icon, WHITE, 3)
				if op then Icons.Put(c.icon, op, 0, 0, 84) else hourglass(c.icon, 2.1) end
				listen(LOOK[state.side]); listen("Hands"); listen(m.gun or "Ridgeback")
				draw(c)
			end
		end
		key.Key.Text = Binds.label("Settings"); key.Visible = #Binds.label("Settings") <= 2
	end
	function screen.Clock(left)
		left = math.max(0, math.ceil(left))
		clock.Text = string.format("%d:%02d", left // 60, left % 60)
		clock.TextColor3 = left < 6 and rgb(255, 214, 90) or WHITE
	end
	local t0, turn, conn = os.clock(), 0, nil
	function screen.Show(up)
		if stage.Visible == up then return end
		stage.Visible = up
		if conn then conn:Disconnect(); conn = nil end
		if not up then
			for _, c in ipairs(columns) do c.mate = nil; draw(c) end -- no figures kept while nobody looks
			return
		end
		M.Preload()
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			drift(t)
			turn = turn % 5 + 1 -- one of them moves each frame
			local c = columns[turn]
			if c and c.o then M.Stand(c.o, c.n, t) end
		end)
	end
	return screen
end
return M

-- Game-wide HUD (layout from Mark's reference screenshot, own art).
-- Designed at 1920x1080 and scaled to the screen height.
-- Reads: ReplicatedStorage.HUD.MatchState (scores, timer, rosters; placeholder data from HUDServer),
-- GunClient state (player attributes AmmoText / FireMode, Guns.Remotes.State),
-- the Humanoid (health), tags HUDObjective / HUDRoom (objective markers, room names),
-- and optional player attributes for gadgets: HUD_Drones, HUD_Pings, HUD_Ability, HUD_AbilityMax,
-- HUD_Gadget, HUD_Special, Stance ("Stand" / "Crouch" / "Prone").
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local HUD = RS:WaitForChild("HUD")
local MS = HUD:WaitForChild("MatchState")
local GunCfg = require(RS:WaitForChild("Guns"):WaitForChild("Config"))
local GunRemotes = RS.Guns:WaitForChild("Remotes")
local Binds = require(RS:WaitForChild("Binds"))
local PPS = game:GetService("ProximityPromptService")

-- ===== palette / fonts =====
local WHITE = Color3.fromRGB(245, 245, 240)
local NAVY = Color3.fromRGB(6, 21, 30)
local BLUE = Color3.fromRGB(43, 100, 138)       -- alive teammate slot
local BLUE_SELF = Color3.fromRGB(54, 142, 203)
local BLUE_DEAD = Color3.fromRGB(30, 47, 57)
local BLUE_TXT = Color3.fromRGB(36, 140, 215)
local CYAN = Color3.fromRGB(27, 252, 226)
local ORANGE = Color3.fromRGB(167, 94, 41)
local ORANGE_TXT = Color3.fromRGB(236, 128, 46)
local ORANGE_DEAD = Color3.fromRGB(58, 42, 31)
local BROWN = Color3.fromRGB(35, 21, 10)
local GOLD = Color3.fromRGB(243, 206, 80)
local OBJ = Color3.fromRGB(226, 236, 40)
local FEED_O = Color3.fromRGB(238, 132, 52)
local FEED_B = Color3.fromRGB(30, 134, 214)
local PANEL = Color3.fromRGB(224, 225, 218)
local DARK = Color3.fromRGB(16, 16, 16)
local FAM = "rbxasset://fonts/families/BuilderSans.json"
local FB = Font.new(FAM, Enum.FontWeight.Bold)
local FX = Font.new(FAM, Enum.FontWeight.ExtraBold)
local FM = Font.new(FAM, Enum.FontWeight.Medium)
-- condensed numerals (health, ammo, timer) like the reference
local OSW = "rbxasset://fonts/families/Oswald.json"
local FN = Font.new(OSW, Enum.FontWeight.Regular)
local FNB = Font.new(OSW, Enum.FontWeight.Bold)
local RED = Color3.fromRGB(226, 40, 44)

-- ===== root, scaled from 1080p =====
local gui = Instance.new("ScreenGui")
gui.Name = "GameHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 2
gui.Parent = plr:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Name = "Root"; root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5); root.Parent = gui
local uiScale = Instance.new("UIScale"); uiScale.Parent = root
local function resize()
	local v = cam.ViewportSize
	local s = math.max(v.Y, 1) / 1080
	uiScale.Scale = s
	root.Size = UDim2.fromOffset(v.X / s, v.Y / s)
end
resize()
cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)

-- ===== helpers =====
local function box(parent, pos, size, color, tr, name)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0; f.Position = pos; f.Size = size
	f.BackgroundColor3 = color or WHITE; f.BackgroundTransparency = tr or 0
	if name then f.Name = name end
	f.Parent = parent
	return f
end
local function corner(f, r) local c = Instance.new("UICorner"); c.CornerRadius = r or UDim.new(1, 0); c.Parent = f; return f end
local function stroke(f, color, th, tr)
	local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = th or 2; s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = f; return s
end
local function text(parent, str, size, color, font, pos, sz, xa, ya)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1; t.Text = str; t.TextSize = size; t.TextColor3 = color or WHITE
	t.FontFace = font or FB; t.Position = pos; t.Size = sz
	t.TextXAlignment = xa or Enum.TextXAlignment.Center; t.TextYAlignment = ya or Enum.TextYAlignment.Center
	t.Parent = parent
	return t
end
-- an icon canvas: children placed in its own pixel space
local function canvas(parent, pos, w, h, anchor)
	local f = box(parent, pos, UDim2.fromOffset(w, h), WHITE, 1)
	f.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
	return f
end
local function rect(c, x, y, w, h, color, rot, round)
	local f = box(c, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), color or WHITE, 0)
	if rot then f.Rotation = rot end
	if round then corner(f, UDim.new(0, round)) end
	return f
end
local function ring(c, x, y, d, color, th)
	local f = box(c, UDim2.fromOffset(x, y), UDim2.fromOffset(d, d), WHITE, 1)
	corner(f); stroke(f, color or WHITE, th or 2)
	return f
end

-- ===== icons (all original, drawn from shapes) =====
local Icons = {}
function Icons.rifle(c, col)      -- 64 x 22
	rect(c, 0, 7, 11, 8, col, nil, 1); rect(c, 10, 5, 28, 8, col); rect(c, 38, 7, 20, 3, col)
	rect(c, 57, 6, 5, 5, col); rect(c, 20, 2, 12, 3, col); rect(c, 26, 12, 6, 10, col, 10); rect(c, 15, 12, 5, 8, col, -12)
end
function Icons.smg(c, col)
	rect(c, 4, 8, 9, 4, col); rect(c, 12, 5, 26, 8, col); rect(c, 38, 7, 12, 3, col)
	rect(c, 24, 13, 5, 9, col); rect(c, 15, 12, 5, 8, col, -12); rect(c, 20, 3, 8, 2, col)
end
function Icons.pistol(c, col)
	rect(c, 18, 4, 28, 7, col, nil, 1); rect(c, 20, 10, 22, 3, col); rect(c, 21, 11, 7, 11, col, -14, 1)
end
Icons.Ridgeback, Icons.Hornet, Icons.Warden = Icons.rifle, Icons.smg, Icons.pistol
function Icons.camera(c)          -- 36 x 24
	rect(c, 0, 3, 24, 18, WHITE, nil, 3)
	local clip = box(c, UDim2.fromOffset(24, 0), UDim2.fromOffset(12, 24), WHITE, 1); clip.ClipsDescendants = true
	local wing = rect(clip, 3, 3, 18, 18, WHITE); wing.Rotation = 45
end
function Icons.pin(c)             -- 24 x 32
	local head = rect(c, 2, 0, 20, 20, WHITE); corner(head)
	local tip = rect(c, 5, 9, 14, 14, WHITE); tip.Rotation = 45
	local hole = rect(c, 8, 6, 8, 8, DARK); corner(hole); hole.ZIndex = 3
end
function Icons.mouse(c, top, bottom) -- 22 x 32
	local b = rect(c, 0, 0, 22, 32, WHITE, nil, 10)
	rect(c, 10, 2, 2, 12, DARK).ZIndex = 2
	rect(c, 0, 14, 22, 2, DARK).ZIndex = 2
	if top then text(c, top, 10, DARK, FB, UDim2.fromOffset(0, 1), UDim2.fromOffset(22, 13)).ZIndex = 3 end
	if bottom then text(c, bottom, 11, DARK, FB, UDim2.fromOffset(0, 16), UDim2.fromOffset(22, 15)).ZIndex = 3 end
	return b
end
function Icons.plates(c)          -- 22 x 22, stacked charges
	for i = 0, 4 do rect(c, 0, i * 4.5, 22, 3, WHITE, nil, 1) end
end
function Icons.reinforce(c)       -- 34 x 30, reinforced wall plate
	for i = 0, 4 do rect(c, 3, 2 + i * 6, 28, 3, WHITE) end
	rect(c, 0, 0, 3, 30, WHITE); rect(c, 31, 0, 3, 30, WHITE)
	rect(c, 15, 0, 4, 30, WHITE)
end
function Icons.shield(c, col)     -- 30 x 36 (defenders)
	local top = rect(c, 2, 0, 26, 20, col, nil, 3)
	local tip = rect(c, 6, 10, 18, 18, col); tip.Rotation = 45
	rect(c, 13, 4, 4, 18, NAVY).ZIndex = 2
end
function Icons.swords(c, col)     -- 40 x 40 (attackers)
	for _, r in ipairs({45, -45}) do
		rect(c, 18, 3, 4, 34, col, r)
		local a = math.rad(r)
		rect(c, 20 - 9 * math.sin(a) - 7, 20 + 9 * math.cos(a) - 2, 14, 4, col, r)
	end
end
function Icons.headshot(c)        -- 24 x 24
	ring(c, 2, 2, 20, WHITE, 2)
	rect(c, 11, 0, 2, 7); rect(c, 11, 17, 2, 7); rect(c, 0, 11, 7, 2); rect(c, 17, 11, 7, 2)
	local d = rect(c, 10, 10, 4, 4); corner(d)
end
function Icons.stance(c, stance)  -- clear silhouettes: standing / crouched / lying flat
	if stance == "Crouch" then
		local head = rect(c, 9, 8, 9, 9, WHITE); corner(head)
		rect(c, 5, 18, 11, 13, WHITE, -18, 3)      -- torso leaning forward
		rect(c, 4, 30, 14, 6, WHITE, nil, 2)       -- thigh, horizontal
		rect(c, 13, 32, 6, 14, WHITE, nil, 2)      -- shin, down to the floor
		rect(c, 1, 38, 6, 8, WHITE, nil, 2)        -- back knee on the ground
	elseif stance == "Prone" then
		local head = rect(c, 0, 33, 9, 9, WHITE); corner(head)
		rect(c, 9, 35, 35, 7, WHITE, nil, 3)
	else
		local head = rect(c, 7, 0, 9, 9, WHITE); corner(head)
		rect(c, 5, 10, 12, 17, WHITE, nil, 3); rect(c, 5, 25, 5, 20, WHITE, nil, 2); rect(c, 12, 25, 5, 20, WHITE, nil, 2)
		rect(c, 13, 11, 9, 4, WHITE)
	end
end
function Icons.Melee(c, col)       -- kill feed icon for melee kills: a blade
	rect(c, 6, 8, 34, 6, col or WHITE, -8, 2)
	rect(c, 38, 4, 14, 9, col or WHITE, -8, 2)
end
function Icons.keycap(c, label, w)  -- white key with the bound key's label (w wide, 26 tall)
	local k = rect(c, 0, 0, w or 26, 26, WHITE, nil, 4)
	local t = text(k, label, #label > 2 and 11 or 16, DARK, FB, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	t.ZIndex = 3
	return k
end
function Icons.frag(c, col)       -- 22 x 30, round grenade with fuse + spoon
	col = col or WHITE
	local b = rect(c, 1, 9, 20, 21, col); corner(b)
	rect(c, 7, 4, 8, 7, col, nil, 1); rect(c, 14, 5, 4, 16, col, 12, 1)
	ring(c, 2, 0, 7, col, 1.5)
end
function Icons.flash(c, col)      -- 18 x 30, can with band + vents
	col = col or WHITE
	rect(c, 2, 6, 14, 24, col, nil, 2)
	rect(c, 2, 14, 14, 3, Color3.fromRGB(90, 160, 90)).ZIndex = 2
	for i = 0, 1 do local v = rect(c, 5 + i * 6, 21, 3, 3, DARK); corner(v); v.ZIndex = 2 end
	rect(c, 6, 2, 6, 5, col, nil, 1); rect(c, 12, 3, 3, 13, col, 8, 1)
end
function Icons.charge(c, col)     -- 30 x 24, folded breach pad
	col = col or WHITE
	rect(c, 0, 4, 30, 18, col, nil, 2)
	for i = 0, 2 do rect(c, 4, 8 + i * 4, 22, 2, DARK).ZIndex = 2 end
	rect(c, 22, 0, 7, 6, col, nil, 1)
end
function Icons.mouseMid(c)        -- 22 x 32, mouse with the middle button / wheel lit
	rect(c, 0, 0, 22, 32, WHITE, nil, 10)
	rect(c, 0, 14, 22, 2, DARK).ZIndex = 2
	rect(c, 8, 2, 6, 11, Color3.fromRGB(240, 200, 60), nil, 3).ZIndex = 3
end
function Icons.ability(c)         -- small device icon for the gadget panel
	local b = rect(c, 4, 2, 14, 22, WHITE, -18, 6)
	rect(c, 8, 0, 6, 6, WHITE, -18, 2)
end

-- operator emblems (placeholder art: each a simple original shape)
local OPS = {
	Anvil = {"square", Color3.fromRGB(205, 210, 214)}, Wren = {"diamond", Color3.fromRGB(190, 220, 200)},
	Lattice = {"grid", Color3.fromRGB(235, 235, 235)}, Ember = {"flame", Color3.fromRGB(240, 170, 120)},
	Halo = {"ring", Color3.fromRGB(240, 244, 236)},
	Volt = {"bolt", Color3.fromRGB(150, 210, 90)}, Mako = {"fin", Color3.fromRGB(245, 245, 245)},
	Spur = {"star", Color3.fromRGB(235, 235, 235)}, Talon = {"claw", Color3.fromRGB(230, 230, 230)},
	Orbit = {"orbit", Color3.fromRGB(225, 232, 240)},
}
local function emblem(c, op, dim)
	local e = OPS[op] or {"square", WHITE}
	local col = e[2]
	local s = e[1]
	if s == "square" then rect(c, 8, 8, 24, 24, col, nil, 4); rect(c, 14, 14, 12, 12, NAVY, nil, 2)
	elseif s == "diamond" then rect(c, 9, 9, 22, 22, col, 45); rect(c, 15, 15, 10, 10, NAVY, 45)
	elseif s == "grid" then for i = 0, 2 do for j = 0, 2 do rect(c, 6 + i * 10, 6 + j * 10, 8, 8, col, nil, 1) end end
	elseif s == "flame" then local a = rect(c, 10, 12, 20, 20, col, 45, 10); rect(c, 16, 6, 8, 14, col, 20, 4)
	elseif s == "ring" then ring(c, 6, 6, 28, col, 4); local d = rect(c, 15, 15, 10, 10, col); corner(d)
	elseif s == "bolt" then rect(c, 16, 3, 7, 18, col, 25); rect(c, 12, 17, 16, 5, col); rect(c, 17, 19, 7, 18, col, 25)
	elseif s == "fin" then rect(c, 4, 22, 32, 8, col, nil, 4); rect(c, 14, 6, 10, 22, col, 25, 3)
	elseif s == "star" then for r = 0, 135, 45 do rect(c, 18, 4, 4, 32, col, r) end
	elseif s == "claw" then for i = 0, 2 do rect(c, 9 + i * 8, 6, 5, 26, col, -15, 2) end
	elseif s == "orbit" then ring(c, 4, 12, 32, col, 3).Size = UDim2.fromOffset(32, 16); local d = rect(c, 14, 14, 12, 12, col); corner(d)
	end
	if dim then
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("Frame") and d.BackgroundColor3 ~= NAVY then d.BackgroundTransparency = math.max(d.BackgroundTransparency, 0.55) end
			if d:IsA("UIStroke") then d.Transparency = 0.55 end
		end
	end
end
local function xMark(c, x, y, col)   -- small X under a dead slot (14 px)
	local a = rect(c, x, y + 6, 16, 3, col or WHITE, 45); local b = rect(c, x, y + 6, 16, 3, col or WHITE, -45)
	return a, b
end

-- ============================================================
-- TOP BAR
-- ============================================================
local top = box(root, UDim2.new(0.5, -960, 0, 0), UDim2.fromOffset(1920, 90), WHITE, 1, "TopBar")
local function clipAt(x, w)
	local c = box(top, UDim2.fromOffset(x, 0), UDim2.fromOffset(w, 72), WHITE, 1)
	c.ClipsDescendants = true
	return c
end
-- left cap (team reinforcements), edge "\" from x 370 (top) to 406 (bottom)
local capL = clipAt(366, 154)
do
	local function slab(leftTop, color)
		-- frame rotated so its left edge runs from (leftTop,0) to (leftTop+36,72) in capL space
		local ang = math.atan2(36, 72)
		local f = box(capL, UDim2.fromOffset(0, 0), UDim2.fromOffset(800, 800), color, 0)
		f.AnchorPoint = Vector2.new(0.5, 0.5); f.Rotation = -math.deg(ang)
		local mx, my = leftTop + 18, 36
		f.Position = UDim2.fromOffset(mx + 400 * math.cos(ang), my - 400 * math.sin(ang))
		return f
	end
	slab(4, BLUE_SELF); slab(9, NAVY); slab(116, BLUE)
end
local reinfIcon = canvas(capL, UDim2.fromOffset(59, 36), 34, 30); Icons.reinforce(reinfIcon)
reinfIcon.ZIndex = 5
local reinfText = text(capL, "10", 40, WHITE, FX, UDim2.fromOffset(84, 6), UDim2.fromOffset(40, 60))

-- blue roster 520..785
local slotsBlue, slotsOrange = {}, {}
for i = 1, 5 do
	local f = box(top, UDim2.fromOffset(520 + (i - 1) * 53, 0), UDim2.fromOffset(53, 72), BLUE_DEAD, 0)
	local line = box(top, UDim2.fromOffset(520 + (i - 1) * 53, 72), UDim2.fromOffset(53, 5), CYAN, 0)
	line.Visible = false
	slotsBlue[i] = {bg = f, line = line}
end
-- blue score 785..900
box(top, UDim2.fromOffset(785, 0), UDim2.fromOffset(115, 72), NAVY, 0)
local roleIconB = canvas(top, UDim2.fromOffset(822, 37), 30, 36)
local blueScore = text(top, "0", 54, BLUE_TXT, FX, UDim2.fromOffset(840, 4), UDim2.fromOffset(52, 64))
-- timer 900..1020
local timerBg = box(top, UDim2.fromOffset(900, 0), UDim2.fromOffset(120, 72), Color3.fromRGB(28, 20, 16), 0.45)
local timer = text(top, "0:00", 46, WHITE, FB, UDim2.fromOffset(900, 6), UDim2.fromOffset(120, 60))
-- your operator's icon card left of the timer (light card, dark emblem, red band along the bottom)
local opBox = box(top, UDim2.fromOffset(843, 2), UDim2.fromOffset(52, 76), Color3.fromRGB(226, 228, 226), 0.05, "OpIcon")
local opBand = box(opBox, UDim2.new(0, 0, 1, -17), UDim2.new(1, 0, 0, 17), RED, 0)
local opName = text(opBand, "", 9, WHITE, FB, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
local opEmb = canvas(opBox, UDim2.fromOffset(26, 29), 40, 40)
-- orange score 1020..1135
box(top, UDim2.fromOffset(1020, 0), UDim2.fromOffset(115, 72), BROWN, 0.1)
local orangeScore = text(top, "0", 54, ORANGE_TXT, FX, UDim2.fromOffset(1024, 4), UDim2.fromOffset(40, 64))
local roleIconO = canvas(top, UDim2.fromOffset(1101, 37), 40, 40)
-- orange roster on an orange base, right edge "/" from x 1437 (top) to 1401 (bottom)
local capR = clipAt(1135, 310)
do
	local ang = math.atan2(36, 72)
	local f = box(capR, UDim2.fromOffset(0, 0), UDim2.fromOffset(800, 800), ORANGE, 0)
	f.AnchorPoint = Vector2.new(0.5, 0.5); f.Rotation = math.deg(ang)
	local mx, my = 1437 - 1135 - 18, 36
	f.Position = UDim2.fromOffset(mx - 400 * math.cos(ang), my - 400 * math.sin(ang))
end
for i = 1, 5 do
	local f = box(top, UDim2.fromOffset(1146 + (i - 1) * 52, 0), UDim2.fromOffset(52, 72), ORANGE_DEAD, 0)
	slotsOrange[i] = {bg = f}
end
local statusText = text(root, "", 18, WHITE, FM, UDim2.new(0.5, -200, 0, 70), UDim2.fromOffset(400, 22))

local function fillSlot(slot, data, team)
	for _, c in ipairs(slot.bg:GetChildren()) do c:Destroy() end
	local alive, unknown, isSelf = data.alive, data.unknown, data.self
	local bg
	if team == "Blue" then bg = (not alive) and BLUE_DEAD or (isSelf and BLUE_SELF or BLUE)
	else bg = (not alive) and ORANGE_DEAD or ORANGE end
	slot.bg.BackgroundColor3 = bg
	if slot.line then slot.line.Visible = isSelf == true and MS:GetAttribute("Mode") ~= "Training" end
	local c = canvas(slot.bg, UDim2.fromOffset(26, 28), 40, 40)
	if unknown then
		local q = text(c, "?", 32, alive and WHITE or Color3.fromRGB(150, 140, 130), FX, UDim2.fromOffset(0, 0), UDim2.fromOffset(40, 40))
		if alive then local qb = box(c, UDim2.fromOffset(4, 2), UDim2.fromOffset(32, 36), Color3.fromRGB(120, 66, 28), 0); qb.ZIndex = 0 end
	else
		emblem(c, data.op, not alive)
	end
	if alive and team == "Blue" then
		-- alive teammate: short white health marks under the portrait
		local m = canvas(slot.bg, UDim2.fromOffset(26, 59), 36, 3)
		rect(m, 0, 0, 24, 3, WHITE); rect(m, 27, 0, 9, 3, WHITE)
	elseif not alive then
		local m = canvas(slot.bg, UDim2.fromOffset(26, 60), 16, 16)
		xMark(m, 0, 0)
	end
end

local function rosterData(team, i)
	local f = MS:FindFirstChild(team)
	local s = f and f:FindFirstChild("Slot" .. i)
	if not s then return {alive = false, op = "", unknown = true} end
	local d = {alive = s:GetAttribute("Alive") == true, op = s:GetAttribute("Operator"), unknown = s:GetAttribute("Unknown") == true,
		self = s:GetAttribute("Self") == true}
	if d.self then
		local h = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		d.alive = h ~= nil and h.Health > 0
	end
	return d
end
local shownOp
local function refreshOp()
	local op = plr:GetAttribute("Operator")
	if not op then for i = 1, 5 do local d = rosterData("Blue", i); if d.self and d.op then op = d.op end end end
	op = op or "Anvil"
	if op == shownOp then return end
	shownOp = op
	for _, c in ipairs(opEmb:GetChildren()) do c:Destroy() end
	emblem(opEmb, op)
	-- dark emblem on the light card (emblem art is drawn light-on-navy for the roster slots)
	for _, d in ipairs(opEmb:GetDescendants()) do
		if d:IsA("Frame") then d.BackgroundColor3 = (d.BackgroundColor3 == NAVY) and Color3.fromRGB(226, 228, 226) or Color3.fromRGB(28, 30, 34) end
		if d:IsA("UIStroke") then d.Color = Color3.fromRGB(28, 30, 34) end
	end
	opName.Text = string.upper(op)
end
local function refreshRosters()
	for i = 1, 5 do fillSlot(slotsBlue[i], rosterData("Blue", i), "Blue"); fillSlot(slotsOrange[i], rosterData("Orange", i), "Orange") end
	refreshOp()
end
plr:GetAttributeChangedSignal("Operator"):Connect(refreshOp)
local function refreshRoles()
	for _, c in ipairs(roleIconB:GetChildren()) do c:Destroy() end
	for _, c in ipairs(roleIconO:GetChildren()) do c:Destroy() end
	local blueDef = (MS:GetAttribute("BlueRole") or "Defense") == "Defense"
	if blueDef then
		Icons.shield(roleIconB, BLUE_TXT); roleIconO.Size = UDim2.fromOffset(40, 40); Icons.swords(roleIconO, ORANGE_TXT)
	else
		roleIconB.Size = UDim2.fromOffset(40, 40); Icons.swords(roleIconB, BLUE_TXT); Icons.shield(roleIconO, ORANGE_TXT)
	end
end
local function refreshScores()
	blueScore.Text = tostring(MS:GetAttribute("BlueScore") or 0)
	orangeScore.Text = tostring(MS:GetAttribute("OrangeScore") or 0)
	statusText.Text = MS:GetAttribute("Status") or ""
	local r = MS:GetAttribute("TeamReinforcements")
	reinfText.Text = r and tostring(r) or ""
end
-- Training (MatchState.Mode = "Training"): no time limit, so the top shows only the timer box with an infinity sign.
-- Everything else on the top bar is kept for matches and just hidden here.
local function training() return MS:GetAttribute("Mode") == "Training" end
local function refreshTimer()
	if training() then
		timer.Text = "\u{221E}"; timer.TextSize = 64; timer.FontFace = FB; timer.Position = UDim2.fromOffset(900, 4)
		timerBg.Position = UDim2.fromOffset(899, 8); timerBg.Size = UDim2.fromOffset(122, 66)
		timerBg.BackgroundColor3 = Color3.fromRGB(20, 20, 22); timerBg.BackgroundTransparency = 0.4
		return
	end
	timer.TextSize = 46; timer.Position = UDim2.fromOffset(900, 6)
	timerBg.Position = UDim2.fromOffset(900, 0); timerBg.Size = UDim2.fromOffset(120, 72)
	timerBg.BackgroundColor3 = Color3.fromRGB(28, 20, 16); timerBg.BackgroundTransparency = 0.45
	local t = math.ceil(MS:GetAttribute("TimeLeft") or 0)
	timer.Text = string.format("%d:%02d", t // 60, t % 60)
end
local function applyMode()
	local tr = training()
	for _, c in ipairs(top:GetChildren()) do
		if c:IsA("GuiObject") then c.Visible = (not tr) or c == timerBg or c == timer or c == opBox end
	end
	if not tr then for i = 1, 5 do slotsBlue[i].line.Visible = rosterData("Blue", i).self == true end end
	statusText.Visible = not tr
	refreshTimer()
end
MS.AttributeChanged:Connect(function(a)
	if a == "Mode" then applyMode()
	elseif a == "TimeLeft" then refreshTimer()
	elseif a == "BlueRole" then refreshRoles()
	else refreshScores() end
end)
for _, d in ipairs(MS:GetDescendants()) do
	if d:IsA("Configuration") then d.AttributeChanged:Connect(refreshRosters) end
end
refreshRoles(); refreshScores(); refreshRosters(); applyMode()

-- ============================================================
-- BOTTOM LEFT: health + stance
-- ============================================================
-- big condensed "110" with a smaller "/ 110", a bar split into 50 HP blocks under it,
-- then the FPS / PING boxes and the place version (as in the reference)
local HX = 58 -- left edge of the health block
local healthNum = text(root, "100", 76, WHITE, FN, UDim2.new(0, HX, 1, -196), UDim2.fromOffset(70, 70), Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom)
healthNum.AutomaticSize = Enum.AutomaticSize.X
healthNum.TextStrokeTransparency = 0.85
local healthMax = text(root, "/ 100", 34, Color3.fromRGB(196, 212, 226), FN, UDim2.new(0, HX + 90, 1, -134), UDim2.fromOffset(80, 40), Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom)
healthMax.AnchorPoint = Vector2.new(0, 1); healthMax.TextStrokeTransparency = 0.85
local BAR_W, BAR_H, BAR_GAP, CHUNK = 250, 24, 3, 50
local barBg = box(root, UDim2.new(0, HX + 2, 1, -122), UDim2.fromOffset(BAR_W, BAR_H), WHITE, 1, "HealthBar")
local chunks = {} -- {bg, fill, ghost, lo, hi}
local function buildBar(mx)
	for _, c in ipairs(barBg:GetChildren()) do c:Destroy() end
	chunks = {}
	mx = math.max(1, mx)
	local lo = 0
	while lo < mx do
		local hi = math.min(mx, lo + CHUNK)
		local x0 = lo / mx * BAR_W
		local w = (hi - lo) / mx * BAR_W - (hi < mx and BAR_GAP or 0)
		local bg = box(barBg, UDim2.fromOffset(x0, 0), UDim2.fromOffset(w, BAR_H), Color3.fromRGB(10, 10, 10), 0.55)
		local ghostF = box(bg, UDim2.fromOffset(0, 0), UDim2.fromScale(0, 1), WHITE, 0.6)
		local fill = box(bg, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(238, 240, 240), 0.02)
		table.insert(chunks, {bg = bg, fill = fill, ghost = ghostF, lo = lo, hi = hi})
		lo = hi
	end
end
local function setBar(hp, ghostHp)
	for _, c in ipairs(chunks) do
		local span = c.hi - c.lo
		c.fill.Size = UDim2.fromScale(math.clamp((hp - c.lo) / span, 0, 1), 1)
		c.ghost.Size = UDim2.fromScale(math.clamp((ghostHp - c.lo) / span, 0, 1), 1)
	end
end
buildBar(100)
-- FPS / PING / VERSION row
local function statBox(x, label)
	local f = box(root, UDim2.new(0, x, 1, -88), UDim2.fromOffset(170, 34), Color3.fromRGB(40, 40, 42), 0.55)
	stroke(f, Color3.fromRGB(150, 150, 150), 1, 0.55)
	box(f, UDim2.fromOffset(0, 17), UDim2.new(1, 0, 0, 1), Color3.fromRGB(170, 170, 170), 0.6)
	local t = text(f, label, 14, Color3.fromRGB(225, 225, 225), FM, UDim2.fromOffset(5, 0), UDim2.fromOffset(160, 17), Enum.TextXAlignment.Left)
	return t
end
local fpsText = statBox(HX - 6, "FPS:")
local pingText = statBox(HX + 170, "PING:")
local verText = text(root, "VERSION: " .. tostring(game.PlaceVersion), 14, Color3.fromRGB(210, 210, 210), FM,
	UDim2.new(0, HX + 350, 1, -72), UDim2.fromOffset(200, 18), Enum.TextXAlignment.Left)
verText.TextTransparency = 0.25
do
	local frames, t0 = 0, os.clock()
	RunService.RenderStepped:Connect(function()
		frames += 1
		local now = os.clock()
		if now - t0 >= 0.5 then
			fpsText.Text = "FPS: " .. math.floor(frames / (now - t0) + 0.5)
			pingText.Text = "PING: " .. math.floor(plr:GetNetworkPing() * 1000 + 0.5)
			frames, t0 = 0, now
		end
	end)
end
local stanceIcon = canvas(root, UDim2.new(0, HX + BAR_W + 34, 1, -132), 22, 46)
local stanceText = text(root, "STAND", 12, WHITE, FB, UDim2.new(0, HX + BAR_W + 4, 1, -104), UDim2.fromOffset(60, 14), Enum.TextXAlignment.Center)
local curStance
local function setStance(s)
	s = s or "Stand"
	if s == curStance then return end
	curStance = s
	for _, c in ipairs(stanceIcon:GetChildren()) do c:Destroy() end
	stanceIcon.Size = s == "Prone" and UDim2.fromOffset(44, 46) or UDim2.fromOffset(22, 46)
	Icons.stance(stanceIcon, s)
	stanceText.Text = string.upper(s)
end
setStance(plr:GetAttribute("Stance"))
plr:GetAttributeChangedSignal("Stance"):Connect(function() setStance(plr:GetAttribute("Stance")) end)

local shownHealth, ghost, ghostT, shownMax = 100, 100, 0, 100
local function hookHealth(char)
	local h = char:WaitForChild("Humanoid")
	local function upd()
		local hp, mx = math.max(0, math.ceil(h.Health)), h.MaxHealth
		if hp < shownHealth then ghost = math.max(ghost, shownHealth); ghostT = os.clock() end
		shownHealth = hp
		if mx ~= shownMax then shownMax = mx; buildBar(mx) end
		healthNum.Text = tostring(hp)
		healthMax.Text = "/ " .. math.floor(mx)
		local k = mx > 0 and hp / mx or 0
		setBar(hp, math.max(hp, ghost))
		healthNum.TextColor3 = (k <= 0.25) and Color3.fromRGB(255, 92, 72) or WHITE
		refreshRosters()
	end
	ghost = h.Health; shownHealth = h.Health
	h.HealthChanged:Connect(upd); h:GetPropertyChangedSignal("MaxHealth"):Connect(upd)
	upd()
end
plr.CharacterAdded:Connect(hookHealth)
if plr.Character then task.spawn(hookHealth, plr.Character) end
task.spawn(function()
	while true do
		-- keep "/ max" right after the number, sitting on its baseline
		healthMax.Position = UDim2.new(0, HX + healthNum.TextBounds.X / uiScale.Scale + 4, 1, -134)
		task.wait(0.2)
	end
end)

-- ============================================================
-- BOTTOM CENTRE: room, compass, counts
-- ============================================================
-- compass: small dark ring round a lighter see-through centre, letters riding outside the ring
-- (N in a blue square), ticks on the ring; room name above; three action icons with their keys to the left.
local R = 62                       -- ring outer radius
local CY = 1080 - 112              -- compass centre (from the top, 1080p)
local roomText = text(root, "", 20, WHITE, FM, UDim2.new(0.5, -200, 1, -(1080 - CY) - R - 50), UDim2.fromOffset(400, 24))
roomText.TextStrokeTransparency = 0.7
local comp = box(root, UDim2.new(0.5, -R, 1, -(1080 - CY) - R), UDim2.fromOffset(R * 2, R * 2), WHITE, 1, "Compass")
do
	local ringF = box(comp, UDim2.fromOffset(13, 13), UDim2.fromOffset(R * 2 - 26, R * 2 - 26), WHITE, 1)
	corner(ringF)
	local st = Instance.new("UIStroke"); st.Thickness = 26; st.Color = Color3.fromRGB(14, 14, 16); st.Transparency = 0.42
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = ringF
	-- light see-through centre
	corner(box(comp, UDim2.fromOffset(R - 35, R - 35), UDim2.fromOffset(70, 70), Color3.fromRGB(236, 226, 206), 0.6))
	-- facing mark at the top of the ring
	local fm = box(comp, UDim2.fromOffset(R - 1, 0), UDim2.fromOffset(2, 12), WHITE, 0.05); fm.ZIndex = 4
end
local LETTER_R, TICK_R = R + 12, R - 7
local letters = {}
for _, d in ipairs({{"N", 0}, {"E", 90}, {"S", 180}, {"W", 270}}) do
	local holder = box(comp, UDim2.fromOffset(0, 0), UDim2.fromOffset(17, 17), BLUE_SELF, d[1] == "N" and 0 or 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5); holder.ZIndex = 4
	if d[1] == "N" then holder.BackgroundColor3 = Color3.fromRGB(38, 110, 210) end
	local t = text(holder, d[1], 15, WHITE, FB, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	t.ZIndex = 5; t.TextStrokeTransparency = 0.8
	letters[#letters + 1] = {holder, d[2]}
end
local ticks = {}
for b = 30, 330, 30 do
	if b % 90 ~= 0 then
		local t = box(comp, UDim2.fromOffset(0, 0), UDim2.fromOffset(2, 7), WHITE, 0.2)
		t.AnchorPoint = Vector2.new(0.5, 0.5); t.ZIndex = 3
		ticks[#ticks + 1] = {t, b}
	end
end
-- objective markers on the compass
local function diamond(parent, size, label, fill, z)
	local d = box(parent, UDim2.fromOffset(0, 0), UDim2.fromOffset(size, size), fill or OBJ, 0)
	d.AnchorPoint = Vector2.new(0.5, 0.5); d.Rotation = 45; d.ZIndex = z or 6
	stroke(d, Color3.fromRGB(20, 20, 0), 1.5, 0.2)
	local t = text(d, label, size * 0.95, Color3.fromRGB(10, 10, 10), FB, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	t.Rotation = -45; t.ZIndex = (z or 6) + 1
	return d
end
local compMarkers = {}

-- action icons left of the compass, each with its keyboard key under it
function Icons.swap(c)            -- 40 x 34: two operators with arrows round them (interact / team action)
	local function person(x, y)
		local hd = rect(c, x + 4, y, 8, 8, WHITE); corner(hd)
		rect(c, x, y + 9, 16, 9, WHITE, nil, 4)
	end
	person(4, 4); person(20, 14)
	rect(c, 22, 2, 12, 2, WHITE, 20); rect(c, 31, 2, 6, 2, WHITE, 70)
	rect(c, 4, 30, 12, 2, WHITE, 20); rect(c, 2, 26, 6, 2, WHITE, 70)
end
local function actionIcon(xOff, iconFn, iw, ih, bind, attr, default)
	local ic = canvas(root, UDim2.new(0.5, xOff, 1, -(1080 - CY) - 6), iw, ih)
	iconFn(ic)
	local key = canvas(root, UDim2.new(0.5, xOff, 1, -(1080 - CY) + 30), 26, 26)
	local function drawKey()
		for _, d in ipairs(key:GetChildren()) do d:Destroy() end
		local l = Binds.label(bind); local w = math.max(26, #l * 9 + 8)
		key.Size = UDim2.fromOffset(w, 26)
		Icons.keycap(key, l, w)
	end
	drawKey(); plr:GetAttributeChangedSignal("Bind_" .. bind):Connect(drawKey)
	if attr then -- small count at the icon's top right
		local t = text(root, "", 14, WHITE, FB, UDim2.new(0.5, xOff + iw / 2 - 2, 1, -(1080 - CY) - 6 - ih / 2 - 8), UDim2.fromOffset(20, 14), Enum.TextXAlignment.Left)
		t.TextStrokeTransparency = 0.6
		local function upd() local v = plr:GetAttribute(attr); t.Text = tostring(v == nil and default or v) end
		plr:GetAttributeChangedSignal(attr):Connect(upd); upd()
	end
end
actionIcon(-318, Icons.swap, 40, 34, "Interact")
actionIcon(-230, Icons.camera, 36, 24, "Drone", "HUD_Drones", 5)
actionIcon(-148, Icons.pin, 24, 32, "Ping", "HUD_Pings", 4)

-- world objective markers (diamond with letter + chevron)
local worldMarkers = {}
local function addWorldMarker(part)
	local bb = Instance.new("BillboardGui")
	bb.Name = "HUDObjectiveMarker"; bb.AlwaysOnTop = true; bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(34, 48); bb.Adornee = part; bb.MaxDistance = 1000
	local d = box(bb, UDim2.fromOffset(17, 16), UDim2.fromOffset(20, 20), WHITE, 1)
	d.AnchorPoint = Vector2.new(0.5, 0.5); d.Rotation = 45
	stroke(d, Color3.fromRGB(176, 186, 52), 2, 0.05)
	local t = text(bb, part:GetAttribute("Label") or "?", 15, Color3.fromRGB(176, 186, 52), FM, UDim2.fromOffset(0, 4), UDim2.fromOffset(34, 24))
	local chev = canvas(bb, UDim2.fromOffset(17, 40), 16, 8)
	rect(chev, 1, 0, 9, 2, Color3.fromRGB(150, 150, 150), 30); rect(chev, 6, 0, 9, 2, Color3.fromRGB(150, 150, 150), -30)
	bb.ResetOnSpawn = false; bb.Parent = plr.PlayerGui -- BillboardGuis do not render inside a ScreenGui
	worldMarkers[part] = bb
	compMarkers[part] = diamond(comp, 15, part:GetAttribute("Label") or "?")
end
local function removeWorldMarker(part)
	if worldMarkers[part] then worldMarkers[part]:Destroy(); worldMarkers[part] = nil end
	if compMarkers[part] then compMarkers[part]:Destroy(); compMarkers[part] = nil end
end
CS:GetInstanceAddedSignal("HUDObjective"):Connect(addWorldMarker)
CS:GetInstanceRemovedSignal("HUDObjective"):Connect(removeWorldMarker)
for _, p in ipairs(CS:GetTagged("HUDObjective")) do addWorldMarker(p) end

local function roomAt(pos)
	for _, p in ipairs(CS:GetTagged("HUDRoom")) do
		if p:IsA("BasePart") then
			local l = p.CFrame:PointToObjectSpace(pos)
			local s = p.Size / 2
			if math.abs(l.X) <= s.X and math.abs(l.Y) <= s.Y and math.abs(l.Z) <= s.Z then return p:GetAttribute("RoomName") or p.Name end
		end
	end
	return ""
end

-- ============================================================
-- BOTTOM RIGHT: gadget panel, weapon panels
-- ============================================================
-- Layout from the loadout reference. Right column (355 wide, right edge 60 px in): flashbang row (dark),
-- current weapon (light card, dark text, big condensed mag + reserve), other weapon (dark).
-- Left column (209 wide): frag row and breach charge row. Each row has its keyboard key to its left.
local RC_X, RC_W = -415, 355              -- right column: offset from the right edge, width
local LC_X, LC_W = -715, 209              -- left column
local ROW_DARK, ROW_DARK_T = Color3.fromRGB(22, 24, 28), 0.38
local Y_FLASH, Y_MAIN, Y_OTHER = -263, -196, -111   -- row tops, from the bottom edge
local H_FLASH, H_MAIN, H_OTHER = 50, 81, 41
local Y_FRAG, Y_CHARGE, H_SIDE = -172, -118, 48
local function rowKey(x, y, h, bind, mouseIcon)
	local k = canvas(root, UDim2.new(1, x - 39, 1, y + h / 2), 26, 26)
	local function draw()
		local b = type(bind) == "function" and bind() or bind
		for _, d in ipairs(k:GetChildren()) do d:Destroy() end
		if mouseIcon and Binds.get(b) == "MouseButton3" then
			k.Size = UDim2.fromOffset(22, 32); Icons.mouseMid(k)
		else
			local l = Binds.label(b); local w = math.max(26, #l * 9 + 8)
			k.Size = UDim2.fromOffset(w, 26); Icons.keycap(k, l, w)
		end
	end
	draw()
	plr.AttributeChanged:Connect(function(a) if string.sub(a, 1, 5) == "Bind_" then draw() end end)
	return k, draw
end
-- flashbang row
local gadPanel = box(root, UDim2.new(1, RC_X, 1, Y_FLASH), UDim2.fromOffset(RC_W, H_FLASH), ROW_DARK, ROW_DARK_T, "FlashRow")
rowKey(RC_X, Y_FLASH, H_FLASH, "Flash", true)
local gadIcon = canvas(gadPanel, UDim2.fromOffset(62, H_FLASH / 2), 18, 30); Icons.flash(gadIcon)
local gadCount = text(gadPanel, "0", 40, WHITE, FNB, UDim2.fromOffset(104, 0), UDim2.fromOffset(60, H_FLASH), Enum.TextXAlignment.Left)
local function refreshSpecial()
	local v = plr:GetAttribute("HUD_Special"); v = v == nil and 0 or v
	gadCount.Text = v < 0 and "\u{221E}" or tostring(v)
	local tr = (v == 0) and 0.55 or 0
	gadCount.TextTransparency = tr
	for _, d in ipairs(gadIcon:GetChildren()) do d.BackgroundTransparency = tr end
end
plr:GetAttributeChangedSignal("HUD_Special"):Connect(refreshSpecial); refreshSpecial()
-- current weapon card
local wPanel = box(root, UDim2.new(1, RC_X, 1, Y_MAIN), UDim2.fromOffset(RC_W, H_MAIN), Color3.fromRGB(232, 233, 230), 0.18, "WeaponRow")
local wIcon = canvas(wPanel, UDim2.fromOffset(62, H_MAIN / 2), 64, 22)
local magText = text(wPanel, "", 72, Color3.fromRGB(16, 16, 18), FNB, UDim2.fromOffset(118, -2), UDim2.fromOffset(80, H_MAIN), Enum.TextXAlignment.Left)
magText.AutomaticSize = Enum.AutomaticSize.X
local resText = text(wPanel, "", 40, Color3.fromRGB(16, 16, 18), FNB, UDim2.fromOffset(190, 22), UDim2.fromOffset(90, 50), Enum.TextXAlignment.Left)
local modeText = text(wPanel, "", 13, Color3.fromRGB(60, 60, 60), FB, UDim2.fromOffset(RC_W - 86, 5), UDim2.fromOffset(78, 14), Enum.TextXAlignment.Right)
-- other weapon row, keyed to the slot that equips it
local oPanel = box(root, UDim2.new(1, RC_X, 1, Y_OTHER), UDim2.fromOffset(RC_W, H_OTHER), ROW_DARK, ROW_DARK_T, "OtherWeaponRow")
local otherBind = "Secondary"
local oKey, drawOKey = rowKey(RC_X, Y_OTHER, H_OTHER, function() return otherBind end)
local sIcon = canvas(oPanel, UDim2.fromOffset(62, H_OTHER / 2), 64, 22)
local sMag = text(oPanel, "", 38, WHITE, FNB, UDim2.fromOffset(118, -1), UDim2.fromOffset(40, H_OTHER), Enum.TextXAlignment.Left)
sMag.AutomaticSize = Enum.AutomaticSize.X
local sRes = text(oPanel, "", 24, WHITE, FNB, UDim2.fromOffset(160, 9), UDim2.fromOffset(60, 30), Enum.TextXAlignment.Left)
-- left column: frag (Grenade bind) + breach charge (Breach bind)
local function sideRow(y, iconFn, iw, ih, bind, name)
	local f = box(root, UDim2.new(1, LC_X, 1, y), UDim2.fromOffset(LC_W, H_SIDE), ROW_DARK, ROW_DARK_T, name)
	rowKey(LC_X, y, H_SIDE, bind)
	local ic = canvas(f, UDim2.fromOffset(56, H_SIDE / 2), iw, ih); iconFn(ic)
	local cnt = text(f, "", 40, WHITE, FNB, UDim2.fromOffset(100, 0), UDim2.fromOffset(100, H_SIDE), Enum.TextXAlignment.Left)
	return f, cnt
end
local _, fragCount = sideRow(Y_FRAG, Icons.frag, 22, 30, "Grenade", "FragRow")
local function refreshGadget() local v = plr:GetAttribute("HUD_Gadget"); fragCount.Text = (v ~= nil and v < 0) and "\u{221E}" or tostring(v == nil and 1 or v) end
plr:GetAttributeChangedSignal("HUD_Gadget"):Connect(refreshGadget); refreshGadget()
local _, chargeTxt = sideRow(Y_CHARGE, Icons.charge, 30, 24, "Breach", "ChargeRow")
local function refreshCharge()
	if plr:GetAttribute("ChargePlanted") then
		chargeTxt.Text = "SET \u{00B7} " .. Binds.label("Detonate"); chargeTxt.TextColor3 = GOLD; chargeTxt.TextSize = 22; chargeTxt.FontFace = FB
	else
		chargeTxt.Text = "1"; chargeTxt.TextColor3 = WHITE; chargeTxt.TextSize = 40; chargeTxt.FontFace = FNB
	end
end
plr:GetAttributeChangedSignal("ChargePlanted"):Connect(refreshCharge); refreshCharge()

-- RELOAD: red word with the reload key, under the crosshair, when the equipped gun has under 5 rounds
local reloadUI = box(root, UDim2.new(0.5, -70, 0.5, 70), UDim2.fromOffset(140, 28), WHITE, 1, "ReloadHint")
local reloadKey = canvas(reloadUI, UDim2.fromOffset(13, 14), 26, 26)
local reloadWord = text(reloadUI, "RELOAD", 22, RED, FX, UDim2.fromOffset(32, 0), UDim2.fromOffset(100, 28), Enum.TextXAlignment.Left)
reloadWord.TextStrokeTransparency = 0.55
local function drawReloadKey()
	for _, d in ipairs(reloadKey:GetChildren()) do d:Destroy() end
	local l = Binds.label("Reload"); local w = math.max(26, #l * 9 + 8)
	reloadKey.Size = UDim2.fromOffset(w, 26); Icons.keycap(reloadKey, l, w)
	reloadWord.Position = UDim2.fromOffset(w + 7, 0)
	reloadUI.Size = UDim2.fromOffset(w + 7 + 84, 28); reloadUI.Position = UDim2.new(0.5, -(w + 7 + 84) / 2, 0.5, 70)
end
drawReloadKey(); plr:GetAttributeChangedSignal("Bind_Reload"):Connect(drawReloadKey)
reloadUI.Visible = false
local RELOAD_BELOW = 5

-- ammo tracking: server truth per gun + live AmmoText for the equipped gun
local ammo = {}
for _, id in ipairs(GunCfg.Order) do local g = GunCfg.Guns[id]; ammo[id] = {g.Mag + (g.Chamber and 1 or 0), g.Reserve} end
local equipped, lastPrimary = nil, nil
local loadout = {}
local function isSecondary(id) local g = GunCfg.Guns[id]; return g and g.Class == "Pistol" end
local function drawGun(c, id, col)
	for _, d in ipairs(c:GetChildren()) do d:Destroy() end
	local fn = Icons[id] or Icons.rifle
	fn(c, col)
end
local function scanLoadout()
	loadout = {}
	local function scan(container)
		if not container then return end
		for _, t in ipairs(container:GetChildren()) do
			local id = t:IsA("Tool") and t:GetAttribute("GunId")
			if id and GunCfg.Guns[id] then loadout[id] = true end
		end
	end
	scan(plr:FindFirstChild("Backpack")); scan(plr.Character)
end
local function refreshWeapons()
	local primary, secondary
	for _, id in ipairs(GunCfg.Order) do
		if loadout[id] then
			if isSecondary(id) then secondary = secondary or id
			elseif not primary or id == lastPrimary then primary = id end
		end
	end
	local main = equipped or primary or secondary
	local other
	for _, id in ipairs(GunCfg.Order) do if loadout[id] and id ~= main then other = id; break end end
	wPanel.Visible = main ~= nil
	if main then
		local txt = (equipped == main) and plr:GetAttribute("AmmoText") or nil
		local a = ammo[main]
		if txt == "RELOADING" then
			magText.Text = tostring(a[1]); resText.Text = tostring(a[2])
			magText.TextTransparency = 0.6
		else
			if txt then
				local m, r = string.match(txt, "^(%d+)%s*/%s*(%d+)$")
				if m then a[1], a[2] = tonumber(m), tonumber(r) end
			end
			magText.Text = tostring(a[1]); resText.Text = tostring(a[2])
			magText.TextTransparency = 0
		end
		drawGun(wIcon, main, Color3.fromRGB(14, 14, 14))
		local fm = plr:GetAttribute("FireMode")
		modeText.Text = (equipped == main and fm and fm ~= "") and string.upper(fm) or ""
	end
	oPanel.Visible = other ~= nil; oKey.Visible = other ~= nil
	if other then
		drawGun(sIcon, other, WHITE)
		sMag.Text = tostring(ammo[other][1]); sRes.Text = tostring(ammo[other][2])
		local slotBind = isSecondary(other) and "Secondary" or "Primary"
		if otherBind ~= slotBind then otherBind = slotBind; drawOKey() end
	end
	-- red RELOAD under the crosshair: equipped gun, fewer than 5 rounds, not already reloading
	local txt = equipped and plr:GetAttribute("AmmoText")
	reloadUI.Visible = equipped ~= nil and txt ~= "RELOADING" and ammo[equipped] ~= nil and ammo[equipped][1] < RELOAD_BELOW
end
task.spawn(function()
	while true do
		local s = uiScale.Scale
		resText.Position = UDim2.fromOffset(118 + magText.TextBounds.X / s + 8, 24)
		sRes.Position = UDim2.fromOffset(118 + sMag.TextBounds.X / s + 6, 9)
		task.wait(0.1)
	end
end)
GunRemotes.State.OnClientEvent:Connect(function(id, mag, reserve)
	if ammo[id] then ammo[id] = {mag, reserve} end
	refreshWeapons()
end)
plr:GetAttributeChangedSignal("AmmoText"):Connect(refreshWeapons)
plr:GetAttributeChangedSignal("FireMode"):Connect(refreshWeapons)
local function hookChar(char)
	local function onAdd(c)
		if c:IsA("Tool") and c:GetAttribute("GunId") then
			equipped = c:GetAttribute("GunId")
			if not isSecondary(equipped) then lastPrimary = equipped end
			scanLoadout(); refreshWeapons()
		end
	end
	char.ChildAdded:Connect(onAdd)
	char.ChildRemoved:Connect(function(c)
		if c:IsA("Tool") and c:GetAttribute("GunId") == equipped then equipped = nil; task.defer(function() scanLoadout(); refreshWeapons() end) end
	end)
	for _, c in ipairs(char:GetChildren()) do onAdd(c) end
end
plr.CharacterAdded:Connect(function(char)
	equipped = nil
	for _, id in ipairs(GunCfg.Order) do local g = GunCfg.Guns[id]; ammo[id] = {g.Mag + (g.Chamber and 1 or 0), g.Reserve} end
	hookChar(char)
	local bp = plr:WaitForChild("Backpack", 5)
	if bp then bp.ChildAdded:Connect(function() scanLoadout(); refreshWeapons() end) end
	task.wait(0.2); scanLoadout(); refreshWeapons()
end)
if plr.Character then hookChar(plr.Character) end
local bp0 = plr:WaitForChild("Backpack", 5)
if bp0 then bp0.ChildAdded:Connect(function() scanLoadout(); refreshWeapons() end) end
scanLoadout(); refreshWeapons()

-- ============================================================
-- RIGHT SIDE: kill feed + score popups
-- ============================================================
local feed = box(root, UDim2.new(1, -1105, 0, 289), UDim2.fromOffset(1000, 200), WHITE, 1, "KillFeed")
local feedLayout = Instance.new("UIListLayout"); feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder; feedLayout.Padding = UDim.new(0, 4); feedLayout.Parent = feed
local feedN = 0
local function nameBox(parent, name, color, order)
	local b = box(parent, UDim2.new(), UDim2.fromOffset(0, 23), color, 0)
	b.AutomaticSize = Enum.AutomaticSize.X; b.LayoutOrder = order
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 7); pad.PaddingRight = UDim.new(0, 7); pad.Parent = b
	local t = text(b, name, 17, WHITE, FM, UDim2.new(), UDim2.fromOffset(0, 23))
	t.AutomaticSize = Enum.AutomaticSize.X
	return b
end
HUD.KillFeed.OnClientEvent:Connect(function(e)
	feedN += 1
	local row = box(feed, UDim2.new(), UDim2.fromOffset(0, 23), WHITE, 1)
	row.AutomaticSize = Enum.AutomaticSize.X; row.LayoutOrder = -feedN
	local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.SortOrder = Enum.SortOrder.LayoutOrder
	l.VerticalAlignment = Enum.VerticalAlignment.Center; l.Parent = row
	local function col(team) return team == "Orange" and FEED_O or FEED_B end
	if e.killer then nameBox(row, e.killer, col(e.killerTeam), 1) end
	local mid = box(row, UDim2.new(), UDim2.fromOffset(e.head and 140 or 106, 23), Color3.fromRGB(0, 0, 0), 0.05)
	mid.LayoutOrder = 2
	local gi = canvas(mid, UDim2.fromOffset(52, 12), 64, 22); gi.Size = UDim2.fromOffset(64, 22)
	local sc = Instance.new("UIScale"); sc.Scale = 1.05; sc.Parent = gi
	drawGun(gi, e.gun or "Ridgeback", WHITE)
	if e.head then local hs = canvas(mid, UDim2.fromOffset(120, 12), 24, 24); local s2 = Instance.new("UIScale"); s2.Scale = 0.85; s2.Parent = hs; Icons.headshot(hs) end
	nameBox(row, e.victim or "?", col(e.victimTeam), 3)
	task.delay(6, function()
		for _, d in ipairs(row:GetDescendants()) do
			if d:IsA("Frame") then TweenService:Create(d, TweenInfo.new(0.5), {BackgroundTransparency = 1}):Play()
			elseif d:IsA("TextLabel") then TweenService:Create(d, TweenInfo.new(0.5), {TextTransparency = 1}):Play() end
		end
		task.wait(0.55); row:Destroy()
	end)
	local rows = {}
	for _, r in ipairs(feed:GetChildren()) do if r:IsA("Frame") then table.insert(rows, r) end end
	if #rows > 5 then table.sort(rows, function(a, b) return a.LayoutOrder > b.LayoutOrder end); rows[1]:Destroy() end
end)

local pops = box(root, UDim2.new(1, -420, 0, 574), UDim2.fromOffset(310, 220), WHITE, 1, "ScorePopups")
local popLayout = Instance.new("UIListLayout"); popLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
popLayout.SortOrder = Enum.SortOrder.LayoutOrder; popLayout.Padding = UDim.new(0, 6); popLayout.Parent = pops
local popN = 0
HUD.Score.OnClientEvent:Connect(function(points, label)
	popN += 1
	local p = box(pops, UDim2.new(), UDim2.fromOffset(310, 48), WHITE, 1)
	p.LayoutOrder = -popN
	local bar = box(p, UDim2.new(1, -3, 0, 0), UDim2.fromOffset(3, 48), GOLD, 0)
	local n = text(p, "+" .. tostring(points), 26, GOLD, FX, UDim2.fromOffset(0, 0), UDim2.new(1, -12, 0, 28), Enum.TextXAlignment.Right)
	local t = text(p, label or "", 18, Color3.fromRGB(240, 224, 150), FM, UDim2.fromOffset(0, 26), UDim2.new(1, -12, 0, 20), Enum.TextXAlignment.Right)
	n.TextStrokeTransparency = 0.85; t.TextStrokeTransparency = 0.85
	task.delay(2.6, function()
		for _, o in ipairs({n, t}) do TweenService:Create(o, TweenInfo.new(0.4), {TextTransparency = 1, TextStrokeTransparency = 1}):Play() end
		TweenService:Create(bar, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
		task.wait(0.45); p:Destroy()
	end)
end)

-- ============================================================
-- MINIMAP (top left): drawn from the map's own parts around you, on your floor, turning with you
-- (you are the red arrow, always pointing up). Walls = solid white lines with end caps, soft walls dashed,
-- windows thin, doorways are gaps (door slots are not solid), furniture / cover outlined.
-- ============================================================
local MM_SIZE, MM_SCALE, MM_RANGE = 230, 5.5, 46     -- px, px per stud, studs gathered around you
local mmFrame = box(root, UDim2.fromOffset(40, 40), UDim2.fromOffset(MM_SIZE, MM_SIZE), WHITE, 1, "Minimap")
local mmCanvas = Instance.new("CanvasGroup")
mmCanvas.Size = UDim2.fromScale(1, 1); mmCanvas.BackgroundColor3 = Color3.fromRGB(26, 26, 30); mmCanvas.BackgroundTransparency = 0.42
mmCanvas.BorderSizePixel = 0; mmCanvas.Parent = mmFrame
stroke(mmFrame, Color3.fromRGB(235, 238, 240), 1.5, 0.15)
local mmPivot = box(mmCanvas, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(0, 0), WHITE, 1, "Pivot")
local mmWorld = box(mmPivot, UDim2.fromOffset(0, 0), UDim2.fromOffset(0, 0), WHITE, 1, "World")
do -- player arrow (red arrowhead, notched back)
	local a = canvas(mmFrame, UDim2.fromScale(0.5, 0.5), 20, 22)
	a.ZIndex = 5
	for i = 0, 10 do
		local w = 2 + i * 1.6
		local r = rect(a, 10 - w / 2, 1 + i * 1.6, w, 2, Color3.fromRGB(230, 30, 30)); r.ZIndex = 6
	end
	local notch = rect(a, 6, 15, 8, 4, Color3.fromRGB(230, 30, 30)); notch.Visible = false
end
local MM_WHITE = Color3.fromRGB(240, 240, 240)
local function mmLine(x, z, len, th, angDeg, tr)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0
	f.BackgroundColor3 = MM_WHITE; f.BackgroundTransparency = tr or 0
	f.Position = UDim2.fromOffset(x * MM_SCALE, z * MM_SCALE)
	f.Size = UDim2.fromOffset(math.max(1, len * MM_SCALE), th)
	f.Rotation = angDeg; f.Parent = mmWorld
	return f
end
local mmSoft = {}
for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("BasePart") and d:GetAttribute("SoftPanel") then table.insert(mmSoft, d) end end
workspace.DescendantAdded:Connect(function(d) if d:IsA("BasePart") and d:GetAttribute("SoftPanel") then table.insert(mmSoft, d) end end)
local function mmSkip(p)
	if p:GetAttribute("Plank") or p:GetAttribute("Glass") == nil and p.Transparency >= 0.95 and not p:GetAttribute("SoftPanel") then return true end
	if p.Name == "Chip" or p.Name == "Flap" or p.Name == "BulletMark" or p.Name == "Blocker" then return true end
	local m = p:FindFirstAncestorOfClass("Model")
	if m and m:FindFirstChildOfClass("Humanoid") then return true end
	return false
end
local function mmBuild(here, floorY)
	mmWorld:ClearAllChildren()
	local sliceLo, sliceHi = floorY + 1.5, floorY + 5.5   -- a horizontal cut through the floor you stand on
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {plr.Character, cam}
	local centre = Vector3.new(here.X, (sliceLo + sliceHi) / 2, here.Z)
	local parts = workspace:GetPartBoundsInBox(CFrame.new(centre), Vector3.new(MM_RANGE * 2, sliceHi - sliceLo, MM_RANGE * 2), params)
	-- soft walls stop answering queries once they've been shot open (their layers take over), so add them from the list
	for _, p in ipairs(mmSoft) do
		if p.Parent and math.abs(p.Position.X - here.X) < MM_RANGE + 6 and math.abs(p.Position.Z - here.Z) < MM_RANGE + 6 then
			table.insert(parts, p)
		end
	end
	local done = {}
	for _, p in ipairs(parts) do
		if not done[p] and p.Anchored and not mmSkip(p) and (p.CanCollide or p:GetAttribute("SoftPanel") or p:GetAttribute("Glass")) then
			done[p] = true
			local cf, sz = p.CFrame, p.Size
			-- only upright-ish parts; take the two horizontal extents
			local rx, rz = cf.RightVector, cf.LookVector
			if math.abs(cf.UpVector.Y) > 0.9 then
				local top = p.Position.Y + sz.Y / 2
				local bottom = p.Position.Y - sz.Y / 2
				if top > sliceLo and bottom < sliceHi and sz.Y > 0.8 then
					local x, z = p.Position.X, p.Position.Z
					local ex, ez = sz.X, sz.Z
					local long, thin, dir = ex, ez, rx
					if ez > ex then long, thin, dir = ez, ex, rz end
					local ang = math.deg(math.atan2(dir.Z, dir.X))
					local tall = top - math.max(bottom, floorY) >= 4
					if p:GetAttribute("Glass") then
						mmLine(x, z, long, 1.5, ang, 0.15)
					elseif p:GetAttribute("SoftPanel") and thin <= 1.6 then
						-- dashed: soft (destructible) wall
						local n = math.max(1, math.floor(long / 1.5))
						local step = long / n
						for i = 0, n - 1 do
							local off = -long / 2 + step * (i + 0.5)
							mmLine(x + dir.X * off, z + dir.Z * off, step * 0.6, 3, ang)
						end
					elseif thin <= 1.6 and long >= 1.5 and tall then
						mmLine(x, z, long, 4, ang)
						-- end caps (slightly wider squares) like the reference
						for _, sgn in ipairs({-1, 1}) do
							local cx, cz = x + dir.X * sgn * (long / 2 - 0.15), z + dir.Z * sgn * (long / 2 - 0.15)
							mmLine(cx, cz, 0.5, 8, ang)
						end
					elseif long >= 1 and long <= 14 and top < floorY + 9 and not tall then
						-- furniture / cover: outlined box
						local f = mmLine(x, z, ex, ez * MM_SCALE, math.deg(math.atan2(rx.Z, rx.X)), 1)
						local st = Instance.new("UIStroke"); st.Color = MM_WHITE; st.Thickness = 2; st.Transparency = 0.1; st.Parent = f
					end
				end
			end
		end
	end
end
do
	local lastBuild, lastPos, lastFloor = 0, nil, nil
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	RunService.RenderStepped:Connect(function()
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local here = hrp.Position
		local now = os.clock()
		if not lastPos or now - lastBuild > 2 or (here - lastPos).Magnitude > 12 then
			rp.FilterDescendantsInstances = {char, cam}
			local res = workspace:Raycast(here, Vector3.new(0, -12, 0), rp)
			local floorY = res and res.Position.Y or (here.Y - 3)
			if not lastFloor or math.abs(floorY - lastFloor) > 3 or now - lastBuild > 2 or (here - lastPos).Magnitude > 12 then
				mmBuild(here, floorY)
				lastBuild, lastPos, lastFloor = now, here, floorY
			end
		end
		local lv = cam.CFrame.LookVector
		local hd = math.deg(math.atan2(lv.X, -lv.Z))
		mmPivot.Rotation = -hd
		mmWorld.Position = UDim2.fromOffset(-here.X * MM_SCALE, -here.Z * MM_SCALE)
	end)
end

-- ============================================================
-- per frame: compass + room
-- ============================================================
local function heading()
	local lv = cam.CFrame.LookVector
	return math.deg(math.atan2(lv.X, -lv.Z))   -- 0 = north (-Z), 90 = east (+X)
end
local lastRoomCheck = 0
RunService.RenderStepped:Connect(function()
	local hd = heading()
	for _, e in ipairs(letters) do
		local rel = math.rad(e[2] - hd)
		local holder = e[1]
		holder.Position = UDim2.fromOffset(R + math.sin(rel) * LETTER_R, R - math.cos(rel) * LETTER_R)
		holder.Rotation = math.deg(rel)
		holder.BackgroundTransparency = (e[2] == 0) and 0 or 1
	end
	for _, e in ipairs(ticks) do
		local rel = math.rad(e[2] - hd)
		e[1].Position = UDim2.fromOffset(R + math.sin(rel) * TICK_R, R - math.cos(rel) * TICK_R)
		e[1].Rotation = math.deg(rel)
	end
	local char = plr.Character
	local rootPart = char and char:FindFirstChild("HumanoidRootPart")
	local here = rootPart and rootPart.Position or cam.CFrame.Position
	for part, d in pairs(compMarkers) do
		local off = part.Position - here
		local flat = Vector3.new(off.X, 0, off.Z)
		local bearing = math.deg(math.atan2(flat.X, -flat.Z))
		local rel = math.rad(bearing - hd)
		local r = 36 + math.clamp(flat.Magnitude / 60, 0, 1) * (R - 44)
		d.Position = UDim2.fromOffset(R + math.sin(rel) * r, R - math.cos(rel) * r)
	end
	local now = os.clock()
	if now - lastRoomCheck > 0.2 then
		lastRoomCheck = now
		roomText.Text = roomAt(here)
	end
	-- health ghost drains after a moment
	if ghost > shownHealth and now - ghostT > 0.8 then ghost = math.max(shownHealth, ghost - 60 * (1 / 60)) end
	setBar(shownHealth, math.max(shownHealth, ghost))
end)

-- ============================================================
-- tidy the older test HUDs (FPControls' MechHUD); nothing is edited in their scripts
-- ============================================================
task.spawn(function()
	local mech = plr.PlayerGui:WaitForChild("MechHUD", 15)
	if not mech then return end
	for _, t in ipairs(mech:GetChildren()) do
		if t:IsA("TextLabel") then
			if t.TextSize == 24 and t.AnchorPoint == Vector2.new(1, 1) then
				t.Visible = false                                  -- old ammo text (now in the weapon panel)
			elseif t.AnchorPoint == Vector2.new(0, 1) then
				-- controls help: top-left, small
				t.AnchorPoint = Vector2.new(0, 0); t.Position = UDim2.fromOffset(16, 300); t.TextSize = 12
				t.TextTransparency = 0.25; t.TextYAlignment = Enum.TextYAlignment.Top; t.TextWrapped = true; t.Size = UDim2.fromOffset(340, 80)
			elseif t.AnchorPoint == Vector2.new(0.5, 0) then
				t.Position = UDim2.new(0.5, 0, 0, 104); t.TextSize = 14  -- cursor / lean status, below the top bar
			end
		end
	end
end)

-- ============================================================
-- PROMPTS: small clean indicator at the wall instead of the black box (prompts use Style Custom)
-- ============================================================
local promptUI = {}
PPS.PromptShown:Connect(function(pr)
	local kc = Binds.keyCode("Interact"); if kc then pr.KeyboardKeyCode = kc end -- rebindable Interact
	if pr.Style ~= Enum.ProximityPromptStyle.Custom or promptUI[pr] then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "PromptMark"; bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.ResetOnSpawn = false
	bb.Size = UDim2.fromOffset(150, 30); bb.Adornee = pr.Parent; bb.Parent = plr.PlayerGui -- BillboardGuis do not render inside a ScreenGui
	local key = box(bb, UDim2.fromOffset(0, 2), UDim2.fromOffset(26, 26), WHITE, 0.05); corner(key, UDim.new(0, 5))
	local kt = text(key, Binds.label("Interact"), 15, DARK, FB, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	local fill = box(key, UDim2.fromOffset(0, 24), UDim2.fromOffset(0, 2), GOLD, 0) -- hold progress along the key's base
	local lab = text(bb, pr.ActionText, 15, WHITE, FB, UDim2.fromOffset(32, 0), UDim2.fromOffset(118, 30), Enum.TextXAlignment.Left)
	lab.TextStrokeTransparency = 0.5
	local holding, t0 = false, 0
	local c1 = pr.PromptButtonHoldBegan:Connect(function() holding, t0 = true, os.clock() end)
	local c2 = pr.PromptButtonHoldEnded:Connect(function() holding = false; fill.Size = UDim2.fromOffset(0, 2) end)
	local c3 = RunService.RenderStepped:Connect(function()
		kt.Text = Binds.label("Interact"); lab.Text = pr.ActionText
		if holding and pr.HoldDuration > 0 then fill.Size = UDim2.fromOffset(26 * math.min(1, (os.clock() - t0) / pr.HoldDuration), 2) end
	end)
	promptUI[pr] = {bb, c1, c2, c3}
end)
PPS.PromptHidden:Connect(function(pr)
	local u = promptUI[pr]; if not u then return end
	promptUI[pr] = nil
	u[1]:Destroy(); u[2]:Disconnect(); u[3]:Disconnect(); u[4]:Disconnect()
end)

-- ============================================================
-- PING (Z): yellow marker with the player's slot number; one per player, 10 s
-- ============================================================
task.spawn(function()
	local pingRemote = RS:WaitForChild("MechRemotes"):WaitForChild("Ping", 30)
	if not pingRemote then return end
	local PING_LIFE = 10
	local pings = {} -- one marker per player: a new ping moves it and restarts its 10 s
	local function makeMarker(slot)
		local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
		a.Transparency = 1; a.Size = Vector3.new(0.2, 0.2, 0.2); a.Parent = workspace.CurrentCamera
		local bb = Instance.new("BillboardGui")
		bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.Size = UDim2.fromOffset(34, 60); bb.Adornee = a
		bb.SizeOffset = Vector2.new(0, 0.5); bb.ResetOnSpawn = false; bb.Parent = plr.PlayerGui
		local d = box(bb, UDim2.fromOffset(17, 15), UDim2.fromOffset(22, 22), OBJ, 0)
		d.AnchorPoint = Vector2.new(0.5, 0.5); d.Rotation = 45; stroke(d, Color3.fromRGB(30, 30, 0), 1.5, 0.2)
		local t = text(bb, tostring(slot or 1), 17, DARK, FX, UDim2.fromOffset(0, 4), UDim2.fromOffset(34, 22)); t.ZIndex = 3
		box(bb, UDim2.fromOffset(16, 30), UDim2.fromOffset(2, 16), OBJ, 0.1)
		local dist = text(bb, "", 12, OBJ, FB, UDim2.fromOffset(-20, 44), UDim2.fromOffset(74, 14))
		dist.TextStrokeTransparency = 0.5
		local m = {part = a, bb = bb, label = t}
		m.conn = RunService.RenderStepped:Connect(function()
			dist.Text = string.format("%dm", math.floor((cam.CFrame.Position - a.Position).Magnitude / 3.25 + 0.5))
		end)
		return m
	end
	pingRemote.OnClientEvent:Connect(function(pos, slot, who)
		local key = who or "?"
		local m = pings[key]
		if not m then m = makeMarker(slot); pings[key] = m end
		m.part.Position = pos; m.label.Text = tostring(slot or 1)
		local stamp = os.clock(); m.stamp = stamp
		task.delay(PING_LIFE, function()
			if pings[key] ~= m or m.stamp ~= stamp then return end -- moved since: that ping's own timer runs
			pings[key] = nil; m.conn:Disconnect(); m.bb:Destroy(); m.part:Destroy()
		end)
	end)
end)

-- Game-wide HUD (layout from Mark's reference screenshot, own art).
-- Designed at 1920x1080 and scaled to the screen height.
-- Reads: ReplicatedStorage.HUD.MatchState (scores, timer, rosters, written by MatchServer; your own team is
-- always drawn on the left, whichever of Blue / Orange it is),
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
local function watchPad(draw)
	game:GetService("UserInputService"):GetPropertyChangedSignal("PreferredInput"):Connect(draw)
	plr.AttributeChanged:Connect(function(a) if a:sub(1, 4) == "Pad_" then draw() end end)
end
local PPS = game:GetService("ProximityPromptService")
local Loadouts = require(RS:WaitForChild("Loadouts"))
local Look = require(RS:WaitForChild("Interface"))

-- ===== palette / fonts =====
local WHITE = Color3.fromRGB(245, 245, 240)
local NAVY = Color3.fromRGB(30, 30, 34)          -- cut-outs inside the white emblem / role art
local OBJ = Color3.fromRGB(255,214,32)
local FEED_O = Color3.fromRGB(238, 132, 52)
local FEED_B = Color3.fromRGB(30, 134, 214)
local DARK = Color3.fromRGB(16, 16, 16)
local FAM = "rbxasset://fonts/families/BuilderSans.json"
local FB = Font.new(FAM, Enum.FontWeight.Bold)
local FX = Font.new(FAM, Enum.FontWeight.ExtraBold)
local FM = Font.new(FAM, Enum.FontWeight.Medium)
-- condensed numerals (health, ammo, timer) like the reference
local OSW = "rbxasset://fonts/families/Oswald.json"
local FNS = Font.new(OSW, Enum.FontWeight.SemiBold)
local FNM = Font.new(OSW, Enum.FontWeight.Medium)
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

-- ===== icons (all original, drawn from shapes; flat white silhouettes like the reference) =====
local Icons = {}
function Icons.rifle(c, col)      -- 64 x 22, assault rifle, muzzle right
	rect(c, 0, 5, 3, 11, col, nil, 1)                       -- butt plate
	rect(c, 2, 7, 11, 6, col); rect(c, 2, 12, 8, 3, col, 8)  -- stock
	rect(c, 12, 5, 24, 8, col, nil, 1)                      -- receiver
	rect(c, 35, 6, 16, 6, col, nil, 1)                      -- handguard
	rect(c, 50, 8, 11, 2, col); rect(c, 59, 7, 5, 4, col)   -- barrel + muzzle
	rect(c, 15, 3, 20, 2, col); rect(c, 19, 0, 10, 4, col, nil, 1) -- rail + optic
	rect(c, 27, 12, 6, 10, col, 14, 1)                      -- magazine
	rect(c, 15, 12, 5, 8, col, -16, 1)                      -- grip
end
function Icons.smg(c, col)        -- 64 x 22, compact SMG with folding stock
	rect(c, 4, 7, 10, 2, col); rect(c, 4, 7, 2, 8, col); rect(c, 4, 13, 8, 2, col)
	rect(c, 13, 4, 23, 8, col, nil, 1)
	rect(c, 35, 6, 9, 5, col, nil, 1); rect(c, 43, 7, 7, 3, col)
	rect(c, 18, 1, 9, 4, col, nil, 1)
	rect(c, 27, 12, 5, 10, col, nil, 1)
	rect(c, 16, 11, 5, 8, col, -14, 1)
end
function Icons.pistol(c, col)     -- 64 x 22, handgun
	rect(c, 18, 3, 28, 6, col, nil, 1); rect(c, 44, 4, 3, 3, col)
	rect(c, 20, 8, 22, 3, col)
	rect(c, 20, 10, 8, 12, col, -14, 2)
	rect(c, 29, 11, 6, 2, col); rect(c, 34, 11, 2, 4, col)
end
function Icons.M4(c, col)         -- 64 x 22, carbine with a collapsing stock and a front sight tower
	rect(c, 0, 5, 9, 4, col, nil, 1); rect(c, 0, 5, 3, 9, col, nil, 1); rect(c, 3, 9, 6, 2, col, 12) -- stock
	rect(c, 9, 6, 6, 2, col)
	rect(c, 14, 5, 17, 8, col, nil, 1)
	rect(c, 30, 5, 17, 6, col, nil, 1)
	rect(c, 47, 7, 14, 2, col); rect(c, 50, 2, 2, 6, col); rect(c, 60, 6, 4, 4, col)
	rect(c, 14, 3, 32, 2, col); rect(c, 18, 0, 9, 4, col, nil, 1)
	rect(c, 25, 12, 5, 9, col, 9, 1); rect(c, 14, 12, 4, 8, col, -18, 1)
end
function Icons.R4C(c, col)        -- the short one, with a grip under the handguard
	rect(c, 3, 5, 9, 4, col, nil, 1); rect(c, 3, 5, 3, 9, col, nil, 1)
	rect(c, 12, 6, 6, 2, col)
	rect(c, 17, 5, 17, 8, col, nil, 1)
	rect(c, 33, 5, 19, 6, col, nil, 1); rect(c, 42, 11, 4, 8, col, nil, 1)
	rect(c, 52, 7, 5, 2, col); rect(c, 56, 6, 5, 4, col)
	rect(c, 17, 3, 34, 2, col); rect(c, 21, 0, 9, 4, col, nil, 1)
	rect(c, 28, 12, 5, 9, col, 9, 1); rect(c, 17, 12, 4, 8, col, -18, 1)
end
function Icons.AK12(c, col)       -- curved magazine, gas tube over the barrel
	rect(c, 0, 5, 3, 11, col, nil, 1); rect(c, 2, 6, 12, 4, col); rect(c, 2, 11, 9, 2, col, -14)
	rect(c, 13, 5, 20, 7, col, nil, 1)
	rect(c, 32, 5, 14, 6, col, nil, 1); rect(c, 45, 4, 8, 3, col)
	rect(c, 46, 8, 14, 2, col); rect(c, 53, 3, 2, 6, col); rect(c, 58, 7, 6, 4, col)
	rect(c, 15, 3, 30, 2, col); rect(c, 19, 0, 8, 4, col, nil, 1)
	rect(c, 27, 11, 6, 6, col, 10, 1); rect(c, 30, 15, 6, 6, col, 28, 1)
	rect(c, 15, 11, 4, 9, col, -18, 1)
end
function Icons.F2(c, col)         -- bullpup: long carry handle, magazine behind the grip
	rect(c, 4, 6, 26, 9, col, nil, 2); rect(c, 4, 6, 4, 12, col, nil, 1)
	rect(c, 28, 7, 20, 7, col, nil, 1)
	rect(c, 20, 1, 27, 3, col, nil, 1); rect(c, 20, 2, 3, 6, col); rect(c, 44, 2, 3, 6, col)
	rect(c, 47, 9, 13, 2, col); rect(c, 57, 8, 6, 4, col)
	rect(c, 16, 14, 6, 8, col, nil, 1); rect(c, 30, 13, 4, 8, col, -12, 1)
	rect(c, 34, 18, 11, 2, col); rect(c, 43, 13, 2, 6, col)
end
function Icons.M590A1(c, col)     -- pump shotgun: barrel over a tube
	rect(c, 0, 8, 3, 9, col, nil, 1); rect(c, 2, 9, 14, 4, col, -8, 1); rect(c, 2, 11, 9, 4, col, nil, 1)
	rect(c, 14, 5, 15, 8, col, nil, 1)
	rect(c, 28, 5, 36, 3, col); rect(c, 28, 9, 30, 3, col, nil, 1)
	rect(c, 36, 8, 13, 6, col, nil, 1)
	rect(c, 61, 3, 2, 3, col); rect(c, 18, 3, 4, 2, col)
	rect(c, 19, 13, 7, 2, col); rect(c, 12, 11, 4, 7, col, 24, 1)
end
function Icons.ITA12(c, col)      -- short pump shotgun: pistol grip and no stock
	rect(c, 14, 4, 20, 9, col, nil, 2); rect(c, 33, 4, 27, 3, col); rect(c, 33, 8, 23, 3, col, nil, 1)
	rect(c, 38, 7, 13, 6, col, nil, 1); rect(c, 38, 11, 3, 5, col, 8)
	rect(c, 17, 2, 14, 2, col); rect(c, 57, 1, 2, 3, col)
	rect(c, 14, 11, 6, 11, col, 14, 2); rect(c, 21, 13, 7, 2, col)
end
function Icons.TCSG12(c, col)     -- rifle-shaped shotgun: fat handguard, deep straight magazine
	rect(c, 0, 5, 3, 11, col, nil, 1); rect(c, 2, 6, 13, 6, col)
	rect(c, 14, 5, 19, 8, col, nil, 1)
	rect(c, 33, 4, 17, 8, col, nil, 2)
	rect(c, 50, 6, 12, 4, col); rect(c, 52, 2, 2, 5, col)
	rect(c, 14, 3, 19, 2, col); rect(c, 19, 0, 9, 4, col, nil, 1)
	rect(c, 25, 12, 7, 10, col, 4, 1); rect(c, 14, 12, 4, 8, col, -18, 1)
end
Icons.P90 = Icons.smg
Icons.L85, Icons.AUG, Icons.G36C, Icons.C416, Icons.SR25, Icons.M249 = Icons.F2, Icons.F2, Icons.R4C, Icons.R4C, Icons.M4, Icons.AK12 -- (the nearest shape)
Icons.UMP, Icons.EVO, Icons.Vector = Icons.smg, Icons.smg, Icons.smg
Icons.MP7, Icons.MP5, Icons.VSN = Icons.smg, Icons.smg, Icons.smg
Icons.Ridgeback, Icons.Hornet, Icons.Warden = Icons.rifle, Icons.smg, Icons.pistol
function Icons.camera(c)          -- 30 x 20, drone camera
	rect(c, 0, 2, 20, 16, WHITE, nil, 3)
	local clip = box(c, UDim2.fromOffset(20, 0), UDim2.fromOffset(10, 20), WHITE, 1); clip.ClipsDescendants = true
	local wing = rect(clip, 3, 3, 14, 14, WHITE); wing.Rotation = 45
	rect(c, 4, 6, 9, 4, DARK, nil, 1).ZIndex = 2
end
function Icons.pin(c)             -- 20 x 28, map pin
	local head = rect(c, 1, 0, 18, 18, WHITE); corner(head)
	local tip = rect(c, 4, 8, 12, 12, WHITE); tip.Rotation = 45
	local hole = rect(c, 6, 5, 8, 8, DARK); corner(hole); hole.ZIndex = 3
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
	rect(c, 2, 0, 26, 20, col, nil, 3)
	local tip = rect(c, 6, 10, 18, 18, col); tip.Rotation = 45
	rect(c, 13, 4, 4, 18, NAVY).ZIndex = 2
end
function Icons.swords(c, col)     -- 40 x 40 (attackers): two crossed swords, each drawn upright in its own rotated layer
	for _, r in ipairs({45, -45}) do
		local l = box(c, UDim2.fromOffset(0, 0), UDim2.fromOffset(40, 40), WHITE, 1); l.Rotation = r
		rect(l, 18.5, 1, 3, 27, col, nil, 1)      -- blade
		rect(l, 13, 27, 14, 3, col, nil, 1)       -- cross guard
		rect(l, 18.5, 30, 3, 6, col)              -- grip
		rect(l, 17.5, 36, 5, 3, col, nil, 1)      -- pommel
	end
end
function Icons.headshot(c)        -- 24 x 24
	ring(c, 2, 2, 20, WHITE, 2)
	rect(c, 11, 0, 2, 7); rect(c, 11, 17, 2, 7); rect(c, 0, 11, 7, 2); rect(c, 17, 11, 7, 2)
	local d = rect(c, 10, 10, 4, 4); corner(d)
end
function Icons.stance(c, stance)  -- clear silhouettes: standing / crouched / lying flat (22 x 46, prone 44 x 46)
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
-- key prompt: small round off-white badge with the bound KEYBOARD key in dark letters
-- (one character = circle, longer labels such as SHIFT / MMB = pill). Returns the badge and its width.
local BADGE = 20
local BADGE_COL = Color3.fromRGB(236, 236, 234)
local function badgeWidth(label) return #label <= 1 and BADGE or (#label * 7 + 12) end
function Icons.keycap(c, label, w)
	w = w or badgeWidth(label)
	local k = rect(c, 0, 0, w, BADGE, BADGE_COL); corner(k)
	local t = text(k, label, #label > 2 and 10 or 13, DARK, FX, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	t.ZIndex = 3
	return k, w
end
function Icons.frag(c, col)       -- 18 x 24, round grenade with fuse + spoon
	col = col or WHITE
	local b = rect(c, 1, 7, 16, 17, col); corner(b)
	rect(c, 5, 3, 7, 6, col, nil, 1); rect(c, 11, 4, 3, 13, col, 14, 1)
	ring(c, 1, 0, 6, col, 1.5)
end
function Icons.flash(c, col)      -- 14 x 24, stun grenade: can with cap + spoon, vent slots
	col = col or WHITE
	rect(c, 1, 6, 12, 18, col, nil, 2)
	for i = 0, 2 do rect(c, 4, 11 + i * 4, 6, 2, DARK).ZIndex = 2 end
	rect(c, 4, 2, 6, 5, col, nil, 1); rect(c, 10, 2, 3, 11, col, 10, 1)
end
function Icons.charge(c, col)     -- 26 x 18, folded breach pad
	col = col or WHITE
	rect(c, 0, 3, 26, 15, col, nil, 2)
	for i = 0, 2 do rect(c, 3, 6 + i * 4, 6, 2, DARK).ZIndex = 2; rect(c, 17, 6 + i * 4, 6, 2, DARK).ZIndex = 2 end
	local w = rect(c, 10, 6, 6, 9, DARK, nil, 1); w.ZIndex = 2
	rect(c, 18, 0, 6, 4, col, nil, 1)
end
-- the other gadgets, each on a 26 x 24 canvas
function Icons.Smoke(c, col)
	rect(c, 8, 7, 10, 17, col, nil, 2); rect(c, 8, 13, 10, 3, DARK).ZIndex = 2; rect(c, 11, 2, 5, 5, col, nil, 1); rect(c, 17, 3, 3, 12, col, 8, 1)
end
function Icons.EMP(c, col)
	corner(rect(c, 5, 6, 17, 17, col)); rect(c, 9, 1, 9, 5, col, nil, 1)
	rect(c, 14, 8, 3, 7, DARK, 25).ZIndex = 2; rect(c, 11, 13, 6, 2, DARK).ZIndex = 2; rect(c, 11, 14, 3, 7, DARK, 25).ZIndex = 2
end
function Icons.Impact(c, col)
	corner(rect(c, 5, 6, 17, 17, col)); rect(c, 9, 1, 9, 5, col, nil, 1)
	for i = 0, 2 do rect(c, 6, 10 + i * 4, 15, 1, DARK).ZIndex = 2 end
end
function Icons.HardBreach(c, col)
	rect(c, 2, 1, 22, 22, col, nil, 3); local h = rect(c, 7, 6, 12, 12, DARK); corner(h); h.ZIndex = 2
end
function Icons.Claymore(c, col)
	rect(c, 3, 6, 20, 11, col, nil, 3); rect(c, 10, 2, 6, 5, col, nil, 1); rect(c, 6, 16, 2, 7, col, 12); rect(c, 18, 16, 2, 7, col, -12)
end
function Icons.Shield(c, col)
	rect(c, 3, 2, 20, 21, col, nil, 2); rect(c, 12, 2, 2, 21, DARK).ZIndex = 2
	rect(c, 5, 8, 6, 3, DARK, -30).ZIndex = 2; rect(c, 15, 8, 6, 3, DARK, 30).ZIndex = 2
end
function Icons.C4(c, col)
	rect(c, 5, 3, 16, 20, col, nil, 2); rect(c, 10, 3, 1, 20, DARK).ZIndex = 2; rect(c, 15, 3, 1, 20, DARK).ZIndex = 2; rect(c, 3, 9, 20, 3, DARK).ZIndex = 2; rect(c, 17, 0, 2, 5, col)
end
function Icons.Wire(c, col)
	for i = 0, 2 do ring(c, i * 7, 6, 12, col, 2) end
	for i = 0, 2 do rect(c, 5 + i * 7, 2, 2, 6, col, 35); rect(c, 5 + i * 7, 16, 2, 6, col, -35) end
end
function Icons.Alarm(c, col)
	corner(rect(c, 8, 8, 10, 10, col)); ring(c, 3, 3, 20, col, 2); local d = rect(c, 12, 12, 2, 2, DARK); d.ZIndex = 2
end
function Icons.BPCam(c, col)
	rect(c, 1, 3, 3, 18, col, nil, 1); rect(c, 22, 3, 3, 18, col, nil, 1); rect(c, 4, 4, 18, 2, col); rect(c, 4, 18, 18, 2, col)
	corner(rect(c, 8, 7, 10, 10, col)); local l = rect(c, 11, 10, 4, 4, DARK); corner(l); l.ZIndex = 2
end
function Icons.Drone(c, col)
	col = col or WHITE
	rect(c, 1, 3, 6, 18, col, nil, 2); rect(c, 19, 3, 6, 18, col, nil, 2); rect(c, 7, 8, 12, 8, col); local l = rect(c, 11, 10, 4, 4, DARK); corner(l); l.ZIndex = 2
end
Icons.Frag, Icons.Flash, Icons.Breach = Icons.frag, Icons.flash, Icons.charge
local ICON_SIZE = {Frag = {18, 24}, Flash = {14, 24}, Breach = {26, 18}} -- the rest are 26 x 24
function Icons.mouseMid(c)        -- 16 x 24, mouse with the middle button / wheel marked
	rect(c, 0, 0, 16, 24, BADGE_COL, nil, 8)
	rect(c, 0, 10, 16, 1, DARK).ZIndex = 2
	rect(c, 6, 2, 4, 7, DARK, nil, 2).ZIndex = 3
end
function Icons.ability(c)         -- small device icon for the gadget panel
	rect(c, 4, 2, 14, 22, WHITE, -18, 6)
	rect(c, 8, 0, 6, 6, WHITE, -18, 2)
end

-- operator emblems (placeholder art: each a simple original shape)
local OPS = {
	Anvil = {"square", Color3.fromRGB(205, 210, 214)}, Wren = {"diamond", Color3.fromRGB(190, 220, 200)},
	Lattice = {"grid", Color3.fromRGB(235, 235, 235)}, Ember = {"flame", Color3.fromRGB(240, 170, 120)},
	Halo = {"ring", Color3.fromRGB(240, 244, 236)},
	Volt = {"bolt", Color3.fromRGB(150, 210, 90)}, Mako = {"fin", Color3.fromRGB(245, 245, 245)},
	Spur = {"star", Color3.fromRGB(235, 235, 235)}, Talon = {"claw", Color3.fromRGB(230, 230, 230)},
	Orbit = {"orbit", Color3.fromRGB(225, 232, 240)}, Recruit = {"helmet", Color3.fromRGB(235, 236, 232)},
}
local function emblem(c, op, dim)
	if Loadouts.ById[op] then
		require(RS:WaitForChild("OperatorIcons")).Put(c, Loadouts.ById[op], 0, 0, 40).ImageTransparency = dim and 0.5 or 0
		return
	end
	local e = OPS[op] or {"square", WHITE}
	local col = e[2]
	local s = e[1]
	if s == "helmet" then Loadouts.RecruitEmblem(function(x, y, w, h, color, r) rect(c, x, y, w, h, color, nil, r) end, col, NAVY)
	elseif s == "square" then rect(c, 8, 8, 24, 24, col, nil, 4); rect(c, 14, 14, 12, 12, NAVY, nil, 2)
	elseif s == "diamond" then rect(c, 9, 9, 22, 22, col, 45); rect(c, 15, 15, 10, 10, NAVY, 45)
	elseif s == "grid" then for i = 0, 2 do for j = 0, 2 do rect(c, 6 + i * 10, 6 + j * 10, 8, 8, col, nil, 1) end end
	elseif s == "flame" then rect(c, 10, 12, 20, 20, col, 45, 10); rect(c, 16, 6, 8, 14, col, 20, 4)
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
-- TOP BAR (match): from the match top-bar references (1080p). One flat strip, 66 tall, flush with the
-- top edge: your team's five portraits on a red base (white health dashes under each, a red line
-- under the living), then a dark-red score box (role icon + score), the timer on a faint dark
-- backing, the enemy score box (dark brown) and the enemy portraits on an orange base.
-- ============================================================
local TB_H = 66
local RED_TEAM, RED_TEAM_D = Color3.fromRGB(196, 38, 40), Color3.fromRGB(112, 22, 24)
local ORG_TEAM, ORG_TEAM_D = Color3.fromRGB(205, 110, 44), Color3.fromRGB(78, 44, 24)
local PORTRAIT = Color3.fromRGB(34, 34, 38)
local top = box(root, UDim2.new(0.5, -960, 0, 0), UDim2.fromOffset(1920, 90), WHITE, 1, "TopBar")
local function gradient(f, c0, c1, rot)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c0, c1); g.Rotation = rot or 0; g.Parent = f
	return g
end
-- team reinforcements: small dark tag left of your roster (hidden when the match gives none)
local reinfBox = box(top, UDim2.fromOffset(444, 0), UDim2.fromOffset(72, TB_H), Color3.fromRGB(14, 14, 16), 0.25, "Reinforcements")
local reinfIcon = canvas(reinfBox, UDim2.fromOffset(22, TB_H / 2), 34, 30); Icons.reinforce(reinfIcon)
local reinfScale = Instance.new("UIScale"); reinfScale.Scale = 0.62; reinfScale.Parent = reinfIcon
local reinfText = text(reinfBox, "10", 30, WHITE, FNS, UDim2.fromOffset(36, 0), UDim2.fromOffset(32, TB_H))
-- rosters
local slotsBlue, slotsOrange = {}, {}
local SLOT_W = 53
local baseB = box(top, UDim2.fromOffset(520, 0), UDim2.fromOffset(SLOT_W * 5, TB_H), WHITE, 0, "TeamBase")
gradient(baseB, Color3.fromRGB(150, 28, 30), RED_TEAM, 90)
for i = 1, 5 do
	local f = box(top, UDim2.fromOffset(520 + (i - 1) * SLOT_W, 0), UDim2.fromOffset(SLOT_W, TB_H), WHITE, 1)
	local line = box(f, UDim2.new(0, 3, 1, -3), UDim2.new(1, -6, 0, 3), WHITE, 0.1) -- under your own slot
	slotsBlue[i] = {bg = f, line = line}
end
-- your score box
local scoreB = box(top, UDim2.fromOffset(785, 0), UDim2.fromOffset(115, TB_H), WHITE, 0.08, "TeamScore")
gradient(scoreB, RED_TEAM_D, Color3.fromRGB(150, 30, 32), 0)
local roleIconB = canvas(top, UDim2.fromOffset(812, TB_H / 2), 30, 36)
local blueScore = text(top, "0", 46, WHITE, FNM, UDim2.fromOffset(836, 0), UDim2.fromOffset(56, TB_H))
-- timer
local timerBg = box(top, UDim2.fromOffset(900, 0), UDim2.fromOffset(120, TB_H), Color3.fromRGB(8, 8, 10), 0.7)
local timer = text(top, "0:00", 44, WHITE, FNM, UDim2.fromOffset(900, 0), UDim2.fromOffset(120, TB_H))
timer.TextStrokeTransparency = 0.85
-- training layout of the card + timer pair (1080p): card 42 x 74, timer box 112 x 54, 48 px from the top
local OPC_W, OPC_H, TIMER_W, TIMER_H, TOP_Y = 42, 74, 112, 54, 48
local TOP_X = 960 - (OPC_W + TIMER_W) // 2
-- your operator's icon card left of the timer in training (light card, dark emblem, red band along the bottom)
local opBox = box(top, UDim2.fromOffset(TOP_X, TOP_Y), UDim2.fromOffset(OPC_W, OPC_H), Color3.fromRGB(226, 228, 226), 0.05, "OpIcon")
local opBand = box(opBox, UDim2.new(0, 0, 1, -15), UDim2.new(1, 0, 0, 15), RED, 0)
local opName = text(opBand, "", 7, WHITE, FX, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
local opEmb = canvas(opBox, UDim2.new(0.5, 0, 0, 28), 40, 40)
local opEmbScale = Instance.new("UIScale"); opEmbScale.Scale = 0.85; opEmbScale.Parent = opEmb
-- enemy score box
box(top, UDim2.fromOffset(1020, 0), UDim2.fromOffset(115, TB_H), ORG_TEAM_D, 0.08, "EnemyScore")
local orangeScore = text(top, "0", 46, WHITE, FNM, UDim2.fromOffset(1028, 0), UDim2.fromOffset(56, TB_H))
local roleIconO = canvas(top, UDim2.fromOffset(1104, TB_H / 2), 40, 40)
local baseO = box(top, UDim2.fromOffset(1135, 0), UDim2.fromOffset(SLOT_W * 5, TB_H), WHITE, 0, "EnemyBase")
do -- the two teams' colours on the bar, as the player has them
	local gradB, gradS, gradO = baseB.UIGradient, scoreB.UIGradient, gradient(baseO, Color3.fromRGB(150, 74, 30), ORG_TEAM, 90)
	local scoreO = top.EnemyScore
	local function deep(c, k) return c:Lerp(Color3.new(), k) end
	local function paint()
		local us, them = Look.Colour("TeamColour"), Look.Colour("EnemyColour")
		if us then us = deep(us, .25) end -- (white portraits stand on it)
		if them then them = deep(them, .25) end
		gradB.Color = ColorSequence.new(us and deep(us, .25) or Color3.fromRGB(150, 28, 30), us or RED_TEAM)
		gradS.Color = ColorSequence.new(us and deep(us, .5) or RED_TEAM_D, us and deep(us, .25) or Color3.fromRGB(150, 30, 32))
		gradO.Color = ColorSequence.new(them and deep(them, .25) or Color3.fromRGB(150, 74, 30), them or ORG_TEAM)
		scoreO.BackgroundColor3 = them and deep(them, .6) or ORG_TEAM_D
	end
	paint(); Look.Changed({"TeamColour", "EnemyColour"}, paint)
end
for i = 1, 5 do
	local f = box(top, UDim2.fromOffset(1135 + (i - 1) * SLOT_W, 0), UDim2.fromOffset(SLOT_W, TB_H), WHITE, 1)
	slotsOrange[i] = {bg = f}
end
local statusText = text(root, "", 15, Color3.fromRGB(225, 225, 225), FM, UDim2.new(0.5, -200, 0, TB_H + 6), UDim2.fromOffset(400, 20))
statusText.TextStrokeTransparency = 0.7

local function fillSlot(slot, data, team)
	for _, c in ipairs(slot.bg:GetChildren()) do if c ~= slot.line then c:Destroy() end end
	if data.empty then -- fewer than five players
		slot.bg.BackgroundTransparency = 1
		if slot.line then slot.line.Visible = false end
		return
	end
	local alive, unknown, isSelf = data.alive, data.unknown, data.self
	-- the selected (your own) slot is a light-grey tile, the rest show the team base through
	slot.bg.BackgroundColor3 = Color3.fromRGB(205, 205, 205)
	slot.bg.BackgroundTransparency = (isSelf and alive) and 0.55 or 1
	if slot.line then slot.line.Visible = isSelf == true and alive == true end
	-- dark portrait square
	local p = box(slot.bg, UDim2.fromOffset(6, 6), UDim2.fromOffset(SLOT_W - 12, SLOT_W - 15), PORTRAIT, alive and 0.15 or 0.5)
	local c = canvas(p, UDim2.fromScale(0.5, 0.5), 40, 40)
	local sc = Instance.new("UIScale"); sc.Scale = 0.85; sc.Parent = c
	if unknown then
		text(c, "?", 30, alive and WHITE or Color3.fromRGB(150, 150, 150), FX, UDim2.fromOffset(0, 0), UDim2.fromOffset(40, 40))
	else
		emblem(c, data.op, not alive)
	end
	if alive and team == "Blue" then
		if data.down then box(p, UDim2.new(0, 0, 0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(200, 34, 30), 0.35) end -- bleeding out
		-- alive teammate: short white health marks under the portrait
		local m = canvas(slot.bg, UDim2.fromOffset(SLOT_W / 2, TB_H - 13), 34, 3)
		rect(m, 0, 0, 15, 3, WHITE); rect(m, 18, 0, 11, 3, WHITE); rect(m, 31, 0, 3, 3, WHITE)
	elseif not alive then
		local m = canvas(slot.bg, UDim2.fromOffset(SLOT_W / 2, TB_H - 12), 16, 16)
		xMark(m, 0, 0, Color3.fromRGB(235, 235, 235))
	end
end

local function training() return MS:GetAttribute("Mode") == "Training" end
local function onOrange() return plr:GetAttribute("HUDTeam") == "Orange" end
-- "Blue" means your side of the top bar: swap the data when you play for Orange
local function side(team) if onOrange() then return team == "Blue" and "Orange" or "Blue" end return team end
local function rosterData(team, i)
	local f = MS:FindFirstChild(side(team))
	local s = f and f:FindFirstChild("Slot" .. i)
	if not s then return {alive = false, op = "", unknown = true} end
	local d = {alive = s:GetAttribute("Alive") == true, op = s:GetAttribute("Operator"), unknown = s:GetAttribute("Unknown") == true,
		self = s:GetAttribute("Self") == true, down = s:GetAttribute("Down") == true}
	if not training() then
		d.self = s:GetAttribute("UserId") == plr.UserId; d.empty = s:GetAttribute("Empty") == true
	elseif d.self then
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
	local blueDef = ((MS:GetAttribute("BlueRole") or "Defense") == "Defense") ~= onOrange()
	if blueDef then
		roleIconB.Size = UDim2.fromOffset(30, 36)
		Icons.shield(roleIconB, WHITE); roleIconO.Size = UDim2.fromOffset(40, 40); Icons.swords(roleIconO, WHITE)
	else
		roleIconB.Size = UDim2.fromOffset(40, 40); Icons.swords(roleIconB, WHITE); Icons.shield(roleIconO, WHITE)
	end
end
-- Training (MatchState.Mode = "Training") has no time limit: see refreshTimer / applyMode
local function refreshScores()
	blueScore.Text = tostring(MS:GetAttribute(side("Blue") .. "Score") or 0)
	orangeScore.Text = tostring(MS:GetAttribute(side("Orange") .. "Score") or 0)
	statusText.Text = MS:GetAttribute("Status") or ""
	local r = MS:GetAttribute("TeamReinforcements")
	reinfText.Text = r and tostring(r) or ""
	reinfBox.Visible = r ~= nil and not training()
end
-- Training (MatchState.Mode = "Training"): no time limit, so the top shows only the timer box with an infinity sign.
-- Everything else on the top bar is kept for matches and just hidden here.
local function refreshTimer()
	if training() then
		-- as in the full-screen reference: small light operator card (red name band) with a
		-- see-through black timer box beside it, a little down from the top edge, centred as a pair
		opBox.Position = UDim2.fromOffset(TOP_X, TOP_Y); opBox.Size = UDim2.fromOffset(OPC_W, OPC_H)
		timerBg.Position = UDim2.fromOffset(TOP_X + OPC_W, TOP_Y + 1); timerBg.Size = UDim2.fromOffset(TIMER_W, TIMER_H)
		timerBg.BackgroundColor3 = Color3.fromRGB(8, 8, 10); timerBg.BackgroundTransparency = 0.45
		timer.TextColor3 = WHITE
		local ends = MS:GetAttribute("HouseEnds") -- the clear-the-house drill has a clock; without one it's unlimited
		if ends then
			local t = math.max(0, math.ceil(ends - workspace:GetServerTimeNow()))
			timer.Text = string.format("%d:%02d", t // 60, t % 60); timer.FontFace = FNM; timer.TextSize = 36
		else timer.Text = "\u{221E}"; timer.FontFace = FB; timer.TextSize = 54 end
		timer.Position = UDim2.fromOffset(TOP_X + OPC_W, TOP_Y - 2); timer.Size = UDim2.fromOffset(TIMER_W, TIMER_H)
		return
	end
	timer.FontFace = FNM; timer.TextSize = 44; timer.Position = UDim2.fromOffset(900, 0); timer.Size = UDim2.fromOffset(120, TB_H)
	timerBg.Position = UDim2.fromOffset(900, 0); timerBg.Size = UDim2.fromOffset(120, TB_H)
	timerBg.BackgroundColor3 = Color3.fromRGB(8, 8, 10); timerBg.BackgroundTransparency = 0.7
	local t = math.ceil(MS:GetAttribute("TimeLeft") or 0)
	timer.Text = string.format("%d:%02d", t // 60, t % 60)
	local phase = MS:GetAttribute("Phase")
	timer.TextColor3 = (phase == "Planted" or phase == "Action" and t <= 15) and RED or WHITE
end
local function applyMode()
	local tr = training()
	for _, c in ipairs(top:GetChildren()) do
		-- match: the full strip (no operator card, as in the match references); training: card + timer only
		if c:IsA("GuiObject") then c.Visible = tr and (c == timerBg or c == timer or c == opBox) or (not tr and c ~= opBox) end
	end
	reinfBox.Visible = not tr and MS:GetAttribute("TeamReinforcements") ~= nil
	statusText.Visible = not tr
	refreshTimer()
end
MS.AttributeChanged:Connect(function(a)
	if a == "Mode" then applyMode(); refreshScores(); refreshRosters()
	elseif a == "TimeLeft" then refreshTimer()
	elseif a == "BlueRole" then refreshRoles()
	else refreshScores() end
end)
for _, d in ipairs(MS:GetDescendants()) do
	if d:IsA("Configuration") then d.AttributeChanged:Connect(refreshRosters) end
end
plr:GetAttributeChangedSignal("HUDTeam"):Connect(function() refreshRoles(); refreshScores(); refreshRosters() end)
refreshRoles(); refreshScores(); refreshRosters(); applyMode()
task.spawn(function() while true do if training() then refreshTimer() end; task.wait(0.25) end end)

-- ============================================================
-- BOTTOM LEFT: health + stance
-- ============================================================
-- From the health reference (1080p): condensed "110" with a smaller "/ 110" on its baseline, a white bar
-- in 50 HP blocks under it, and the FPS / PING boxes + place version along the bottom edge, which start
-- further left than the health block. The stance figure stands right of the bar.
local HX = 120                 -- left edge of the health number + bar
local STAT_X = 60              -- left edge of the FPS box
local BAR_W, BAR_H, BAR_GAP, CHUNK = 196, 18, 3, 50
local BAR_Y = -104             -- bar top, from the bottom edge
local healthNum = text(root, "100", 52, WHITE, FNM, UDim2.new(0, HX - 2, 1, BAR_Y - 4), UDim2.fromOffset(60, 52), Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom)
healthNum.AnchorPoint = Vector2.new(0, 1); healthNum.AutomaticSize = Enum.AutomaticSize.X
healthNum.TextStrokeTransparency = 0.85
local healthMax = text(root, "/ 100", 28, Color3.fromRGB(214, 220, 226), FNM, UDim2.new(0, HX + 70, 1, BAR_Y - 9), UDim2.fromOffset(80, 30), Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom)
healthMax.AnchorPoint = Vector2.new(0, 1); healthMax.TextStrokeTransparency = 0.85
local barBg = box(root, UDim2.new(0, HX, 1, BAR_Y), UDim2.fromOffset(BAR_W, BAR_H), WHITE, 1, "HealthBar")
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
		local bg = box(barBg, UDim2.fromOffset(x0, 0), UDim2.fromOffset(w, BAR_H), Color3.fromRGB(10, 10, 12), 0.6)
		local ghostF = box(bg, UDim2.fromOffset(0, 0), UDim2.fromScale(0, 1), WHITE, 0.6)
		local fill = box(bg, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(240, 240, 238), 0.04)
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
-- FPS / PING / VERSION row: thin grey-outlined see-through boxes, label in the top half, a hairline across
local STAT_W, STAT_H = 144, 30
local function statBox(x, label)
	local f = box(root, UDim2.new(0, x, 1, -31 - STAT_H), UDim2.fromOffset(STAT_W, STAT_H), Color3.fromRGB(30, 30, 32), 0.6)
	stroke(f, Color3.fromRGB(170, 170, 170), 1, 0.45)
	box(f, UDim2.fromOffset(0, STAT_H // 2), UDim2.new(1, 0, 0, 1), Color3.fromRGB(180, 180, 180), 0.55)
	local t = text(f, label, 13, Color3.fromRGB(232, 232, 232), FM, UDim2.fromOffset(5, 0), UDim2.new(1, -10, 0, STAT_H // 2), Enum.TextXAlignment.Left)
	return t
end
local fpsText = statBox(STAT_X, "FPS:")
local pingText = statBox(STAT_X + STAT_W + 6, "PING:")
local verText = text(root, "VERSION: " .. tostring(game.PlaceVersion), 13, Color3.fromRGB(220, 220, 220), FM,
	UDim2.new(0, STAT_X + 2 * STAT_W + 18, 1, -31 - 16), UDim2.fromOffset(200, 16), Enum.TextXAlignment.Left)
verText.TextTransparency = 0.3; verText.TextStrokeTransparency = 0.9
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
-- stance figure right of the bar, feet level with the bar's base (white, no caption, as in the reference)
local stanceIcon = canvas(root, UDim2.new(0, HX + BAR_W + 26, 1, BAR_Y + BAR_H), 22, 46, Vector2.new(0, 1))
local stanceScale = Instance.new("UIScale"); stanceScale.Scale = 0.9; stanceScale.Parent = stanceIcon
local curStance
local function setStance(s)
	s = s or "Stand"
	if s == curStance then return end
	curStance = s
	for _, c in ipairs(stanceIcon:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	stanceIcon.Size = s == "Prone" and UDim2.fromOffset(44, 46) or UDim2.fromOffset(22, 46)
	Icons.stance(stanceIcon, s)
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
		healthNum.TextColor3 = (k <= 0.25) and Color3.fromRGB(235, 64, 56) or WHITE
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
		healthMax.Position = UDim2.new(0, HX - 2 + healthNum.TextBounds.X / uiScale.Scale + 3, 1, BAR_Y - 9)
		task.wait(0.2)
	end
end)

-- ============================================================
-- BOTTOM CENTRE: room, compass, counts
-- ============================================================
-- From the action/compass references (1080p): a small see-through dark disc (88 px) with a lighter
-- centre, short white ticks at its rim and the letters just outside it (N on a small blue square, as in
-- every reference), the room name in clean white text above, and three white action icons to the left,
-- each with its round key badge under it.
local R = 44                       -- disc outer radius
local CY = 1080 - 105              -- compass centre (from the top, 1080p)
local roomText = text(root, "", 17, WHITE, FM, UDim2.new(0.5, -200, 1, -(1080 - CY) - 77 - 11), UDim2.fromOffset(400, 22))
roomText.TextStrokeTransparency = 0.6; roomText.TextStrokeColor3 = Color3.fromRGB(20, 20, 20)
local comp = box(root, UDim2.new(0.5, -R, 1, -(1080 - CY) - R), UDim2.fromOffset(R * 2, R * 2), WHITE, 1, "Compass")
do
	corner(box(comp, UDim2.fromOffset(0, 0), UDim2.fromOffset(R * 2, R * 2), Color3.fromRGB(14, 14, 16), 0.5))
	-- slightly darker outer band
	local band = box(comp, UDim2.fromOffset(1, 1), UDim2.fromOffset(R * 2 - 2, R * 2 - 2), WHITE, 1); corner(band)
	stroke(band, Color3.fromRGB(8, 8, 10), 5, 0.55)
	-- lighter see-through centre with a thin dark edge
	local CR = 17
	local ctr = box(comp, UDim2.fromOffset(R - CR, R - CR), UDim2.fromOffset(CR * 2, CR * 2), Color3.fromRGB(236, 232, 224), 0.62)
	corner(ctr); stroke(ctr, Color3.fromRGB(10, 10, 12), 2, 0.4)
	-- facing mark at the top of the disc
	local fm = box(comp, UDim2.fromOffset(R - 1, -3), UDim2.fromOffset(2, 9), WHITE, 0.05); fm.ZIndex = 4
end
local LETTER_R, TICK_R = R + 9, R - 4
local NBLUE = Color3.fromRGB(34, 108, 214)
local letters = {}
for _, d in ipairs({{"N", 0}, {"E", 90}, {"S", 180}, {"W", 270}}) do
	local holder = box(comp, UDim2.fromOffset(0, 0), UDim2.fromOffset(14, 14), NBLUE, d[1] == "N" and 0 or 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5); holder.ZIndex = 4
	local t = text(holder, d[1], 13, WHITE, FB, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	t.ZIndex = 5; t.TextStrokeTransparency = d[1] == "N" and 1 or 0.6
	letters[#letters + 1] = {holder, d[2]}
end
local ticks = {}
for b = 30, 330, 30 do
	if b % 90 ~= 0 then
		local t = box(comp, UDim2.fromOffset(0, 0), UDim2.fromOffset(2, 6), WHITE, 0.15)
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

-- action icons left of the compass, each with its keyboard key badge under it
function Icons.swap(c)            -- 32 x 32: two operators with arrows round them (switch operator)
	local function person(x, y)
		local hd = rect(c, x + 3, y, 7, 7, WHITE); corner(hd)
		rect(c, x, y + 8, 13, 8, WHITE, nil, 4)
	end
	person(2, 2); person(17, 14)
	rect(c, 17, 3, 10, 2, WHITE, 20); rect(c, 25, 4, 6, 2, WHITE, 70)
	rect(c, 4, 28, 10, 2, WHITE, 20); rect(c, 1, 24, 6, 2, WHITE, 70)
end
local ACT_ICON_Y, ACT_KEY_Y = -15, 21   -- icon / badge centres relative to the compass centre
local function actionIcon(xOff, iconFn, iw, ih, bind, attr, default)
	local ic = canvas(root, UDim2.new(0.5, xOff, 1, -(1080 - CY) + ACT_ICON_Y), iw, ih)
	iconFn(ic)
	local key = canvas(root, UDim2.new(0.5, xOff, 1, -(1080 - CY) + ACT_KEY_Y), BADGE, BADGE)
	local function drawKey()
		for _, d in ipairs(key:GetChildren()) do d:Destroy() end
		local l = Binds.label(bind); local w = badgeWidth(l)
		key.Size = UDim2.fromOffset(w, BADGE)
		Icons.keycap(key, l, w)
	end
	drawKey(); watchPad(drawKey); plr:GetAttributeChangedSignal("Bind_" .. bind):Connect(drawKey)
	if attr then -- small count at the icon's top right
		local t = text(root, "", 12, WHITE, FB, UDim2.new(0.5, xOff + iw / 2, 1, -(1080 - CY) + ACT_ICON_Y - ih / 2 - 7), UDim2.fromOffset(20, 12), Enum.TextXAlignment.Left)
		t.TextStrokeTransparency = 0.6
		local function upd() local v = plr:GetAttribute(attr); t.Text = tostring(v == nil and default or v) end
		plr:GetAttributeChangedSignal(attr):Connect(upd); upd()
		return ic, key, t
	end
	return ic, key
end
do -- switch operator: only where you can, in Clear House and the shooting range (TestMenu)
	local ic, key = actionIcon(-268, Icons.swap, 32, 32, "TestMenu")
	local function upd() local on = MS:GetAttribute("Mode") ~= "Match" and not MS:GetAttribute("Room"); ic.Visible = on; key.Visible = on end
	for _, a in ipairs({"Mode", "Room"}) do MS:GetAttributeChangedSignal(a):Connect(upd) end
	upd()
end
actionIcon(-210, Icons.camera, 30, 20, "Drone", "HUD_Cams", 0)
actionIcon(-152, Icons.pin, 20, 28, "Ping", "HUD_Pings", 4)

-- world objective markers (diamond with letter + chevron)
local worldMarkers = {}
local function addWorldMarker(part)
	local bb = Instance.new("BillboardGui")
	bb.Name = "HUDObjectiveMarker"; bb.AlwaysOnTop = true; bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(34, 48); bb.Adornee = part; bb.MaxDistance = 1000
	local armed = part:GetAttribute("Armed") -- the planted defuser: PROTECT / DESTROY over its diamond, all of it clear above the case
	if armed then
		bb.Size = UDim2.fromOffset(150, 76); bb.StudsOffsetWorldSpace = Vector3.new(0, 1.9, 0)
	end
	local x, y = armed and 58 or 0, armed and 28 or 0
	local d = box(bb, UDim2.fromOffset(x + 17, y + 16), UDim2.fromOffset(20, 20), WHITE, 1)
	d.AnchorPoint = Vector2.new(0.5, 0.5); d.Rotation = 45
	d.Name="Plate"; d.BackgroundColor3=OBJ
	stroke(d,OBJ,2,0)
	if armed then
		local action=text(bb,"",18,OBJ,FB,UDim2.fromOffset(0,2),UDim2.fromOffset(150,24))
		action.Name="Action"; action.TextStrokeTransparency=.2
	end
	local letter=text(bb, part:GetAttribute("Label") or "?", 15, OBJ, FM, UDim2.fromOffset(x, y + 4), UDim2.fromOffset(34, 24))
	letter.Name="Letter"
	local chev = canvas(bb, UDim2.fromOffset(x + 17, y + 40), 16, 8)
	rect(chev, 1, 0, 9, 2, Color3.fromRGB(150, 150, 150), 30); rect(chev, 6, 0, 9, 2, Color3.fromRGB(150, 150, 150), -30)
	bb.ResetOnSpawn = false; bb.Parent = plr.PlayerGui -- BillboardGuis do not render inside a ScreenGui
	worldMarkers[part] = bb
	compMarkers[part] = diamond(comp, 11, part:GetAttribute("Label") or "?")
end
local function removeWorldMarker(part)
	if worldMarkers[part] then worldMarkers[part]:Destroy(); worldMarkers[part] = nil end
	if compMarkers[part] then compMarkers[part]:Destroy(); compMarkers[part] = nil end
end
CS:GetInstanceAddedSignal("HUDObjective"):Connect(addWorldMarker)
CS:GetInstanceRemovedSignal("HUDObjective"):Connect(removeWorldMarker)
for _, p in ipairs(CS:GetTagged("HUDObjective")) do addWorldMarker(p) end

local function roomAt(pos)
	local scene = workspace:FindFirstChild("UmbraObservatory")
	if scene and scene:FindFirstChild("Rooms") then return require(scene.Rooms).at(pos) end -- a map that knows its rooms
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
-- Ability above guns, utility and deployment to their left.
local drawGun -- also used by the kill feed
do -- (scoped: this file is close to Luau's limit of 200 locals)
local RC_X, RC_W = -312, 250              -- right column: offset from the right edge, width
local LC_X, LC_W = -526, 150              -- left column
local ROW_DARK, ROW_DARK_T = Color3.fromRGB(26, 28, 32), 0.35
local CARD, CARD_T, CARD_TXT = Color3.fromRGB(226, 227, 225), 0.1, Color3.fromRGB(26, 26, 28)
local H_FLASH, H_MAIN, H_OTHER, ROW_GAP = 34, 56, 34, 4
local Y_OTHER = -50 - H_OTHER                       -- row tops, from the bottom edge
local Y_MAIN = Y_OTHER - ROW_GAP - H_MAIN
local Y_FLASH = Y_MAIN - ROW_GAP - H_FLASH
local H_SIDE = 34
local Y_CHARGE = Y_OTHER
local Y_FRAG = Y_CHARGE - ROW_GAP - H_SIDE
local ICON_X, NUM_X = 36, 80                         -- icon centre / number left edge inside a row
local function rowKey(x, y, h, bind, mouseIcon)
	local k = canvas(root, UDim2.new(1, x - 9, 1, y + h / 2), BADGE, BADGE, Vector2.new(1, 0.5))
	local function draw()
		local b = type(bind) == "function" and bind() or bind
		for _, d in ipairs(k:GetChildren()) do d:Destroy() end
		if mouseIcon and not Binds.usingPad() and Binds.get(b) == "MouseButton3" then
			k.Size = UDim2.fromOffset(16, 24); Icons.mouseMid(k)
		else
			local l = Binds.label(b); local w = badgeWidth(l)
			k.Size = UDim2.fromOffset(w, BADGE); Icons.keycap(k, l, w)
		end
	end
	draw(); watchPad(draw)
	plr.AttributeChanged:Connect(function(a) if string.sub(a, 1, 5) == "Bind_" then draw() end end)
	return k, draw
end
-- current weapon card
local wPanel = box(root, UDim2.new(1, RC_X, 1, Y_MAIN), UDim2.fromOffset(RC_W, H_MAIN), CARD, CARD_T, "WeaponRow")
local wIcon = canvas(wPanel, UDim2.fromOffset(ICON_X + 2, H_MAIN / 2), 64, 22)
local wIconScale = Instance.new("UIScale"); wIconScale.Scale = 0.72; wIconScale.Parent = wIcon
local magText = text(wPanel, "", 50, CARD_TXT, FNS, UDim2.fromOffset(NUM_X, -1), UDim2.fromOffset(40, H_MAIN), Enum.TextXAlignment.Left)
magText.AutomaticSize = Enum.AutomaticSize.X
local resText = text(wPanel, "", 24, CARD_TXT, FNS, UDim2.fromOffset(130, 21), UDim2.fromOffset(60, 30), Enum.TextXAlignment.Left)
local modeText = text(wPanel, "", 10, Color3.fromRGB(70, 70, 72), FX, UDim2.fromOffset(RC_W - 66, 4), UDim2.fromOffset(60, 12), Enum.TextXAlignment.Right)
-- other weapon row, keyed to the slot that equips it
local oPanel = box(root, UDim2.new(1, RC_X, 1, Y_OTHER), UDim2.fromOffset(RC_W, H_OTHER), ROW_DARK, ROW_DARK_T, "OtherWeaponRow")
local otherBind = "Secondary"
local oKey, drawOKey = rowKey(RC_X, Y_OTHER, H_OTHER, function() return otherBind end)
local sIcon = canvas(oPanel, UDim2.fromOffset(ICON_X + 2, H_OTHER / 2), 64, 22)
local sIconScale = Instance.new("UIScale"); sIconScale.Scale = 0.62; sIconScale.Parent = sIcon
local sMag = text(oPanel, "", 30, WHITE, FNS, UDim2.fromOffset(NUM_X, 0), UDim2.fromOffset(30, H_OTHER), Enum.TextXAlignment.Left)
sMag.AutomaticSize = Enum.AutomaticSize.X
local sRes = text(oPanel, "", 18, WHITE, FNS, UDim2.fromOffset(110, 11), UDim2.fromOffset(60, 20), Enum.TextXAlignment.Left)
box(wPanel,UDim2.fromOffset(0,0),UDim2.new(0,6,1,0),Color3.fromRGB(53,239,221),0,"Equipped")
local mainBind="Primary"
local mainKey,drawMainKey=rowKey(RC_X,Y_MAIN,H_MAIN,function() return mainBind end)
do
	local bar=box(root,UDim2.new(1,RC_X,1,Y_FLASH),UDim2.fromOffset(RC_W,H_FLASH),ROW_DARK,ROW_DARK_T,"AbilityRow")
	local key=rowKey(RC_X,Y_FLASH,H_FLASH,"Ability",true)
	local symbol=canvas(bar,UDim2.fromOffset(ICON_X,H_FLASH/2),26,24)
	local Art=require(RS:WaitForChild("AbilityIcons"))
	local left=text(bar,"",30,WHITE,FNS,UDim2.fromOffset(NUM_X,0),UDim2.fromOffset(40,H_FLASH),Enum.TextXAlignment.Left) -- how many you have, like the gadgets
	local status=text(bar,"",16,WHITE,FX,UDim2.fromOffset(NUM_X+46,0),UDim2.fromOffset(RC_W-NUM_X-56,H_FLASH),Enum.TextXAlignment.Left)
	local meter=box(bar,UDim2.fromOffset(74,0),UDim2.fromOffset(RC_W-74,H_FLASH),ROW_DARK,.3,"Wear") -- the hammer's: how much of it is left
	local fill=box(meter,UDim2.fromScale(0,0),UDim2.fromScale(1,1),Color3.fromRGB(11,143,218),.08,"Available")
	for i=1,9 do box(meter,UDim2.fromScale(i/10,.3),UDim2.new(0,1,.4,0),DARK,.2,"Divider").ZIndex=2 end
	local drone=box(root,UDim2.new(1,LC_X,1,Y_CHARGE),UDim2.fromOffset(LC_W,H_SIDE),ROW_DARK,ROW_DARK_T,"DeployDrone")
	local droneKey=rowKey(LC_X,Y_CHARGE,H_SIDE,"DroneThrow")
	Icons.Drone(canvas(drone,UDim2.fromOffset(ICON_X,H_SIDE/2),26,24))
	local count=text(drone,"",30,WHITE,FNS,UDim2.fromOffset(NUM_X,0),UDim2.fromOffset(60,H_SIDE),Enum.TextXAlignment.Left)
	local last,nextUpdate,faded=nil,0,nil
	RunService.Heartbeat:Connect(function()
		if os.clock()<nextUpdate then return end
		nextUpdate=os.clock()+.1
		local c=plr.Character
		local op=c and Loadouts.ById[c:GetAttribute("OperatorReady")]
		local attack=(op and op.Side or plr:GetAttribute("TestSide"))=="Attack"
		drone.Visible,droneKey.Visible=attack,attack
		count.Text=tostring(plr:GetAttribute("HUD_Drones") or 2)
		if op and not op.Ability then op=nil end -- (a Recruit has none)
		bar.Visible,key.Visible=op~=nil,op~=nil
		if not op then return end
		if op~=last then
			last=op
			symbol:ClearAllChildren()
			Art.Draw(symbol,op.Id,WHITE)
			meter.Visible=Art.Gauge[op.Id]==true
			left.Visible,status.Visible=not meter.Visible,not meter.Visible
			faded=nil
		end
		local uses=c:GetAttribute("AbilityUses") or 0
		if op.Id=="Titch" then uses=2-(c:GetAttribute("LaserUsed") or 0) end -- (drones: the laser's shots are on their feed)
		fill.Size=UDim2.fromScale(math.clamp(uses/math.max(1,op.Charges),0,1),1)
		left.Text=tostring(uses)
		local ready=c:GetAttribute("RemoteReady")
		local wait=op.Id~="Titch" and uses>0 and math.ceil((c:GetAttribute("AbilityNext") or 0)-workspace:GetServerTimeNow()) or 0
		status.Text=ready and "DETONATE" or wait>0 and wait.."s" or ""
		local tr=not ready and (uses<=0 and .55 or wait>0 and .3) or 0 -- none left, or not yet
		if tr==faded then return end
		faded=tr
		left.TextTransparency=tr
		for _,d in symbol:GetDescendants() do
			if d:IsA("UIStroke") then d.Transparency=tr elseif d:IsA("Frame") and d.BackgroundColor3==WHITE and d.BackgroundTransparency<1 then d.BackgroundTransparency=tr end
		end
	end)
end
local gadgetRows = {}
for bind, r in pairs({Flash = {LC_X, Y_FRAG, LC_W, H_SIDE}, Grenade = {LC_X, Y_FRAG, LC_W, H_SIDE}, Breach = {LC_X, Y_FRAG, LC_W, H_SIDE}}) do
	local f = box(root, UDim2.new(1, r[1], 1, r[2]), UDim2.fromOffset(r[3], r[4]), ROW_DARK, ROW_DARK_T, bind .. "Row")
	gadgetRows[bind] = {frame = f, key = rowKey(r[1], r[2], r[4], bind, bind == "Flash"), h = r[4],
		count = text(f, "", 30, WHITE, FNS, UDim2.fromOffset(NUM_X, 0), UDim2.fromOffset(r[3] - NUM_X, r[4]), Enum.TextXAlignment.Left)}
end
local function refreshGadgets()
	local on = {}
	local kit=Loadouts.Kit(plr)
	local keys=Loadouts.Keys(kit)
	for i,g in ipairs(kit) do
		local bind=keys[g]
		local row=gadgetRows[bind]
		if row then
			on[bind]=g
			local top=Y_FRAG-(i-1)*(H_SIDE+ROW_GAP)
			row.frame.Position=UDim2.new(1,LC_X,1,top)
			row.key.Position=UDim2.new(1,LC_X-9,1,top+H_SIDE/2)
		end
	end
	for bind, r in pairs(gadgetRows) do
		local g = on[bind]
		r.frame.Visible = g ~= nil; r.key.Visible = g ~= nil
		if g then
			if r.shows ~= g then
				r.shows = g
				if r.icon then r.icon:Destroy() end
				local s = ICON_SIZE[g] or {26, 24}
				r.icon = canvas(r.frame, UDim2.fromOffset(ICON_X, r.h / 2), s[1], s[2]); Icons[g](r.icon, WHITE)
			end
			local n = plr:GetAttribute(Loadouts.CountAttr(g))
			if n == nil then n = g == "Flash" and 0 or 1 end
			local set = g == "Breach" and plr:GetAttribute("ChargePlanted") or g == "C4" and plr:GetAttribute("C4Planted")
			r.count.Text = set and "SET \u{00B7} " .. Binds.label("Detonate") or n < 0 and "\u{221E}" or tostring(n)
			r.count.TextSize = set and 16 or 30; r.count.FontFace = set and FX or n < 0 and FB or FNS
			local tr = n == 0 and not set and 0.55 or 0
			r.count.TextTransparency = tr
			for _, d in ipairs(r.icon:GetChildren()) do if d:IsA("Frame") and d.BackgroundColor3 == WHITE and d.BackgroundTransparency < 1 then d.BackgroundTransparency = tr end end
			for _, d in ipairs(r.icon:GetDescendants()) do if d:IsA("UIStroke") then d.Transparency = tr end end -- rings (wire, alarm, frag pin)
		end
	end
end
plr.AttributeChanged:Connect(function(a)
	if a == "Kit" or a == "ChargePlanted" or a == "C4Planted" or a == "HUD_Gadget" or a == "HUD_Special" or a:sub(1, 4) == "Has_" or a == "Bind_Detonate" then refreshGadgets() end
end)
refreshGadgets()

-- RELOAD: red word with the reload key badge, under the crosshair, when the equipped gun has under 5 rounds
local reloadUI = box(root, UDim2.new(0.5, -50, 0.5, 64), UDim2.fromOffset(100, 22), WHITE, 1, "ReloadHint")
local reloadKey = canvas(reloadUI, UDim2.fromOffset(0, 11), BADGE, BADGE, Vector2.new(0, 0.5))
local reloadWord = text(reloadUI, "RELOAD", 18, RED, FX, UDim2.fromOffset(26, 0), UDim2.fromOffset(70, 22), Enum.TextXAlignment.Left)
reloadWord.TextStrokeTransparency = 0.6
local function drawReloadKey()
	for _, d in ipairs(reloadKey:GetChildren()) do d:Destroy() end
	local l = Binds.label("Reload"); local w = badgeWidth(l)
	reloadKey.Size = UDim2.fromOffset(w, BADGE); Icons.keycap(reloadKey, l, w)
	reloadWord.Position = UDim2.fromOffset(w + 6, 0)
	local total = w + 6 + 66
	reloadUI.Size = UDim2.fromOffset(total, 22); reloadUI.Position = UDim2.new(0.5, -total / 2, 0.5, 64)
end
drawReloadKey(); watchPad(drawReloadKey); plr:GetAttributeChangedSignal("Bind_Reload"):Connect(drawReloadKey)
reloadUI.Visible = false
local RELOAD_BELOW = 5

-- ammo tracking: server truth per gun + live AmmoText for the equipped gun
local ammo = {}
for _, id in ipairs(GunCfg.Order) do local g = GunCfg.Guns[id]; ammo[id] = {g.Mag + (g.Chamber and 1 or 0), g.Reserve} end
local equipped, lastPrimary = nil, nil
local loadout = {}
local function isSecondary(id) return table.find(Loadouts.Secondary, id) ~= nil end
function drawGun(c, id, col)
	for _, d in ipairs(c:GetChildren()) do if d:IsA("GuiObject") then d:Destroy() end end -- keep the icon's UIScale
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
	mainKey.Visible = main ~= nil
	if main then
		local bind=isSecondary(main) and "Secondary" or "Primary"
		if mainBind~=bind then mainBind=bind; drawMainKey() end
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
		drawGun(wIcon, main, CARD_TXT)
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
		resText.Position = UDim2.fromOffset(NUM_X + magText.TextBounds.X / s + 7, 21)
		sRes.Position = UDim2.fromOffset(NUM_X + sMag.TextBounds.X / s + 5, 11)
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
end

-- ============================================================
-- RIGHT SIDE: kill feed + score popups
-- ============================================================
do -- (scoped: this file is close to Luau's limit of 200 locals)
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
	if not Look.On("ShowFeed") then return end
	feedN += 1
	local row = box(feed, UDim2.new(), UDim2.fromOffset(0, 23), WHITE, 1)
	row.AutomaticSize = Enum.AutomaticSize.X; row.LayoutOrder = -feedN
	local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.SortOrder = Enum.SortOrder.LayoutOrder
	l.VerticalAlignment = Enum.VerticalAlignment.Center; l.Parent = row
	local function col(team) return side(team) == "Orange" and Look.Colour("EnemyColour", FEED_O) or Look.Colour("TeamColour", FEED_B) end
	local function who(id, name) return id == plr.UserId and "YOU" or name end
	if e.killer then nameBox(row, who(e.killerId, e.killer), col(e.killerTeam), 1) end
	local mid = box(row, UDim2.new(), UDim2.fromOffset(e.head and 140 or 106, 23), Color3.fromRGB(0, 0, 0), 0.05)
	mid.LayoutOrder = 2
	local gi = canvas(mid, UDim2.fromOffset(52, 12), 64, 22); gi.Size = UDim2.fromOffset(64, 22)
	local sc = Instance.new("UIScale"); sc.Scale = 1.05; sc.Parent = gi
	if ICON_SIZE[e.gun] or e.gun and Loadouts.GadgetInfo[e.gun] then -- a gadget did it
		local s = ICON_SIZE[e.gun] or {26, 24}
		local gc = canvas(gi, UDim2.fromOffset(32, 11), s[1], s[2]); Icons[e.gun](gc, WHITE)
		local gs = Instance.new("UIScale"); gs.Scale = 0.8; gs.Parent = gc -- 24 px art in a 23 px row
	elseif e.gun == "Fall" then text(gi, "FELL", 17, WHITE, FM, UDim2.fromOffset(12, 0), UDim2.fromOffset(40, 22))
	else drawGun(gi, e.gun or "Ridgeback", WHITE) end
	if e.head then local hs = canvas(mid, UDim2.fromOffset(120, 12), 24, 24); local s2 = Instance.new("UIScale"); s2.Scale = 0.85; s2.Parent = hs; Icons.headshot(hs) end
	nameBox(row, who(e.victimId, e.victim or "?"), col(e.victimTeam), 3)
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
end

do
local pops = box(root, UDim2.new(1, -420, 0, 574), UDim2.fromOffset(310, 220), WHITE, 1, "ScorePopups")
local popLayout = Instance.new("UIListLayout"); popLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
popLayout.SortOrder = Enum.SortOrder.LayoutOrder; popLayout.Padding = UDim.new(0, 6); popLayout.Parent = pops
local gold = Color3.fromRGB(255, 218, 67)
local total = text(root, "", 31, WHITE, FNS, UDim2.new(.5, 55, .5, -87), UDim2.fromOffset(130, 42), Enum.TextXAlignment.Left)
total.Name = "ScoreTotal"
total.Visible = false
total.ZIndex = 10
local fade = TweenService:Create(total, TweenInfo.new(.25), {TextTransparency = 1, TextStrokeTransparency = 1})
local sequence, pending = 0, nil
local function signed(n) return n<0 and tostring(n) or "+"..n end
local function breakdown(batch)
	local tint=batch.sum<0 and RED or gold
	local height = 50 + (#batch - 1) * 23
	local p = box(pops, UDim2.new(), UDim2.fromOffset(310, height), WHITE, 1, "Award")
	p.LayoutOrder = -batch.order
	local bar = box(p, UDim2.new(1, -4, 0, 0), UDim2.fromOffset(4, 48), tint, 0)
	local function line(value, y, size, color, font)
		local row = text(p, value, size, color, font, UDim2.fromOffset(0, y), UDim2.new(1, -12, 0, size + 5), Enum.TextXAlignment.Right)
		row.TextStrokeTransparency = .32
	end
	line(signed(batch[1].points), -3, 24, tint, FNS)
	line(batch[1].label, 23, 17, tint, FM)
	for i = 2, #batch do
		local bonus = batch[i]
		line(bonus.label .. "   " .. signed(bonus.points), 50 + (i - 2) * 23, 16, bonus.points<0 and RED or WHITE, FM)
	end
	task.delay(2.6, function()
		for _, row in ipairs(p:GetChildren()) do
			if row:IsA("TextLabel") then
				TweenService:Create(row, TweenInfo.new(.4), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
			end
		end
		TweenService:Create(bar, TweenInfo.new(.4), {BackgroundTransparency = 1}):Play()
		task.wait(.45)
		p:Destroy()
	end)
end
HUD.Score.OnClientEvent:Connect(function(points, label)
	if not Look.On("ShowScore") then return end
	-- Combine the separate events from one action (e.g. a kill and headshot).
	if not pending or (pending.sum<0)~=(points<0) then
		sequence += 1
		local batch = {order = sequence, sum = 0}
		pending = batch
		task.delay(.2, function() if pending==batch then pending = nil end end)
		task.delay(1, breakdown, batch)
		task.delay(1.4, function()
			if sequence == batch.order then fade:Play() end
		end)
	end
	table.insert(pending, {points = points, label = label or ""})
	pending.sum += points
	fade:Cancel()
	total.TextColor3=pending.sum<0 and RED or WHITE
	total.Text = signed(pending.sum)
	total.TextTransparency, total.TextStrokeTransparency = 0, .2
	total.Visible = true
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
RunService.RenderStepped:Connect(function(dt)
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
		-- match markers can be for one side only (attribute VisibleTo = "Attack" / "Defense")
		local only = part:GetAttribute("VisibleTo")
		local vis = (only == nil or only == plr:GetAttribute("MatchRole")) and not _G.KillcamOn
		d.Visible = vis
		local bb=worldMarkers[part]
		if bb then
			bb.Enabled=vis
			local attack=plr:GetAttribute("MatchRole")=="Attack"
			local hollow=attack and MS:GetAttribute("CaseDropped") and part:GetAttribute("Label")~="D"
			local gold=Look.Colour("ObjectiveColour",OBJ)
			local ink=hollow and gold or Color3.fromRGB(18,21,22)
			d.BackgroundColor3,bb.Plate.BackgroundColor3=gold,gold
			bb.Plate.UIStroke.Color=gold
			d.BackgroundTransparency=hollow and 1 or 0
			d.UIStroke.Color=hollow and gold or Color3.fromRGB(20,20,0)
			d.TextLabel.TextColor3=ink
			bb.Plate.BackgroundTransparency=d.BackgroundTransparency
			bb.Letter.TextColor3=ink
			if bb:FindFirstChild("Action") then bb.Action.Text=attack and "PROTECT" or "DESTROY"; bb.Action.TextColor3=gold end
		end
		local off = part.Position - here
		local flat = Vector3.new(off.X, 0, off.Z)
		local bearing = math.deg(math.atan2(flat.X, -flat.Z))
		local rel = math.rad(bearing - hd)
		local r = R * 0.45 + math.clamp(flat.Magnitude / 60, 0, 1) * R * 0.4
		d.Position = UDim2.fromOffset(R + math.sin(rel) * r, R - math.cos(rel) * r)
	end
	local now = os.clock()
	if now - lastRoomCheck > 0.2 then
		lastRoomCheck = now
		roomText.Text = roomAt(here)
	end
	-- health ghost drains after a moment
	if ghost > shownHealth and now - ghostT > 0.8 then ghost = math.max(shownHealth, ghost - 60 * dt) end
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
				t.AnchorPoint = Vector2.new(0, 0); t.Position = UDim2.new(0, 16, 0.37, 0); t.TextSize = 12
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
local function buildPrompt(pr)
	return pr.Name == "ReinforcePrompt" or pr.Name == "BarricadePrompt"
end
local function promptBind(pr)
	if buildPrompt(pr) then return end
	pr.GamepadKeyCode = Binds.padCode("Interact")
	local kc = Binds.keyCode("Interact"); if kc then pr.KeyboardKeyCode = kc end
end
-- Capture one visible target per physical press. A tap stays available to GunClient's reload.
do
	local active
	local function finish(pr)
		if active ~= pr then return end
		active = nil
		pr:InputHoldEnd()
	end
	PPS.PromptButtonHoldBegan:Connect(function(pr)
		if buildPrompt(pr) and active ~= pr then pr:InputHoldEnd() end
	end)
	PPS.PromptHidden:Connect(finish)
	PPS.PromptTriggered:Connect(finish)
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then return end
		if active or _G.MechMenuOpen or Binds.blocked(input, processed) or not Binds.is(input, "Interact") then return end
		if Binds.is(input, "Fire") then return end
		local target
		for pr in pairs(promptUI) do
			if not buildPrompt(pr) then return end -- a native interaction takes priority
			if pr.Enabled and pr.MaxActivationDistance > 0 then target = pr end
		end
		if not target then return end
		local visible = promptUI[target]
		Binds.tapHold(input, function() end, function()
			if active or promptUI[target] ~= visible or not PPS.Enabled or _G.MechMenuOpen then return end
			if not target.Enabled or target.MaxActivationDistance <= 0 or not Loadouts.CanFortify(plr) then return end
			if not Binds.down("Interact") then return end
			active = target
			target:InputHoldBegin()
		end, function() finish(target) end)
	end)
end
plr:GetAttributeChangedSignal("Pad_Interact"):Connect(function()
	for pr in pairs(promptUI) do promptBind(pr) end
end)
PPS.PromptShown:Connect(function(pr)
	promptBind(pr)
	if pr.Style ~= Enum.ProximityPromptStyle.Custom or promptUI[pr] then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "PromptMark"; bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.ResetOnSpawn = false
	bb.Size = UDim2.fromOffset(220, 30); bb.Adornee = pr.Parent; bb.Parent = plr.PlayerGui -- BillboardGuis do not render inside a ScreenGui
	-- round key badge (same as the HUD's) with a hold-progress ring drawn as a filling underline
	local key = box(bb, UDim2.fromOffset(2, 4), UDim2.fromOffset(22, 22), BADGE_COL, 0); corner(key)
	local kt = text(key, Binds.label("Interact"), 13, DARK, FX, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	local fill = box(bb, UDim2.fromOffset(2, 28), UDim2.fromOffset(0, 2), WHITE, 0) -- hold progress under the badge
	local lab = text(bb, pr.ActionText, 15, WHITE, FM, UDim2.fromOffset(30, 0), UDim2.fromOffset(188, 30), Enum.TextXAlignment.Left)
	lab.TextStrokeTransparency = 0.5
	local holding, t0 = false, 0
	local c1 = pr.PromptButtonHoldBegan:Connect(function() holding, t0 = true, os.clock() end)
	local c2 = pr.PromptButtonHoldEnded:Connect(function() holding = false; fill.Size = UDim2.fromOffset(0, 2) end)
	local c3 = RunService.RenderStepped:Connect(function()
		kt.Text = Binds.label("Interact"); lab.Text = (buildPrompt(pr) and "Hold to " or "") .. pr.ActionText
		if holding and pr.HoldDuration > 0 then fill.Size = UDim2.fromOffset(22 * math.min(1, (os.clock() - t0) / pr.HoldDuration), 2) end
	end)
	promptUI[pr] = {bb, c1, c2, c3}
end)
PPS.PromptHidden:Connect(function(pr)
	local u = promptUI[pr]; if not u then return end
	promptUI[pr] = nil
	u[1]:Destroy(); u[2]:Disconnect(); u[3]:Disconnect(); u[4]:Disconnect()
end)

-- ============================================================
-- PING (Z): yellow marker with the player's slot number; one per player, 10 s. Tapped twice it's a warning: red with a "!"
-- ============================================================
task.spawn(function()
	local pingRemote = RS:WaitForChild("MechRemotes"):WaitForChild("Ping", 30)
	if not pingRemote then return end
	local PING_LIFE = 10
	local DANGER = Color3.fromRGB(226, 48, 36)
	local pings = {} -- one marker per player: a new ping moves it and restarts its 10 s
	local function makeMarker(slot)
		local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
		a.Transparency = 1; a.Size = Vector3.new(0.2, 0.2, 0.2); a.Parent = workspace.CurrentCamera
		local bb = Instance.new("BillboardGui")
		bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.Size = UDim2.fromOffset(34, 60); bb.ClipsDescendants = false; bb.Adornee = a
		bb.SizeOffset = Vector2.new(0, 0.5); bb.ResetOnSpawn = false; bb.Parent = plr.PlayerGui
		local d = box(bb, UDim2.fromOffset(17, 15), UDim2.fromOffset(22, 22), OBJ, 0)
		d.AnchorPoint = Vector2.new(0.5, 0.5); d.Rotation = 45; stroke(d, Color3.fromRGB(30, 30, 0), 1.5, 0.2)
		local t = text(bb, tostring(slot or 1), 17, DARK, FX, UDim2.fromOffset(0, 4), UDim2.fromOffset(34, 22)); t.ZIndex = 3
		local stem = box(bb, UDim2.fromOffset(16, 30), UDim2.fromOffset(2, 16), OBJ, 0.1)
		local dist = text(bb, "", 12, OBJ, FB, UDim2.fromOffset(-63, 44), UDim2.fromOffset(160, 14))
		dist.TextStrokeTransparency = 0.5
		local m = {part = a, bb = bb, label = t}
		local word = ""
		function m.look(slot, danger, what)
			word = what and what .. "  " or "" -- what it's on, before how far
			local col = danger and DANGER or Look.Colour("PingColour", OBJ)
			d.BackgroundColor3, stem.BackgroundColor3, dist.TextColor3 = col, col, col
			t.Text = danger and "!" or tostring(slot or 1)
			t.TextColor3 = danger and Color3.new(1, 1, 1) or DARK; t.TextSize = danger and 21 or 17
			m.popped = danger and os.clock() or nil
		end
		m.conn = RunService.RenderStepped:Connect(function()
			if m.popped then -- the warning jumps out for a moment as it lands
				local x = math.min(1, (os.clock() - m.popped) / 0.22)
				local s = 22 + 12 * (1 - x) ^ 2
				d.Size = UDim2.fromOffset(s, s)
				if x >= 1 then m.popped = nil end
			end
			dist.Text = word .. string.format("%dm", math.floor((cam.CFrame.Position - a.Position).Magnitude / 3.25 + 0.5))
		end)
		return m
	end
	pingRemote.OnClientEvent:Connect(function(pos, slot, who, danger, what)
		local key = who or "?"
		local m = pings[key]
		if not m then m = makeMarker(slot); pings[key] = m end
		m.part.Position = pos; m.look(slot, danger, what)
		local stamp = os.clock(); m.stamp = stamp
		task.delay(PING_LIFE, function()
			if pings[key] ~= m or m.stamp ~= stamp then return end -- moved since: that ping's own timer runs
			pings[key] = nil; m.conn:Disconnect(); m.bb:Destroy(); m.part:Destroy()
		end)
	end)
end)

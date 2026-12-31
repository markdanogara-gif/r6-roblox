-- The selection menu, opened by Testing ground on the main menu (MainMenu): LOCATIONS > OPERATORS > LOADOUT, then DEPLOY into
-- the testing ground. Attackers or defenders is the switch over the operators (in a match you play the side you're on). Laid out like references/operator-select-dec24-ref.png and loadout-dec24-ref.png, own art.
-- In a match it opens by itself before every round (MatchState.Phase "Pick") for the side you're on: choose what to carry, vote for the
-- bomb site or pick where to start from, READY. What you had on that side last time is still there. Once you're READY it shows
-- the loading screen (Lineup): your team, and what each of them is still doing.
-- What can be picked: ReplicatedStorage.Loadouts. The server side is TestGround (player attribute InMenu = open).
-- The TestMenu key (7) brings the operators back up in Clear House and the shooting range, and only there; DEPLOY then reads RESPAWN.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local WHITE, DIM = Color3.fromRGB(245, 245, 242), Color3.fromRGB(150, 160, 172)
local BLUE, CYAN, PLATE = Color3.fromRGB(40, 150, 226), Color3.fromRGB(20, 240, 220), Color3.fromRGB(172, 180, 198) -- the loadout pages: buttons, what's picked, the light cards
local ORANGE, DARK = Color3.fromRGB(238, 84, 44), Color3.fromRGB(16, 19, 24)
local FAM, OSW = "rbxasset://fonts/families/BuilderSans.json", "rbxasset://fonts/families/Oswald.json"
local FB, FM = Font.new(FAM, Enum.FontWeight.Bold), Font.new(FAM, Enum.FontWeight.Medium)
local FN = Font.new(OSW, Enum.FontWeight.SemiBold)

local gui = Instance.new("ScreenGui")
gui.Name = "TestMenu"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 45
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local back = Instance.new("Frame"); back.Size = UDim2.fromScale(1, 1); back.BackgroundColor3 = WHITE; back.BorderSizePixel = 0
back.Active = true; back.Parent = gui
do
	local g = Instance.new("UIGradient"); g.Rotation = 65
	g.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.fromRGB(27, 36, 82)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(38, 46, 88)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 62, 92))})
	g.Parent = back
	for i, d in ipairs({{0.30, 0.10, 0.93}, {0.47, 0.03, 0.86}, {0.63, 0.16, 0.95}, {0.80, 0.02, 0.86}, {0.93, 0.12, 0.95}}) do -- slanted streaks of light: {across, how wide, how faint}
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(d[1], 0.5); f.Size = UDim2.new(d[2] * 0.4, 1, 1.5, 0)
		f.Rotation = 27; f.BackgroundColor3 = i % 2 == 0 and Color3.fromRGB(80, 220, 235) or Color3.fromRGB(120, 110, 220); f.BackgroundTransparency = d[3]; f.Parent = back
		local fade = Instance.new("UIGradient"); fade.Rotation = 90; fade.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1)}); fade.Parent = f
	end
end
local function setMenuFlag(on) on = on or _G.MainMenuOpen == true; _G.TestMenuOpen = on; _G.MechMenuOpen = on or _G.CamsOpen == true end -- frees the cursor, blocks the game keys
setMenuFlag(true) -- up before anything else has loaded; MainMenu lies on top of it
gui.Parent = plr:WaitForChild("PlayerGui")

local L = require(RS:WaitForChild("Loadouts"))
local Icons = require(RS:WaitForChild("OperatorIcons"))
local Guns = RS:WaitForChild("Guns")
local C = require(Guns:WaitForChild("Config"))
local M = require(Guns:WaitForChild("Models"))
local Skin = require(Guns:WaitForChild("Skin"))
local A = M.Attach
local Grenade = require(Guns:WaitForChild("Grenade"))
local BC = require(Guns:WaitForChild("BreachCharge"))
local Gd = require(RS:WaitForChild("Guns"):WaitForChild("Gadgets"))
local Binds = require(RS:WaitForChild("Binds"))
local Lineup = require(RS:WaitForChild("Lineup"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remote = RS:WaitForChild("MechRemotes"):WaitForChild("TestMenu")

local pick = {Side = nil, Operator = nil, Primary = nil, Secondary = nil, Gadgets = {}, Attach = {}} -- Attach: gun id -> its attachments, kept while you play
local page = "OPERATORS" -- (the first one shown is tabList()[1])
local matchPick = RS:WaitForChild("MechRemotes"):WaitForChild("MatchPick")
local swapping = false -- an attacker's menu is open again while the drones are out (the TestMenu key, until the last seconds of preparation)
local function canSwap() return MS:GetAttribute("Mode") == "Match" and MS:GetAttribute("Phase") == "Prep" and plr:GetAttribute("DroneLock") == true and (MS:GetAttribute("TimeLeft") or 0) > 7 end
local function picking() return MS:GetAttribute("Mode") == "Match" and (MS:GetAttribute("Phase") == "Pick" or swapping) and plr:GetAttribute("MatchRole") ~= nil end
-- a match's places to choose from: the attackers' spawns, or the bomb sites when defenders vote. nil: nothing to choose
local function places()
	if swapping then return nil end -- (where you start is settled by then)
	local list = string.split(MS:GetAttribute(plr:GetAttribute("MatchRole") == "Attack" and "Spawns" or "Sites") or "", "|")
	return #list > 1 and list or nil
end
local function placeKey() return plr:GetAttribute("MatchRole") == "Attack" and "PickSpawn" or "PickSite" end
local mem = L.Clean() -- what's kept between games: L.Clean has the shape
local confirmed = {} -- side -> you've picked an operator for it yourself
local kept = {} -- side -> what was picked for it, while you play the other one
local function dodgeBan() -- banned since you last played them: a Recruit until you choose somebody else
	if not pick.Side or not L.Banned(pick.Operator) then return end
	confirmed[pick.Side] = nil
	local kit = L.Check({Side = pick.Side})
	pick.Operator, pick.Primary, pick.Secondary, pick.Gadgets = kit.Operator, kit.Primary, kit.Secondary, kit.Gadgets
end
local function takeSide(side)
	if pick.Side == side then dodgeBan(); return end
	if pick.Side then kept[pick.Side] = {Operator = pick.Operator, Primary = pick.Primary, Secondary = pick.Secondary, Gadgets = pick.Gadgets, Location = pick.Location} end
	local old = kept[side] or mem.Last[side] and L.Remember(mem, side) or L.Check({Side = side, Primary = pick.Primary, Secondary = pick.Secondary})
	pick.Side, pick.Operator, pick.Primary, pick.Secondary, pick.Gadgets = side, old.Operator, old.Primary, old.Secondary, table.clone(old.Gadgets)
	dodgeBan()
	pick.Location = old.Location -- nil until you choose one
end
local open = false
local fit, fitSlot = nil, nil -- the gun whose own page is open (part of the LOADOUT page), and which of its slots is being picked
local function kitOf(gun) return A.Check(gun, pick.Side, pick.Attach[gun]) end

-- ===== drawing helpers (1080p design pixels, scaled to the screen height) =====
local root = Instance.new("Frame"); root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5); root.Parent = back
local scale = Instance.new("UIScale"); scale.Parent = root
local function resize()
	local v = cam.ViewportSize
	scale.Scale = math.min(math.max(v.Y, 1) / 1080, math.max(v.X, 1) / 1680) -- narrow windows shrink it so nothing is cut off
	root.Size = UDim2.fromOffset(v.X / scale.Scale, v.Y / scale.Scale)
end
resize(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
local LEFT, RIGHT, MID = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center
local function box(parent, x, y, w, h, color, tr, class)
	local f = Instance.new(class or "Frame")
	f.BorderSizePixel = 0; f.Position = UDim2.fromOffset(x, y); f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color or WHITE; f.BackgroundTransparency = tr or 0
	if class == "TextButton" then f.Text = ""; f.Selectable = false; f.AutoButtonColor = false end
	f.Parent = parent
	return f
end
local function text(parent, str, size, x, y, w, h, color, font, align)
	local t = box(parent, x, y, w, h, WHITE, 1, "TextLabel")
	t.Text = str; t.TextSize = size; t.TextColor3 = color or WHITE; t.FontFace = font or FB
	t.TextXAlignment = align or LEFT; t.TextYAlignment = Enum.TextYAlignment.Center
	return t
end
local function stroke(f, color, th, tr)
	local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = th or 1; s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = f; return s
end
local function round(f, r) local c = Instance.new("UICorner"); c.CornerRadius = r and UDim.new(0, r) or UDim.new(1, 0); c.Parent = f; return f end
local function gradient(f, a, b, rot) local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(a, b); g.Rotation = rot or 0; g.Parent = f; return g end

local function recruitEmblem(parent, x, y, size, side)
	local f = box(parent, x, y, size, size, L.SideColor[side])
	gradient(f, Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150), 90)
	local k = size / 40
	L.RecruitEmblem(function(rx, ry, w, h, col, r) round(box(f, rx * k, ry * k, w * k, h * k, col), r * k) end, WHITE, DARK)
	return f
end
local function dots(parent, x, y, n, of, d)
	for i = 1, of do round(box(parent, x + (i - 1) * (d + 8), y, d, d, WHITE, i <= n and 0 or 0.72)) end
end

-- ===== 3D pictures of guns and gadgets =====
local FRONT = {C4 = Vector3.new(-0.5, 0.25, 1), Alarm = Vector3.new(-0.4, 0.3, 1), HardBreach = Vector3.new(-0.4, 0.15, 1), BPCam = Vector3.new(-0.5, 0.25, 1), -- where each one is seen from
	Claymore = Vector3.new(-0.45, 0.3, -1), Shield = Vector3.new(-0.5, 0.15, -1), Wire = Vector3.new(-0.6, 0.7, -1)}
local function view3d(v, model, dir, wide, w, h) -- the model filling a w x h ViewportFrame, seen from dir
	model.Parent = v
	local cf, size = model:GetBoundingBox()
	local c = Instance.new("Camera"); c.FieldOfView = 20; c.Parent = v; v.CurrentCamera = c
	dir = dir.Unit
	local across = wide or size.Z * math.sqrt(1 - dir.Z * dir.Z) + size.X * math.abs(dir.Z)
	local need = math.max(size.Y, across * h / w) * 1.12
	local deep = math.abs(dir.X) * size.X + math.abs(dir.Y) * size.Y + math.abs(dir.Z) * size.Z
	c.CFrame = CFrame.lookAt(cf.Position + dir * (need / 2 / math.tan(math.rad(10)) + deep / 2), cf.Position)
end
local function viewport(parent, x, y, w, h, name)
	local v = box(parent, x, y, w, h, WHITE, 1, "ViewportFrame"); v.Name = name
	v.Ambient = Color3.fromRGB(225, 230, 240); v.LightColor = Color3.fromRGB(255, 250, 240); v.LightDirection = Vector3.new(-1, -1.4, -0.8)
	return v
end
-- one attachment, or a charm, by itself
local PIECE = {Sight = Vector3.new(-0.75, 0.3, 0.8), Barrel = Vector3.new(-1, 0.15, -0.25), Grip = Vector3.new(-1, 0.05, -0.4), Under = Vector3.new(-0.6, 0.6, -0.8)}
local function piecePicture(parent, x, y, w, h, slot, id, paint)
	local v = viewport(parent, x, y, w, h, "Piece" .. id)
	local function draw()
		if v.Parent == nil then return end
		v:ClearAllChildren()
		local model = Instance.new("Model")
		if slot == "Charm" then
			for _, c in ipairs(A.Charm(id)) do c[1].Anchored = true; c[1].CFrame = c[2]; c[1].Parent = model end
		else
			local e = A.Piece(id, paint)
			if not e then return end
			local p = e.part:Clone(); p.CFrame = CFrame.new(e.c); p.Parent = model
		end
		view3d(v, model, slot == "Charm" and Vector3.new(-1, 0.1, 0.35) or PIECE[slot], nil, w, h)
	end
	draw()
	if slot ~= "Charm" then
		local look = Skin.Name("Attach", paint)
		if not Skin.Get("Attach") then Skin.OnReady("Attach", draw) end
		if look ~= "Attach" and not Skin.Get(look) then Skin.OnReady(look, draw) end
	end
	return v
end
local picture
function picture(parent, x, y, w, h, what, kit, look) -- kit = a gun's attachments; look = where it's seen from, if not side on
	local skinned = C.Guns[what] and Skin.Name(what, kit and kit.Skin)
	if skinned and not Skin.Get(skinned) then -- its mesh or its skin is still being made: swap the picture when it's there
		Skin.OnReady(skinned, function()
			local old = parent.Parent and parent:FindFirstChild("Picture" .. what)
			if old then old:Destroy(); picture(parent, x, y, w, h, what, kit, look) end
		end)
	end
	local v = viewport(parent, x, y, w, h, "Picture" .. what)
	local model
	if C.Guns[what] then
		local list; model, list = M.Build(what, true, false, kit)
		for _, e in ipairs(list) do e[1].CFrame = e[2] end
	elseif what == "Breach" then
		local list; model, list = BC.Build(true)
		BC.Pose(list, CFrame.identity, 0)
	elseif Gd.Has(what) then
		local kind = what == "Wire" and "WireSpool" or what
		local list; model, list = Gd.Build(kind, true)
		Gd.Pose(kind, list, CFrame.identity, 1)
	else
		local list; model, list = Grenade.Build(true, what)
		Grenade.Place(list, CFrame.identity)
	end
	for _, p in ipairs(model:GetDescendants()) do -- near-black parts vanish on the dark cards: lift them to grey
		if p:IsA("BasePart") and p.Name ~= "AtCharm" then
			local h, sat, val = p.Color:ToHSV()
			if val < 0.45 then p.Color = Color3.fromHSV(h, sat * 0.6, 0.34 + val * 0.4) end
		end
	end
	local gun = C.Guns[what] ~= nil
	local _, size = model:GetBoundingBox()
	-- guns side on, muzzle left; gadgets three-quarter
	if look then view3d(v, model, look, nil, w, h)
	elseif gun then view3d(v, model, Vector3.new(-1, 0.12, 0.12), size.Z, w, h)
	else view3d(v, model, FRONT[what] or Vector3.new(-0.7, 0.35, what == "Breach" and 1 or -1), math.max(size.X, size.Z) * 1.1, w, h) end
	return v
end

-- ===== the figure on the right =====
local figure, tint = require(RS:WaitForChild("RecruitFigure")).New()
local dressed
local function dress() -- him in the operator you've picked, with the gun as you've fitted it
	local gun = pick.Primary
	local kit = gun and kitOf(gun)
	local key = tostring(pick.Side) .. tostring(pick.Operator) .. tostring(gun) .. (kit and A.Pack(kit) or "")
	if key ~= dressed then dressed = key; tint(pick.Side, pick.Operator, gun, kit) end
end
figure.AnchorPoint = Vector2.new(1, 1); figure.Position = UDim2.new(1, 0, 1, 0); figure.Size = UDim2.fromOffset(620, 1010); figure.Parent = root

-- ===== top bar =====
local bar = box(root, 0, 0, 0, 62, Color3.new(0, 0, 0), 0.45); bar.Size = UDim2.new(1, 0, 0, 62)
local topMid = box(bar, 0, 0, 200, 62, WHITE, 1); topMid.AnchorPoint = Vector2.new(0.5, 0); topMid.Position = UDim2.fromScale(0.5, 0)
local topEmblem = box(topMid, 26, 0, 46, 62, WHITE, 1)
local timer = text(topMid, "60:00", 36, 82, 0, 140, 62, WHITE, FN)
local topRight = box(bar, 0, 0, 320, 62, WHITE, 1); topRight.AnchorPoint = Vector2.new(1, 0); topRight.Position = UDim2.new(1, -56, 0, 0)
local topSmall, topBig = text(topRight, "", 16, 0, 8, 246, 22, DIM, FM, RIGHT), text(topRight, "", 20, 0, 28, 246, 24, WHITE, FB, RIGHT)
local gear = box(topRight, 264, 6, 50, 50, DARK, 0.4, "TextButton"); stroke(gear, WHITE, 1, 0.6)
do
	for i = 0, 3 do local t = box(gear, 22, 11, 6, 28, WHITE); t.Rotation = i * 45 end
	round(box(gear, 14, 14, 22, 22, WHITE)); round(box(gear, 20, 20, 10, 10, DARK))
end
local main = box(bar, 100, 0, 200, 62, WHITE, 1, "TextButton"); text(main, "< MAIN MENU", 20, 0, 0, 200, 62, WHITE, FB)
main.Activated:Connect(function() if _G.OpenMainMenu then _G.OpenMainMenu() end end)
do -- it starts to the right of Roblox's own buttons, which keep their size when the menu shrinks
	local GuiService = game:GetService("GuiService")
	local function place() main.Position = UDim2.fromOffset(math.max(100, GuiService.TopbarInset.Min.X / scale.Scale + 10), 0) end
	place(); GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place); scale:GetPropertyChangedSignal("Scale"):Connect(place)
end
gear.Activated:Connect(function() if _G.OpenSettings then _G.OpenSettings() end end)

-- ===== tabs =====
local fresh = false -- came through Clear House on the main menu: the place is chosen again, even if you've been in before
local function tabList()
	if picking() then return places() and {"LOCATIONS", "OPERATORS", "LOADOUT"} or {"OPERATORS", "LOADOUT"} end
	if pick.Range or plr:GetAttribute("TestSide") and not fresh then return {"OPERATORS", "LOADOUT"} end -- (already in: you've got your place)
	return {"LOCATIONS", "OPERATORS", "LOADOUT"} -- where first, then who, as in Siege
end
local function beside(by) local t = tabList(); return t[(table.find(t, page) or 1) + by] end -- the page before or after this one
local tabBar = box(root, 100, 132, 560, 60, WHITE, 1)
local content = box(root, 0, 200, 0, 0, WHITE, 1); content.Size = UDim2.new(1, 0, 1, -200)
local show
-- Share actions with mouse clicks and keep the same row across redraws.
local rows, row, col = {}, 1, 1
local pad, outline, lastFit = UIS.GamepadEnabled, nil, nil
local function bind(button, r, c, action, preview)
	button.Activated:Connect(action)
	rows[r] = rows[r] or {}
	rows[r][c] = {button = button, press = action, preview = preview}
end
local function highlight()
	if outline then outline:Destroy(); outline = nil end
	if not pad or not open then return end
	if not rows[row] then row, col = 1, 1 end
	local line = rows[row]
	if not line then return end
	col = math.clamp(col, 1, #line)
	if line[col].preview then line[col].preview() end
	outline = box(line[col].button, -3, -3, 0, 0, WHITE, 1)
	outline.Size = UDim2.new(1, 6, 1, 6)
	outline.ZIndex = 20
	stroke(outline, Color3.fromRGB(255, 178, 64), 4, 0)
end
local function navigate(dir)
	pad = true
	if _G.MenuSfx then _G.MenuSfx("Hover") end -- (the mouse's own sounds: MenuAudio)
	if dir.Y ~= 0 then
		local best = math.huge
		for r in pairs(rows) do
			local distance = (r - row) * dir.Y
			if distance > 0 then best = math.min(best, distance) end
		end
		if best < math.huge then
			row += dir.Y * best
			col = math.ceil(#rows[row] / 2)
		end
	else
		col += dir.X
	end
	highlight()
end

local function drawTabs()
	for _, c in ipairs(tabBar:GetChildren()) do c:Destroy() end
	local tabs = tabList()
	local at = table.find(tabs,page)
	for i,name in ipairs(tabs) do
		local x = (i-1)*180
		local on = i==at
		local b = box(tabBar,x,0,180,36,WHITE,1,"TextButton")
		text(b,name,on and 28 or 22,0,0,180,36,WHITE,FN,MID)
		b.Activated:Connect(function() fit=nil; show(name) end)
		if i<#tabs then box(tabBar,x+98,46,164,2,WHITE,i<at and 0 or .6) end
		if on then box(tabBar,x,44,180,5,CYAN) end
		local d=round(box(tabBar,x+82,39,16,16,on and CYAN or Color3.fromRGB(46,57,71)))
		stroke(d,WHITE,2,on and 0 or .35)
	end
end

local function sideIcon(parent, side, x, y, k, col, hole) -- a shield, or two crossed swords, 120 x 120 at k = 1
	local c = box(parent, x, y, 120 * k, 120 * k, WHITE, 1)
	local function bit(p, bx, by, w, h, r, color) local b = box(p, bx * k, by * k, w * k, h * k, color or col); if r then round(b, r * k) end return b end
	if side == "Defense" then
		bit(c, 18, 6, 84, 62, 6); bit(c, 30, 30, 60, 60, 6).Rotation = 45
		bit(c, 18, 40, 84, 22); bit(c, 55, 20, 10, 66, 2, hole); bit(c, 34, 40, 52, 10, 2, hole)
	else
		for _, s in ipairs({1, -1}) do
			local holder = box(c, 54 * k, 0, 12 * k, 120 * k, WHITE, 1); holder.Rotation = 45 * s
			bit(holder, 0, 0, 12, 82, 5); bit(holder, -14, 82, 40, 9, 3); bit(holder, 1, 92, 10, 26, 3)
		end
	end
end
local pages = {}
local choose
local function sideSwitch(x, y, w, h) -- attackers or defenders: the first row of the page it's on
	local half, small = w / 2, w < 500
	local switch = box(content, x, y, w, h, DARK, 0.35); stroke(switch, WHITE, 1, 0.7)
	for i, side in ipairs(L.Sides) do
		local on = side == pick.Side
		local b = box(switch, (i - 1) * half, 0, half, h, on and L.SideColor[side] or DARK, on and 0 or 1, "TextButton")
		local edge = stroke(b, WHITE, 2, 1)
		local words, col = L.SideName[side], on and WHITE or DIM
		local k = small and 0.22 or 0.3
		sideIcon(b, side, small and 14 or 62, (h - 120 * k) / 2, k, col, on and L.SideColor[side] or DARK)
		text(b, words, small and 22 or 28, small and 48 or 112, 0, 200, h, col, FN)
		text(b, tostring(i), 16, half - (small and 28 or 38), 0, 24, h, col, FB, MID).TextTransparency = 0.35
		if on then box(b, 0, h - 4, half, 4, WHITE) end
		b.MouseEnter:Connect(function() edge.Transparency = on and 1 or 0.2 end); b.MouseLeave:Connect(function() edge.Transparency = 1 end)
		bind(b, 1, i, function() choose(side) end)
	end
end
local locations = {
	Attack = {"CLIFF ROAD","OLD JETTY","PINE RIDGE"},
	Defense = {"2F  CONTROL ROOM / SIGNAL ROOM","2F  DIRECTOR'S OFFICE / CHART ROOM","1F  OPTICS LAB / MIRROR WORKSHOP","B1  BOILER ROOM / CISTERN"},
}
local function placeAt() if picking() then return plr:GetAttribute(placeKey()) end return pick.Location end
local function placePick(i) -- in a match it's a vote for the site, or your own spawn (MatchServer)
	if picking() then matchPick:FireServer(pick.Side=="Attack" and "Spawn" or "Site", i) else pick.Location=i end
	show(beside(1))
end
local function placeNames()
	local own, list = locations[pick.Side], picking() and places()
	if list and (workspace:GetAttribute("Map")~="Umbra" or #list~=#own) then return list, false end
	return own, true
end
local drawStrip
local placeVotes = {} -- the rows on screen, for the dots of whoever chose them
local function drawPlaceVotes()
	for i,b in pairs(placeVotes) do
		if not b.Parent then placeVotes[i]=nil; continue end
		local old=b:FindFirstChild("Votes")
		if old then old:Destroy() end
		local n=0
		for _,p in ipairs(Players:GetPlayers()) do if p:GetAttribute("HUDTeam")==plr:GetAttribute("HUDTeam") and p:GetAttribute(placeKey())==i then n+=1 end end
		local f=box(b,300,8,70,12,WHITE,1);f.Name="Votes"
		for k=1,n do round(box(f,(k-1)*14,0,10,10,DARK)) end
	end
end
function pages.LOCATIONS()
	local attack = pick.Side=="Attack"
	local at = placeAt()
	local names, umbra = placeNames()
	local blue,cyan = Color3.fromRGB(39,158,218),Color3.fromRGB(32,239,220)
	local floor = attack and 0 or ({10,10,0,-10})[at or 1]
	-- Only static map geometry belongs in the preview.
	local map=box(content,0,0,0,0,Color3.fromRGB(34,52,61))
	map.Size=UDim2.fromScale(1,1)
	map.ClipsDescendants=true
	local zoom=attack and 2 or 5.15
	local scene=workspace:FindFirstChild("UmbraObservatory")
	local sections={"Outside","Scenery","Approaches",floor==10 and "2F" or floor==-10 and "B1" or "1F","Hero"}
	-- Project the footprint of each part onto the selected floor, back to front.
	local function draw(p,exterior)
		if not p:IsA("BasePart") or p.Transparency>=.9 then return end
		local name,size,pos=p.Name,p.Size,p.Position
		local wall=name=="Wall" or name=="StubWall" or name=="SoftWall" or name=="SoftPanel"
		local tree=name=="PineTrunk" or name=="Trunk"
		local deck=name=="Floor" or name=="SoftFloor" or name=="FloorBase"
		if not exterior and (pos.Y>floor+8.4 or pos.Y<floor-2) then return end
		if name=="Boundary" or name=="PineBranch" or name=="CoastalPine" or name=="Juniper" then return end
		if not wall and not tree and size.X*size.Z<4 and size.Magnitude<8 then return end
		local w,h=size.X*zoom,size.Z*zoom
		if tree then w,h=12*zoom,12*zoom end
		local ground=name=="Ground"
		local color=wall and WHITE or tree and Color3.fromRGB(45,70,55) or ground and Color3.fromRGB(90,101,76) or p.Color
		if deck then color=color:Lerp(Color3.fromRGB(89,62,44),.45) end
		local layer=exterior and (ground and 1 or tree and 3 or 2) or wall and 7 or deck and 4 or 5
		local tile=box(map,0,0,math.max(2,w),math.max(2,h),color)
		tile.Position=UDim2.new(.62,pos.X*zoom,.5,pos.Z*zoom)
		tile.AnchorPoint=Vector2.new(.5,.5)
		tile.Rotation=math.deg(math.atan2(p.CFrame.RightVector.Z,p.CFrame.RightVector.X))
		tile.ZIndex=layer
		if tree or name=="SeaStack" then round(tile) end
		if tree or deck or name=="SeaStack" then
			gradient(tile,WHITE,Color3.fromRGB(105,114,110),55)
			stroke(tile,DARK,1,.65)
		elseif wall then stroke(tile,DARK,1,.3) end
	end
	if scene and umbra then
		for i,name in ipairs(sections) do
			local section=scene:FindFirstChild(name)
			if section then for _,p in ipairs(section:GetDescendants()) do draw(p,i<=3) end end
		end
	end
	local mechanics=workspace:FindFirstChild("MechanicsRange")
	if mechanics and umbra then
		for _,p in ipairs(mechanics:GetDescendants()) do
			if p.Name=="SoftFloor" or p.Name=="SoftPanel" or p.Name=="Hatch" then draw(p,false) end
		end
	end
	local shade=box(map,0,0,730,0,DARK)
	shade.Size=UDim2.new(0,730,1,0)
	shade.ZIndex=8
	gradient(shade,WHITE,WHITE,0).Transparency=NumberSequence.new(.08,1)
	local markers = {}
	for _,p in ipairs(game:GetService("CollectionService"):GetTagged(attack and "AttackSpawn" or "BombSpot")) do
		if not umbra or not p:IsDescendantOf(workspace) then continue end
		local i = attack and table.find(locations.Attack,string.upper(p:GetAttribute("Spawn") or "")) or p:GetAttribute("Site")
		if not i or (not attack and math.abs(p.Position.Y-floor) > 2) then continue end
		if attack and markers[i] then continue end
		markers[i]=true
		local x,y=p.Position.X*zoom,p.Position.Z*zoom
		local on = at==i
		local dot=round(box(map,x-14,y-14,28,28,on and cyan or WHITE,0,"TextButton"))
		dot.Position=UDim2.new(.62,x-14,.5,y-14)
		dot.ZIndex=9
		stroke(dot,on and cyan or WHITE,8,.55)
		dot.Activated:Connect(function() placePick(i) end)
	end
	if plr:GetAttribute("MapReady")~=workspace:GetAttribute("Map") then
		local connection
		connection=plr:GetAttributeChangedSignal("MapReady"):Connect(function()
			if map.Parent and plr:GetAttribute("MapReady")==workspace:GetAttribute("Map") then show("LOCATIONS") end
		end)
		map.Destroying:Once(function() connection:Disconnect() end)
	end
	local solo = not picking() -- which side comes first (in a match it's given)
	local down, first = solo and 62 or 0, solo and 1 or 0
	if solo then sideSwitch(60, 14, 378, 46) end
	text(content,attack and "SPAWN LOCATION" or picking() and "VOTE FOR THE BOMB SITE" or "OBJECTIVE LOCATION",24,60,18+down,400,44,WHITE,FN)
	table.clear(placeVotes)
	for i,name in ipairs(names) do
		local on=at==i
		local b=box(content,on and 48 or 60,71+down+(i-1)*77,on and 402 or 378,70,on and blue or WHITE,.09,"TextButton")
		round(box(b,18,25,18,18,DARK,on and 0 or 1));stroke(b:GetChildren()[1],DARK,2,0)
		text(b,umbra and name:gsub(" / ","\n"..name:sub(1,4)) or name,21,56,0,320,70,DARK,FB)
		if on then box(b,0,64,402,6,cyan) end
		bind(b,i+first,1,function() placePick(i) end)
		if picking() then placeVotes[i]=b end
	end
	drawPlaceVotes()
	text(content,not umbra and "" or attack and "EXTERIOR" or floor==10 and "SECOND FLOOR" or floor==0 and "FIRST FLOOR" or "BASEMENT",38,60,488+down*.8,400,56,WHITE,FN)
	local nextButton=box(content,60,572+down*.6,378,64,blue,0,"TextButton")
	local after=beside(1)
	text(nextButton,after.."  >",28,0,0,378,64,WHITE,FN,MID)
	bind(nextButton,#names+1+first,1,function() show(after) end)
end
function choose(side) -- the switch over the operators
	if picking() or side == pick.Side then return end
	takeSide(side)
	show(page == "LOCATIONS" and page or "OPERATORS")
end

-- in a match your team sees who you've picked, as soon as you have. The server takes one of these every 0.3 s, so the last one waits its turn
local told, untold = 0, false
local function tell()
	if not picking() or swapping then return end
	if os.clock() - told < 0.4 then untold = true; return end
	told, untold = os.clock(), false
	remote:FireServer("Pick", pick)
end
-- ===== OPERATORS =====
local function panel(x, y, w, h, tr) return box(content, x, y, w, h, DARK, tr or 0.55) end
function pages.OPERATORS()
	local ops = L.Operators[pick.Side]
	local selected = L.ById[pick.Operator] or ops[1]
	local px = 830
	local details = box(content, 0, 0, 1600, 400, WHITE, 1)
	details.Name = "OperatorPreview"
	local shown
	local function preview(op)
		if shown == op or not details.Parent then return end
		shown = op
		details:ClearAllChildren()
		text(details, op.Name, 60, px + 146, 8, 540, 64, WHITE, FN); text(details, op.Ability or "NO ABILITY", 20, px + 148, 74, 580, 26, DIM, FB)
		Icons.Put(details, op, px, 6, 126)
		local description = text(details, op.Description, 17, px + 148, 101, 610, 42, WHITE, FM)
		description.TextWrapped = true
		text(details, tostring(op.HP).." HP", 20, px + 600, 152, 150, 24, WHITE, FB)
		text(details, op.Ability and "ABILITY" or "GADGETS", 20, px, 152, 240, 24, WHITE, FB)
		local s = text(details, op.Ability and Binds.label("Ability").."   /   "..op.Charges.." USES" or "TWO OF THESE", 18, px, 178, 240, 46, DIM, FM); s.TextYAlignment = Enum.TextYAlignment.Top
		for i, d in ipairs({{"SPEED", op.Speed}, {"ARMOUR", op.Health}}) do
			text(details, d[1], 20, px + 290 + (i - 1) * 144, 152, 140, 24, WHITE, FB); dots(details, px + 290 + (i - 1) * 144, 186, d[2], 3, 14)
		end
		text(details, "WEAPONS", 30, px, 250, 400, 36, WHITE, FN)
		local all = {}
		for _, id in ipairs(op.Primaries) do table.insert(all, id) end
		for _, id in ipairs(op.Secondaries) do table.insert(all, id) end
		local wide = math.min(200, 800 / #all) -- all on one row
		for i, id in ipairs(all) do
			local x, y = px + (i - 1) * wide, 290
			text(details, string.upper(C.Guns[id].Class), 15, x, y, 196, 20, WHITE, FB); text(details, C.Guns[id].Name, 16, x, y + 18, 196, 20, DIM, FM)
			picture(details, x, y + 38, wide - 24, 58, id)
		end
		text(details, "GADGETS", 30, px, 406, 400, 36, WHITE, FN)
		for i, g in ipairs(op.GadgetList) do
			local x, y = px + ((i - 1) % 4) * 200, 444 + ((i - 1) // 4) * 112
			text(details, L.GadgetInfo[g][1], 16, x, y, 196, 22, DIM, FB); picture(details, x, y + 24, 110, 78, g)
		end
	end
	preview(selected)
	-- a wall of emblems: whoever you've picked stands out with their name under them, the empty places are for operators to come
	local TILE, GAP, ACROSS, PLACES = 88, 12, 7, 28
	local top, first = 10, 1
	if not picking() then -- attackers or defenders, and what you're going into (in a match the side is given)
		top, first = 84, 2
		sideSwitch(68, 10, ACROSS * (TILE + GAP) - GAP, 58)
		local range = box(content, 68, top + 4 * (TILE + GAP) + 6, 344, 46, pick.Range and ORANGE or DARK, pick.Range and 0 or 0.35, "TextButton")
		local line = stroke(range, WHITE, 1, 0.7)
		range.MouseEnter:Connect(function() line.Transparency = 0 end); range.MouseLeave:Connect(function() line.Transparency = 0.7 end)
		text(range, pick.Range and "SHOOTING RANGE   /   ON" or "SHOOTING RANGE   /   OFF", 20, 0, 0, 344, 46, WHITE, FN, MID)
		bind(range, 9, 1, function() pick.Range = not pick.Range; show("OPERATORS") end)
	end
	local function at(i) return 68 + ((i - 1) % ACROSS) * (TILE + GAP), top + ((i - 1) // ACROSS) * (TILE + GAP) end
	for i = #ops + 1, PLACES do
		local x, y = at(i)
		local empty = box(content, x, y, TILE, TILE, DARK, 0.72)
		L.RecruitEmblem(function(rx, ry, w, h, col, r) round(box(empty, 22 + rx * 1.1, 22 + ry * 1.1, w * 1.1, h * 1.1, WHITE, col == DARK and 1 or 0.93), r) end, WHITE, DARK)
	end
	for i, choice in ipairs(ops) do
		local active = choice.Id == pick.Operator and confirmed[pick.Side]==true
		local x, y = at(i)
		local b = box(content, x, y, TILE, TILE, DARK, 0, "TextButton"); b.ZIndex = 2
		Icons.Put(b, choice, 0, 0, TILE)
		local out = L.Banned(choice.Id)
		if out then
			local veil = box(b, 0, 0, TILE, TILE, DARK, 0.35); veil.ZIndex = 4
			for _, turn in ipairs({45, -45}) do local bar = box(b, TILE / 2 - 36, TILE / 2 - 4, 72, 8, Color3.fromRGB(226, 46, 40)); bar.Rotation = turn; bar.ZIndex = 5 end
		end
		local frame = box(b, -6, -6, TILE + 12, TILE + 44, ORANGE); frame.ZIndex = -1; frame.Visible = active
		local name = text(b, choice.Name, 19, -6, TILE + 6, TILE + 12, 30, WHITE, FB, MID); name.Visible = active
		local border = stroke(b, WHITE, 3, 1)
		local function inspect() preview(choice) end
		b.MouseEnter:Connect(function() border.Transparency = 0; b.ZIndex = 3; name.Visible = true; frame.Visible = true; inspect() end)
		b.MouseLeave:Connect(function()
			border.Transparency = 1; b.ZIndex = 2; name.Visible = active; frame.Visible = active
			if shown == choice and not pad then preview(selected) end
		end)
		bind(b, first + (i - 1) // ACROSS, (i - 1) % ACROSS + 1, function()
			if out then return end
			confirmed[pick.Side] = true
			if pick.Operator ~= choice.Id then -- the guns and gadgets they can't have are changed for ones they can
				local kit = mem.Ops[choice.Id] and L.Remember(mem, pick.Side, choice.Id) or L.Check({Side = pick.Side, Operator = choice.Id, Secondary = pick.Secondary, Gadgets = pick.Gadgets})
				pick.Operator, pick.Primary, pick.Secondary, pick.Gadgets = kit.Operator, kit.Primary, kit.Secondary, kit.Gadgets
			end
			tell()
			show("LOADOUT")
		end, inspect)
	end
end

-- ===== LOADOUT =====
local mapT0 = os.clock()
workspace:GetAttributeChangedSignal("Map"):Connect(function() mapT0 = os.clock() end)
local function mapLoad() -- how much of the map is here (0 to 1), nil once it's ready (MapLook)
	if picking() or plr:GetAttribute("MapReady") == workspace:GetAttribute("Map") or os.clock() - mapT0 > 60 then return nil end
	return plr:GetAttribute("MapLoad") or 0
end
local function deployText()
	local load = mapLoad()
	return load and string.format("LOADING THE MAP  %d%%", load * 100) or plr:GetAttribute("TestSide") ~= nil and "RESPAWN" or "DEPLOY", load and 28 or 36
end
local goText -- the words on the button, while it's up outside a match
local endSwap -- set below
local function deploy()
	if mapLoad() then return end
	if not picking() then fresh = false; remote:FireServer("Deploy", pick); return end
	if swapping then
		if L.Banned(pick.Operator) then return end
		confirmed[pick.Side] = true
		remote:FireServer("Pick", pick); swapping = false; endSwap()
		return
	end
	if plr:GetAttribute("Ready") then matchPick:FireServer("Wait"); return end
	confirmed[pick.Side] = true
	tell()
	matchPick:FireServer("Ready")
end
local function cycle(list, now, by) return list[(table.find(list, now) - 1 + by) % #list + 1] end
-- ===== the LOADOUT page, laid out like Mark's picture of 31 December: light cards on the left, bars and words in the middle, the operator on the right =====
local FI = Font.new(OSW, Enum.FontWeight.SemiBold, Enum.FontStyle.Italic)
local TOP = -200 -- the pages start this far down the screen (content); the numbers below are from the top of it
local turns = {} -- the same by keyboard: keys 1-4 step through the cards (with Shift: backwards)
local function hover(b, f) b.MouseEnter:Connect(function() f(true) end); b.MouseLeave:Connect(function() f(false) end) end
local function plate(parent, x, y, w, h, class) -- a light see-through card
	local f = box(parent, x, y, w, h, PLATE, 0.1, class)
	return f, stroke(f, WHITE, 2, 1)
end
-- one card: arrows either side, a dash for every choice. n0 = its key. open = what a click on it does
local function card(n0, y, h, title, name, list, item, turn, open, draw)
	text(content, title, 21, 55, y + TOP - 31, 420, 26, WHITE, FM)
	local f, edge = plate(content, 54, y + TOP, 444, h, open and "TextButton")
	local n = #list
	if open then
		hover(f, function(on) edge.Transparency = on and 0 or 1; f.BackgroundTransparency = on and 0 or 0.1 end)
		bind(f, n0 + 1, n > 1 and turn and 2 or 1, open)
		text(f, "CLICK TO CUSTOMISE", 12, 0, 3, 444, 16, Color3.fromRGB(70, 78, 98), FB, MID)
	end
	draw(f)
	text(f, name, 23, 48, h - 39, 348, 26, DARK, FB, MID)
	for i = 1, n do box(f, 222 - n * 13 + (i - 1) * 26 + 2, h - 5, 22, 5, WHITE, list[i] == item and 0 or 0.55) end
	turns[n0] = turn and n > 1 and turn or nil
	if not turns[n0] then return end
	for _, d in ipairs({{0, "<", -1}, {399, ">", 1}}) do
		local b = box(f, d[1], (h - 72) / 2, 45, 72, Color3.fromRGB(226, 230, 238), 0, "TextButton")
		local t = text(b, d[2], 30, 0, 0, 45, 70, DARK, FB, MID)
		hover(b, function(on) b.BackgroundColor3 = on and DARK or Color3.fromRGB(226, 230, 238); t.TextColor3 = on and WHITE or DARK end)
		bind(b, n0 + 1, d[3] < 0 and 1 or (open and 3 or 2), function() turn(d[3]); show("LOADOUT") end)
	end
end
local function setGadget(slot, by)
	local all = L.ById[pick.Operator].GadgetList
	local g = pick.Gadgets[slot]
	for _ = 1, #all do -- skip the one in the other slot
		g = cycle(all, g, by)
		if g ~= pick.Gadgets[3 - slot] then break end
	end
	pick.Gadgets[slot] = g
end
local function available(id)
	local slots = {}
	for _, slot in ipairs(A.Slots) do
		if #A.Choices(id, slot, pick.Side) > 1 then table.insert(slots, slot) end
	end
	return slots
end
local function rpm(g) return table.find(g.Modes, "Auto") and math.floor(60 / g.Rate / 10 + 0.5) * 10 or nil end -- nil: a shot for every pull
local function bullet(parent, x, y) box(parent, x, y + 3, 22, 9, WHITE); round(box(parent, x + 16, y + 3, 16, 9, WHITE)); box(parent, x - 5, y + 2, 3, 11, WHITE) end
local function openGun(id) fit = id; fitSlot = nil; show("LOADOUT") end
local fitting
function pages.LOADOUT()
	if fit then fitting(); return end
	local op = L.ById[pick.Operator]
	-- the big button
	local go = box(content, 38, 236 + TOP, 473, 89, BLUE, 0, "TextButton")
	gradient(go, Color3.new(1, 1, 1), Color3.fromRGB(196, 222, 255), 90)
	local foot = box(go, 0, 80, 473, 9, CYAN); foot.ZIndex = 2
	for i = 0, 11 do box(go, 330 + i * 12, 80 - i * 3, 5, i * 3, CYAN, 0.75 - i * 0.03) end -- the flare running up its right end
	local ready = picking() and not swapping and plr:GetAttribute("Ready")
	local words, size = deployText()
	local t = text(go, ready and "WAITING FOR THE OTHERS" or swapping and "CHANGE OPERATOR" or picking() and "READY" or words, ready and 28 or picking() and 36 or size, 0, 0, 473, 80, DARK, FI, MID)
	goText = not picking() and t or nil
	local st = stroke(go, WHITE, 3, 1)
	hover(go, function(on) st.Transparency = on and 0 or 1 end)
	bind(go, 1, 1, deploy)

	local function gunCard(n0, y, h, title, slot, list)
		card(n0, y, h, title, C.Guns[pick[slot]].Name, list, pick[slot], function(by) pick[slot] = cycle(list, pick[slot], by) end, function() openGun(pick[slot]) end,
			function(f) picture(f, 60, 14, 324, h - 52, pick[slot], kitOf(pick[slot])) end)
	end
	gunCard(1, 358, 143, "PRIMARY WEAPON", "Primary", op.Primaries)
	gunCard(2, 550, 107, "SECONDARY WEAPON", "Secondary", op.Secondaries)
	if op.Ability then
		card(3, 706, 107, "UNIQUE ABILITY", op.Ability, {op.Ability}, op.Ability, nil, nil, function(f) Icons.Put(f, op, 194, 8, 56) end)
	end
	local first = op.Ability and 1 or 0 -- a Recruit's own two gadgets take both places
	for slot = 1, op.Gadgets do
		local g, n = pick.Gadgets[slot], slot + first
		card(2 + n, 550 + n * 156, 107, op.Gadgets > 1 and "GADGET " .. slot or "GADGET", g and L.GadgetInfo[g][1] or "EMPTY", op.GadgetList, g,
			g and function(by) setGadget(slot, by) end, nil, function(f) if g then picture(f, 152, 6, 140, 62, g) end end)
	end

	-- how both guns behave, and what's on them
	for i, id in ipairs({pick.Primary, pick.Secondary}) do
		local kit = kitOf(id)
		local g, y0 = A.ConfigOf(id, kit), (i == 1 and 382 or 555) + TOP
		local fast = rpm(g)
		for n, m in ipairs({
			{"DAMAGE", g.Pellets and g.Damage .. " x" .. g.Pellets or tostring(g.Damage), g.Damage / 182},
			{"FIRE RATE", fast and tostring(fast) or nil, fast and fast / 1300 or 0},
			{"MOBILITY", tostring(math.floor(50 * (g.Move or 1) + 0.5)), 50 * (g.Move or 1) / 55}, -- 50 = your operator's own pace
			{"CAPACITY", tostring(g.Mag), g.Mag / 100},
		}) do
			local y = y0 + (n - 1) * 33
			text(content, m[1], 21, 663, y - 13, 100, 26, WHITE, FM)
			box(content, 763, y - 2, 422, 5, WHITE, 0.62); box(content, 763, y - 2, 422 * math.clamp(m[3], 0, 1), 5, WHITE)
			if m[2] then text(content, m[2], 24, 1197, y - 18, 90, 28, WHITE, FB) else bullet(content, 1202, y - 8) end
		end
		local shown = 0
		for _, slot in ipairs(available(id)) do
			if kit[slot] ~= "None" and kit[slot] ~= "Iron" then
				piecePicture(content, 1284, y0 - 20 + shown * 35, 46, 32, slot, kit[slot], kit.Paint)
				shown += 1
			end
		end
	end
	-- the ability and the gadgets in words
	local y = 735 + TOP
	local function about(name, words2, key)
		text(content, name, 38, 663, y - 24, 520, 44, WHITE, FI)
		if key then local k = round(box(content, 1290, y - 14, 34 + math.max(0, #key - 2) * 9, 30, WHITE, 0.12), 6); text(k, key, 17, 0, 0, 34 + math.max(0, #key - 2) * 9, 30, DARK, FB, MID) end
		local t2 = text(content, words2, 20, 663, y + 21, 660, 52, Color3.fromRGB(190, 198, 214), FM); t2.TextWrapped = true; t2.TextYAlignment = Enum.TextYAlignment.Top
		y += 169
	end
	if op.Ability then about(op.Ability, op.Description, Binds.label("Ability")) end
	for _, g in ipairs(pick.Gadgets) do about(L.GadgetInfo[g][1], L.GadgetInfo[g][2], Binds.label(L.Keys(pick.Gadgets)[g])) end
end

-- ===== a gun's own page, laid out like Mark's picture of the R4-C: its attachments and its looks on the left, all it does on the right =====
local FROM = {Sight = Vector3.new(-1, 0.42, 0.75), Barrel = Vector3.new(-1, 0.16, -0.7), Grip = Vector3.new(-1, -0.12, -0.35), Under = Vector3.new(1, 0.16, -0.6), Charm = Vector3.new(-1, 0.05, -0.3)}
local function setPart(slot, item)
	local kit = table.clone(kitOf(fit)); kit[slot] = item
	pick.Attach[fit] = kit
	show("LOADOUT")
end
local function isLook(slot) return table.find(A.Looks, slot) ~= nil end
local function choicesOf(slot) return isLook(slot) and A.LookChoices(slot) or A.Choices(fit, slot, pick.Side) end
local function itemName(slot, id) return isLook(slot) and (A.LookOf(slot, id) and A.LookOf(slot, id).Name or slot == "Charm" and "NONE" or "FACTORY") or A.Items[id].Name end
local function itemPicture(f, slot, id, kit, x, y, w, h) -- what a tile shows
	if slot == "Skin" then local k = table.clone(kit); k.Skin = id; k.Charm = "None"; picture(f, x, y, w, h, fit, k)
	elseif slot == "Paint" then -- on the sight, or whatever else is fitted
		local on = "Holo"
		local where = "Sight"
		for _, s in ipairs({"Sight", "Barrel", "Grip"}) do if kit[s] ~= "None" and kit[s] ~= "Iron" then on, where = kit[s], s; break end end
		piecePicture(f, x, y, w, h, where, on, id)
	elseif id == "None" then text(f, "NONE", 22, x, y, w, h, Color3.fromRGB(96, 104, 124), FB, MID)
	else piecePicture(f, x, y, w, h, slot, id, kit.Paint) end
end
local function fitBack() if fitSlot then fitSlot = nil else fit = nil end show("LOADOUT") end
function fitting()
	local kit, base, op = kitOf(fit), C.Guns[fit], L.ById[pick.Operator]
	local INK = Color3.fromRGB(70, 78, 98)
	table.clear(turns)
	-- who and what
	Icons.Put(content, op, 60, 84 + TOP, 92)
	text(content, "HOME  /  " .. L.SideName[pick.Side] .. "  /  " .. op.Name .. "  /  LOADOUT", 19, 170, 80 + TOP, 800, 24, DIM, FB)
	text(content, fitSlot and base.Name .. "  /  " .. (A.LookName[fitSlot] or A.SlotName[fitSlot]) or base.Name, 48, 170, 104 + TOP, 860, 56, WHITE, FI)
	text(content, fitSlot and "Pick one. It's fitted straight away." or "Manage your attachments and visual customisation.", 19, 170, 158 + TOP, 800, 24, DIM, FM)
	local back = box(content, 60, 960 + TOP, 250, 48, DARK, 0.35, "TextButton"); local bs = stroke(back, WHITE, 2, 0.4)
	hover(back, function(on) bs.Transparency = on and 0 or 0.4 end)
	text(back, fitSlot and "<   BACK TO THE GUN" or "<   BACK TO LOADOUT", 19, 0, 0, 250, 48, WHITE, FB, MID)

	local slots = available(fit)
	local all = table.clone(slots); for _, s in ipairs(A.Looks) do table.insert(all, s) end
	if not fitSlot then
		local function tile(slot, n, x, y, w, h, r, c)
			local list = choicesOf(slot)
			local f, edge = plate(content, x, y + TOP, w, h, "TextButton")
			hover(f, function(on) edge.Transparency = on and 0 or 1; f.BackgroundTransparency = on and 0 or 0.1 end)
			text(f, itemName(slot, kit[slot]), 21, 16, 8, w - 60, 28, DARK, FB)
			text(f, (A.LookName[slot] or A.SlotName[slot]) .. "   " .. table.find(list, kit[slot]) .. "/" .. #list, 15, 16, 34, w - 60, 20, INK, FB)
			text(f, tostring(n), 16, w - 34, 8, 20, 24, INK, FB, RIGHT)
			if isLook(slot) then itemPicture(f, slot, kit[slot], kit, 16, 62, w - 32, h - 76) else itemPicture(f, slot, kit[slot], kit, w - 260, 30, 230, h - 40) end
			turns[n] = function(by) setPart(slot, cycle(list, kit[slot], by)) end
			bind(f, r, c, function() fitSlot = slot; show("LOADOUT") end)
		end
		text(content, "ATTACHMENTS", 24, 60, 214 + TOP, 500, 32, WHITE, FN)
		for i, slot in ipairs(slots) do tile(slot, i, 60 + (i - 1) % 2 * 502, 254 + (i - 1) // 2 * 162, 492, 152, 1 + (i - 1) // 2, (i - 1) % 2 + 1) end
		text(content, "VISUAL CUSTOMISATION", 24, 60, 590 + TOP, 500, 32, WHITE, FN)
		for i, slot in ipairs(A.Looks) do tile(slot, #slots + i, 60 + (i - 1) * 335, 630, 324, 290, 5, i) end
	else
		local list = choicesOf(fitSlot)
		local look = isLook(fitSlot)
		for i, id in ipairs(list) do
			local on = id == kit[fitSlot]
			local f, edge = plate(content, 60 + (i - 1) % 3 * 335, 214 + (i - 1) // 3 * 232 + TOP, 324, 222, "TextButton")
			if on then f.BackgroundColor3 = WHITE; f.BackgroundTransparency = 0; box(f, 0, 216, 324, 6, CYAN) end
			hover(f, function(over) edge.Transparency = over and 0 or 1 end)
			text(f, itemName(fitSlot, id), 21, 14, 8, 290, 28, DARK, FB)
			if look then itemPicture(f, fitSlot, id, kit, 16, 44, 292, 160)
			else
				itemPicture(f, fitSlot, id, kit, 32, 36, 260, 118)
				local t = text(f, A.Items[id].Text, 16, 14, 158, 296, 44, INK, FM); t.TextWrapped = true
			end
			bind(f, 1 + (i - 1) // 3, (i - 1) % 3 + 1, function() setPart(fitSlot, id) end)
		end
		turns[1] = function(by) setPart(fitSlot, cycle(list, kit[fitSlot], by)) end
	end
	bind(back, 9, 1, fitBack)

	-- the gun, and the numbers with what's on it against the bare gun
	local X = 1190
	local g = A.ConfigOf(fit, kit)
	local info = L.GunInfo[fit]
	text(content, base.Name, 44, X, 84 + TOP, 560, 50, WHITE, FI); text(content, string.upper(base.Class), 20, X, 134 + TOP, 560, 24, DIM, FB)
	local about = text(content, info.About or "", 18, X, 160 + TOP, 620, 26, WHITE, FM); about.TextWrapped = true
	picture(content, X, 194 + TOP, 640, 284, fit, kit, fitSlot and FROM[fitSlot] or nil)
	local function change(now, was) local p = math.floor((now / was - 1) * 100 + 0.5); return p ~= 0 and (p > 0 and "+" or "") .. p .. "%" or nil end
	local function heading(str, y) text(content, str, 23, X, y + TOP, 400, 30, WHITE, FI) end
	local function stat(i, y, label, value, k, diff) -- one of three side by side, with its bar
		local x = X + (i - 1) * 218
		text(content, label, 17, x, y + TOP, 210, 22, DIM, FB); text(content, value, 25, x, y + 21 + TOP, 130, 30, WHITE, FB)
		if diff then text(content, diff, 17, x + 104, y + 24 + TOP, 86, 26, CYAN, FB, RIGHT) end
		if k then box(content, x, y + 55 + TOP, 190, 4, WHITE, 0.65); box(content, x, y + 55 + TOP, 190 * math.clamp(k, 0, 1), 4, WHITE) end
		return x
	end
	local function reload(gun) return gun.ReloadShell and gun.ReloadStart + gun.ReloadShell * gun.Mag + gun.ReloadEnd or gun.ReloadTac end
	local fast = rpm(g)
	heading("FIREPOWER", 488)
	stat(1, 520, "DAMAGE", g.Pellets and g.Damage .. " x" .. g.Pellets or tostring(g.Damage), g.Damage / 182, change(g.Damage, base.Damage))
	stat(2, 520, "FIRE RATE", fast and fast .. " RPM" or g.Modes[1] == "Pump" and "PUMP" or "SINGLE", fast and fast / 1300 or 0)
	local dx = stat(3, 520, "DESTRUCTION", "", nil)
	local ic = box(content, dx, 545 + TOP, 28, 28, WHITE)
	for n, p in ipairs({{5, 5, 7}, {16, 8, 7}, {8, 17, 7}, {19, 19, 5}}) do if n <= (info.Destruction == "Low" and 2 or info.Destruction == "Medium" and 3 or 4) then round(box(ic, p[1], p[2], p[3], p[3], DARK)) end end
	text(content, info.Destruction, 23, dx + 38, 544 + TOP, 150, 30, WHITE, FB)
	heading("AMMO", 598)
	stat(1, 630, "MAGAZINE", g.Mag .. (g.Chamber and " +1" or ""), g.Mag / 100)
	stat(2, 630, "MAX CAPACITY", tostring(g.Mag + g.Reserve), (g.Mag + g.Reserve) / 300)
	stat(3, 630, "RELOAD SPEED", string.format("%.2f SEC", reload(g)), reload(g) / 5, change(reload(g), reload(base)))
	heading("ACCURACY", 708)
	stat(1, 740, "ADS TIME", string.format("%.2f SEC", g.AdsTime), g.AdsTime / 0.6, change(g.AdsTime, base.AdsTime))
	local rx = stat(2, 740, "RECOIL PATTERN", "", nil)
	do -- the first shots of a burst, climbing up somebody's outline: hot at the start
		local f = box(content, rx, 768 + TOP, 130, 150, DARK, 0.6)
		local shade = Color3.fromRGB(84, 98, 170)
		round(box(f, 50, 6, 30, 34, shade)); round(box(f, 26, 44, 78, 106, shade), 16); box(f, 26, 100, 78, 50, shade)
		local x, y, pts, high, wide = 0, 0, {{0, 0}}, 0, 0
		for i = 1, math.min(g.Mag, 12) - 1 do
			local k = i <= #g.recoil and i or (g.recoilLoop or 1) + (i - #g.recoil - 1) % (#g.recoil - (g.recoilLoop or 1) + 1)
			x -= g.recoil[k][2]; y += g.recoil[k][1] -- (positive = to the left)
			table.insert(pts, {x, y}); high = math.max(high, y); wide = math.max(wide, math.abs(x))
		end
		local s = math.min(118 / math.max(high, 6), 52 / math.max(wide, 2))
		for i, p in ipairs(pts) do round(box(f, 65 + p[1] * s - 4, 134 - p[2] * s - 4, 8, 8, Color3.fromRGB(255, 80, 60):Lerp(Color3.fromRGB(255, 226, 110), i / #pts))) end
	end
	local cx = stat(3, 740, "CONTROL DIFFICULTY", "", nil)
	dots(content, cx, 772 + TOP, info.Control, 5, 14)
	local function kick(gun, i) local t = 0; for _, r in ipairs(gun.recoil) do t += math.abs(r[i]) end return t / #gun.recoil end
	for n, d in ipairs({{"VERTICAL", change(kick(g, 1), kick(base, 1))}, {"SIDEWAYS", change(kick(g, 2), kick(base, 2))}}) do
		text(content, d[1], 15, cx, 796 + n * 22 + TOP, 110, 20, DIM, FB); text(content, d[2] or "-", 16, cx + 104, 796 + n * 22 + TOP, 86, 20, d[2] and CYAN or DIM, FB, RIGHT)
	end
	heading("MOBILITY", 822)
	stat(1, 854, "RUN SPEED MODIFIER", string.format("%+d%%", ((g.Move or 1) - 1) * 100):gsub("^%+0%%", "0%%"), 0.5 * (g.Move or 1) ^ 4)
end

-- ===== ready: the loading screen (Lineup) =====
local selections = {} -- teammate -> {Operator, Primary}
local loading = Lineup.New(back, {edit = function() deploy() end, settings = function() if _G.OpenSettings then _G.OpenSettings() end end})
local DOING = {LOCATIONS = {Attack = "Choosing Spawn", Defense = "Choosing Site"}, OPERATORS = {Attack = "Choosing Operator", Defense = "Choosing Operator"}}
local function squad() -- your team and what they've picked, bots in the places nobody has taken (MatchServer says how many); foes: is each one ready?
	local team = plr:GetAttribute("HUDTeam") or "Blue"
	local mates, foes = {}, {}
	for _, p in ipairs(Players:GetPlayers()) do
		if not p:GetAttribute("MatchRole") then continue end
		if p:GetAttribute("HUDTeam") ~= team then table.insert(foes, p:GetAttribute("Ready") == true); continue end
		local mine = p == plr
		local kit = mine and (confirmed[pick.Side] or p:GetAttribute("Ready")) and pick or selections[p] or {}
		local gun = kit.Primary
		table.insert(mates, {key = p.UserId, self = mine, name = p.DisplayName, op = kit.Operator, gun = gun, side = kit.Secondary, gadgets = kit.Gadgets, place = p:GetAttribute(placeKey()),
			kit = gun and (mine and kitOf(gun) or A.Kit(p, gun)) or nil,
			status = p:GetAttribute("Ready") and "Ready" or DOING[p:GetAttribute("PickPage")] and DOING[p:GetAttribute("PickPage")][pick.Side] or "Managing Loadout"})
	end
	table.sort(mates, function(a, b) return a.key < b.key end)
	local bot = L.Operators[pick.Side][1]
	for i = 1, MS:GetAttribute("PickBots" .. pick.Side) or 0 do table.insert(mates, {key = -i, name = "BOT " .. i, op = bot.Id, gun = bot.Primary, status = "Ready"}) end
	for _ = 1, MS:GetAttribute("PickBots" .. (pick.Side == "Attack" and "Defense" or "Attack")) or 0 do table.insert(foes, true) end
	return team, team == "Blue" and "Orange" or "Blue", mates, foes
end
local function lineup()
	local team, other, mates, foes = squad()
	loading.Set({team = team, side = pick.Side, round = MS:GetAttribute("Round") or 1, own = MS:GetAttribute(team .. "Score") or 0, other = MS:GetAttribute(other .. "Score") or 0,
		mates = mates, foes = foes, places = math.max(5, #mates, #foes)})
	loading.Clock(MS:GetAttribute("TimeLeft") or 0)
	rows[1] = {{button = loading.edit, press = deploy}}
	highlight()
end
-- in a match, along the top of every page: your team's tiles (operator, guns, gadget, where they start), the score and the clock, and the others as question marks
local strip = box(root, 0, 0, 1600, 118, WHITE, 1); strip.AnchorPoint = Vector2.new(0.5, 0); strip.Position = UDim2.fromScale(0.5, 0); strip.Visible = false
local stripKey, stripTime
function drawStrip()
	strip.Visible = picking()
	if not strip.Visible then return end
	local team, other, mates, foes = squad()
	local list = places() or {}
	local key = {team, pick.Side, MS:GetAttribute("Round") or 1, MS:GetAttribute(team .. "Score") or 0, MS:GetAttribute(other .. "Score") or 0}
	for _, m in ipairs(mates) do table.insert(key, m.key .. (m.op or "-") .. (m.gun or "") .. (m.side or "") .. table.concat(m.gadgets or {}) .. (m.place or "")) end
	for _, on in ipairs(foes) do table.insert(key, on and "?" or ".") end
	key = table.concat(key, "|")
	if key == stripKey then return end
	stripKey = key
	strip:ClearAllChildren()
	local own, foe = Lineup.TEAM[team], Lineup.TEAM[other]
	local MIDDLE, WIDE = 800, 119
	local x = MIDDLE - 158
	for i = math.min(#mates, 5), 1, -1 do
		local m = mates[i]
		x -= WIDE
		local f = box(strip, x, 0, WIDE - 1, 112, m.self and own or own:Lerp(Color3.new(0, 0, 0), 0.35))
		if m.self then box(f, 0, 112, WIDE - 1, 6, CYAN) end
		local op = m.op and L.ById[m.op]
		if op then
			Icons.Put(f, op, 6, 6, 50)
			for n, what in ipairs({m.gun or false, m.side or false, m.gadgets and m.gadgets[1] or false}) do
				if what then picture(f, 62, 4 + (n - 1) * 19, 52, 18, what) end
			end
		else text(f, "...", 34, 0, 0, WIDE - 1, 48, WHITE, FN, MID) end
		local at = text(f, m.place and list[m.place] or m.name, 15, 4, 64, WIDE - 9, 44, WHITE, FM, MID); at.TextWrapped = true; at.TextTruncate = Enum.TextTruncate.AtEnd
	end
	local cut = box(strip, x - 56, 0, 56, 112, own:Lerp(Color3.new(0, 0, 0), 0.35)); gradient(cut, WHITE, WHITE).Transparency = NumberSequence.new(1, 0) -- it fades out at the end
	local function score(sx, color, side, n, flip)
		local f = box(strip, sx, 0, 103, 72, DARK, 0.1)
		sideIcon(f, side, flip and 60 or 8, 20, 0.28, color, DARK); text(f, tostring(n), 46, flip and 10 or 48, 0, 46, 70, color, FN, MID)
	end
	local facing = pick.Side == "Attack" and "Defense" or "Attack"
	score(MIDDLE - 158, own, pick.Side, MS:GetAttribute(team .. "Score") or 0, false); score(MIDDLE + 54, foe, facing, MS:GetAttribute(other .. "Score") or 0, true)
	stripTime = text(strip, "", 42, MIDDLE - 55, 6, 109, 56, WHITE, FN, MID)
	text(strip, "ROUND " .. (MS:GetAttribute("Round") or 1), 18, MIDDLE - 55, 74, 109, 22, WHITE, FM, MID)
	local n = math.min(#foes, 5)
	local band = box(strip, MIDDLE + 157, 0, n * 48 + 10, 72, foe:Lerp(Color3.new(0, 0, 0), 0.25))
	for i = 1, n do
		local f = box(band, 8 + (i - 1) * 48, 13, 38, 46, foe:Lerp(Color3.new(0, 0, 0), 0.5))
		text(f, foes[i] and "?" or "...", 27, 0, 0, 38, 46, WHITE, FN, MID)
	end
end
matchPick.OnClientEvent:Connect(function(mate,id,primary,secondary,gadgets)
	if not mate or not picking() then return end
	selections[mate] = {Operator=id,Primary=primary,Secondary=secondary,Gadgets=gadgets}
	if open then drawStrip() end
	if open and not swapping and plr:GetAttribute("Ready") then show("LINEUP") end
end)
MS:GetAttributeChangedSignal("Phase"):Connect(function() table.clear(selections) end)

function show(name)
	local locked = picking() and not swapping and plr:GetAttribute("Ready") == true
	if locked then name = "LINEUP" elseif name=="LINEUP" then name="LOADOUT" end
	loading.Show(locked); root.Visible = not locked
	figure.Visible = not locked and name~="LOCATIONS" and not (fit and name=="LOADOUT")
	if picking() and not locked and plr:GetAttribute("PickPage") ~= name then matchPick:FireServer("Page", name) end -- for the others' loading screen
	if name ~= "LOADOUT" then fit = nil end
	local at = fit and fit .. (fitSlot or "")
	if page ~= name or lastFit ~= at then row, col = 1, 1 end
	lastFit = at
	tabBar.Visible = fit == nil
	table.clear(rows)
	page = name
	content:ClearAllChildren()
	for _, c in ipairs(topEmblem:GetChildren()) do c:Destroy() end
	topMid.Visible = pick.Side ~= nil and not picking()
	if pick.Side then
		if confirmed[pick.Side] and L.ById[pick.Operator] then Icons.Put(topEmblem, L.ById[pick.Operator], 0, 0, 46) else recruitEmblem(topEmblem, 0, 0, 46, pick.Side) end
		box(topEmblem, 0, 46, 46, 16, Color3.fromRGB(170, 30, 32))
	end
	main.Visible = not picking()
	if picking() then
		topSmall.Text, topBig.Text = MS:GetAttribute("BoardMode") or "MATCH", string.upper(workspace:GetAttribute("Map") or "")
	else topSmall.Text, topBig.Text = pick.Range and "SHOOTING RANGE" or "CLEAR HOUSE", pick.Range and "WEAPON TEST" or "CLEAR THE HOUSE" end
	if locked then lineup(); return end
	drawTabs()
	pages[name]()
	drawStrip()
	-- the way back out, once you've been in
	if plr:GetAttribute("TestSide") and not picking() then
		local b = box(content, 0, 0, 300, 30, WHITE, 1, "TextButton"); b.AnchorPoint = Vector2.new(0, 1); b.Position = UDim2.new(0, 100, 1, -34)
		text(b, "[" .. Binds.label("TestMenu") .. "]  BACK TO THE TESTING GROUND", 17, 0, 0, 420, 30, WHITE, FB)
		bind(b, 99, 1, function() remote:FireServer("Close") end)
	end
	highlight()
	if figure.Visible then dress() end
	local big = name == "LOADOUT" -- on the loadout page he's close enough to be cut off at the knees
	figure.Size = big and UDim2.fromOffset(860, 1400) or UDim2.fromOffset(620, 1010)
	figure.Position = big and UDim2.new(1, 170, 1, 400) or UDim2.new(1, 70, 1, 0)
	figure.ImageTransparency = name == "OPERATORS" and 0.45 or 0
end

-- ===== open / close =====
local function setOpen(on)
	row, col, pad = 1, 1, UIS.GamepadEnabled
	if not on then table.clear(rows) end
	open = on; gui.Enabled = on; fit = nil
	setMenuFlag(on)
	if on and picking() then takeSide(plr:GetAttribute("MatchRole")); Lineup.Preload(); show(places() and "LOCATIONS" or "OPERATORS") -- you choose, nothing is chosen for you
	elseif on and _G.PracticeChoice then
		pick.Range = _G.PracticeChoice=="Shooting Range"
		_G.PracticeChoice = nil
		fresh = true
		takeSide(pick.Side or "Attack")
		show(tabList()[1])
	elseif on then takeSide(pick.Side or "Attack"); show(tabList()[1])
	else loading.Show(false); content:ClearAllChildren() end
end
function endSwap() swapping = false; setOpen(false) end
local function refresh()
	if swapping and not canSwap() then endSwap() end
	local want = not _G.MainMenuOpen and (picking() or MS:GetAttribute("Mode") ~= "Match" and not MS:GetAttribute("Room") and plr:GetAttribute("InMenu") == true)
	if want ~= open or want and picking() and pick.Side ~= plr:GetAttribute("MatchRole") then setOpen(want) end
end
for _, a in ipairs({"Phase", "Room", "Mode"}) do MS:GetAttributeChangedSignal(a):Connect(refresh) end
plr:GetAttributeChangedSignal("MatchRole"):Connect(refresh)
plr:GetAttributeChangedSignal("Ready"):Connect(function() if open and picking() then show(page) end end)
local function votes(p)
	for _, a in ipairs({"PickSite", "PickSpawn"}) do
		p:GetAttributeChangedSignal(a):Connect(function() if open then drawPlaceVotes(); drawStrip() end end)
	end
	if p~=plr then
		local function update()
			if open and picking() and not swapping and plr:GetAttribute("Ready") then show("LINEUP") end
		end
		p:GetAttributeChangedSignal("Ready"):Connect(function() update(); if open then drawStrip() end end)
		p:GetAttributeChangedSignal("PickPage"):Connect(update)
		p:GetAttributeChangedSignal("MatchRole"):Connect(update)
	end
end
Players.PlayerRemoving:Connect(function(p)
	selections[p]=nil
	task.defer(function() if open and page=="LINEUP" then show(page) end end)
end)
Players.PlayerAdded:Connect(votes)
for _, p in ipairs(Players:GetPlayers()) do votes(p) end
if MS:GetAttribute("Mode") ~= "Match" and not MS:GetAttribute("Room") and not _G.MainMenuOpen then setOpen(true) else setOpen(false); refresh() end
_G.RefreshTestMenu = refresh -- MainMenu opened or closed
local function rangeArrival()
	if not MS:GetAttribute("RangeArrival") then return end
	pick.Range=true
	if open and not picking() then show("OPERATORS") end
end
MS:GetAttributeChangedSignal("RangeArrival"):Connect(rangeArrival)
rangeArrival()
plr:GetAttributeChangedSignal("InMenu"):Connect(refresh)

plr.AttributeChanged:Connect(function(a) if open and (a:sub(1, 5) == "Bind_" or a:sub(1, 4) == "Pad_") then show(page) end end) -- key labels
local CARD_KEYS = {"One", "Two", "Three", "Four", "Five", "Six", "Seven"}
local FIT_KEYS = {Five = "Primary", Six = "Secondary"}
local guiService = game:GetService("GuiService")
local function canUsePad()
	local settings = plr.PlayerGui:FindFirstChild("SettingsMenu")
	return open and not _G.MainMenuOpen and not (settings and settings.Enabled)
		and not guiService.MenuIsOpen and not UIS:GetFocusedTextBox()
end
local arrows = {
	[Enum.KeyCode.DPadLeft] = -Vector2.xAxis, [Enum.KeyCode.DPadRight] = Vector2.xAxis,
	[Enum.KeyCode.DPadUp] = -Vector2.yAxis, [Enum.KeyCode.DPadDown] = Vector2.yAxis,
}
local stick
local function moveStick(i)
	local p = i.Position
	if not canUsePad() or p.Magnitude < 0.4 then stick = nil; return end
	if p.Magnitude < 0.65 then return end
	local dir = math.abs(p.X) > math.abs(p.Y) and Vector2.new(math.sign(p.X), 0) or Vector2.new(0, -math.sign(p.Y))
	if stick ~= dir then stick = dir; navigate(dir) end
end
UIS.InputChanged:Connect(function(i)
	if i.KeyCode == Enum.KeyCode.Thumbstick1 then moveStick(i)
	elseif open and pad and i.UserInputType == Enum.UserInputType.MouseMovement and i.Delta.Magnitude > 0 then
		pad = false
		highlight()
	end
end)
UIS.InputEnded:Connect(function(i)
	if i.KeyCode == Enum.KeyCode.Thumbstick1 then stick = nil end
end)
UIS.InputBegan:Connect(function(i, gp)
	if canUsePad() then
		local key = i.KeyCode
		if page=="LINEUP" and key==Enum.KeyCode.ButtonB then deploy(); return end
		if arrows[key] then navigate(arrows[key]); return end
		if key == Enum.KeyCode.Thumbstick1 then moveStick(i); return end
		if key == Enum.KeyCode.ButtonA then
			pad = true
			highlight()
			if _G.MenuSfx then _G.MenuSfx("Click") end
			if rows[row] then rows[row][col].press() end
			return
		end
		if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
			pad = true
			if _G.MenuSfx then _G.MenuSfx(key == Enum.KeyCode.ButtonR1 and "Click" or "Back") end
			if fit then fitBack()
			elseif key == Enum.KeyCode.ButtonR1 then
				show(beside(1) or page)
			elseif beside(-1) then show(beside(-1))
			elseif key == Enum.KeyCode.ButtonB then
				if picking() then -- (the first page: nowhere back to go)
				elseif plr:GetAttribute("TestSide") then remote:FireServer("Close")
				elseif _G.OpenMainMenu then _G.OpenMainMenu() end
			end
			return
		end
	end
	local set = plr.PlayerGui:FindFirstChild("SettingsMenu")
	if gp or _G.MainMenuOpen or set and set.Enabled then return end -- settings on top: its keys (rebinding) aren't ours
	if Binds.is(i, "TestMenu") then
		if swapping then endSwap()
		elseif canSwap() and not open then swapping = true; setOpen(true)
		elseif open then remote:FireServer("Close")
		elseif MS:GetAttribute("Mode") ~= "Match" and not MS:GetAttribute("Room") and not _G.MechMenuOpen and not plr:GetAttribute("MatchBusy") then remote:FireServer("Open") end
	elseif open and _G.MechMenuOpen then
		local k = i.KeyCode
		if page=="LINEUP" then
			if k==Enum.KeyCode.Return or k==Enum.KeyCode.Backspace then deploy() end
		elseif (page == "OPERATORS" or page == "LOCATIONS") and not picking() and (k == Enum.KeyCode.One or k == Enum.KeyCode.Two) then
			choose(k == Enum.KeyCode.One and "Attack" or "Defense")
		elseif page=="LOCATIONS" then
			if k==Enum.KeyCode.Return then show(beside(1))
			elseif k==Enum.KeyCode.Backspace then show(beside(-1) or page)
			else local n=table.find(CARD_KEYS,k.Name); if n and (placeNames())[n] then placePick(n) end end
		elseif k == Enum.KeyCode.Return then if page == "OPERATORS" then show(beside(1)) else deploy() end
		elseif k == Enum.KeyCode.Backspace and fit then fitBack()
		elseif page == "LOADOUT" and FIT_KEYS[k.Name] and not fit then openGun(pick[FIT_KEYS[k.Name]])
		elseif k == Enum.KeyCode.Backspace then show(beside(-1) or page)
		elseif page == "LOADOUT" then
			local turn = turns[table.find(CARD_KEYS, k.Name) or 0] -- visible rows only
			if turn then turn(UIS:IsKeyDown(Enum.KeyCode.LeftShift) and -1 or 1); show("LOADOUT") end
		end
	end
end)
-- ===== loadouts save by themselves, as you change them =====
task.spawn(function()
	local mech = RS:WaitForChild("MechRemotes")
	local save = mech:WaitForChild("SaveLoadout")
	local function current() -- everything as it is on the screen now
		local now = {Last = {}, Ops = {}, Guns = {}}
		if pick.Side and pick.Primary then
			if confirmed[pick.Side] then now.Last[pick.Side] = pick.Operator end
			now.Ops[pick.Operator] = L.Note(pick)
		end
		for gun, kit in pairs(pick.Attach) do now.Guns[gun] = A.Pack(A.Check(gun, pick.Side or "Attack", kit)) end
		return now
	end
	local base = current()
	local ok, got = pcall(function() return mech:WaitForChild("SavedLoadout"):InvokeServer() end)
	if ok and got then
		local mine, before = L.Clean(got), current()
		for gun, v in pairs(mine.Guns) do if not pick.Attach[gun] then pick.Attach[gun] = A.Unpack(v) end end
		mem = mine
		-- already on a page: put the kept one there, unless they've changed something in the meantime
		if pick.Side and mine.Last[pick.Side] and not confirmed[pick.Side] and before.Ops[pick.Operator] == base.Ops[pick.Operator] then
			local kit = L.Remember(mine, pick.Side)
			pick.Operator, pick.Primary, pick.Secondary, pick.Gadgets = kit.Operator, kit.Primary, kit.Secondary, kit.Gadgets
			if open then show(page) end
		end
	end
	for id, v in pairs(current().Ops) do if not mem.Ops[id] and (base.Ops[id] == nil or base.Ops[id] == v) then base.Ops[id] = v end end
	while true do
		task.wait(1)
		local now, new, any = current(), {Last = {}, Ops = {}, Guns = {}}, false
		for part, list in pairs(now) do for k, v in pairs(list) do
			if (mem[part][k] or base[part][k]) ~= v then new[part][k], mem[part][k], any = v, v, true end
		end end
		if any then save:FireServer(new) end
	end
end)
_G.MenuOperator = function() -- the main menu shows whoever you last chose: side, operator, gun, what's on it
	local side = pick.Side
	if side and confirmed[side] and pick.Primary then return side, pick.Operator, pick.Primary, kitOf(pick.Primary) end
	side = side and mem.Last[side] and side or mem.Last.Attack and "Attack" or mem.Last.Defense and "Defense"
	if side then
		local kept = L.Remember(mem, side)
		return side, kept.Operator, kept.Primary, A.Check(kept.Primary, side, pick.Attach[kept.Primary])
	end
	local day = os.date("!*t").yday -- nobody chosen yet: another one each day
	side = L.Sides[day % 2 + 1]
	local ops = {}
	for _, o in ipairs(L.Operators[side]) do if o.Ability then table.insert(ops, o) end end
	local o = ops[day // 2 % #ops + 1]
	return side, o.Id, o.Primaries[1]
end
local sent, stand = false, false
RunService.Heartbeat:Connect(function()
	if not open then return end
	if goText and goText.Parent then
		local words, size = deployText()
		if goText.Text ~= words then goText.Text, goText.TextSize = words, size end
	end
	if picking() then
		local left = MS:GetAttribute("TimeLeft") or 0
		timer.Text = string.format("0:%02d", math.ceil(left)); timer.TextColor3 = left < 6 and ORANGE or WHITE
		if stripTime then stripTime.Text, stripTime.TextColor3 = timer.Text, timer.TextColor3 end
		if page == "LINEUP" then loading.Clock(left) end
		if untold then tell() end
		if swapping then if not canSwap() then endSwap() end
		elseif left > 5 then stand = false
		elseif not stand and left > 0 then stand = true; if not plr:GetAttribute("Ready") then deploy() end end -- everybody gets to see the team before they go in
		if swapping then sent = false
		elseif left > 2 then sent = false elseif not sent then sent = true; untold = true end -- time's nearly up: what's on the screen counts, ready or not
		return
	end
	timer.TextColor3 = WHITE
	local ends = MS:GetAttribute("HouseEnds")
	local t = ends and math.max(0, math.ceil(ends - workspace:GetServerTimeNow())) or 3600
	timer.Text = string.format("%d:%02d", t // 60, t % 60)
end)

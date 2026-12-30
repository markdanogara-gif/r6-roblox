-- The selection menu, opened by Testing ground on the main menu (MainMenu): SIDE > OPERATORS > LOADOUT, then DEPLOY into
-- the testing ground. Laid out like references/operator-select-dec24-ref.png and loadout-dec24-ref.png, own art.
-- In a match it opens by itself before every round (MatchState.Phase "Pick") for the side you're on: choose what to carry, vote for the
-- bomb site or pick where to start from, READY. What you had on that side last time is still there.
-- What can be picked: ReplicatedStorage.Loadouts. The server side is TestGround (player attribute InMenu = open).
-- The Menu key (L) brings it back up in the testing ground; there DEPLOY reads RESPAWN.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local WHITE, DIM = Color3.fromRGB(245, 245, 242), Color3.fromRGB(150, 160, 172)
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
	g.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 49, 63)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(58, 72, 90)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 30, 39))})
	g.Parent = back
end
local function setMenuFlag(on) on = on or _G.MainMenuOpen == true; _G.TestMenuOpen = on; _G.MechMenuOpen = on end -- frees the cursor, blocks the game keys
setMenuFlag(true) -- up before anything else has loaded; MainMenu lies on top of it
gui.Parent = plr:WaitForChild("PlayerGui")

local L = require(RS:WaitForChild("Loadouts"))
local Guns = RS:WaitForChild("Guns")
local C = require(Guns:WaitForChild("Config"))
local M = require(Guns:WaitForChild("Models"))
local Skin = require(Guns:WaitForChild("Skin"))
local A = M.Attach
local Grenade = require(Guns:WaitForChild("Grenade"))
local BC = require(Guns:WaitForChild("BreachCharge"))
local Gd = require(RS:WaitForChild("Guns"):WaitForChild("Gadgets"))
local Binds = require(RS:WaitForChild("Binds"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remote = RS:WaitForChild("MechRemotes"):WaitForChild("TestMenu")

local pick = {Side = nil, Operator = nil, Primary = nil, Secondary = nil, Gadgets = {}, Attach = {}} -- Attach: gun id -> its attachments, kept while you play
local page = "SIDE"
local matchPick = RS:WaitForChild("MechRemotes"):WaitForChild("MatchPick")
local function picking() return MS:GetAttribute("Mode") == "Match" and MS:GetAttribute("Phase") == "Pick" and plr:GetAttribute("MatchRole") ~= nil end
local kept = {} -- side -> what was picked for it, while you play the other one
local function takeSide(side)
	if pick.Side == side then return end
	if pick.Side then kept[pick.Side] = {Operator = pick.Operator, Primary = pick.Primary, Secondary = pick.Secondary, Gadgets = pick.Gadgets} end
	local old = kept[side] or L.Check({Side = side, Primary = pick.Primary, Secondary = pick.Secondary})
	pick.Side, pick.Operator, pick.Primary, pick.Secondary, pick.Gadgets = side, old.Operator, old.Primary, old.Secondary, table.clone(old.Gadgets)
end
local open = false
local fit, fitSlot = nil, "Sight" -- the gun whose attachments are being picked (part of the LOADOUT page), and which slot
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
local picture
function picture(parent, x, y, w, h, what, kit, look) -- kit = a gun's attachments; look = where it's seen from, if not side on
	if C.Guns[what] and not Skin.Get(what) then -- its mesh is still being made: swap the picture when it's there
		Skin.OnReady(what, function()
			local old = parent.Parent and parent:FindFirstChild("Picture" .. what)
			if old then old:Destroy(); picture(parent, x, y, w, h, what, kit, look) end
		end)
	end
	local v = box(parent, x, y, w, h, WHITE, 1, "ViewportFrame"); v.Name = "Picture" .. what
	v.Ambient = Color3.fromRGB(225, 230, 240); v.LightColor = Color3.fromRGB(255, 250, 240); v.LightDirection = Vector3.new(-1, -1.4, -0.8)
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
		if p:IsA("BasePart") then
			local h, sat, val = p.Color:ToHSV()
			if val < 0.45 then p.Color = Color3.fromHSV(h, sat * 0.6, 0.34 + val * 0.4) end
		end
	end
	model.Parent = v
	local cf, size = model:GetBoundingBox()
	local c = Instance.new("Camera"); c.FieldOfView = 20; c.Parent = v; v.CurrentCamera = c
	local gun = C.Guns[what] ~= nil
	-- guns side on, muzzle left; gadgets three-quarter
	local dir = gun and Vector3.new(-1, 0.12, 0.12).Unit or (FRONT[what] or Vector3.new(-0.7, 0.35, what == "Breach" and 1 or -1)).Unit
	local wide = gun and size.Z or math.max(size.X, size.Z) * 1.1
	if look then dir = look.Unit; wide = size.Z * math.sqrt(1 - dir.Z * dir.Z) + size.X * math.abs(dir.Z) end
	local need = math.max(size.Y, wide * h / w) * 1.12
	local deep = gun and math.abs(dir.X) * size.X + math.abs(dir.Y) * size.Y + math.abs(dir.Z) * size.Z or size.Magnitude
	c.CFrame = CFrame.lookAt(cf.Position + dir * (need / 2 / math.tan(math.rad(10)) + deep / 2), cf.Position)
	return v
end

-- ===== the figure on the right =====
local figure, tint = require(RS:WaitForChild("RecruitFigure")).New()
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
local TABS = {"SIDE", "LOCATIONS", "OPERATORS", "LOADOUT"}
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
	local tabs = picking() and {"OPERATORS","LOADOUT"} or pick.Range and {"SIDE","OPERATORS","LOADOUT"} or TABS
	local at = table.find(tabs,page)
	for i,name in ipairs(tabs) do
		local x = (i-1)*180
		local on = i==at
		local b = box(tabBar,x,0,180,36,WHITE,1,"TextButton")
		text(b,name,on and 28 or 22,0,0,180,36,WHITE,FN,MID)
		b.Activated:Connect(function() if name=="SIDE" or pick.Side then fit=nil; show(name) end end)
		if i<#tabs then box(tabBar,x+98,46,164,2,WHITE,i<at and 0 or .6) end
		if on then box(tabBar,x,44,180,5,ORANGE) end
		local d=round(box(tabBar,x+82,39,16,16,on and ORANGE or Color3.fromRGB(46,57,71)))
		stroke(d,WHITE,2,on and 0 or .35)
	end
end

local function sideIcon(parent, side, x, y)
	local c = box(parent, x, y, 120, 120, WHITE, 1)
	if side == "Defense" then
		round(box(c, 18, 6, 84, 62, WHITE), 6); local d = round(box(c, 30, 30, 60, 60, WHITE), 6); d.Rotation = 45
		box(c, 18, 40, 84, 22, WHITE); round(box(c, 55, 20, 10, 66, DARK), 2); round(box(c, 34, 40, 52, 10, DARK), 2)
	else
		for _, s in ipairs({1, -1}) do
			local holder = box(c, 54, 0, 12, 120, WHITE, 1); holder.Rotation = 45 * s
			round(box(holder, 0, 0, 12, 82, WHITE), 5); round(box(holder, -14, 82, 40, 9, WHITE), 3); round(box(holder, 1, 92, 10, 26, WHITE), 3)
		end
	end
end
local pages = {}
local locations = {
	Attack = {"CLIFF ROAD","OLD JETTY","PINE RIDGE"},
	Defense = {"2F  CONTROL ROOM / SIGNAL ROOM","2F  DIRECTOR'S OFFICE / CHART ROOM","1F  OPTICS LAB / MIRROR WORKSHOP","B1  BOILER ROOM / CISTERN"},
}
function pages.LOCATIONS()
	local attack = pick.Side=="Attack"
	local blue,cyan = Color3.fromRGB(39,158,218),Color3.fromRGB(32,239,220)
	local floor = attack and 0 or ({10,10,0,-10})[pick.Location or 1]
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
	if scene then
		for i,name in ipairs(sections) do
			local section=scene:FindFirstChild(name)
			if section then for _,p in ipairs(section:GetDescendants()) do draw(p,i<=3) end end
		end
	end
	local mechanics=workspace:FindFirstChild("MechanicsRange")
	if mechanics then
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
		if not p:IsDescendantOf(workspace) then continue end
		local i = attack and table.find(locations.Attack,string.upper(p:GetAttribute("Spawn") or "")) or p:GetAttribute("Site")
		if not i or (not attack and math.abs(p.Position.Y-floor) > 2) then continue end
		if attack and markers[i] then continue end
		markers[i]=true
		local x,y=p.Position.X*zoom,p.Position.Z*zoom
		local on = pick.Location==i
		local dot=round(box(map,x-14,y-14,28,28,on and cyan or WHITE,0,"TextButton"))
		dot.Position=UDim2.new(.62,x-14,.5,y-14)
		dot.ZIndex=9
		stroke(dot,on and cyan or WHITE,8,.55)
		dot.Activated:Connect(function() pick.Location=i;show("OPERATORS") end)
	end
	if plr:GetAttribute("MapReady")~=workspace:GetAttribute("Map") then
		local connection
		connection=plr:GetAttributeChangedSignal("MapReady"):Connect(function()
			if map.Parent and plr:GetAttribute("MapReady")==workspace:GetAttribute("Map") then show("LOCATIONS") end
		end)
		map.Destroying:Once(function() connection:Disconnect() end)
	end
	text(content,attack and "SPAWN LOCATION" or "OBJECTIVE LOCATION",24,60,18,400,44,WHITE,FN)
	for i,name in ipairs(locations[pick.Side]) do
		local on=pick.Location==i
		local b=box(content,on and 48 or 60,71+(i-1)*77,on and 402 or 378,70,on and blue or WHITE,.09,"TextButton")
		round(box(b,18,25,18,18,DARK,on and 0 or 1));stroke(b:GetChildren()[1],DARK,2,0)
		text(b,name:gsub(" / ","\n"..name:sub(1,4)),21,56,0,320,70,DARK,FB)
		if on then box(b,0,64,402,6,cyan) end
		bind(b,i,1,function() pick.Location=i;show("OPERATORS") end)
	end
	text(content,attack and "EXTERIOR" or floor==10 and "SECOND FLOOR" or floor==0 and "FIRST FLOOR" or "BASEMENT",38,60,488,400,56,WHITE,FN)
	local nextButton=box(content,60,572,378,64,blue,0,"TextButton")
	text(nextButton,"OPERATORS  >",28,0,0,378,64,WHITE,FN,MID)
	bind(nextButton,#locations[pick.Side]+1,1,function() show("OPERATORS") end)
end
local function choose(side)
	takeSide(side)
	tint(side)
	pick.Location=1
	show(pick.Range and "OPERATORS" or "LOCATIONS")
end
function pages.SIDE()
	local toggle=box(content,790,34,320,52,pick.Range and ORANGE or DARK,.1,"TextButton")
	text(toggle,pick.Range and "SHOOTING RANGE   /   ON" or "SHOOTING RANGE   /   OFF",23,0,0,320,52,WHITE,FN,MID)
	bind(toggle,2,1,function() pick.Range=not pick.Range; show("SIDE") end)
	text(content, "CHOOSE YOUR SIDE", 44, 100, 34, 700, 50, WHITE, FN)
	for i, side in ipairs(L.Sides) do
		local col = L.SideColor[side]
		local card = box(content, 100 + (i - 1) * 520, 116, 490, 560, DARK, 0.35, "TextButton")
		local edge = stroke(card, WHITE, 1, 0.7)
		local glow = box(card, 0, 0, 490, 560, col, 0)
		local g = gradient(glow, Color3.new(1, 1, 1), Color3.new(1, 1, 1), 90)
		g.Transparency = NumberSequence.new(1, 0.35)
		local lift = box(card, 0, 0, 490, 560, WHITE, 1)
		sideIcon(lift, side, 185, 120)
		text(lift, L.SideName[side], 54, 0, 300, 490, 60, WHITE, FN, MID)
		text(lift, L.SideText[side], 20, 20, 366, 450, 30, WHITE, FM, MID)
		local bottom = box(card, 0, 552, 490, 8, col)
		local key = text(lift, "PRESS " .. i, 18, 0, 476, 490, 24, WHITE, FB, MID); key.TextTransparency = 0.35
		card.MouseEnter:Connect(function() edge.Transparency = 0; edge.Thickness = 2; bottom.BackgroundColor3 = WHITE; g.Transparency = NumberSequence.new(0.8, 0) end)
		card.MouseLeave:Connect(function() edge.Transparency = 0.7; edge.Thickness = 1; bottom.BackgroundColor3 = col; g.Transparency = NumberSequence.new(1, 0.35) end)
		bind(card, 1, i, function() choose(side) end)
	end
end

-- ===== OPERATORS =====
local function panel(x, y, w, h, tr) return box(content, x, y, w, h, DARK, tr or 0.55) end
function pages.OPERATORS()
	local ops = L.Operators[pick.Side]
	local selected = L.ById[pick.Operator] or ops[1]
	local px = 830
	recruitEmblem(content, px, 6, 122, pick.Side)
	local details = box(content, 0, 0, 1600, 400, WHITE, 1)
	details.Name = "OperatorPreview"
	local shown
	local function preview(op)
		if shown == op or not details.Parent then return end
		shown = op
		details:ClearAllChildren()
		text(details, op.Name, 60, px + 146, 8, 540, 64, WHITE, FN); text(details, op.Ability, 20, px + 148, 74, 580, 26, DIM, FB)
		local description = text(details, op.Description, 17, px + 148, 101, 610, 42, WHITE, FM)
		description.TextWrapped = true
		text(details, tostring(op.HP).." HP", 20, px + 600, 152, 150, 24, WHITE, FB)
		text(details, "ABILITY", 20, px, 152, 240, 24, WHITE, FB)
		local s = text(details, Binds.label("Ability").."   /   "..op.Charges.." USES", 18, px, 178, 240, 46, DIM, FM); s.TextYAlignment = Enum.TextYAlignment.Top
		for i, d in ipairs({{"SPEED", op.Speed}, {"ARMOUR", op.Health}}) do
			text(details, d[1], 20, px + 290 + (i - 1) * 144, 152, 140, 24, WHITE, FB); dots(details, px + 290 + (i - 1) * 144, 186, d[2], 3, 14)
		end
		text(details, "WEAPONS", 30, px, 250, 400, 36, WHITE, FN)
		local all = {}
		for _, id in ipairs(op.Primaries) do table.insert(all, id) end
		for _, id in ipairs(L.Arsenal[pick.Side].Secondary) do table.insert(all, id) end
		for i, id in ipairs(all) do
			local x, y = px + ((i - 1) % 4) * 200, 290 + ((i - 1) // 4) * 108
			text(details, string.upper(C.Guns[id].Class), 15, x, y, 196, 20, WHITE, FB); text(details, C.Guns[id].Name, 16, x, y + 18, 196, 20, DIM, FM)
			picture(details, x, y + 38, 170, 58, id)
		end
	end
	preview(selected)
	for i, choice in ipairs(ops) do
		local active = choice.Id == pick.Operator
		local color = L.SideColor[pick.Side]
		local b = box(content, 68, 6+(i-1)*77, 700, 70, active and color or DARK, active and 0.12 or 0.18, "TextButton")
		box(b,0,0,6,70,color)
		text(b,string.format("%02d",i),22,22,16,60,34,WHITE,FB)
		text(b,choice.Name,29,86,0,240,40,WHITE,FN)
		text(b,choice.Ability,17,308,0,250,40,WHITE,FB)
		text(b,C.Guns[choice.Primary].Name .. (#choice.Primaries>1 and " +"..tostring(#choice.Primaries-1) or ""),17,575,0,118,40,WHITE,FB)
		text(b,choice.Description,15,86,35,608,32,WHITE,FM).TextWrapped = true
		local border = stroke(b,WHITE,2,1)
		local function inspect() preview(choice) end
		b.MouseEnter:Connect(function() border.Transparency = 0; inspect() end)
		b.MouseLeave:Connect(function()
			border.Transparency = 1
			if shown == choice and not pad then preview(selected) end
		end)
		bind(b, i, 1, function()
			if pick.Operator ~= choice.Id then pick.Operator, pick.Primary = choice.Id, choice.Primary end
			show("LOADOUT")
		end, inspect)
	end
	local gy = 406
	text(content, "GADGETS", 30, px, gy, 400, 36, WHITE, FN)
	local gs = L.Gadgets[pick.Side]
	for i, g in ipairs(gs) do
		local x, y = px + ((i - 1) % 4) * 200, gy + 38 + ((i - 1) // 4) * 112
		text(content, L.GadgetInfo[g][1], 16, x, y, 196, 22, DIM, FB); picture(content, x, y + 24, 110, 78, g)
	end
end

-- ===== LOADOUT =====
local function slotIcon(parent, slot, x, y, col, k) -- 18 x 18
	k = k or 1
	local f = box(parent, x, y, 18 * k, 18 * k, WHITE, 1)
	local function bit(bx, by, w, h, r) local b = box(f, bx * k, by * k, w * k, h * k, col); if r then round(b, r * k) end return b end
	if slot == "Sight" then
		local ring = round(box(f, 2 * k, 2 * k, 14 * k, 14 * k, WHITE, 1)); stroke(ring, col, 2); round(bit(7, 7, 4, 4))
	elseif slot == "Barrel" then bit(0, 5, 13, 8, 2); bit(14, 7, 4, 4)
	elseif slot == "Grip" then bit(1, 2, 16, 4, 1); bit(6, 7, 6, 10, 2)
	else bit(0, 5, 9, 8, 2); bit(10, 8, 3, 2); bit(14, 8, 3, 2) end
end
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
local function deploy()
	if mapLoad() then return end
	if not picking() then remote:FireServer("Deploy", pick); return end
	if plr:GetAttribute("Ready") then matchPick:FireServer("Wait"); return end
	remote:FireServer("Pick", pick)
	matchPick:FireServer("Ready")
end
-- before a round: defenders vote for the bomb site, attackers choose where they start
local function drawVotes()
	local old = content:FindFirstChild("Votes")
	if old then old:Destroy(); rows[20] = nil end
	if not picking() or page ~= "LOADOUT" or fit then return end
	local attack = pick.Side == "Attack"
	local list = MS:GetAttribute(attack and "Spawns" or "Sites")
	if not list then return end
	list = string.split(list, "|")
	local f = box(content, 664, 664, 820, 90, WHITE, 1); f.Name = "Votes"
	text(f, attack and "WHERE YOU START" or "VOTE FOR THE BOMB SITE", 18, 0, 0, 500, 24, WHITE, FB)
	local w = (820 - (#list - 1) * 10) / #list
	for i, name in ipairs(list) do
		local key, n = attack and "PickSpawn" or "PickSite", 0
		for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("HUDTeam") == plr:GetAttribute("HUDTeam") and p:GetAttribute(key) == i then n += 1 end end
		local on = plr:GetAttribute(key) == i
		local b = box(f, (i - 1) * (w + 10), 30, w, 58, on and WHITE or DARK, on and 0.04 or 0.45, "TextButton"); local st = stroke(b, WHITE, 1, on and 0 or 0.7)
		local t = text(b, name, 17, 8, 4, w - 16, 32, on and DARK or WHITE, FB, MID); t.TextWrapped = true
		dots(b, w / 2 - math.max(n, 1) * 8 + 4, 42, n, n, 8)
		for _, c in ipairs(b:GetChildren()) do if on and c:IsA("Frame") then c.BackgroundColor3 = DARK end end
		b.MouseEnter:Connect(function() st.Transparency = 0 end); b.MouseLeave:Connect(function() st.Transparency = on and 0 or 0.7 end)
		bind(b, 20, i, function() matchPick:FireServer(attack and "Spawn" or "Site", i)
			if attack then show("OPERATORS") end
		end)
	end
	highlight()
end
local function cycle(list, now, by) return list[(table.find(list, now) - 1 + by) % #list + 1] end
-- one card with arrows either side and a dash for every option
local turns = {} -- the same by keyboard: keys 1-4 step through the four cards (with Shift: backwards)
local function card(n0, y, h, title, item, name, list, turn, kit, open) -- open = what a click on it does (its arrows still step through)
	text(content, title, 18, 76, y, 420, 24, WHITE, FB)
	local f = box(content, 76, y + 28, 428, h, DARK, 0.45, open and "TextButton"); local edge = stroke(f, WHITE, 1, 0.75)
	if open then
		f.MouseEnter:Connect(function() edge.Transparency = 0; f.BackgroundTransparency = 0.3 end)
		f.MouseLeave:Connect(function() edge.Transparency = 0.75; f.BackgroundTransparency = 0.45 end)
		bind(f, n0 + 1, #list > 1 and turn and 2 or 1, open)
		text(f, "CLICK TO FIT ATTACHMENTS", 13, 0, 5, 428, 18, DIM, FB, MID)
	end
	if item then picture(f, 84, 8, 260, h - 48, item, kit) end
	text(f, name, 20, 0, h - 40, 428, 24, item and WHITE or DIM, FB, MID)
	local n = #list
	for i = 1, n do box(f, 214 - n * 13 + (i - 1) * 26, h - 12, 22, 4, WHITE, list[i] == item and 0 or 0.65) end
	turns[n0] = turn and n > 1 and turn or nil
	if turns[n0] then
		text(content, "PRESS " .. n0, 14, 304, y, 200, 24, DIM, FB, RIGHT)
		for _, d in ipairs({{12, "<", -1}, {372, ">", 1}}) do
			local b = box(f, d[1], h / 2 - 34, 44, 68, DARK, 0.2, "TextButton"); local st = stroke(b, WHITE, 1, 0.45)
			text(b, d[2], 26, 0, 0, 44, 66, WHITE, FB, MID)
			b.MouseEnter:Connect(function() st.Transparency = 0; b.BackgroundColor3 = ORANGE end)
			b.MouseLeave:Connect(function() st.Transparency = 0.45; b.BackgroundColor3 = DARK end)
			bind(b, n0 + 1, d[3] < 0 and 1 or (open and 3 or 2), function() turn(d[3]); show("LOADOUT") end)
		end
	end
end
local function setGadget(slot, by)
	local all = L.Gadgets[pick.Side]
	local g = pick.Gadgets[slot]
	for _ = 1, #all do -- skip the one in the other slot
		g = cycle(all, g, by)
		if g ~= pick.Gadgets[3 - slot] then break end
	end
	pick.Gadgets[slot] = g
end
-- ===== attachments: one gun, its four slots, what can go in the picked one, and what that changes =====
local FROM = {Sight = Vector3.new(-1, 0.42, 0.75), Barrel = Vector3.new(-1, 0.16, -0.7), Grip = Vector3.new(-1, -0.12, -0.35), Under = Vector3.new(1, 0.16, -0.6)}
local function setPart(slot, item)
	local kit = table.clone(kitOf(fit)); kit[slot] = item
	pick.Attach[fit] = kit; fitSlot = slot
	show("LOADOUT")
end
local function available(id)
	local slots = {}
	for _,slot in ipairs(A.Slots) do
		if #A.Choices(id,slot,pick.Side)>1 then table.insert(slots,slot) end
	end
	return slots
end
local function fitting()
	local kit, base = kitOf(fit), C.Guns[fit]
	local back = box(content, 76, 14, 260, 40, WHITE, 1, "TextButton"); text(back, "<  BACK TO LOADOUT", 20, 0, 0, 260, 40, WHITE, FB)
	bind(back, 1, 1, function() fit = nil; show("LOADOUT") end)
	table.clear(turns)
	local slots = available(fit)
	if not table.find(slots,fitSlot) then fitSlot = slots[1] end
	for n, slot in ipairs(slots) do
		local choices, y = A.Choices(fit, slot, pick.Side), 70 + (n - 1) * 84
		local on = slot == fitSlot
		local f = box(content, 76, y, 428, 76, DARK, on and 0.15 or 0.45, "TextButton"); local st = stroke(f, WHITE, on and 2 or 1, on and 0 or 0.75)
		slotIcon(f, slot, 22, 28, WHITE, 1.2)
		text(f, A.SlotName[slot], 15, 68, 12, 240, 20, DIM, FB); text(f, A.Items[kit[slot]].Name, 22, 68, 34, 320, 28, WHITE, FB)
		do
			turns[n] = function(by) setPart(slot, cycle(choices, kit[slot], by)) end
			text(f, tostring(n), 18, 380, 24, 28, 28, DIM, FB, RIGHT)
			f.MouseEnter:Connect(function() st.Transparency = 0 end); f.MouseLeave:Connect(function() st.Transparency = on and 0 or 0.75 end)
			bind(f, n + 1, 1, function() fitSlot = slot; show("LOADOUT") end)
		end
	end
	-- the gun with it all on, seen from where the picked slot shows best
	local v = panel(540, 14, 944, 392, 0.5)
	text(v, C.Guns[fit].Name, 34, 24, 12, 500, 40, WHITE, FN)
	picture(v, 30, 50, 884, 330, fit, kit, FROM[fitSlot])
	-- what fits the picked slot
	local choices = fitSlot and A.Choices(fit, fitSlot, pick.Side) or {}
	for n, id in ipairs(choices) do
		local x = A.Items[id]
		local on = id == kit[fitSlot]
		local b = box(content, 540 + ((n - 1) % 3) * 318, 420 + ((n - 1) // 3) * 84, 308, 74, on and WHITE or DARK, on and 0.04 or 0.45, "TextButton")
		local st = stroke(b, WHITE, 1, on and 0 or 0.75)
		text(b, x.Name, 20, 16, 10, 280, 26, on and DARK or WHITE, FB)
		local about = text(b, x.Text, 15, 16, 36, 284, 30, on and Color3.fromRGB(60, 66, 74) or DIM, FM); about.TextWrapped = true
		b.MouseEnter:Connect(function() st.Transparency = 0 end); b.MouseLeave:Connect(function() st.Transparency = on and 0 or 0.75 end)
		bind(b, 10 + (n - 1) // 3, (n - 1) % 3 + 1, function() setPart(fitSlot, id) end)
	end
	-- the numbers, against the bare gun
	local g = A.ConfigOf(fit, kit)
	local function sum(gun, i) local t = 0; for _, r in ipairs(gun.recoil) do t += math.abs(r[i]) end return t / #gun.recoil end
	local reload = function(gun) return gun.ReloadShell or gun.ReloadTac end
	local function change(now, was) local p = math.floor((now / was - 1) * 100 + 0.5); return p == 0 and "-" or (p > 0 and "+" or "") .. p .. "%" end
	local s = panel(76, 420, 428, 242)
	for n, r in ipairs({
		{"AIMING TIME", string.format("%d MS", g.AdsTime * 1000 + 0.5), change(g.AdsTime, base.AdsTime)},
		{"VERTICAL RECOIL", string.format("%.2f", sum(g, 1)), change(sum(g, 1), sum(base, 1))},
		{"HORIZONTAL RECOIL", string.format("%.2f", sum(g, 2)), change(sum(g, 2), sum(base, 2))},
		{base.ReloadShell and "RELOAD, EACH SHELL" or "RELOAD TIME", string.format("%.1f S", reload(g)), change(reload(g), reload(base))},
		{"DAMAGE", tostring(g.Damage), change(g.Damage, base.Damage)},
		{"DAMAGE FAR AWAY", tostring(math.floor(g.Damage * g.FalloffMin + 0.5)), change(g.Damage * g.FalloffMin, base.Damage * base.FalloffMin)},
		{"MOVEMENT SPEED", "", change(g.Move or 1, 1)},
	}) do
		local y = 11 + (n - 1) * 32
		text(s, r[1], 17, 20, y, 220, 26, DIM, FB); text(s, r[2], 19, 214, y, 110, 26, WHITE, FB, RIGHT); text(s, r[3], 19, 328, y, 80, 26, r[3] == "-" and DIM or WHITE, FB, RIGHT)
	end
end
function pages.LOADOUT()
	if fit then fitting(); return end
	local go = box(content, 68, 4, 444, 72, ORANGE, 0, "TextButton")
	gradient(go, Color3.fromRGB(170, 170, 170), Color3.new(1, 1, 1), 90); box(go, 0, 66, 444, 6, Color3.fromRGB(255, 120, 74)).ZIndex = 2
	local ready = picking() and plr:GetAttribute("Ready")
	local words, size = deployText()
	local t = text(go, ready and "WAITING FOR THE OTHERS" or picking() and "READY" or words, (ready and 28) or picking() and 36 or size, 0, 0, 444, 66, WHITE, FN, MID)
	goText = not picking() and t or nil
	local st = stroke(go, WHITE, 2, 1)
	go.MouseEnter:Connect(function() st.Transparency = 0 end); go.MouseLeave:Connect(function() st.Transparency = 1 end)
	bind(go, 1, 1, deploy)

	card(1, 92, 136, "PRIMARY WEAPON", pick.Primary, C.Guns[pick.Primary].Name, L.ById[pick.Operator].Primaries, function(by) pick.Primary = cycle(L.ById[pick.Operator].Primaries,pick.Primary,by) end, kitOf(pick.Primary), function() fit = pick.Primary; show("LOADOUT") end)
	card(2, 268, 116, "SECONDARY WEAPON", pick.Secondary, C.Guns[pick.Secondary].Name, L.Arsenal[pick.Side].Secondary, function(by) pick.Secondary = cycle(L.Arsenal[pick.Side].Secondary, pick.Secondary, by) end, kitOf(pick.Secondary), function() fit = pick.Secondary; show("LOADOUT") end)
	local all = L.Gadgets[pick.Side]
	local op = L.ById[pick.Operator]
	card(3,424,120,"GADGET 1   /   ABILITY",nil,op.Ability.."   ["..Binds.label("Ability").."]",{},nil)
	for slot = 1, L.GadgetSlots do
		local g = pick.Gadgets[slot]
		card(4, 584, 120, "GADGET 2", g, g and L.GadgetInfo[g][1] or "EMPTY", all, g and function(by) setGadget(slot, by) end)
	end

	-- who, and how the guns behave
	local head = panel(664, 4, 820, 74)
	recruitEmblem(head, 12, 7, 60, pick.Side); text(head, L.ById[pick.Operator].Name, 30, 88, 6, 400, 36, WHITE, FN); text(head, L.ById[pick.Operator].Ability, 18, 88, 42, 400, 22, DIM, FM)
	local stats = panel(664, 128, 820, 302)
	for i, id in ipairs({pick.Primary, pick.Secondary}) do
		local g, info, y = A.ConfigOf(id, kitOf(id)), L.GunInfo[id], 12 + (i - 1) * 148
		local function meter(label, value, k, yy)
			text(stats, label, 18, 22, yy, 210, 22, DIM, FB); text(stats, value, 22, 22, yy + 22, 210, 26, WHITE, FN)
			box(stats, 22, yy + 50, 214, 5, WHITE, 0.75); box(stats, 22, yy + 50, 214 * math.clamp(k, 0, 1), 5, WHITE)
		end
		meter("DAMAGE", g.Pellets and g.Damage .. " x " .. g.Pellets or tostring(g.Damage), g.Damage / 100, y)
		meter("FIRE RATE", table.find(g.Modes, "Auto") and math.floor(60 / g.Rate / 10 + 0.5) * 10 .. " RPM" or g.Modes[1] == "Pump" and "PUMP ACTION" or "SINGLE SHOT", 60 / g.Rate / 1200, y + 68)
		text(stats, "DESTRUCTION", 18, 268, y, 220, 22, DIM, FB)
		local ic = box(stats, 268, y + 26, 30, 30, WHITE)
		for n, p in ipairs({{5, 5, 8}, {17, 9, 7}, {8, 18, 7}, {20, 20, 5}}) do if n <= (info.Destruction == "Low" and 2 or info.Destruction == "Medium" and 3 or 4) then round(box(ic, p[1], p[2], p[3], p[3], DARK)) end end
		text(stats, info.Destruction, 22, 310, y + 26, 180, 30, WHITE, FB)
		text(stats, "CONTROL DIFFICULTY", 18, 268, y + 68, 240, 22, DIM, FB); dots(stats, 268, y + 98, info.Control, 5, 14)
		-- what's on it, only to look at: a click on the weapon itself opens the attachment page
		local kit = kitOf(id)
		local b = box(stats, 524, y - 6, 288, 134, WHITE, 1); stroke(b, WHITE, 1, 0.8)
		for n, slot in ipairs(available(id)) do
			slotIcon(b, slot, 12, 8 + (n - 1) * 24, kit[slot] ~= "None" and WHITE or DIM)
			text(b, A.Items[kit[slot]].Name, 17, 42, 6 + (n - 1) * 24, 240, 22, kit[slot] ~= "None" and WHITE or DIM, FB)
		end
		text(b, "ATTACHMENTS", 15, 12, 106, 200, 22, DIM, FB)
		if i == 1 then box(stats, 22, 148, 776, 1, WHITE, 0.85) end
	end
	local info = panel(664, 446, 820, 206)
	text(info,op.Ability,28,22,12,600,36,WHITE,FN)
	text(info,"KEY  "..Binds.label("Ability"),18,600,16,198,28,WHITE,FB,RIGHT)
	text(info,op.Description,18,22,48,780,44,DIM,FM)
	for slot, g in ipairs(pick.Gadgets) do
		text(info, L.GadgetInfo[g][1], 28, 22, 12 + slot * 94, 600, 36, WHITE, FN)
		text(info, "KEY  " .. Binds.label(L.Keys(pick.Gadgets)[g]), 18, 600, 16 + slot * 94, 198, 28, WHITE, FB, RIGHT)
		local about = text(info, L.GadgetInfo[g][2], 18, 22, 48 + slot * 94, 780, 44, DIM, FM)
		about.TextWrapped = true; about.TextYAlignment = Enum.TextYAlignment.Top -- long ones take two lines
	end
end

local portraits = require(RS:WaitForChild("RecruitFigure"))
local selections = {}
local function lineup()
	local team = {}
	for _, mate in ipairs(Players:GetPlayers()) do
		if mate:GetAttribute("MatchRole") == pick.Side then table.insert(team,mate) end
	end
	table.sort(team,function(a,b) return a.UserId < b.UserId end)
	local width = math.min(5,#team)*320-16
	local panel = box(content,0,0,math.max(width,760),738,WHITE,1)
	panel.AnchorPoint = Vector2.new(.5,0)
	panel.Position = UDim2.fromScale(.5,0)
	local accent = pick.Side=="Attack" and ORANGE or Color3.fromRGB(24,131,215)
	local ready = 0
	for i,mate in ipairs(team) do
		if i>5 then break end
		local locked = mate:GetAttribute("Ready")
		local kit = mate==plr and pick or selections[mate]
		local id = locked and kit and kit.Operator or nil
		local gun = kit and C.Guns[kit.Primary]
		local status = locked and ("READY   /   "..(gun and gun.Name or pick.Side)) or "CHOOSING LOADOUT"
		if locked then ready += 1 end
		local card = portraits.Banner(panel,pick.Side,id,mate.DisplayName,accent,status)
		card.Position = UDim2.new(.5,-width/2+(i-1)*320,0,84)
	end
	text(panel,string.upper(workspace:GetAttribute("Map") or "BOMB").."   /   BOMB",28,0,0,500,48,WHITE,FN)
	text(panel,ready.." / "..#team.." READY",24,0,0,math.max(width,760),48,WHITE,FN,RIGHT)
	local edit = box(panel,0,694,264,56,DARK,0,"TextButton")
	text(edit,"EDIT LOADOUT",22,0,0,264,56,WHITE,FB,MID)
	bind(edit,1,1,deploy)
	highlight()
end
matchPick.OnClientEvent:Connect(function(mate,id,primary)
	if not mate or not picking() then return end
	selections[mate] = {Operator=id,Primary=primary}
	if open and plr:GetAttribute("Ready") then show("LINEUP") end
end)
MS:GetAttributeChangedSignal("Phase"):Connect(function() table.clear(selections) end)

function show(name)
	local locked = picking() and plr:GetAttribute("Ready") == true
	if locked then name = "LINEUP" elseif name=="LINEUP" then name="LOADOUT" end
	tabBar.Visible = not locked
	figure.Visible = not locked and name~="LOCATIONS"
	if name ~= "LOADOUT" then fit = nil end
	if page ~= name or lastFit ~= fit then row, col = 1, 1 end
	lastFit = fit
	table.clear(rows)
	page = name
	content:ClearAllChildren()
	for _, c in ipairs(topEmblem:GetChildren()) do c:Destroy() end
	topMid.Visible = pick.Side ~= nil
	if pick.Side then recruitEmblem(topEmblem, 0, 0, 46, pick.Side); box(topEmblem, 0, 46, 46, 16, Color3.fromRGB(170, 30, 32)) end
	main.Visible = not picking()
	if picking() then
		topSmall.Text = "ROUND " .. (MS:GetAttribute("Round") or 1) .. "  \u{00B7}  " .. (MS:GetAttribute("BlueScore") or 0) .. " - " .. (MS:GetAttribute("OrangeScore") or 0)
		topBig.Text = pick.Side == "Attack" and "YOU'RE ATTACKING" or "YOU'RE DEFENDING"
	else topSmall.Text, topBig.Text = pick.Range and "SHOOTING RANGE" or "CLEAR HOUSE", pick.Range and "WEAPON TEST" or "CLEAR THE HOUSE" end
	if locked then lineup(); return end
	drawTabs()
	pages[name]()
	drawVotes()
	-- the way back out, once you've been in
	if plr:GetAttribute("TestSide") and not picking() then
		local b = box(content, 0, 0, 300, 30, WHITE, 1, "TextButton"); b.AnchorPoint = Vector2.new(0, 1); b.Position = UDim2.new(0, 100, 1, -34)
		text(b, "[" .. Binds.label("TestMenu") .. "]  BACK TO THE TESTING GROUND", 17, 0, 0, 420, 30, WHITE, FB)
		bind(b, 99, 1, function() remote:FireServer("Close") end)
	end
	highlight()
	figure.Position = UDim2.new(1, name == "SIDE" and 0 or 70, 1, 0)
	figure.ImageTransparency = name == "OPERATORS" and 0.45 or 0
end

-- ===== open / close =====
local function setOpen(on)
	row, col, pad = 1, 1, UIS.GamepadEnabled
	if not on then table.clear(rows) end
	open = on; gui.Enabled = on; fit = nil
	setMenuFlag(on)
	if on and picking() then takeSide(plr:GetAttribute("MatchRole")); tint(pick.Side); show("LOADOUT")
	elseif on and _G.PracticeChoice then
		pick.Range = _G.PracticeChoice=="Shooting Range"
		_G.PracticeChoice = nil
		show("SIDE")
	elseif on then show(plr:GetAttribute("TestSide") and pick.Side and "LOADOUT" or "SIDE") else content:ClearAllChildren() end
end
local function refresh()
	local want = not _G.MainMenuOpen and (picking() or MS:GetAttribute("Mode") ~= "Match" and not MS:GetAttribute("Room") and plr:GetAttribute("InMenu") == true)
	if want ~= open or want and picking() and pick.Side ~= plr:GetAttribute("MatchRole") then setOpen(want) end
end
for _, a in ipairs({"Phase", "Room", "Mode"}) do MS:GetAttributeChangedSignal(a):Connect(refresh) end
plr:GetAttributeChangedSignal("MatchRole"):Connect(refresh)
plr:GetAttributeChangedSignal("Ready"):Connect(function() if open and picking() then show(page) end end)
local function votes(p)
	for _, a in ipairs({"PickSite", "PickSpawn"}) do
		p:GetAttributeChangedSignal(a):Connect(function() if open then drawVotes() end end)
	end
	if p~=plr then
		local function update()
			if open and picking() and plr:GetAttribute("Ready") then show("LINEUP") end
		end
		p:GetAttributeChangedSignal("Ready"):Connect(update)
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
	if open and not picking() then show("SIDE") end
end
MS:GetAttributeChangedSignal("RangeArrival"):Connect(rangeArrival)
rangeArrival()
plr:GetAttributeChangedSignal("InMenu"):Connect(refresh)

plr.AttributeChanged:Connect(function(a) if open and (a:sub(1, 5) == "Bind_" or a:sub(1, 4) == "Pad_") then show(page) end end) -- key labels
local CARD_KEYS = {"One", "Two", "Three", "Four"}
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
			if rows[row] then rows[row][col].press() end
			return
		end
		if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
			pad = true
			if fit then fit = nil; show("LOADOUT")
			elseif key == Enum.KeyCode.ButtonR1 then
				if pick.Side then show(page=="SIDE" and pick.Range and "OPERATORS" or TABS[table.find(TABS, page) + 1] or page) end
			elseif page == "LOADOUT" then show("OPERATORS")
			elseif page == "OPERATORS" and not picking() then show(pick.Range and "SIDE" or "LOCATIONS")
			elseif page=="LOCATIONS" then show("SIDE")
			elseif key == Enum.KeyCode.ButtonB then
				if picking() then show("LOADOUT")
				elseif plr:GetAttribute("TestSide") then remote:FireServer("Close")
				elseif _G.OpenMainMenu then _G.OpenMainMenu() end
			end
			return
		end
	end
	local set = plr.PlayerGui:FindFirstChild("SettingsMenu")
	if gp or _G.MainMenuOpen or set and set.Enabled then return end -- settings on top: its keys (rebinding) aren't ours
	if Binds.is(i, "TestMenu") then
		if open then remote:FireServer("Close")
		elseif MS:GetAttribute("Mode") ~= "Match" and not _G.MechMenuOpen and not plr:GetAttribute("MatchBusy") then remote:FireServer("Open") end
	elseif open and _G.MechMenuOpen then
		local k = i.KeyCode
		if page=="LINEUP" then
			if k==Enum.KeyCode.Return or k==Enum.KeyCode.Backspace then deploy() end
		elseif page == "SIDE" then
			if k == Enum.KeyCode.One then choose("Attack") elseif k == Enum.KeyCode.Two then choose("Defense") end
		elseif page=="LOCATIONS" then
			if k==Enum.KeyCode.Return then show("OPERATORS")
			elseif k==Enum.KeyCode.Backspace then show("SIDE")
			else local n=table.find(CARD_KEYS,k.Name); if n and locations[pick.Side][n] then pick.Location=n; show("OPERATORS") end end
		elseif k == Enum.KeyCode.Return then if page == "OPERATORS" then show("LOADOUT") else deploy() end
		elseif k == Enum.KeyCode.Backspace and fit then fit = nil; show("LOADOUT")
		elseif page == "LOADOUT" and FIT_KEYS[k.Name] then fit = pick[FIT_KEYS[k.Name]]; show("LOADOUT")
		elseif k == Enum.KeyCode.Backspace then show((page == "LOADOUT" or picking()) and "OPERATORS" or "SIDE")
		elseif page == "LOADOUT" then
			local turn = turns[table.find(CARD_KEYS, k.Name) or 0] -- visible rows only
			if turn then turn(UIS:IsKeyDown(Enum.KeyCode.LeftShift) and -1 or 1); show("LOADOUT") end
		end
	end
end)
local sent = false
RunService.Heartbeat:Connect(function()
	if not open then return end
	if goText and goText.Parent then
		local words, size = deployText()
		if goText.Text ~= words then goText.Text, goText.TextSize = words, size end
	end
	if picking() then
		local left = MS:GetAttribute("TimeLeft") or 0
		timer.Text = string.format("0:%02d", math.ceil(left)); timer.TextColor3 = left < 6 and ORANGE or WHITE
		if left > 2 then sent = false elseif not sent then sent = true; remote:FireServer("Pick", pick) end -- time's nearly up: what's on the screen counts, ready or not
		return
	end
	timer.TextColor3 = WHITE
	local ends = MS:GetAttribute("HouseEnds")
	local t = ends and math.max(0, math.ceil(ends - workspace:GetServerTimeNow())) or 3600
	timer.Text = string.format("%d:%02d", t // 60, t % 60)
end)

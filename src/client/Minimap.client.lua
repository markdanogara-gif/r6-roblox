-- Minimap (top left), Siege style.
-- A square ViewportFrame (it clips its 3D content properly) showing a flat white plan of the map around you,
-- sliced through the floor you stand on and turned so your view direction is always UP. You are the red arrow.
--   walls        = solid white bars with slightly wider end caps
--   soft walls   = dashed (SoftPanel; still drawn after they've been shot open)
--   glass / low  = thin lines
--   doorways     = gaps (DoorSlot parts are non-colliding, so they're skipped)
--   furniture / cover = white outline boxes
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local plr = Players.LocalPlayer

local GUI_NAME = "Minimap"
local DESIGN_H = 1080
local MAP_POS, MAP_SIZE = 40, 230       -- design px (top left corner, square size)
local PX_PER_STUD = 5.5                 -- => about 42 studs across
local VIEW_STUDS = MAP_SIZE / PX_PER_STUD
local RANGE = 46                        -- studs gathered around you per rebuild
local FOV = 20
local CAM_H = (VIEW_STUDS / 2) / math.tan(math.rad(FOV / 2))
local PX = 1 / PX_PER_STUD              -- one design pixel, in studs
local WHITE = Color3.fromRGB(240, 240, 240)
local RED = Color3.fromRGB(230, 30, 30)

local connections = {}
local function connect(sig, fn) local c = sig:Connect(fn); table.insert(connections, c); return c end

-- ===== GUI =====
local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromOffset(1920, 1080)
root.Parent = gui
do
	local Look = require(game:GetService("ReplicatedStorage"):WaitForChild("Interface"))
	local function shown() root.Visible = Look.On("ShowMap") end
	shown(); Look.Changed({"ShowMap"}, shown)
end
local uiScale = Instance.new("UIScale")
uiScale.Parent = root

local vpf = Instance.new("ViewportFrame")
vpf.Name = "Map"
vpf.Position = UDim2.fromOffset(MAP_POS, MAP_POS)
vpf.Size = UDim2.fromOffset(MAP_SIZE, MAP_SIZE)
vpf.BackgroundColor3 = Color3.fromRGB(26, 26, 30)
vpf.BackgroundTransparency = 0.42
vpf.BorderSizePixel = 0
vpf.Ambient = Color3.new(1, 1, 1)
vpf.LightColor = Color3.new(0, 0, 0)
vpf.LightDirection = Vector3.new(0, -1, 0)
vpf.ImageTransparency = 0
vpf.Parent = root
local border = Instance.new("UIStroke")
border.Color = Color3.fromRGB(235, 238, 240)
border.Thickness = 1.5
border.Transparency = 0.15
border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
border.Parent = vpf

local vcam = Instance.new("Camera")
vcam.FieldOfView = FOV
vcam.Parent = vpf
vpf.CurrentCamera = vcam
local world = Instance.new("WorldModel")
world.Parent = vpf

do -- player arrow: red arrowhead with a notched back, fixed at the centre, pointing up
	local arrow = Instance.new("Frame")
	arrow.Name = "Arrow"
	arrow.BackgroundTransparency = 1
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(14, 16)
	arrow.ZIndex = 5
	arrow.Parent = vpf
	local function row(x, y, w)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = RED
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, 1)
		f.ZIndex = 6
		f.Parent = arrow
	end
	for y = 0, 15 do
		local hw = 0.5 + y * 0.42          -- half width grows towards the back
		local inner = y >= 10 and (y - 9) * 0.75 or 0  -- notch cut into the back
		if inner <= 0 then
			row(7 - hw, y, hw * 2)
		else
			row(7 - hw, y, hw - inner)
			row(7 + inner, y, hw - inner)
		end
	end
end

local function fitScale()
	local cam = workspace.CurrentCamera
	if cam then uiScale.Scale = cam.ViewportSize.Y / DESIGN_H end
end
fitScale()
connect(workspace:GetPropertyChangedSignal("CurrentCamera"), fitScale)

-- ===== map geometry =====
local softPanels = {}
local function trackSoft(d)
	if d:IsA("BasePart") and d:GetAttribute("SoftPanel") then softPanels[d] = true end
end
for _, d in ipairs(workspace:GetDescendants()) do trackSoft(d) end
connect(workspace.DescendantAdded, trackSoft)
connect(workspace.DescendantRemoving, function(d) softPanels[d] = nil end)

local SKIP_NAMES = {Chip = true, Flap = true, BulletMark = true, BulletHole = true, LegGuard = true, HeadGuard = true}
local function skip(p)
	if p:IsA("Terrain") or not p.Anchored then return true end
	if SKIP_NAMES[p.Name] then return true end
	if p:GetAttribute("Plank") or p:GetAttribute("BarricadePlank") or p:GetAttribute("DoorSlot") or p:GetAttribute("BarricadeSlot") or p:GetAttribute("Barricade") then return true end
	local soft, glass = p:GetAttribute("SoftPanel"), p:GetAttribute("Glass")
	if not soft and not glass then
		if not p.CanCollide or p.Transparency >= 0.95 then return true end
	end
	local m = p:FindFirstAncestorOfClass("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then return true end
		m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
	end
	return false
end

-- The plan is redrawn a little each frame. Umbra puts about 700 parts and 450 bars within reach: doing that in one go held up
-- a frame every 12 studs, which you felt as a stutter as you walked. Only bars that weren't there already are made.
local BUDGET = 0.0012 -- seconds of a frame it may take
local sliceT = 0
local function rest() if os.clock() - sliceT > BUDGET then coroutine.yield() end end
local plan = Instance.new("Model"); plan.Name = "Plan"; plan.Parent = world
local live = {}  -- key -> the bar standing in the plan
local wanted     -- key -> {x, z, dx, dz, len, wid, layer, transp}: what the drawing under way needs

-- a flat white bar on the plan: centre (x, z), along unit direction (dx, dz), length and width in studs
local function bar(x, z, dx, dz, len, wid, layer, transp)
	wanted[string.format("%.2f %.2f %.3f %.3f %.2f %.2f %d", x, z, dx, dz, len, wid, layer)] = {x, z, dx, dz, len, wid, layer, transp}
end
local function makeBar(x, z, dx, dz, len, wid, layer, transp)
	local b = Instance.new("Part")
	b.Anchored = true
	b.CanCollide = false; b.CanQuery = false; b.CanTouch = false
	b.CastShadow = false
	b.Material = Enum.Material.SmoothPlastic
	b.Color = WHITE
	b.Transparency = transp or 0
	b.Size = Vector3.new(math.max(len, 0.05), 0.05, math.max(wid, 0.05))
	b.CFrame = CFrame.fromMatrix(Vector3.new(x, layer * 0.05, z), Vector3.new(dx, 0, dz), Vector3.yAxis, Vector3.new(-dz, 0, dx))
	b.Parent = plan
	return b
end

local WALL_W, CAP_LEN, CAP_W = 5 * PX, 4 * PX, 9 * PX
local SOFT_W, THIN_W, OUTLINE_W = 4 * PX, 2 * PX, 2 * PX

-- Turn a part into a plan segment: {kind, x, z, dir, side, long, thin}, or nil.
-- kind: "wall" (solid, tall), "soft" (dashed), "thin" (glass, sills, railings), "box" (furniture outline)
local function classify(p, floorY, sliceLo, sliceHi)
	local cf, sz = p.CFrame, p.Size
	-- the part's most vertical local axis; the other two give its footprint
	local axes = {{cf.RightVector, sz.X}, {cf.UpVector, sz.Y}, {cf.LookVector, sz.Z}}
	local vi, best = 1, -1
	for i, a in ipairs(axes) do
		local y = math.abs(a[1].Y)
		if y > best then vi, best = i, y end
	end
	if best < 0.9 then return nil end -- tilted (ramps, debris): leave out
	local h = axes[vi][2]
	local top, bottom = p.Position.Y + h / 2, p.Position.Y - h / 2
	if top <= sliceLo or bottom >= sliceHi then return nil end
	local hA, hB
	for i, a in ipairs(axes) do
		if i ~= vi then if hA then hB = a else hA = a end end
	end
	local dirA, dirB = Vector3.new(hA[1].X, 0, hA[1].Z).Unit, Vector3.new(hB[1].X, 0, hB[1].Z).Unit
	local long, thin, dir, side = hA[2], hB[2], dirA, dirB
	if hB[2] > hA[2] then long, thin, dir, side = hB[2], hA[2], dirB, dirA end
	local tall = top - math.max(bottom, floorY) >= 4.5
	local seg = {x = p.Position.X, z = p.Position.Z, dir = dir, side = side, long = long, thin = thin,
		axes = {{dirA, hA[2]}, {dirB, hB[2]}}}
	if p:GetAttribute("Glass") then
		seg.kind = "thin"
	elseif p:GetAttribute("SoftPanel") then
		if thin > 2 then return nil end
		seg.kind = tall and "soft" or "thin"  -- low soft panels sit under windows
	elseif tall and thin <= 1.6 then
		seg.kind = "wall"                     -- includes short posts / frames that are part of a wall
	elseif thin <= 1.6 and long >= 1.5 then
		seg.kind = "thin"
	elseif long >= 0.8 then
		seg.kind = "box"
	else
		return nil -- tiny
	end
	return seg
end

-- Short, squarish wall pieces (posts, door frames) have no clear direction of their own:
-- line them up with the longer wall they sit in, so they continue it instead of crossing it.
local function alignShort(segs)
	for _, s in ipairs(segs) do
		rest()
		if s.kind == "wall" and s.long < 1.6 then
			local bestD, bestS = math.huge, nil
			for _, o in ipairs(segs) do
				if o ~= s and o.long >= 1.6 and (o.kind == "wall" or o.kind == "soft") then
					local dx, dz = s.x - o.x, s.z - o.z
					local along = math.abs(dx * o.dir.X + dz * o.dir.Z) - o.long / 2
					local across = math.abs(dx * o.side.X + dz * o.side.Z)
					if across <= o.thin / 2 + 0.3 and along <= 2 and along < bestD then bestD, bestS = along, o end
				end
			end
			if bestS then
				local d = bestS.dir
				local function extent(v)
					local e = 0
					for _, a in ipairs(s.axes) do e += math.abs(a[1].X * v.X + a[1].Z * v.Z) * a[2] end
					return e
				end
				s.dir, s.side = d, bestS.side
				s.long, s.thin = extent(d), extent(bestS.side)
			end
		end
	end
end

-- is point (px, pz) on another segment's footprint?
local function touches(segs, self, px, pz)
	for _, s in ipairs(segs) do
		if s ~= self and s.kind ~= "box" then
			local dx, dz = px - s.x, pz - s.z
			if math.abs(dx * s.dir.X + dz * s.dir.Z) <= s.long / 2 + 0.3
				and math.abs(dx * s.side.X + dz * s.side.Z) <= s.thin / 2 + 0.3 then
				return true
			end
		end
	end
	return false
end

local function draw(segs)
	for _, s in ipairs(segs) do
		rest()
		local x, z, d, sd, long, thin = s.x, s.z, s.dir, s.side, s.long, s.thin
		if s.kind == "wall" then
			bar(x, z, d.X, d.Z, long, WALL_W, 0)
			-- end caps (a slightly wider block) only where the wall ends freely: doorways, wall ends
			for _, sg in ipairs({-1, 1}) do
				local ex, ez = x + d.X * sg * long / 2, z + d.Z * sg * long / 2
				if not touches(segs, s, ex + d.X * sg * 0.05, ez + d.Z * sg * 0.05) then
					local off = sg * math.max(0, long / 2 - CAP_LEN / 2)
					bar(x + d.X * off, z + d.Z * off, d.X, d.Z, CAP_LEN, CAP_W, 1)
				end
			end
		elseif s.kind == "soft" then
			local n = math.max(1, math.floor(long / 1.3 + 0.5))
			local step = long / n
			for i = 0, n - 1 do
				local off = -long / 2 + step * (i + 0.5)
				bar(x + d.X * off, z + d.Z * off, d.X, d.Z, step * 0.55, SOFT_W, 1)
			end
		elseif s.kind == "thin" then
			bar(x, z, d.X, d.Z, long, THIN_W, 0, 0.1)
		else
			local lx, lz = long / 2, thin / 2
			for _, sg in ipairs({-1, 1}) do
				local o = sg * (lz - OUTLINE_W / 2)
				bar(x + sd.X * o, z + sd.Z * o, d.X, d.Z, long, OUTLINE_W, 0)
				o = sg * (lx - OUTLINE_W / 2)
				bar(x + d.X * o, z + d.Z * o, sd.X, sd.Z, thin, OUTLINE_W, 0)
			end
		end
	end
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local function build(here, floorY, newFloor)
	local sliceLo, sliceHi = floorY + 1.5, floorY + 5.5   -- horizontal cut through the floor you're on
	local cam = workspace.CurrentCamera
	overlap.FilterDescendantsInstances = {plr.Character, cam}
	local centre = Vector3.new(here.X, (sliceLo + sliceHi) / 2, here.Z)
	local parts = workspace:GetPartBoundsInBox(CFrame.new(centre), Vector3.new(RANGE * 2, sliceHi - sliceLo, RANGE * 2), overlap)
	-- soft walls stop answering queries once shot open, so add them from the list
	for p in pairs(softPanels) do
		if p.Parent and math.abs(p.Position.X - here.X) < RANGE + 6 and math.abs(p.Position.Z - here.Z) < RANGE + 6 then
			table.insert(parts, p)
		end
	end
	local segs, done = {}, {}
	for _, p in ipairs(parts) do
		rest()
		if not done[p] then
			done[p] = true
			if not skip(p) then
				local s = classify(p, floorY, sliceLo, sliceHi)
				if s then table.insert(segs, s) end
			end
		end
	end
	wanted = {}
	alignShort(segs)
	draw(segs)
	local function clear()
		for key, b in pairs(live) do
			if not wanted[key] then rest(); b:Destroy(); live[key] = nil end
		end
	end
	if newFloor then clear() end -- not two floors on top of each other
	for key, w in pairs(wanted) do
		if not live[key] then rest(); live[key] = makeBar(table.unpack(w, 1, 8)) end
	end
	clear()
end

-- ===== update =====
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.RespectCanCollide = true
local lastBuild, lastPos, lastFloor = -math.huge, nil, nil
local job -- the drawing under way
connect(RunService.RenderStepped, function()
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if not hrp or not cam then return end
	fitScale()
	local here = hrp.Position
	local now = os.clock()
	rp.FilterDescendantsInstances = {char, cam}
	local res = workspace:Raycast(here, Vector3.new(0, -12, 0), rp)
	local floorY = res and res.Position.Y or (lastFloor or here.Y - 3)
	local newFloor = not lastPos or math.abs(floorY - lastFloor) > 3
	if newFloor or not job and (now - lastBuild > 2 or (here - lastPos).Magnitude > 8) then
		job = coroutine.create(build)
		lastBuild, lastPos, lastFloor = now, here, floorY
	end
	if job then
		sliceT = os.clock()
		local ok, err = coroutine.resume(job, here, floorY, newFloor)
		if not ok then warn("Minimap: " .. tostring(err)) end
		if coroutine.status(job) == "dead" then job = nil end
	end
	-- camera straight down over you, your view direction pointing up on the map
	local lv = cam.CFrame.LookVector
	local fwd = Vector3.new(lv.X, 0, lv.Z)
	if fwd.Magnitude < 1e-3 then
		local up = cam.CFrame.UpVector
		fwd = Vector3.new(up.X, 0, up.Z)
		if lv.Y > 0 then fwd = -fwd end
	end
	if fwd.Magnitude < 1e-3 then fwd = Vector3.new(0, 0, -1) end
	fwd = fwd.Unit
	vcam.CFrame = CFrame.lookAt(Vector3.new(here.X, CAM_H, here.Z), Vector3.new(here.X, 0, here.Z), fwd)
end)

-- stop everything if the GUI goes away
gui.Destroying:Connect(function()
	for _, c in ipairs(connections) do c:Disconnect() end
	table.clear(connections)
end)

-- the testing ground's objective box sits above the map
task.spawn(function()
	local MS = game:GetService("ReplicatedStorage"):WaitForChild("HUD"):WaitForChild("MatchState")
	local function place() vpf.Position = UDim2.fromOffset(MAP_POS, MS:GetAttribute("HouseFloor") and MAP_POS + 94 or MAP_POS) end
	connect(MS:GetAttributeChangedSignal("HouseFloor"), place); place()
end)
gui.Parent = plr:WaitForChild("PlayerGui")

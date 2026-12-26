-- How breakable walls look on this player's screen, and what flies off them.
-- The server (Destruction) builds a cut wall from plain parts; this dresses them: paint, wood grain, end grain, broken
-- fibres on snapped boards, the crumbling lip and torn paper round a hole. The pictures are painted once by Guns/WallArt
-- and shared by every wall. If this device can't make pictures, the plain parts stay as they are.
-- Splinters, boards, plaster, dust and smoke come as short messages (WallRemote) and only live here, pooled and capped.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")
local Art = require(RS:WaitForChild("Guns"):WaitForChild("WallArt"))
local remote = RS:WaitForChild("WallRemote")

local BUDGET = 0.0015   -- seconds a frame spent dressing walls,
local RUSH = 0.005      -- or fresh hole edges and broken ends, so a new hole is finished within a few frames
local PAINT_TILE = 1.6  -- studs
local GRAIN_TILE = 2.2
local MAX_PIECES = 240  -- lying and flying together; the oldest go first
local GRAVITY = 42      -- studs/s2: real gravity at this scale is 32 (9.8 m x 3.25), a little more so it lands with weight
local STAY = 7          -- seconds small bits lie on the floor

local function ghost(class)
	local p = Instance.new(class or "Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- ===== pictures =====
local pics = {} -- name -> Content
local images = {} -- the pictures behind them, kept alive
local ready, broken = false, false

-- the same spot always picks the same number, 0 to n - 1
local function pick(p, n) return math.floor(math.abs(p.X * 71.3 + p.Y * 113.7 + p.Z * 37.9) * 7) % n end
-- n: the face, tu / tv: studs per tile, row: which version of a picture with several
local function wear(part, n, name, color, tu, tv, row)
	local t = Instance.new("Texture")
	t.Face = n; t.ColorMapContent = pics[name]
	if color then t.Color3 = color end
	t.StudsPerTileU = tu; t.StudsPerTileV = tv
	if row then t.OffsetStudsV = row * tv / Art.INFO[name][3] end
	if row and name == "Wood" then t.OffsetStudsU = pick(part.Position, 41) / 41 * tu end -- no two boards with their knots in line
	t.Parent = part
	return t
end
local function lighter(c, k) return Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k)) end

local F = Enum.NormalId

-- ===== dressing =====
-- a card with broken fibres past the end of a snapped board. root: where the board ends (X = out of the board, Y = across it)
local function fibres(root, len, h, t, color, parent, row)
	local c = ghost(); c.Name = "Fibres"; c.Transparency = 1
	c.Size = Vector3.new(len, h, t); c.CFrame = root * CFrame.new(len / 2 - 0.05, 0, 0)
	wear(c, F.Back, "Splinter", color, len, h * 8, row * 2)
	wear(c, F.Front, "Splinter", color, len, h * 8, row * 2 + 1)
	c.Parent = parent
	return c
end

local dress = {}

-- the intact panel: paint, or floorboards. Gone while the panel is hidden behind its layers
local function panel(p)
	if not p:IsA("BasePart") or p:FindFirstChild("WallFace") then return end
	local s = p.Size
	local thin = s.X <= s.Y and s.X <= s.Z and "X" or s.Y <= s.Z and "Y" or "Z"
	local list = {}
	local faces = thin == "X" and {F.Right, F.Left} or thin == "Y" and {F.Top, F.Bottom} or {F.Front, F.Back}
	for _, f in ipairs(faces) do
		local t
		if p:GetAttribute("SoftFloor") and not p:GetAttribute("SoftPanel") then
			-- grain along the longer way (Destruction.Prepare); a face's picture runs along Z on X faces, else along X
			local u, v = thin == "X" and s.Z or s.X, thin == "Y" and s.Z or s.Y
			t = wear(p, f, v > u and "WoodV" or "Wood", lighter(p.Color, 1.15), v > u and 0.8 or GRAIN_TILE, v > u and GRAIN_TILE or 0.8)
		else
			t = wear(p, f, "Paint", nil, PAINT_TILE, PAINT_TILE)
		end
		t.Name = "WallFace"
		table.insert(list, t)
	end
	local function sync()
		for _, t in ipairs(list) do t.Transparency = p.Transparency end
	end
	p:GetPropertyChangedSignal("Transparency"):Connect(sync); sync()
end

-- bits too small to see it on go without: the paint is a faint, even veil
local function big(a, b) return a * b > 0.12 and math.min(a, b) > 0.05 end
function dress.Wallskin(p, wall)
	local s = p.Size
	local out = wall and (p.Position - wall.at.Position):Dot(wall.out) > 0 and wall.out or wall and -wall.out
	if not out then return end
	if p:IsA("WedgePart") then
		if not big(s.Y, s.Z) then return end
		wear(p, p.CFrame.RightVector:Dot(out) > 0 and F.Right or F.Left, "Paint", nil, PAINT_TILE, PAINT_TILE)
	else
		if not big(s.X, s.Y) then return end
		wear(p, p.CFrame.LookVector:Dot(out) > 0 and F.Front or F.Back, "Paint", nil, PAINT_TILE, PAINT_TILE)
	end
end

local function board(p)
	local s, c, row = p.Size, lighter(p.Color, 1.15), pick(p.Position, 4)
	local across = s.Y
	wear(p, F.Front, "Wood", c, GRAIN_TILE, across * 4, row); wear(p, F.Back, "Wood", c, GRAIN_TILE, across * 4, (row + 1) % 4)
	if s.Z > 0.1 then
		wear(p, F.Top, "Wood", c, GRAIN_TILE, s.Z * 4, (row + 2) % 4); wear(p, F.Bottom, "Wood", c, GRAIN_TILE, s.Z * 4, (row + 3) % 4)
		wear(p, F.Right, "EndGrain", c, 0.3, 0.3); wear(p, F.Left, "EndGrain", c, 0.3, 0.3)
	end
end
dress.Walllath, dress.Wallstud, dress.Plank = board, board, board

function dress.Flap(p)
	local s, c, row = p.Size, lighter(p.Color, 1.12), pick(p.Position, 4)
	if not p:IsA("WedgePart") then
		wear(p, F.Front, "Wood", c, GRAIN_TILE, s.Y * 4, row); wear(p, F.Back, "Wood", c, GRAIN_TILE, s.Y * 4, row)
		return
	end
	wear(p, F.Right, "Wood", c, GRAIN_TILE, s.Y * 4, row); wear(p, F.Left, "Wood", c, GRAIN_TILE, s.Y * 4, row)
	local cf = p.CFrame
	local x, y = -cf.ZVector, cf.YVector
	fibres(CFrame.fromMatrix(cf.Position + cf.ZVector * s.Z / 2, x, y), s.Z * 1.25 + math.min(0.1, s.Z), s.Y, s.X + 0.006, c, p, row)
end

-- one stretch of a hole's edge (X along it, Y away from the hole, Z through the plaster)
function dress.TornEdge(p, wall)
	local s = p.Size
	wear(p, F.Bottom, "Gypsum", nil, 0.9, s.Z)
	if not wall then return end
	local out = (p.Position - wall.at.Position):Dot(wall.out) > 0 and wall.out or -wall.out
	local z = p.CFrame.ZVector:Dot(out) > 0 and 1 or -1
	local h = math.clamp(s.X * 1.15 - 0.035, 0.055, 0.19) * (0.8 + pick(p.Position, 97) / 97 * 0.6)
	local c = ghost(); c.Name = "Lip"; c.Transparency = 1
	c.Size = Vector3.new(s.X * 1.03, h, 0.004)
	local n = pick(p.Position, 8)
	c.CFrame = p.CFrame * CFrame.new(0, -s.Y / 2 + 0.008 + h * (0.5 - Art.LIP_CUT), z * (s.Z / 2 + 0.003 + n * 0.0003))
	wear(c, z > 0 and F.Back or F.Front, "Lip", nil, s.X * 1.03, h * 8, n)
	c.Parent = p
end

-- a bullet through floorboards: a hole split along the grain instead of the server's plain dark square
local Holes = require(RS:WaitForChild("Guns"):WaitForChild("HoleArt"))
function dress.BulletMark(p, wall)
	local pic = _G.HolePicture and _G.HolePicture(Holes.LOOKS.wood[1] + pick(p.Position, Holes.LOOKS.wood[2])) -- HoleClient's
	if not pic then return end
	local c = ghost(); c.Name = "SplitHole"; c.Transparency = 1; c.Size = Vector3.new(0.2, 0.2, 0.02)
	local z = wall and ((p.Position - wall.at.Position):Dot(wall.out) > 0 and -wall.out or wall.out) -- into the floor
	c.CFrame = z and wall.run and CFrame.fromMatrix(p.Position, wall.run, z:Cross(wall.run), z) or p.CFrame
	local d = Instance.new("Decal"); d.Face = F.Front; d.ColorMapContent = pic; d.Parent = c
	c.Parent = p
	p.Transparency = 1
end

-- what still has to be dressed. Edges and broken ends first: they are what you look at
local first, later, from1, from2 = {}, {}, 1, 1
local function next_()
	if from1 <= #first then local j = first[from1]; first[from1] = false; from1 += 1; return j end
	if from2 <= #later then local j = later[from2]; later[from2] = false; from2 += 1; return j end
	first, later, from1, from2 = {}, {}, 1, 1
	return nil
end
local function work()
	if not ready then return end
	local start = os.clock()
	repeat
		local j = next_()
		if not j then return end
		local p = j[1]
		if p.Parent then
			local ok, err = pcall(j[2], p, j[3])
			if not ok then broken = true; ready = false; warn("WallClient: plain walls from here on: " .. tostring(err)); return end
		end
	until os.clock() - start > (from1 <= #first and RUSH or BUDGET)
end
RunService.Heartbeat:Connect(work)

local function layers(folder)
	local at, out = folder:GetAttribute("At"), folder:GetAttribute("Out")
	local wall = at and out and {at = at, out = out, run = folder:GetAttribute("Run")} or nil
	local function add(p)
		local fn = not broken and dress[p.Name]
		if fn and p:IsA("BasePart") then table.insert((p.Name == "TornEdge" or p.Name == "Flap") and first or later, {p, fn, wall}) end
	end
	folder.DescendantAdded:Connect(add)
	for _, p in ipairs(folder:GetDescendants()) do add(p) end
end
CS:GetInstanceAddedSignal("SoftLayers"):Connect(layers)
for _, f in ipairs(CS:GetTagged("SoftLayers")) do layers(f) end
local function soft(p) if not broken then table.insert(later, {p, panel}) end end
CS:GetInstanceAddedSignal("SoftWall"):Connect(soft)
for _, p in ipairs(CS:GetTagged("SoftWall")) do soft(p) end

-- ===== flying bits =====
local flying = {} -- {part, offs = {part = offset}, pos, rot, v, axis, spin, floor, ...}
local lying = {}  -- landed, oldest first
local pool = {}   -- kind -> spare pieces
local alive = 0
local CRUMB = Color3.fromRGB(206, 198, 180)
local RAW = Color3.fromRGB(222, 192, 146)
local SOOT = Color3.fromRGB(24, 21, 19)
local home

local rand = Random.new()
local function between(a, b) return rand:NextNumber(a, b) end

local make = {} -- kind -> function(): the parts of a new piece
function make.crumb() local p = ghost("WedgePart"); p.Material = Enum.Material.SmoothPlastic; return {p} end
function make.splinter() local p = ghost("WedgePart"); p.Material = Enum.Material.Wood; return {p} end
function make.slab() -- six sheets of the same broken shape close together: solid from any side, ragged all round
	if not ready then local core = ghost(); core.Material = Enum.Material.SmoothPlastic; return {core} end
	local list, row = {sheets = {}}, rand:NextInteger(0, 3)
	for i = 1, 3 do
		local c = ghost(); c.Transparency = 1; list[i] = c
		list.sheets[i] = {wear(c, F.Back, "Chunk", nil, 1, 8, row * 2), wear(c, F.Front, "Chunk", nil, 1, 8, row * 2 + 1)}
	end
	list.row = row
	return list
end
function make.board()
	local p = ghost(); p.Material = Enum.Material.Wood
	if not ready then return {p} end
	local row = rand:NextInteger(0, 3)
	local list = {p}
	for i = 1, 2 do
		local c = ghost(); c.Transparency = 1; list[i + 1] = c
	end
	list.grain = {wear(p, F.Front, "Wood", nil, GRAIN_TILE, 1, row), wear(p, F.Back, "Wood", nil, GRAIN_TILE, 1, row),
		wear(p, F.Top, "Wood", nil, GRAIN_TILE, 0.3, row), wear(p, F.Bottom, "Wood", nil, GRAIN_TILE, 0.3, row)}
	list.ends = {}
	for i = 2, 3 do
		list.ends[i] = {wear(list[i], F.Back, "Splinter", nil, 1, 8, row * 2), wear(list[i], F.Front, "Splinter", nil, 1, 8, row * 2 + 1)}
	end
	return list
end

-- sets a piece's size and colours; returns where its parts sit and its thickness
local shape = {}
local function plain(b, size, color) b[1].Size = size; b[1].Color = color end
shape.crumb, shape.splinter = plain, plain
function shape.slab(b, size, color)
	if not b.sheets then b[1].Size = size; b[1].Color = color; return end
	local c = color:Lerp(Color3.new(1, 1, 1), 0.6)
	for i, pair in ipairs(b.sheets) do
		b[i].Size = Vector3.new(size.X, size.Y, size.Z * (1.4 - i * 0.4))
		for k, t in ipairs(pair) do
			t.StudsPerTileU = size.X; t.StudsPerTileV = size.Y * 8; t.OffsetStudsV = (b.row * 2 + k - 1) * size.Y
			t.Color3 = i == 1 and c or lighter(c, 0.72)
		end
	end
end
function shape.board(b, size, color)
	b[1].Size = size; b[1].Color = color
	if not b.grain then return end
	local c = lighter(color, 1.15)
	for i, t in ipairs(b.grain) do t.Color3 = c; if i < 3 then t.StudsPerTileV = size.Y * 4 end end
	b.offs = {CFrame.identity}
	for i = 2, 3 do
		local len = size.Y * between(1.2, 2.6)
		b[i].Size = Vector3.new(len, size.Y, size.Z + 0.004)
		b.offs[i] = (i == 2 and CFrame.identity or CFrame.Angles(0, math.pi, 0)) * CFrame.new(size.X / 2 + len / 2 - 0.03, 0, 0)
		for _, t in ipairs(b.ends[i]) do t.StudsPerTileU = len; t.StudsPerTileV = size.Y * 8; t.Color3 = c end
	end
end

local function drop(b) -- back to the pool
	alive -= 1
	b.gone = true
	for _, p in ipairs(b) do if p:IsA("BasePart") then p.Parent = nil end end
	pool[b.kind] = pool[b.kind] or {}
	table.insert(pool[b.kind], b)
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude; rays.RespectCanCollide = true
local function filter()
	local list = {workspace.CurrentCamera}
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do if p.Character then table.insert(list, p.Character) end end
	for _, f in ipairs(CS:GetTagged("SoftLayers")) do table.insert(list, f) end
	rays.FilterDescendantsInstances = list
end

local function spawnPiece(kind, size, cf, color, v, spin, stay)
	if alive >= MAX_PIECES then
		local old = table.remove(lying, 1) or table.remove(flying, 1)
		if old then drop(old) end
	end
	local spare = pool[kind]
	local b = spare and table.remove(spare)
	if not b then b = make[kind](); b.kind = kind end
	b.gone = nil
	shape[kind](b, size, color)
	alive += 1
	b.pos, b.rot, b.v = cf.Position, cf.Rotation, v
	b.axis, b.spin = rand:NextUnitVector(), spin
	b.stay, b.hops, b.settle, b.size = stay or STAY + between(0, 3), 0, nil, size
	-- one look sideways and one down: what it bounces off and where it comes to rest
	local flat = Vector3.new(v.X, 0, v.Z)
	b.reach = math.huge
	if flat.Magnitude > 1 then
		local hit = workspace:Raycast(b.pos, flat.Unit * flat.Magnitude * 0.9, rays)
		if hit then b.reach = math.max(0, hit.Distance - 0.1); b.wall = hit.Normal end
	end
	local t = math.min(0.6, flat.Magnitude > 0 and b.reach / flat.Magnitude or 0.6)
	local hit = workspace:Raycast(b.pos + flat * t * 0.9 + Vector3.new(0, 0.1, 0), Vector3.new(0, -60, 0), rays)
	b.floor = hit and hit.Position.Y or b.pos.Y - 60
	if not hit then b.stay = 0 end
	if not home then home = Instance.new("Folder"); home.Name = "WallBits"; home.Parent = workspace end
	for i, p in ipairs(b) do
		if p:IsA("BasePart") then
			p.CFrame = b.offs and cf * b.offs[i] or cf
			p.Parent = home
		end
	end
	table.insert(flying, b)
	return b
end

-- how to lie flat: the least turn that puts the thinnest side up
local function flatten(b)
	local s, r = b.size, b.rot
	local a, h = r.ZVector, s.Z
	if s.X <= s.Y and s.X <= s.Z then a, h = r.XVector, s.X elseif s.Y <= s.Z then a, h = r.YVector, s.Y end
	if a.Y < 0 then a = -a end
	local axis = a:Cross(Vector3.yAxis)
	local goal = axis.Magnitude > 1e-3 and CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(a.Y, -1, 1))) * r or r
	return goal, h
end

local function step(dt)
	dt = math.min(dt, 0.05)
	local parts, cfs = {}, {}
	for i = #flying, 1, -1 do
		local b = flying[i]
		local rest = false
		if b.settle then
			b.settle += dt / 0.13
			local k = math.min(1, b.settle)
			b.pos = b.from:Lerp(b.to, k); b.rot = b.rotFrom:Lerp(b.goal, k)
			rest = k >= 1
		else
			b.v -= Vector3.new(0, GRAVITY * dt, 0)
			if b.kind == "crumb" or b.kind == "splinter" then b.v *= 1 - 0.9 * dt end -- light bits are held back by the air
			local move = b.v * dt
			b.reach -= Vector3.new(move.X, 0, move.Z).Magnitude
			if b.reach <= 0 and b.wall then
				local n = b.wall; b.wall = nil; b.reach = math.huge
				b.v = (b.v - n * 2 * b.v:Dot(n)) * 0.3; move = Vector3.zero
			end
			b.pos += move
			b.rot = CFrame.fromAxisAngle(b.axis, b.spin * dt) * b.rot
			-- how far its lowest corner hangs down
			local r, s = b.rot, b.size
			local low = (math.abs(r.XVector.Y) * s.X + math.abs(r.YVector.Y) * s.Y + math.abs(r.ZVector.Y) * s.Z) / 2
			if b.v.Y < 0 and b.pos.Y - low <= b.floor then
				b.hops += 1
				local bounce = -b.v.Y * (b.kind == "board" and 0.3 or b.kind == "splinter" and 0.26 or 0.16)
				if bounce < 1.8 or b.hops > 3 then
					local goal, h = flatten(b)
					b.settle, b.from, b.rotFrom, b.goal = 0, b.pos, b.rot, goal
					-- never two at exactly the same height: they would flicker through each other
					b.to = Vector3.new(b.pos.X + b.v.X * 0.04, b.floor + h / 2 + between(0.002, 0.012), b.pos.Z + b.v.Z * 0.04)
				else
					b.pos = Vector3.new(b.pos.X, b.floor + low, b.pos.Z)
					b.v = Vector3.new(b.v.X * 0.5, bounce, b.v.Z * 0.5)
					b.spin *= -0.55 -- a corner catches and turns it back over
				end
			end
		end
		local cf = CFrame.new(b.pos) * b.rot
		for k, p in ipairs(b) do
			if p:IsA("BasePart") then table.insert(parts, p); table.insert(cfs, b.offs and cf * b.offs[k] or cf) end
		end
		if rest then
			table.remove(flying, i); b.till = os.clock() + b.stay; table.insert(lying, b)
		elseif b.pos.Y < b.floor - 5 then table.remove(flying, i); drop(b) end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	-- a few a frame: what has lain there long enough sinks away
	local now, n = os.clock(), 0
	for i = #lying, 1, -1 do
		local b = lying[i]
		if now > b.till then
			b.sink = (b.sink or 0) + dt
			if b.sink > 0.5 then b.sink = nil; table.remove(lying, i); drop(b)
			else
				for _, p in ipairs(b) do if p:IsA("BasePart") then p.CFrame -= Vector3.new(0, dt * 0.2, 0) end end
			end
			n += 1
			if n > 20 then break end
		end
	end
end
RunService.Heartbeat:Connect(function(dt) if #flying > 0 or #lying > 0 then step(dt) end end)

local function anyTurn() return CFrame.fromAxisAngle(rand:NextUnitVector(), between(0, 6.28)) end
local function spread(k) return rand:NextUnitVector() * between(0, k) end
-- long and thin, most of them short: a wedge tapering along its length, the way wood splits
local function splinter(at, color, v, long, stay)
	local len = 0.12 + (long or 0.55) * rand:NextNumber() ^ 2.2
	spawnPiece("splinter", Vector3.new(between(0.015, 0.035), between(0.025, 0.05) + len * 0.035, len), at,
		color:Lerp(RAW, between(0.15, 0.75)), v, between(4, 18), stay)
end
-- a chip of plaster: a flat, crooked flake; the bigger ones broken-edged slabs. Never a cube
local function crumb(at, color, v, big, stay)
	local d = 0.03 + (big or 0.1) * rand:NextNumber() ^ 2
	color = (rand:NextNumber() < 0.7 and CRUMB or color):Lerp(Color3.fromRGB(150, 140, 122), between(0, 0.5))
	if d > 0.1 then spawnPiece("slab", Vector3.new(d * between(1, 1.6), d, between(0.025, 0.04)), at, color, v, between(4, 14), stay)
	else spawnPiece("crumb", Vector3.new(d * between(0.3, 0.6), d * between(0.6, 1.1), d * between(0.9, 1.9)), at, color, v, between(4, 16), stay) end
end

-- ===== dust =====
local puffs, turn = {}, 0
local function puff(pos)
	turn = turn % 14 + 1
	local e = puffs[turn]
	if not e then
		local a = ghost(); a.Name = "WallDust"; a.Transparency = 1; a.Size = Vector3.new(0.1, 0.1, 0.1)
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/smoke_main.dds"; pe.LightEmission = 0; pe.LightInfluence = 1; pe.Enabled = false
		pe.Rotation = NumberRange.new(0, 360); pe.RotSpeed = NumberRange.new(-40, 40); pe.Parent = a
		e = {a, pe}; puffs[turn] = e
	end
	e[1].Position = pos
	if e[1].Parent ~= workspace then e[1].Parent = workspace end
	return e[2]
end
local function keys(list)
	for i, k in ipairs(list) do list[i] = NumberSequenceKeypoint.new(k[1], k[2]) end
	return NumberSequence.new(list)
end

-- ===== messages =====
local show = {}
function show.dust(pos, color, n, size, speed)
	local pe = puff(pos)
	pe.Color = ColorSequence.new(color:Lerp(Color3.fromRGB(120, 110, 96), 0.25))
	pe.Size = keys({{0, size * 0.7}, {0.3, size * 1.8}, {1, size * 3}}); pe.Transparency = keys({{0, 0.45}, {0.3, 0.68}, {1, 1}})
	pe.Lifetime = NumberRange.new(0.4 + size * 0.3, 0.9 + size * 0.8); pe.Speed = NumberRange.new(speed * 0.4, speed)
	pe.SpreadAngle = Vector2.new(180, 180); pe.Drag = 5; pe.Acceleration = Vector3.new(0, -1.2, 0)
	pe:Emit(n)
end
function show.smoke(pos, radius, n)
	local pe = puff(pos)
	pe.Color = ColorSequence.new(Color3.fromRGB(70, 66, 62), Color3.fromRGB(140, 134, 126))
	pe.Size = keys({{0, radius * 0.3}, {1, radius * 1.1}}); pe.Transparency = keys({{0, 0.45}, {0.4, 0.75}, {1, 1}})
	pe.Lifetime = NumberRange.new(1.2, 2.6); pe.Speed = NumberRange.new(1, radius * 2)
	pe.SpreadAngle = Vector2.new(180, 180); pe.Drag = 3; pe.Acceleration = Vector3.new(0, 1, 0)
	pe:Emit(n)
end
function show.wood(cf, color, n, push)
	for _ = 1, n do
		splinter(cf * CFrame.new(between(-0.12, 0.12), between(-0.1, 0.1), 0) * CFrame.Angles(0, math.pi / 2 * (rand:NextNumber() < 0.5 and 1 or -1), 0) * CFrame.Angles(between(-0.5, 0.5), between(-0.5, 0.5), 0),
			color, push * between(2, 8) + Vector3.new(0, between(0.5, 4), 0) + spread(2.2))
	end
end
function show.plaster(cf, color, n, push)
	for _ = 1, n do
		crumb(CFrame.new(cf.Position + spread(0.12)) * anyTurn(), color, push * between(1.5, 6) + Vector3.new(0, between(0, 2.5), 0) + spread(1.6), n > 4 and 0.13 or 0.07)
	end
end
-- plaster that has lost its hold: it comes down in slabs from where it was
function show.slabs(list, color, push)
	for _, s in ipairs(list) do
		local w, h = math.clamp(s[2], 0.12, 1.3), math.clamp(s[3], 0.12, 1.3)
		spawnPiece("slab", Vector3.new(w, h, 0.06), s[1], color:Lerp(CRUMB, 0.3), push * between(0.5, 2) + spread(0.4), between(0.5, 2.5), 14 + between(0, 4))
	end
end
-- a blasted wall. cf: the middle of the hole (X along the wall, Y up); box: how far the wall goes from there
function show.rubble(cf, r, push, box, R, plaster, lath)
	local function spot()
		local a, d = between(0, 6.28), math.sqrt(rand:NextNumber()) * r * 0.9
		return cf * CFrame.new(math.clamp(math.cos(a) * d, box[1], box[2]), math.clamp(math.sin(a) * d, box[3], box[4]), 0)
	end
	local function away(k) return push * ((rand:NextNumber() < 0.75 and 1 or -0.6) * k) + Vector3.new(0, between(0, 4), 0) + spread(2.5) end
	local function burnt(c) return c:Lerp(SOOT, rand:NextNumber() ^ 2 * 0.6) end
	for _ = 1, R.Shards do
		local w = 0.22 + 0.6 * rand:NextNumber() ^ 1.6
		spawnPiece("slab", Vector3.new(w, w * between(0.6, 1.1), 0.06), spot() * anyTurn(), burnt(CRUMB), away(between(4, 10)), between(3, 11), R.Stay + between(0, 3))
	end
	for _ = 1, R.Boards do
		spawnPiece("board", Vector3.new(between(0.35, 1.5), between(0.13, 0.2), 0.06), spot() * CFrame.Angles(between(-0.4, 0.4), between(-0.6, 0.6), between(-0.6, 0.6)),
			burnt(lath:Lerp(RAW, between(0, 0.4))), away(between(4, 9)), between(2, 9), R.Stay + between(0, 3))
	end
	for _ = 1, R.Splinters do splinter(spot() * anyTurn(), burnt(lath), away(between(4, 13)), 1, R.Stay + between(0, 3)) end
	for _ = 1, R.Crumbs do crumb(spot() * anyTurn(), burnt(plaster), away(between(3, 11)), 0.16, R.Stay + between(0, 3)) end
end

local FAR = 150 -- studs: bits this far off can't be seen
local PLACE = {dust = true, smoke = true}
remote.OnClientEvent:Connect(function(list)
	local eye = workspace.CurrentCamera.CFrame.Position
	local set = false
	for _, m in ipairs(list) do
		local fn = show[m[1]]
		local at = PLACE[m[1]] and m[2] or m[1] == "slabs" and m[2][1] and m[2][1][1].Position or typeof(m[2]) == "CFrame" and m[2].Position
		if fn and at and (at - eye).Magnitude < FAR then
			if not set and not PLACE[m[1]] then filter(); set = true end
			fn(table.unpack(m, 2))
		end
	end
end)

-- ===== getting ready =====
-- The pictures are painted a little a frame, then each stays on a speck in front of the camera: a picture nothing on
-- screen wears for a while can come back plain white (seen with the guns' polish), and a wall must never do that.
task.spawn(function()
	local t = os.clock()
	local function rest() if os.clock() - t > 0.003 then task.wait(); t = os.clock() end end
	local ok, err = pcall(function()
		for name in pairs(Art.INFO) do
			local px, w, h = Art.Paint(name, rest)
			local img = AssetService:CreateEditableImage({Size = Vector2.new(w, h)})
			if not img then error("no image memory left") end
			img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), px)
			images[name] = img; pics[name] = Content.fromObject(img)
			task.wait(); t = os.clock()
		end
	end)
	if not ok then
		broken = true; first, later = {}, {}
		for _, img in pairs(images) do img:Destroy() end
		warn("WallClient: plain walls instead: " .. tostring(err)); return
	end
	ready = true
	local specks, cfs = {}, {}
	for name in pairs(pics) do
		local p = ghost(); p.Name = "WallKeep"; p.Transparency = 1; p.Size = Vector3.new(0.02, 0.02, 0.02)
		wear(p, F.Back, name, nil, 0.02, 0.02).Transparency = 0.97
		p.Parent = workspace.CurrentCamera; table.insert(specks, p)
	end
	RunService:BindToRenderStep("WallKeep", Enum.RenderPriority.Last.Value, function()
		local cam = workspace.CurrentCamera
		for i, p in ipairs(specks) do
			if p.Parent ~= cam then p.Parent = cam end
			cfs[i] = cam.CFrame * CFrame.new((i - 4) * 0.03, -0.05, -4)
		end
		workspace:BulkMoveTo(specks, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end)

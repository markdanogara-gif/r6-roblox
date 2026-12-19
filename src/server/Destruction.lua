-- Destruction rules for the mechanics test range.
-- SoftPanel / SoftFloor: plywood panels. On first hit the panel is swapped for a grid of 1-stud wood cells
-- (seamless, same look). Bullets splinter a cell after ChunkHP hits, melee punches a small hole,
-- charges blow a big hole. Broken cells throw thin wood splinters, not blocks.
-- The original panel stays hidden (no collide/query) so it can still be reinforced; reinforcing patches it.
-- Glass shatters on any hit.
-- Hatch: charges and melee only. Barricade: a few bullets or one melee.
-- Anything with attribute Reinforced = true never breaks. Frames / Brick / Floor never break.
local Debris = game:GetService("Debris")
local D = {}
local CHUNK = 1
local MELEE_HOLE = 0.85 -- melee removes cells whose centre is within this of the hit: a ~1-2 stud punch hole
local WOOD = Color3.fromRGB(176,142,98)
local cellsOf = {} -- hidden original panel -> its cell folder
D.WOOD = WOOD

local function isProtected(p) return p:GetAttribute("Reinforced") == true end

function D.spark(pos, normal)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.CastShadow = false
	a.Size = Vector3.new(0.25,0.25,0.25); a.Material = Enum.Material.Neon; a.Color = Color3.fromRGB(255,200,120)
	a.CFrame = CFrame.new(pos + (normal or Vector3.zero)*0.05)
	a.Parent = workspace
	Debris:AddItem(a, 0.08)
end

local function debrisFrom(part, n, push)
	for i = 1, n do
		local b = Instance.new("Part")
		b.Size = part.Size / math.max(2, n^(1/2)) * 0.9
		b.Size = Vector3.new(math.clamp(b.Size.X,0.2,1.2), math.clamp(b.Size.Y,0.2,1.2), math.clamp(b.Size.Z,0.2,1.2))
		b.CFrame = part.CFrame * CFrame.new((math.random()-0.5)*part.Size.X*0.6, (math.random()-0.5)*part.Size.Y*0.6, (math.random()-0.5)*part.Size.Z*0.6)
		b.Color = part.Color; b.Material = part.Material; b.Transparency = part.Transparency
		b.CanQuery = false; b.CanTouch = false; b.Massless = true
		b.CollisionGroup = "Default"
		b.Parent = workspace
		b.AssemblyLinearVelocity = (push or Vector3.zero) * (8 + math.random()*10) + Vector3.new(0, 6, 0)
		Debris:AddItem(b, 3)
	end
end

local function breakWhole(part, push)
	if not part.Parent then return end
	debrisFrom(part, part:GetAttribute("Glass") and 6 or 4, push)
	part:Destroy()
end

-- thin wood splinters instead of blocks
local function splinters(c, n, push)
	for i = 1, n do
		local b = Instance.new("Part")
		b.Size = Vector3.new(0.08 + math.random()*0.06, 0.08, 0.35 + math.random()*0.6)
		b.CFrame = c.CFrame * CFrame.new((math.random()-0.5)*0.6, (math.random()-0.5)*0.6, 0)
			* CFrame.Angles(math.random()*6.28, math.random()*6.28, math.random()*6.28)
		b.Color = c.Color:Lerp(Color3.fromRGB(230,205,160), math.random()*0.5); b.Material = Enum.Material.Wood
		b.CanCollide = math.random() < 0.5; b.CanQuery = false; b.CanTouch = false; b.Massless = true; b.CastShadow = false
		b.Parent = workspace
		b.AssemblyLinearVelocity = (push or Vector3.zero) * (6 + math.random()*10) + Vector3.new((math.random()-0.5)*4, 3 + math.random()*4, (math.random()-0.5)*4)
		b.AssemblyAngularVelocity = Vector3.new(math.random()-0.5, math.random()-0.5, math.random()-0.5) * 20
		Debris:AddItem(b, 2 + math.random())
	end
end

local function updateIntegrity(folder)
	local owner
	for p, f in pairs(cellsOf) do if f == folder then owner = p end end
	if owner and owner.Parent then
		local n = 0
		for _, c in ipairs(folder:GetChildren()) do if c:IsA("BasePart") then n += 1 end end
		owner:SetAttribute("Integrity", n / folder:GetAttribute("Total"))
	end
end

local function breakChunk(c, push)
	if not c.Parent then return end
	splinters(c, 3, push)
	c:Destroy()
end

function D.fracture(part)
	local s = part.Size
	local dims = {X = s.X, Y = s.Y, Z = s.Z}
	local thin = "X"
	for _, k in ipairs({"Y","Z"}) do if dims[k] < dims[thin] then thin = k end end
	local others = {}
	for _, k in ipairs({"X","Y","Z"}) do if k ~= thin then table.insert(others, k) end end
	local na = math.max(1, math.round(dims[others[1]] / CHUNK))
	local nb = math.max(1, math.round(dims[others[2]] / CHUNK))
	local la, lb = dims[others[1]] / na, dims[others[2]] / nb
	if part:GetAttribute("Fractured") then return cellsOf[part] end
	local folder = Instance.new("Folder"); folder.Name = part.Name .. "_Chunks"
	folder:SetAttribute("Total", na * nb)
	local hp = part:GetAttribute("ChunkHP") or 3
	for i = 0, na - 1 do
		for j = 0, nb - 1 do
			local off = {X = 0, Y = 0, Z = 0}
			off[others[1]] = -dims[others[1]]/2 + la*(i + 0.5)
			off[others[2]] = -dims[others[2]]/2 + lb*(j + 0.5)
			local size = {X = dims.X, Y = dims.Y, Z = dims.Z}
			size[others[1]] = la; size[others[2]] = lb
			local c = Instance.new("Part")
			c.Name = "Chunk"; c.Anchored = true
			c.Size = Vector3.new(size.X, size.Y, size.Z)
			c.CFrame = part.CFrame * CFrame.new(off.X, off.Y, off.Z)
			c.Color = part.Color; c.Material = part.Material
			c.TopSurface = Enum.SurfaceType.Smooth; c.BottomSurface = Enum.SurfaceType.Smooth
			c:SetAttribute("Chunk", true); c:SetAttribute("HP", hp)
			c.Parent = folder
		end
	end
	folder.Parent = part.Parent
	-- keep the panel (and its reinforce prompt) but take it out of play
	part:SetAttribute("Fractured", true); part:SetAttribute("Integrity", 1)
	part:SetAttribute("OrigTransparency", part.Transparency)
	part.Transparency = 1; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
	cellsOf[part] = folder
	part.AncestryChanged:Connect(function() if not part.Parent then folder:Destroy(); cellsOf[part] = nil end end)
	return folder
end

-- Reinforcing a damaged panel patches it: cells go, the original panel comes back solid.
function D.Repair(part)
	local folder = cellsOf[part]
	if not folder then return end
	cellsOf[part] = nil
	folder:Destroy()
	part.Transparency = part:GetAttribute("OrigTransparency") or 0
	part.CanCollide = true; part.CanQuery = true; part.CanTouch = true
	part:SetAttribute("Fractured", nil); part:SetAttribute("Integrity", nil)
end

-- Soft panels look like plywood.
function D.StyleSoft(part)
	part.Material = Enum.Material.Wood; part.Color = WOOD
end

local function nearestChunk(folder, pos)
	local best, bd = nil, math.huge
	for _, c in ipairs(folder:GetChildren()) do
		local d = (c.Position - pos).Magnitude
		if d < bd then best, bd = c, d end
	end
	return best
end

local function removeRadius(folder, pos, r, push)
	for _, c in ipairs(folder:GetChildren()) do
		if c:IsA("BasePart") and (c.Position - pos).Magnitude <= r then breakChunk(c, push) end
	end
	updateIntegrity(folder)
end

-- kind: "bullet" | "melee". Returns true if the hit was on something breakable (for penetration).
function D.Damage(part, pos, kind, dir)
	if not part or not part.Parent then return false end
	if isProtected(part) then D.spark(pos); return false end
	local push = dir or Vector3.zero
	if part:GetAttribute("Glass") then breakWhole(part, push); return true end
	if part:GetAttribute("Barricade") then
		local hp = (part:GetAttribute("HP") or 4) - (kind == "melee" and 4 or 1)
		if hp <= 0 then breakWhole(part, push) else part:SetAttribute("HP", hp) end
		return true
	end
	if part:GetAttribute("Hatch") then
		if kind == "melee" then
			local hp = (part:GetAttribute("HP") or 3) - 1
			if hp <= 0 then breakWhole(part, push) else part:SetAttribute("HP", hp) end
		else D.spark(pos) end
		return false
	end
	if part:GetAttribute("SoftPanel") or part:GetAttribute("SoftFloor") then
		local folder = D.fracture(part)
		part = nearestChunk(folder, pos)
		if not part then return true end
	end
	if part:GetAttribute("Chunk") then
		local folder = part.Parent
		if kind == "melee" then
			-- small punch hole: the cell you hit, plus any whose centre is very close
			breakChunk(part, push); removeRadius(folder, pos, MELEE_HOLE, push); return true
		end
		local hp = (part:GetAttribute("HP") or 3) - 1
		if hp <= 0 then breakChunk(part, push); updateIntegrity(folder)
		else part:SetAttribute("HP", hp); part.Color = part.Color:Lerp(Color3.fromRGB(60,45,30), 0.2); splinters(part, 1, push) end
		return true
	end
	return false
end

function D.Blast(pos, radius)
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius)) do
		if p.Parent and not isProtected(p) then
			if (p:GetAttribute("SoftPanel") or p:GetAttribute("SoftFloor")) and not p:GetAttribute("Fractured") then D.fracture(p)
			elseif p:GetAttribute("Glass") or p:GetAttribute("Barricade") or p:GetAttribute("Hatch") then
				breakWhole(p, (p.Position - pos).Unit)
			end
		end
	end
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius)) do
		if p.Parent and p:GetAttribute("Chunk") and (p.Position - pos).Magnitude <= radius then
			breakChunk(p, (p.Position - pos).Unit)
		end
	end
	for _, f in pairs(cellsOf) do updateIntegrity(f) end
	-- people
	local seen = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius * 2)) do
		local m = p:FindFirstAncestorOfClass("Model")
		local h = m and m:FindFirstChildOfClass("Humanoid")
		if h and not seen[h] then
			seen[h] = true
			local root = m:FindFirstChild("HumanoidRootPart") or p
			local d = (root.Position - pos).Magnitude
			h:TakeDamage(math.max(0, 120 * (1 - d / (radius * 2))))
		end
	end
	local e = Instance.new("Explosion")
	e.Position = pos; e.BlastRadius = 0; e.BlastPressure = 0; e.DestroyJointRadiusPercent = 0
	e.Parent = workspace
end

-- ===== Reinforcement =====
-- Our own design: dark ribbed steel sheet, red clamp plates with bolt discs,
-- and a hydraulic bar across the middle that extends and locks when the hold finishes.
local TweenService = game:GetService("TweenService")
local STEEL = Color3.fromRGB(44,48,52)
local RED = Color3.fromRGB(150,38,34)
local BRASS = Color3.fromRGB(196,140,52)

-- Where the plate goes. Returns final CFrame (local +Z points away from the wall, toward the reinforcer), width, height, isHatch
function D.PlateFrame(part, fromPos)
	local cf, s = part.CFrame, part.Size
	if part:GetAttribute("Hatch") then
		-- hatch: plate sits underneath, facing down
		local pos = part.Position - Vector3.yAxis * (s.Y/2 + 0.05)
		return CFrame.fromMatrix(pos, cf.RightVector, -cf.LookVector, -Vector3.yAxis), s.X, s.Z, true
	end
	-- walls are built with thickness on local Z
	local n = cf.LookVector
	if (fromPos - part.Position):Dot(n) < 0 then n = -n end
	local right = Vector3.yAxis:Cross(n).Unit
	local pos = part.Position + n * (s.Z/2 + 0.05)
	return CFrame.fromMatrix(pos, right, Vector3.yAxis, n), s.X, s.Y, false
end

local function mk(model, name, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.CanCollide = false; p.CastShadow = true
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.Metal
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Reinforced", true)
	p.Parent = model
	return p
end

-- Builds the plate at the origin. Every part stores its plate-local CFrame in attribute "L";
-- moving parts (lever, rod) carry a Role. D.Pose places everything for a hold progress k (0..1).
local function piece(m, name, size, L, color, mat, shape, role)
	local p = mk(m, name, size, L, color, mat, shape)
	p:SetAttribute("L", L)
	if role then p:SetAttribute("Role", role) end
	return p
end
-- tall parts are cut into <=1 stud pieces so the plate can slide up out of the floor cleanly
local function vsplit(m, name, size, L, color, mat)
	local n = math.max(1, math.ceil(size.Y / 0.5 - 1e-6))
	local seg = size.Y / n
	for i = 0, n - 1 do
		piece(m, name, Vector3.new(size.X, seg, size.Z), L * CFrame.new(0, -size.Y/2 + seg*(i + 0.5), 0), color, mat)
	end
end
local DISC = CFrame.Angles(0, math.rad(90), 0) -- cylinder facing the viewer

function D.BuildPlate(w, h)
	local m = Instance.new("Model"); m.Name = "Reinforcement"
	vsplit(m, "Sheet", Vector3.new(w, h, 0.14), CFrame.new(0, 0, 0.07), STEEL, Enum.Material.DiamondPlate)
	-- horizontal corrugation ribs
	local ribs = math.floor(h / 0.5)
	for i = 0, ribs - 1 do
		local y = -h/2 + 0.25 + i * (h - 0.5) / math.max(1, ribs - 1)
		piece(m, "Rib", Vector3.new(w - 0.08, 0.2, 0.14), CFrame.new(0, y, 0.18), Color3.fromRGB(82,88,94), Enum.Material.Metal)
	end
	-- red clamp plates with bolts, staggered; middle band left clear for the jack
	local rows = math.max(2, math.floor(h / 1.6))
	for r = 0, rows - 1 do
		local y = -h/2 + 0.8 + r * (h - 1.6) / math.max(1, rows - 1)
		if math.abs(y) > 0.9 then
			local cols = math.max(2, math.floor(w / 2.2))
			for c2 = 0, cols - 1 do
				local x = -w/2 + 0.8 + c2 * (w - 1.6) / math.max(1, cols - 1) + ((r % 2 == 0) and 0.35 or -0.35)
				x = math.clamp(x, -w/2 + 0.6, w/2 - 0.6)
				piece(m, "Clamp", Vector3.new(1.0, 0.42, 0.1), CFrame.new(x, y, 0.33), RED, Enum.Material.Metal)
				piece(m, "Clamp", Vector3.new(0.7, 0.3, 0.1), CFrame.new(x, y + 0.3, 0.33), RED, Enum.Material.Metal)
				for _, bx in ipairs({-0.42, 0.42}) do
					piece(m, "Bolt", Vector3.new(0.08, 0.16, 0.16), CFrame.new(x + bx, y, 0.42) * DISC, Color3.fromRGB(40,40,42), Enum.Material.Metal, Enum.PartType.Cylinder)
				end
			end
		end
	end
	-- red edge rails
	for _, x in ipairs({-w/2 + 0.12, w/2 - 0.12}) do
		vsplit(m, "Rail", Vector3.new(0.24, h, 0.3), CFrame.new(x, 0, 0.22), RED, Enum.Material.Metal)
	end
	-- red top and bottom edges (the top edge is what you see rising first)
	piece(m, "Rail", Vector3.new(w, 0.3, 0.3), CFrame.new(0, h/2 - 0.15, 0.22), RED, Enum.Material.Metal)
	piece(m, "Rail", Vector3.new(w, 0.3, 0.3), CFrame.new(0, -h/2 + 0.15, 0.22), RED, Enum.Material.Metal)
	-- hydraulic jack across the middle: left mount, housing, brass collar, hub with lever, rod extends right
	local x0 = -w/2 + 0.4
	local hubX = math.min(w/2 - 1.6, 0.55)
	piece(m, "Mount", Vector3.new(0.14, 0.75, 0.75), CFrame.new(x0, 0, 0.5) * DISC, Color3.fromRGB(105,105,100), Enum.Material.Metal, Enum.PartType.Cylinder)
	local hEnd = hubX - 0.75
	piece(m, "Housing", Vector3.new(hEnd - x0, 0.42, 0.42), CFrame.new((x0 + hEnd)/2, 0, 0.55), Color3.fromRGB(165,160,145), Enum.Material.Metal, Enum.PartType.Cylinder)
	piece(m, "Collar", Vector3.new(0.2, 0.52, 0.52), CFrame.new(hEnd, 0, 0.55), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
	piece(m, "Hub", Vector3.new(1.1, 0.62, 0.5), CFrame.new(hubX - 0.15, 0, 0.55), Color3.fromRGB(64,66,60), Enum.Material.Metal)
	piece(m, "HubCap", Vector3.new(0.12, 0.5, 0.5), CFrame.new(hubX, 0, 0.86) * DISC, RED, Enum.Material.Metal, Enum.PartType.Cylinder)
	-- lever (swings on the hub cap)
	piece(m, "Lever", Vector3.new(2.6, 0.16, 0.16), CFrame.new(), RED, Enum.Material.Metal, nil, "Lever"):SetAttribute("Off", 1.35)
	piece(m, "LeverSleeve", Vector3.new(0.8, 0.24, 0.24), CFrame.new(), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder, "Lever"):SetAttribute("Off", 0.5)
	-- rod + right mount
	piece(m, "Rod", Vector3.new(0.3, 0.24, 0.24), CFrame.new(), Color3.fromRGB(195,195,200), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, "Rod")
	piece(m, "RodTip", Vector3.new(0.14, 0.75, 0.75), CFrame.new(), Color3.fromRGB(105,105,100), Enum.Material.Metal, Enum.PartType.Cylinder, "RodTip")
	m:SetAttribute("Pivot", Vector3.new(hubX, 0, 0.92))
	m:SetAttribute("RodStart", hubX + 0.4)
	m:SetAttribute("RodFull", (w/2 - 0.4) - (hubX + 0.4))
	return m
end

-- Timeline (from Mark's reference clip, 5s hold):
--   0.0-1.4s  nothing yet (weapon lowered)
--   1.4-2.2s  plate slides straight up the wall out of the floor, flat against it
--   2.2-3.6s  hands work the jack
--   3.6-4.6s  lever swings up from ~20 deg to vertical, rod extends to the far edge
--   4.6-5.0s  hold; locks on completion
function D.Pose(m, cf, w, h, isHatch, k)
	local s = math.clamp((k - 0.28) / 0.16, 0, 1); s = 1 - (1 - s)^3
	local base
	if isHatch then base = cf * CFrame.new(0, 0, 3 * (1 - s))
	else base = cf * CFrame.new(0, -h * (1 - s), 0.2 * (1 - s)) end
	local lv = math.clamp((k - 0.72) / 0.2, 0, 1); lv = lv * lv * (3 - 2 * lv)
	local theta = math.rad(20 + 70 * lv)
	local pivot = m:GetAttribute("Pivot")
	local rodStart, rodFull = m:GetAttribute("RodStart"), m:GetAttribute("RodFull")
	local rodLen = 0.3 + (rodFull - 0.3) * lv
	local floorY = cf.Position.Y - h/2
	local parts, cfs = {}, {}
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local L = p:GetAttribute("L")
			local role = p:GetAttribute("Role")
			if role == "Lever" then
				L = CFrame.new(pivot) * CFrame.Angles(0, 0, theta) * CFrame.new(p:GetAttribute("Off"), 0, 0)
			elseif role == "Rod" then
				L = CFrame.new(rodStart + rodLen/2, 0, 0.55)
				p.Size = Vector3.new(rodLen, p.Size.Y, p.Size.Z)
			elseif role == "RodTip" then
				L = CFrame.new(rodStart + rodLen, 0, 0.5) * DISC
			end
			local wcf = base * L
			table.insert(parts, p); table.insert(cfs, wcf)
			if not isHatch then p.Transparency = (wcf.Position.Y < floorY) and 1 or 0 end
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Attacker side: pale plywood skin over the wall with a grid of four-point star bolt heads.
local PLY = Color3.fromRGB(236,210,158)
local BOLT = Color3.fromRGB(78,58,42)
function D.BuildFarSide(m, part, cf, w, h)
	local t = part:GetAttribute("Hatch") and part.Size.Y or part.Size.Z
	local pos = cf.Position - cf.ZVector * (t + 0.1)
	local far = CFrame.fromMatrix(pos, -cf.XVector, cf.YVector, -cf.ZVector)
	local skin = mk(m, "Plywood", Vector3.new(w, h, 0.05), far * CFrame.new(0, 0, 0.025), PLY, Enum.Material.Wood)
	skin.CanCollide = false
	-- sparse, slightly irregular scatter (~2.3 studs apart), same pattern every time for the same wall
	local p0 = part.Position
	local rng = Random.new(math.floor(p0.X * 7 + p0.Y * 13 + p0.Z * 17))
	local cols = math.max(2, math.floor(w / 2.3))
	local rows = math.max(2, math.floor(h / 2.0))
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local x = -w/2 + w * (c + 0.5) / cols + ((r % 2 == 0) and -0.45 or 0.45) + rng:NextNumber(-0.35, 0.35)
			local y = -h/2 + h * (r + 0.5) / rows + rng:NextNumber(-0.4, 0.4)
			if math.abs(x) < w/2 - 0.35 and math.abs(y) < h/2 - 0.35 then
				local base = far * CFrame.new(x, y, 0.07)
				-- four-point star: two thin crossed spikes + a small diamond centre
				mk(m, "BoltStar", Vector3.new(0.5, 0.07, 0.04), base, BOLT, Enum.Material.Metal)
				mk(m, "BoltStar", Vector3.new(0.07, 0.5, 0.04), base, BOLT, Enum.Material.Metal)
				mk(m, "BoltStar", Vector3.new(0.16, 0.16, 0.05), base * CFrame.Angles(0, 0, math.rad(45)), BOLT, Enum.Material.Metal)
			end
		end
	end
end

-- Lock the plate in: final pose, solid, bolts through to the other side.
function D.LockPlate(m, cf, part, w, h)
	local isHatch = part and part:GetAttribute("Hatch") or false
	D.Pose(m, cf, w, h, isHatch, 1)
	for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") then p.Transparency = 0; p.CanCollide = (p.Name == "Sheet") end end
	if part and w then D.BuildFarSide(m, part, cf, w, h) end
end

-- Start pose for an animated hold.
function D.PlateStart(m, cf, w, h, isHatch)
	D.Pose(m, cf, w, h, isHatch, 0)
end

-- Instant reinforce (no animation), kept for scripts/tests.
function D.Reinforce(part, fromPos)
	if not part.Parent or part:GetAttribute("Reinforced") then return false end
	local cf, w, h = D.PlateFrame(part, fromPos)
	D.Repair(part)
	local m = D.BuildPlate(w, h)
	m.Parent = part.Parent
	D.LockPlate(m, cf, part, w, h)
	D.Attach(part, m)
	return true
end

function D.Attach(part, m)
	part:SetAttribute("Reinforced", true)
	part.AncestryChanged:Connect(function() if not part.Parent then m:Destroy() end end)
end

return D

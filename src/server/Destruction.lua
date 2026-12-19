-- Destruction rules for the mechanics test range.
-- SoftPanel / SoftFloor: wooden panels built from narrow vertical planks (slight colour variation, wood grain).
-- Damage cuts real holes: each plank is split around the hit, with a little random length per plank so
-- edges come out ragged, plus torn flaps bent away from the shot. Bullets make small pellet-sized holes,
-- melee a ~1 stud punch hole, charges a big hole. Broken wood throws thin splinters, not blocks.
-- The original panel part stays hidden (no collide/query) and keeps the reinforce prompt; reinforcing patches it.
-- Glass shatters on any hit.
-- Hatch: charges and melee only.
-- Barricades: 12 horizontal planks; each plank breaks on its own (see BARRICADE below).
-- Anything with attribute Reinforced = true never breaks. Frames / Brick / Floor never break.
local Debris = game:GetService("Debris")
local D = {}
local PLANK = 0.4        -- plank width in studs
local BULLET_HOLE = 0.22 -- hole radius per bullet (pellet-sized)
local MELEE_HOLE = 0.6   -- melee punch hole radius (~1.2 studs across)
local WOOD = Color3.fromRGB(176,142,98)
local panels = {}                               -- hidden panel part -> plank data
local plankOf = setmetatable({}, {__mode = "k"}) -- plank part -> {data, col}
D.WOOD = WOOD

-- ===== barricade tuning =====
-- A plank has PlankHP. A bullet does Bullet to the plank it hits and Splash to the planks either side,
-- so an AR needs ~20 well-spread hits for a full barricade, but hammering one spot only breaks that slit.
-- Melee does Melee to every plank within MeleeReach studs of the hit (~4 planks): ~3 hits clear it.
D.BARRICADE = {Planks = 12, PlankHP = 100, Bullet = 55, Splash = 12, Melee = 100, MeleeReach = 1.1,
	Thick = 0.22, Gap = 0.05, Color = Color3.fromRGB(92,76,58)}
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
local function splinters(cf, color, n, push)
	for i = 1, n do
		local b = Instance.new("Part")
		b.Size = Vector3.new(0.06 + math.random()*0.06, 0.06, 0.25 + math.random()*0.5)
		b.CFrame = cf * CFrame.new((math.random()-0.5)*0.3, (math.random()-0.5)*0.3, 0)
			* CFrame.Angles(math.random()*6.28, math.random()*6.28, math.random()*6.28)
		b.Color = color:Lerp(Color3.fromRGB(230,205,160), math.random()*0.5); b.Material = Enum.Material.Wood
		b.CanCollide = math.random() < 0.5; b.CanQuery = false; b.CanTouch = false; b.Massless = true; b.CastShadow = false
		b.Parent = workspace
		b.AssemblyLinearVelocity = (push or Vector3.zero) * (6 + math.random()*10) + Vector3.new((math.random()-0.5)*4, 3 + math.random()*4, (math.random()-0.5)*4)
		b.AssemblyAngularVelocity = Vector3.new(math.random()-0.5, math.random()-0.5, math.random()-0.5) * 20
		Debris:AddItem(b, 2 + math.random())
	end
end

-- ===== plank panels =====
local AX = {X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis}

local function makeSeg(data, col, a, b)
	local len = b - a
	local s = Instance.new("Part")
	s.Name = "Plank"; s.Anchored = true
	-- part X runs along the plank so the wood grain follows its length
	s.Size = Vector3.new(len, col.w - 0.002, data.thick)
	s.CFrame = data.cf * CFrame.fromMatrix(data.uA * col.u + data.vA * (a + b) / 2, data.vA, data.uA)
	s.Color = col.color; s.Material = data.mat
	s.TopSurface = Enum.SurfaceType.Smooth; s.BottomSurface = Enum.SurfaceType.Smooth
	s:SetAttribute("Plank", true)
	s.Parent = data.folder
	plankOf[s] = {data = data, col = col}
	return {a = a, b = b, part = s}
end

-- Swap a soft panel for planks. The panel itself is hidden but kept (it carries the reinforce prompt).
function D.Prepare(part)
	if panels[part] then return panels[part] end
	if part:GetAttribute("SoftPanel") then part.Material = Enum.Material.Wood; part.Color = WOOD end
	local s = part.Size
	local dims = {X = s.X, Y = s.Y, Z = s.Z}
	local thin = "X"
	for _, k in ipairs({"Y","Z"}) do if dims[k] < dims[thin] then thin = k end end
	local others = {}
	for _, k in ipairs({"X","Y","Z"}) do if k ~= thin then table.insert(others, k) end end
	-- planks run along the most vertical axis (walls), or the longer one (floors)
	local cf = part.CFrame
	local function up(k) return math.abs(cf:VectorToWorldSpace(AX[k]).Y) end
	local vk, uk = others[1], others[2]
	if up(others[2]) > up(others[1]) + 0.1 or (math.abs(up(others[1]) - up(others[2])) <= 0.1 and dims[others[2]] > dims[others[1]]) then
		vk, uk = others[2], others[1]
	end
	local folder = Instance.new("Folder"); folder.Name = part.Name .. "_Planks"
	local data = {panel = part, folder = folder, cf = cf, uA = AX[uk], vA = AX[vk], tA = AX[thin],
		SU = dims[uk], SV = dims[vk], thick = dims[thin], mat = part.Material, cols = {}, removed = 0}
	local n = math.max(1, math.round(data.SU / PLANK))
	local w = data.SU / n
	local h, sat, v = part.Color:ToHSV()
	local rng = Random.new(math.floor(cf.Position.X * 7 + cf.Position.Z * 13))
	for i = 1, n do
		local col = {u = -data.SU/2 + w * (i - 0.5), w = w,
			color = Color3.fromHSV(h, math.clamp(sat * rng:NextNumber(0.95, 1.05), 0, 1), math.clamp(v * rng:NextNumber(0.95, 1.03), 0, 1))}
		col.segs = {makeSeg(data, col, -data.SV/2, data.SV/2)}
		data.cols[i] = col
	end
	data.total = data.SU * data.SV
	folder.Parent = part.Parent
	part:SetAttribute("OrigTransparency", part.Transparency)
	part.Transparency = 1; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
	part:SetAttribute("Fractured", true); part:SetAttribute("Integrity", 1)
	panels[part] = data
	part.AncestryChanged:Connect(function() if not part.Parent then folder:Destroy(); panels[part] = nil end end)
	return data
end
D.fracture = D.Prepare -- old name

-- cut [r0, r1] (along the plank) out of one plank column
local function cut(data, col, r0, r1, push)
	local keep = {}
	for _, seg in ipairs(col.segs) do
		if seg.b <= r0 or seg.a >= r1 or not seg.part.Parent then
			if seg.part.Parent then table.insert(keep, seg) end
		else
			local lo, hi = math.max(seg.a, r0), math.min(seg.b, r1)
			data.removed += (hi - lo) * col.w
			splinters(data.cf * CFrame.new(data.uA * col.u + data.vA * (lo + hi) / 2), col.color, math.clamp(math.ceil((hi - lo) * 3), 1, 4), push)
			seg.part:Destroy()
			if r0 - seg.a > 0.06 then table.insert(keep, makeSeg(data, col, seg.a, r0)) end
			if seg.b - r1 > 0.06 then table.insert(keep, makeSeg(data, col, r1, seg.b)) end
		end
	end
	col.segs = keep
end

local function segAt(col, v)
	for _, seg in ipairs(col.segs) do if v >= seg.a and v <= seg.b and seg.part.Parent then return seg end end
end

-- torn flap of wood left hanging on the hole's edge, bent away from the shot
local function flap(data, col, v, side, push)
	local seg = segAt(col, v); if not seg then return end
	local dirT = ((push or Vector3.zero):Dot(data.cf:VectorToWorldSpace(data.tA)) >= 0) and 1 or -1
	local len = 0.2 + math.random() * 0.3
	local f = Instance.new("Part")
	f.Name = "Flap"; f.Anchored = true; f.CanCollide = false; f.CanQuery = false; f.CanTouch = false; f.CastShadow = false
	f.Size = data.uA * (col.w * (0.6 + math.random() * 0.5)) + data.vA * len + data.tA * 0.05
	local axisU = data.uA
	local bend = math.rad(25 + math.random() * 40) * dirT * side
	f.CFrame = data.cf * CFrame.new(data.uA * col.u + data.vA * v + data.tA * (data.thick / 2 * dirT))
		* CFrame.fromAxisAngle(axisU, -bend) * CFrame.new(data.vA * (-side * len / 2))
	f.Color = col.color:Lerp(Color3.fromRGB(235,220,190), 0.45); f.Material = Enum.Material.Wood
	f.Parent = seg.part
end

-- punch a ragged hole of radius r around world position pos
local function hole(data, pos, r, push)
	local lp = data.cf:PointToObjectSpace(pos)
	local dt = math.abs(lp:Dot(data.tA))
	if dt >= r then return end
	r = math.sqrt(r * r - dt * dt)
	local cu, cv = lp:Dot(data.uA), lp:Dot(data.vA)
	for _, col in ipairs(data.cols) do
		local du = math.max(0, math.abs(col.u - cu) - col.w / 2)
		if du < r then
			local half = math.sqrt(r * r - du * du) * (0.7 + math.random() * 0.6)
			local r0, r1 = cv - half, cv + half
			cut(data, col, r0, r1, push)
			if math.random() < 0.45 then flap(data, col, r1 + 0.02, 1, push) end
			if math.random() < 0.45 then flap(data, col, r0 - 0.02, -1, push) end
		end
	end
	data.panel:SetAttribute("Integrity", math.clamp(1 - data.removed / data.total, 0, 1))
end

-- Reinforcing a damaged panel patches it: planks go, the original panel comes back solid.
function D.Repair(part)
	local data = panels[part]
	if not data then return end
	panels[part] = nil
	data.folder:Destroy()
	part.Transparency = part:GetAttribute("OrigTransparency") or 0
	part.CanCollide = true; part.CanQuery = true; part.CanTouch = true
	part:SetAttribute("Fractured", nil); part:SetAttribute("Integrity", nil)
end
D.StyleSoft = D.Prepare -- old name

local function isSoft(p) return (p:GetAttribute("SoftPanel") or p:GetAttribute("SoftFloor")) and not p:GetAttribute("Hatch") end

-- kind: "bullet" | "melee". Returns true if the hit was on something breakable (for penetration).

function D.Damage(part, pos, kind, dir)
	if not part or not part.Parent then return false end
	if isProtected(part) then D.spark(pos); return false end
	local push = dir or Vector3.zero
	if part:GetAttribute("Glass") then breakWhole(part, push); return true end
	if part:GetAttribute("BarricadePlank") then
		local B = D.BARRICADE
		local m = part.Parent
		local up = m:GetAttribute("Up") or Vector3.yAxis
		for _, pl in ipairs(m:GetChildren()) do
			if pl:IsA("BasePart") and pl:GetAttribute("BarricadePlank") then
				local dv = math.abs((pl.Position - pos):Dot(up))
				local dmg = 0
				if kind == "melee" then
					if dv <= B.MeleeReach then dmg = B.Melee end
				elseif pl == part then dmg = B.Bullet
				elseif dv <= pl.Size.Y * 1.2 then dmg = B.Splash end
				if dmg > 0 then D.HurtPlank(pl, dmg, push) end
			end
		end
		return true
	end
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
	local info = plankOf[part]
	if not info and isSoft(part) then
		local data = D.Prepare(part)
		hole(data, pos, kind == "melee" and MELEE_HOLE or BULLET_HOLE, push)
		return true
	end
	if info then
		if isProtected(info.data.panel) then D.spark(pos); return false end
		hole(info.data, pos, kind == "melee" and MELEE_HOLE or BULLET_HOLE, push)
		return true
	end
	return false
end

function D.Blast(pos, radius)
	local hit = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius)) do
		if p.Parent and not isProtected(p) then
			local info = plankOf[p]
			if info then hit[info.data] = true
			elseif isSoft(p) then hit[D.Prepare(p)] = true
			elseif p:GetAttribute("BarricadePlank") then D.HurtPlank(p, math.huge, (p.Position - pos).Unit)
			elseif p:GetAttribute("Glass") or p:GetAttribute("Barricade") or p:GetAttribute("Hatch") then
				breakWhole(p, (p.Position - pos).Unit)
			end
		end
	end
	for data in pairs(hit) do
		if not isProtected(data.panel) then hole(data, pos, radius, (data.cf.Position - pos).Unit) end
	end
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

-- ===== barricades =====
-- Builds 12 weathered horizontal planks across an opening (slot part), nailed at both ends.
-- Returns the model; it destroys itself when the last plank breaks.
function D.BuildBarricade(slot, fromPos)
	local B = D.BARRICADE
	local s = slot.Size
	local dims = {X = s.X, Y = s.Y, Z = s.Z}
	local thin = "X"
	for _, k in ipairs({"Y","Z"}) do if dims[k] < dims[thin] then thin = k end end
	local AXV = {X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis}
	local others = {}
	for _, k in ipairs({"X","Y","Z"}) do if k ~= thin then table.insert(others, k) end end
	local cf = slot.CFrame
	local function upness(k) return math.abs(cf:VectorToWorldSpace(AXV[k]).Y) end
	local vk, uk = others[1], others[2]
	if upness(uk) > upness(vk) then vk, uk = uk, vk end
	local uW, vW, tW = cf:VectorToWorldSpace(AXV[uk]), cf:VectorToWorldSpace(AXV[vk]), cf:VectorToWorldSpace(AXV[thin])
	if vW.Y < 0 then vW = -vW end
	-- sit on the builder's side of the opening, flush with its face
	local side = (fromPos and (fromPos - cf.Position):Dot(tW) < 0) and -1 or 1
	local centre = cf.Position + tW * side * (math.max(0, dims[thin] / 2 - B.Thick / 2))
	local W, H = dims[uk] + 0.3, dims[vk]
	local pitch = H / B.Planks
	local m = Instance.new("Model"); m.Name = "Barricade"
	m:SetAttribute("Up", vW)
	local rng = Random.new()
	local h0, s0, v0 = B.Color:ToHSV()
	for i = 1, B.Planks do
		local p = Instance.new("Part")
		p.Name = "Plank"; p.Anchored = true
		p.Size = Vector3.new(W + rng:NextNumber(-0.15, 0.15), pitch - B.Gap, B.Thick)
		p.CFrame = CFrame.fromMatrix(centre + vW * (-H/2 + pitch * (i - 0.5)) + uW * rng:NextNumber(-0.06, 0.06), uW, vW)
		p.Color = Color3.fromHSV(h0, s0 * rng:NextNumber(0.85, 1.1), v0 * rng:NextNumber(0.8, 1.12))
		p.Material = Enum.Material.Wood
		p:SetAttribute("BarricadePlank", true); p:SetAttribute("HP", B.PlankHP)
		for _, x in ipairs({-1, 1}) do
			local n = Instance.new("Part")
			n.Name = "Nail"; n.Anchored = true; n.CanCollide = false; n.CanQuery = false; n.CanTouch = false; n.CastShadow = false
			n.Size = Vector3.new(0.09, 0.09, 0.03); n.Color = Color3.fromRGB(45,42,40); n.Material = Enum.Material.Metal
			n.CFrame = p.CFrame * CFrame.new(x * (p.Size.X/2 - 0.2), 0, B.Thick/2 + 0.01)
			n.Parent = p
			local n2 = n:Clone(); n2.CFrame = p.CFrame * CFrame.new(x * (p.Size.X/2 - 0.2), 0, -B.Thick/2 - 0.01); n2.Parent = p
		end
		p.Parent = m
	end
	m.Parent = slot.Parent
	return m
end

-- Damage one barricade plank. First hit: it darkens, cracks loose and sags a little (clear damaged state).
-- At 0 HP it splinters away; when no planks are left the barricade is gone.
function D.HurtPlank(p, dmg, push)
	if not p.Parent then return end
	local hp = (p:GetAttribute("HP") or 100) - dmg
	local m = p.Parent
	splinters(p.CFrame, p.Color, (hp <= 0) and 5 or 1, push)
	if hp <= 0 then
		p:Destroy()
		local left = 0
		for _, c in ipairs(m:GetChildren()) do if c:IsA("BasePart") then left += 1 end end
		if left == 0 then m:Destroy() end
		return
	end
	if not p:GetAttribute("Cracked") then
		p:SetAttribute("Cracked", true)
		p.Color = p.Color:Lerp(Color3.fromRGB(30,24,18), 0.35)
		local tilt = CFrame.Angles(0, 0, math.rad((math.random() < 0.5 and -1 or 1) * (3 + math.random() * 4)))
		local shift = CFrame.new(0, -0.04, ((push or Vector3.zero):Dot(p.CFrame.LookVector) >= 0 and 1 or -1) * 0.05)
		local new = p.CFrame * shift * tilt
		for _, n in ipairs(p:GetChildren()) do if n:IsA("BasePart") then n.CFrame = new * p.CFrame:ToObjectSpace(n.CFrame) end end
		p.CFrame = new
	end
	p:SetAttribute("HP", hp)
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

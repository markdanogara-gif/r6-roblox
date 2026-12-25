-- First-person arms: gloved hands and sleeved forearms, shared by the gun, grenades, breach charge, barricades
-- and melee. The shapes are meshes built on each player's own client from the numbers in ArmMeshes (made by
-- tools/meshes/arms.py). If a client can't build meshes, simple rounded parts stand in.
--   local rig = Arms.New(viewmodel)
--   Arms.Pose(rig, 1, "Grip", handCFrame, shoulder) -- every frame, per side (-1 left, 1 right)
-- Poses: Grip (upright grip, finger on the trigger) and Hold (same, closed fist): the grip's middle sits at
-- (0,-.1,.08) of handCFrame. Support: under a handguard, whose underside is at y = 0. Open: palm down, wrist at
-- the origin, fingers along -Z. Press: wrist at the origin, palm pushed towards -Z.
local AssetService = game:GetService("AssetService")
local Data = require(script.Parent:WaitForChild("ArmMeshes"))
local A = {}
A.GLOVE, A.SLEEVE = Color3.fromRGB(168, 130, 82), Color3.fromRGB(58, 47, 39)
local POSES = {"Grip", "Hold", "Support", "Open", "Press"}
local UPPER, FORE = 1.0, 1.05 -- arm lengths in studs; they stretch if a hand has to reach further

local templates = {} -- ["1Grip"] -> MeshPart
A.Ready = false      -- true once every mesh is built

local function dress(p, name, color)
	p.Name = name; p.Color = color; p.Material = color == A.GLOVE and Enum.Material.SmoothPlastic or Enum.Material.Fabric -- fabric is too coarse on fingers
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	return p
end

local digit, BASE = {}, #Data.alphabet
for i = 1, BASE do digit[string.byte(Data.alphabet, i)] = i - 1 end
local function buildMesh(d, mirror)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then error("no mesh memory left") end
	local s, at = d.verts, 1
	local function read()
		local a, b = string.byte(s, at, at + 1)
		at += 2
		return digit[a] * BASE + digit[b]
	end
	local top, ids = BASE * BASE - 1, {}
	for i = 1, #s // 6 do
		local x, y, z = read(), read(), read()
		x = x / top - 0.5
		ids[i] = mesh:AddVertex(Vector3.new((mirror and -x or x) * d.size.X, (y / top - 0.5) * d.size.Y, (z / top - 0.5) * d.size.Z))
	end
	local tint -- a colour for each corner (the bomb): d.pal is hex colours, d.cols says which one each corner has
	if d.cols then
		local pal = {}
		for i = 1, #d.pal, 6 do table.insert(pal, mesh:AddColor(Color3.fromHex(d.pal:sub(i, i + 5)), 1)) end
		tint, s, at = {}, d.cols, 1
		for i = 1, #ids do tint[ids[i]] = pal[read() + 1] end
	end
	s, at = d.tris, 1
	for _ = 1, #s // 6 do
		local a, b, c = ids[read() + 1], ids[read() + 1], ids[read() + 1]
		if mirror then b, c = c, b end
		local face = mesh:AddTriangle(a, b, c)
		if tint then mesh:SetFaceColors(face, {tint[a], tint[b], tint[c]}) end
	end
	local content = Content.fromObject(mesh)
	-- a finished copy takes far less memory than an editable one
	local ok, result, packed = pcall(function() return AssetService:CreateDataModelContentAsync(content) end)
	local small = ok and result == Enum.CreateContentResult.Success
	local part = AssetService:CreateMeshPartAsync(small and packed or content, {
		CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise})
	if small then mesh:Destroy() end
	return part
end
A.BuildMesh = buildMesh -- also builds the menu's Recruit figure (RecruitMesh) and the bomb (BombClient)
task.spawn(function()
	local ok, err = pcall(function()
		for _, side in ipairs({1, -1}) do
			for _, pose in ipairs(POSES) do templates[side .. pose] = dress(buildMesh(Data[pose], side < 0), "Hand", A.GLOVE) end
			templates[side .. "Sleeve"] = dress(buildMesh(Data.Sleeve, side < 0), "Sleeve", A.SLEEVE)
		end
	end)
	if ok then A.Ready = true else warn("Arms: simple arms instead: " .. tostring(err)) end
end)

local function make(key, sleeve)
	if A.Ready then return templates[key]:Clone() end
	local p = Instance.new("Part")
	if sleeve then p.Shape = Enum.PartType.Cylinder end
	return dress(p, sleeve and "Sleeve" or "Hand", sleeve and A.SLEEVE or A.GLOVE)
end

function A.New(parent)
	return {parent = parent, meshes = A.Ready, sides = {}}
end

local function limb(rig, s, key, side, a, b, scale) -- a = the end nearer the hand
	local p = s[key]
	if not p then p = make(side .. "Sleeve", true); p.Parent = rig.parent; s[key] = p end
	local len = (a - b).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, a)
	if rig.meshes then
		p.Size = Vector3.new(Data.Sleeve.size.X * scale, Data.Sleeve.size.Y * scale, len + 0.04)
		p.CFrame = cf
	else
		p.Size = Vector3.new(len + 0.04, 0.24 * scale, 0.24 * scale)
		p.CFrame = cf * CFrame.Angles(0, math.pi / 2, 0)
	end
end

function A.Pose(rig, side, pose, cf, shoulder)
	if rig.meshes ~= A.Ready then -- the meshes finished while this was on screen
		for _, s in pairs(rig.sides) do for _, p in pairs(s) do if typeof(p) == "Instance" then p:Destroy() end end end
		rig.meshes, rig.sides = A.Ready, {}
	end
	local s = rig.sides[side]
	if not s then s = {}; rig.sides[side] = s end
	if s.pose ~= pose then
		if s.hand then s.hand:Destroy() end
		s.hand = make(side .. pose); s.hand.Parent = rig.parent; s.pose = pose
	end
	local d = Data[pose]
	local flip = Vector3.new(side, 1, 1)
	if not rig.meshes then s.hand.Size = d.size * Vector3.new(0.7, 0.7, 0.8) end
	s.hand.CFrame = cf * CFrame.new(d.c * flip)
	-- two-bone arm: wrist to elbow to shoulder, elbow hanging down and out
	local wrist = cf * (d.w * flip)
	local to = shoulder - wrist
	local dist = math.max(to.Magnitude, 0.05)
	local dir = to / dist
	local k = math.max(1, dist * 1.02 / (UPPER + FORE))
	local up, fore = UPPER * k, FORE * k
	local along = math.clamp((dist * dist + fore * fore - up * up) / (2 * dist), -fore, fore)
	local bend = math.sqrt(math.max(0, fore * fore - along * along))
	local cam = workspace.CurrentCamera.CFrame
	local pole = cam:VectorToWorldSpace(Vector3.new(side * 0.6, -1, 0.2))
	pole = pole - dir * pole:Dot(dir)
	pole = pole.Magnitude > 1e-3 and pole.Unit or cam.UpVector
	local elbow = wrist + dir * along + pole * bend
	limb(rig, s, "fore", side, wrist, elbow, 1.12)
	limb(rig, s, "upper", side, elbow, shoulder, 1.2)
end

-- take one arm away (another script is drawing it)
function A.Hide(rig, side)
	local s = rig.sides[side]
	if not s then return end
	for _, p in pairs(s) do if typeof(p) == "Instance" then p:Destroy() end end
	rig.sides[side] = nil
end

-- where the shoulders are, for a view CFrame (world space)
function A.Shoulder(view, side) return view * Vector3.new(side * 0.8, -1.6, 0.6) end

return A

-- First-person arms: gloved hands and sleeved forearms, shared by the gun, grenades, breach charge, barricades
-- and melee. The shapes are textured meshes from Guns/Skin (made by tools/models/hands.py), sleeves in the colours of
-- your side. Until they're ready, or if a client can't build meshes, simple rounded parts stand in.
--   local rig = Arms.New(viewmodel)
--   Arms.Pose(rig, 1, "Grip", handCFrame, shoulder) -- every frame, per side (-1 left, 1 right)
-- Poses: Grip (upright grip, finger on the trigger) and Hold (same, closed fist): the grip's middle sits at
-- (0,-.1,.08) of handCFrame. Support: under a handguard, whose underside is at y = 0. Open: palm down, wrist at
-- the origin, fingers along -Z. Press: wrist at the origin, palm pushed towards -Z.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local Skin = require(script.Parent:WaitForChild("Skin"))
local V = Vector3.new
-- size and middle of each hand and where its wrist is, for a right hand
local Data = {
	Grip = {size = V(0.41, 0.39, 0.81), c = V(0.027, -0.095, 0.157), w = V(0.115, -0.16, 0.4)},
	Hold = {size = V(0.41, 0.39, 0.72), c = V(0.027, -0.095, 0.203), w = V(0.115, -0.16, 0.4)},
	Support = {size = V(0.51, 0.52, 0.62), c = V(0.011, -0.02, 0.132), w = V(0.14, -0.15, 0.28)},
	Open = {size = V(0.42, 0.21, 0.86), c = V(-0.06, 0, -0.225), w = V(0, 0, 0.04)},
	Press = {size = V(0.42, 0.7, 0.38), c = V(-0.059, 0.242, 0.014), w = V(0, 0, 0.04)},
	Sleeve = {size = V(0.34, 0.3, 1)},
}
local ALPHABET = "#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[^_`abcdefghijklmnopqrstuvwxyz{|}~"
local A = {}
A.GLOVE, A.SLEEVE = Color3.fromRGB(168, 130, 82), Color3.fromRGB(58, 47, 39)
local THICK = 1.18 -- how much thicker the sleeves are than they were modelled
local UPPER, FORE = 1.0, 1.05 -- arm lengths in studs; they stretch if a hand has to reach further


local function dress(p, name, color)
	p.Name = name; p.Color = color; p.Material = color == A.GLOVE and Enum.Material.SmoothPlastic or Enum.Material.Fabric -- fabric is too coarse on fingers
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	return p
end

local digit, BASE = {}, #ALPHABET
for i = 1, BASE do digit[string.byte(ALPHABET, i)] = i - 1 end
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
A.BuildMesh = buildMesh -- for the bomb (BombClient)

local function sleeveSkin()
	return Players.LocalPlayer:GetAttribute("TestSide") == "Defense" and "SleeveDefense" or "SleeveAttack"
end
local function ready() -- which set to draw with: the sleeve's name, or nil while they're still the simple ones
	local name = sleeveSkin()
	return Skin.Get("Hands") and Skin.Get(name) and name or nil
end
if game:GetService("RunService"):IsClient() then ready() end -- start building them

local function make(rig, key, side, sleeve)
	if rig.skin then
		local set = Skin.Get(sleeve and rig.skin or "Hands", true)
		local e = set[(side < 0 and not sleeve) and "L" .. key or key]
		local p = e.part:Clone(); p.CastShadow = false
		return p, e
	end
	local p = Instance.new("Part")
	if sleeve then p.Shape = Enum.PartType.Cylinder end
	return dress(p, sleeve and "Sleeve" or "Hand", sleeve and A.SLEEVE or A.GLOVE)
end

function A.New(parent)
	return {parent = parent, skin = ready(), sides = {}}
end

local function limb(rig, s, key, side, a, b, scale) -- a = the end nearer the hand
	local p = s[key]
	if not p then p = make(rig, "Sleeve", side, true); p.Parent = rig.parent; s[key] = p end
	local len = (a - b).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, a)
	if rig.skin then
		p.Size = Vector3.new(Data.Sleeve.size.X * scale, Data.Sleeve.size.Y * scale, len + 0.04)
		p.CFrame = cf
	else
		p.Size = Vector3.new(len + 0.04, 0.24 * scale, 0.24 * scale)
		p.CFrame = cf * CFrame.Angles(0, math.pi / 2, 0)
	end
end

function A.Pose(rig, side, pose, cf, shoulder)
	local skin = ready()
	if rig.skin ~= skin then -- the meshes finished, or you changed sides, while this was on screen
		for _, s in pairs(rig.sides) do for _, p in pairs(s) do if typeof(p) == "Instance" then p:Destroy() end end end
		rig.skin, rig.sides = skin, {}
	end
	local s = rig.sides[side]
	if not s then s = {}; rig.sides[side] = s end
	if s.pose ~= pose then
		if s.hand then s.hand:Destroy() end
		s.hand, s.mesh = make(rig, pose, side); s.hand.Parent = rig.parent; s.pose = pose
	end
	local d = Data[pose]
	local flip = Vector3.new(side, 1, 1)
	if not rig.skin then s.hand.Size = d.size * Vector3.new(0.7, 0.7, 0.8) end
	s.hand.CFrame = cf * CFrame.new(s.mesh and s.mesh.c or d.c * flip)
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
	limb(rig, s, "fore", side, wrist, elbow, 1.12 * THICK)
	limb(rig, s, "upper", side, elbow, shoulder, 1.2 * THICK)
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

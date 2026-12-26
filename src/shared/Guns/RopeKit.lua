-- What somebody on a rope wears: a loop on the front of the belt, a snap link through it and the descender the rope runs through.
-- Drawn on the operator's hips (OperatorClient), and the rope everyone sees ends there. Client only.
--   local k = RopeKit.New(parent); RopeKit.Place(k, pelvis CFrame, up) -> where the rope comes out (up = towards the hook); RopeKit.Remove(k)
local K = {}
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
K.BELT = V(0, 0.10, -0.33) -- the front of the belt, from the hips
local STEEL, ALLOY, WEB = Color3.fromRGB(150, 153, 158), Color3.fromRGB(196, 92, 40), Color3.fromRGB(38, 40, 36)
local LIST = {} -- {shape, size, CFrame from the belt (rope goes up), colour, material}
local function add(...) table.insert(LIST, {...}) end
add("Block", V(0.17, 0.12, 0.035), CF(0, -0.02, 0.02), WEB, "Fabric")       -- the loop stitched to the belt
add("Block", V(0.09, 0.035, 0.13), CF(0, 0.045, -0.035), WEB, "Fabric")
add("Block", V(0.09, 0.12, 0.03), CF(0, -0.005, -0.09), WEB, "Fabric")
do -- the snap link: a rounded D of round bar
	local ring = {V(-0.05, 0.02, 0), V(0.05, 0.02, 0), V(0.085, 0.07, 0), V(0.075, 0.22, 0), V(0.04, 0.27, 0), V(-0.04, 0.27, 0), V(-0.075, 0.22, 0), V(-0.085, 0.07, 0)}
	for i, a in ipairs(ring) do
		local b = ring[i % #ring + 1]
		add("Cylinder", V((b - a).Magnitude + 0.02, 0.034, 0.034), CF(0, 0, -0.07) * CFrame.lookAt((a + b) / 2, b) * ANG(0, math.pi / 2, 0), STEEL, "Metal")
	end
	add("Cylinder", V(0.09, 0.055, 0.055), CF(0.08, 0.145, -0.07) * ANG(0, 0, math.pi / 2), STEEL, "Metal") -- its screw gate
end
add("Block", V(0.02, 0.27, 0.12), CF(-0.045, 0.38, -0.07), ALLOY, "Metal")  -- the descender: two cheeks, a wheel between them, a lever
add("Block", V(0.02, 0.27, 0.12), CF(0.045, 0.38, -0.07), ALLOY, "Metal")
add("Cylinder", V(0.07, 0.11, 0.11), CF(0, 0.42, -0.07), STEEL, "Metal")
add("Cylinder", V(0.13, 0.045, 0.045), CF(0, 0.29, -0.07), STEEL, "Metal")
add("Block", V(0.03, 0.19, 0.04), CF(0.075, 0.35, -0.12) * ANG(0.45, 0, 0), WEB, "SmoothPlastic")
local OUT = V(0, 0.5, -0.07)

function K.New(parent)
	local k = {model = Instance.new("Model"), parts = {}}
	k.model.Name = "RopeKit"
	for _, e in ipairs(LIST) do
		local p = Instance.new("Part")
		p.Shape = Enum.PartType[e[1]]; p.Size = e[2]; p.Color = e[4]; p.Material = Enum.Material[e[5]]
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = k.model
		table.insert(k.parts, p)
	end
	k.model.Parent = parent
	return k
end
function K.Place(k, pelvis, hook)
	local at = pelvis * K.BELT
	local up = hook - at
	up = up.Magnitude > 0.1 and up.Unit or pelvis.UpVector
	local out = pelvis.LookVector -- pulled tight, everything hangs in line with the rope, its flat side to the belly
	out = out - up * out:Dot(up)
	out = out.Magnitude > 0.05 and out.Unit or pelvis.RightVector:Cross(up)
	local cf = CFrame.fromMatrix(at, up:Cross(-out), up, -out)
	for i, p in ipairs(k.parts) do p.CFrame = cf * LIST[i][3] end
	return cf * OUT
end
function K.Remove(k) k.model:Destroy() end
return K

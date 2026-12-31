-- What weapon attachments (Guns/Attachments) do on screen every frame:
--   the reticle: kept on the point the bullets go to, and only seen through the glass
--   lasers: a dot where the beam lands, yours and everyone else's, and a faint beam on other people's
--   GunMove (player attribute): how much faster the grip in your hands lets you walk, read by FPControls
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Guns = RS:WaitForChild("Guns")
local Attach = require(Guns:WaitForChild("Models")).Attach
local Look = require(RS:WaitForChild("Interface"))
local Skin = require(Guns:WaitForChild("Skin"))
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local V = Vector3.new

-- ===== the reticle =====
local lastVm, glass, aimFrame
local function restyle() -- the colour, shape, size and strength they've chosen
	local item = glass and glass:GetAttribute("Sight")
	if aimFrame and item then
		Attach.DrawMark(aimFrame, item, {colour = Look.Colour("SightColour"), shape = Look.Pick("SightShape")[2], size = Look.Get("SightSize") / 100, clear = 1 - Look.Get("SightOpacity") / 100})
	end
end
Look.Changed({"SightColour", "SightShape", "SightSize", "SightOpacity"}, restyle)
local function findReticle(vm)
	lastVm = vm
	glass = vm:FindFirstChild("AtReticle")
	local g = glass and glass:FindFirstChild("Reticle")
	aimFrame = g and g:FindFirstChild("Aim")
	restyle()
end
local function onGlass(eye, dir) -- where a line from the eye crosses the glass, in its own sideways and up; nil if it doesn't
	local o, d = glass.CFrame:PointToObjectSpace(eye), glass.CFrame:VectorToObjectSpace(dir)
	if d.Z > -0.2 or o.Z <= 0 then return nil end
	local p = o + d * (-o.Z / d.Z)
	return Vector2.new(p.X, p.Y)
end
local function reticle(vm)
	if vm ~= lastVm or glass and not glass.Parent then findReticle(vm) end
	if not aimFrame then return end
	local eye, half = cam.CFrame.Position, glass.Size / 2
	local aim = onGlass(eye, cam.CFrame.LookVector)      -- the aim point: bullets leave along the middle of the view
	local far = onGlass(eye, glass.CFrame.LookVector)    -- a real sight's dot: far off along the barrel, so it slides off the glass when you aren't behind it
	local p = far
	if aim then
		local off = math.max(math.abs(aim.X) / half.X, math.abs(aim.Y) / half.Y)
		local k = math.clamp((1 - off) / 0.35, 0, 1) -- looking through the middle of the glass: the aim point
		p = far and far:Lerp(aim, k) or k > 0 and aim or nil
	end
	local seen = p ~= nil and (if glass:GetAttribute("Round") then p.Magnitude < half.X * 0.97 else math.abs(p.X) < half.X and math.abs(p.Y) < half.Y)
	aimFrame.Visible = seen
	if seen then aimFrame.Position = UDim2.fromScale(0.5 + p.X / glass.Size.X, 0.5 - p.Y / glass.Size.Y) end
end

-- ===== lasers =====
local folder = Instance.new("Folder"); folder.Name = "Lasers"; folder.Parent = workspace
local RANGE, SEEN, MOST = 200, 120, 6 -- how far a beam reaches, how close someone has to be for theirs to be drawn, and how many of them at once
local OUT = CFrame.new(-0.024, 0, -0.17) -- the emitter, from the middle of the box
local BEAM = Color3.fromRGB(255, 36, 28)
local spare, used = {}, {} -- {dot, beam}
local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
local function bit(shape, clear)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Shape = shape; p.Material = Enum.Material.Neon; p.Color = BEAM; p.Transparency = clear; p.Parent = folder
	return p
end
local function light(who) -- the pair of parts for one gun, kept while its laser is on
	local l = used[who]
	if l then return l end
	l = table.remove(spare) or {dot = bit(Enum.PartType.Cylinder, 0), beam = bit(Enum.PartType.Block, 0.9)}
	used[who] = l
	return l
end
local function off(who)
	local l = used[who]
	if not l then return end
	used[who] = nil
	l.dot.CFrame = CFrame.new(0, -5000, 0); l.beam.CFrame = l.dot.CFrame
	table.insert(spare, l)
end
local function shine(who, from, dir, skip, beam)
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(from, dir * RANGE, params)
	local l = light(who)
	local col = Look.Colour("LaserColour", BEAM, who)
	if l.dot.Color ~= col then l.dot.Color = col; l.beam.Color = col end
	if hit then
		local far = (hit.Position - cam.CFrame.Position).Magnitude
		local d = math.clamp(0.035 + far * 0.0016, 0.04, 0.2) * (cam.FieldOfView / 70) * Look.Get("LaserSize") / 100
		l.dot.Size = V(0.008, d, d)
		l.dot.CFrame = CFrame.lookAt(hit.Position + hit.Normal * 0.01, hit.Position + hit.Normal) * CFrame.Angles(0, math.rad(90), 0)
	else l.dot.CFrame = CFrame.new(0, -5000, 0) end
	if beam then
		local len = math.min(hit and hit.Distance or RANGE, 14) -- it fades into the air
		l.beam.Size = V(0.012, 0.012, len); l.beam.CFrame = CFrame.lookAt(from, from + dir) * CFrame.new(0, 0, -len / 2)
	else l.beam.CFrame = CFrame.new(0, -5000, 0) end
end
local function heldGun(p)
	local tool = p.Character and p.Character:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("GunId")
end
local function mine(vm)
	local box = vm and vm:FindFirstChild("AtLaser")
	if not box then off(plr); return end
	local from = (box.CFrame * OUT).Position
	params.FilterDescendantsInstances = {plr.Character, cam, folder}
	-- it's zeroed on the aim point; swung away (sprinting, reloading) it points where the gun does
	local eye, look = cam.CFrame.Position, cam.CFrame.LookVector
	local gun = box.CFrame.LookVector
	local target = workspace:Raycast(eye, look * RANGE, params)
	local dir = ((target and target.Position or eye + look * RANGE) - from).Unit
	local k = math.clamp((gun:Dot(look) - 0.95) / 0.04, 0, 1)
	shine(plr, from, gun:Lerp(dir, k).Unit, {plr.Character, cam, folder}, false)
end
local function others()
	local n, eye = 0, cam.CFrame.Position
	for _, p in ipairs(Players:GetPlayers()) do
		if p == plr then continue end
		local gun = heldGun(p)
		local kit = gun and Attach.Kit(p, gun)
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local at = kit and kit.Under == "Laser" and n < MOST and root and (root.Position - eye).Magnitude < SEEN and _G.OperatorMuzzle and _G.OperatorMuzzle(p.Character)
		if at then n += 1; shine(p, at.Position - at.UpVector * 0.08, at.LookVector, {p.Character, folder, workspace:FindFirstChild("Operators")}, true)
		else off(p) end
	end
end
Players.PlayerRemoving:Connect(off)

local tick, move = 0, 1
RunService:BindToRenderStep("Attachments", Enum.RenderPriority.Camera.Value + 6, function(dt) -- after GunClient has placed the gun
	cam = workspace.CurrentCamera
	local vm = cam:FindFirstChild("GunViewmodel")
	if vm then reticle(vm) else lastVm, glass, aimFrame = nil, nil, nil end
	mine(vm)
	tick += dt
	if tick < 1 / 30 then return end
	tick = 0
	others()
	local gun = heldGun(plr)
	local now = gun and Attach.Kit(plr, gun) and Attach.Config(plr, gun).Move or 1
	if now ~= move then move = now; plr:SetAttribute("GunMove", now) end
end)

task.delay(1, function() Skin.Get("Attach") end) -- after the gun and hands have been asked for

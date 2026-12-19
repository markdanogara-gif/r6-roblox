-- Grenade: hold X to pull the pin and hold it (cooking: it goes off 5 s after X was pressed),
-- release X to throw. Right-click while holding puts the pin back (cancel).
-- While held, an arc preview shows the flight path, bounces and where it ends up when the fuse runs out.
-- The server (MechanicsServer) owns the fuse and the explosion; values below mirror it.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local G = require(RS:WaitForChild("Guns"):WaitForChild("Grenade"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local FUSE, SPEED, LIFT, SPAWN = 5.0, 55, 8, 1.6     -- keep in step with MechanicsServer
local BOUNCE, SLIDE = 0.4, 0.85                       -- restitution / tangential keep per bounce (approx.)
local BLAST = 3

local holding, t0, stowed, throwT
local hands, handParts, nade, nadeList
local preview = Instance.new("Folder"); preview.Name = "GrenadeArc"
local dots, marks = {}, {}
local ring

local function newPart(size, color, shape, parent)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Size = size; p.Color = color; p.Material = Enum.Material.Neon
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
for i = 1, 70 do dots[i] = newPart(Vector3.new(0.12, 0.12, 0.12), Color3.fromRGB(255, 255, 255), Enum.PartType.Ball, preview); dots[i].Transparency = 0.25 end
for i = 1, 5 do marks[i] = newPart(Vector3.new(0.28, 0.28, 0.28), Color3.fromRGB(255, 190, 60), Enum.PartType.Ball, preview) end
ring = newPart(Vector3.new(0.05, BLAST * 2, BLAST * 2), Color3.fromRGB(255, 70, 50), Enum.PartType.Cylinder, preview)
ring.Transparency = 0.6
local HIDE = CFrame.new(0, -1e4, 0)

-- ===== FP hands (same style as the reinforce hands) =====
local function makeHands()
	local m = Instance.new("Model"); m.Name = "GrenadeHands"
	local list = {}
	for _, side in ipairs({-1, 1}) do
		for _, d in ipairs({{"Sleeve", Vector3.new(0.22, 0.22, 1.1), Color3.fromRGB(52, 58, 64), Vector3.new(0, 0, 0.55)},
			{"Glove", Vector3.new(0.26, 0.1, 0.32), Color3.fromRGB(28, 30, 32), Vector3.new(0, 0, -0.3)}}) do
			local p = newPart(d[2], d[3], nil, m); p.Material = Enum.Material.Fabric
			table.insert(list, {p, side, d[4]})
		end
	end
	return m, list
end

local function myHum() local c = plr.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function reEquip()
	local t = stowed; stowed = nil
	if not t then return end
	task.delay(0.3, function()
		local hum, char = myHum(), plr.Character
		if holding or not hum or hum.Health <= 0 or t.Parent ~= plr.Backpack or char:FindFirstChildOfClass("Tool") then return end
		hum:EquipTool(t)
	end)
end
local function clear(keepHandsFor)
	holding = false
	preview.Parent = nil
	if nade then nade:Destroy(); nade = nil end
	if hands then
		local h = hands
		if keepHandsFor then task.delay(keepHandsFor, function() h:Destroy(); if hands == h then hands = nil end end)
		else h:Destroy(); hands = nil end
	end
	reEquip()
end

local function start()
	local hum = myHum()
	if holding or not hum or hum.Health <= 0 or _G.MechMenuOpen then return end
	if plr:GetAttribute("HUD_Gadget") == 0 then return end
	if throwT and os.clock() - throwT < 0.55 then return end -- server cooldown
	holding, t0, throwT = true, os.clock(), nil
	remotes:WaitForChild("Grenade"):FireServer("Cook")
	local tool = plr.Character:FindFirstChildOfClass("Tool")
	if tool then stowed = tool; hum:UnequipTools() end
	if hands then hands:Destroy() end
	hands, handParts = makeHands(); hands.Parent = cam
	nade, nadeList = G.Build(true); nade.Parent = hands
	preview.Parent = cam
end

local function throw()
	if not holding then return end
	remotes.Grenade:FireServer("Throw", cam.CFrame.Position, cam.CFrame.LookVector)
	throwT = os.clock()
	if nade then nade:Destroy(); nade = nil end
	clear(0.3)
end

local function cancel()
	if not holding then return end
	remotes.Grenade:FireServer("Cancel")
	clear()
end

UIS.InputBegan:Connect(function(i, gp)
	if gp then return end
	if i.KeyCode == Enum.KeyCode.X then start()
	elseif i.UserInputType == Enum.UserInputType.MouseButton2 and holding then cancel() end
end)
UIS.InputEnded:Connect(function(i)
	if i.KeyCode == Enum.KeyCode.X then throw() end
end)
plr.CharacterAdded:Connect(function(char)
	if holding then clear() end
	stowed = nil
	char.ChildAdded:Connect(function(c)
		-- switching to a gun (1/2/3) while holding puts the grenade away
		if holding and c:IsA("Tool") then stowed = nil; cancel() end
	end)
end)
if plr.Character then
	plr.Character.ChildAdded:Connect(function(c) if holding and c:IsA("Tool") then stowed = nil; cancel() end end)
end

-- ===== arc preview: same launch as the server, stepped with gravity, bouncing off solid surfaces =====
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local function simulate(timeLeft)
	params.FilterDescendantsInstances = {plr.Character, cam}
	local dir = cam.CFrame.LookVector
	local p = cam.CFrame.Position + dir * SPAWN
	local v = dir * SPEED + Vector3.new(0, LIFT, 0)
	local gv = Vector3.new(0, -workspace.Gravity, 0)
	local dt, t = 1 / 60, 0
	local pts, bounces, normal = {}, {}, Vector3.yAxis
	local step = 0
	while t < timeLeft and t < 4 do
		local nv = v + gv * dt
		local delta = (v + nv) * 0.5 * dt
		local hit = delta.Magnitude > 1e-4 and workspace:Spherecast(p, G.RADIUS, delta, params)
		if hit then
			normal = hit.Normal
			p = p + delta.Unit * hit.Distance + normal * 0.01
			local vn = normal * nv:Dot(normal)
			local vt = nv - vn
			if vn.Magnitude > 4 then
				v = vt * SLIDE - vn * BOUNCE
				if #bounces < #marks then table.insert(bounces, p) end
			else
				v = vt * 0.9 -- rolling / sliding along the surface
				if v.Magnitude < 0.6 then break end
			end
		else
			p = p + delta; v = nv
		end
		t += dt; step += 1
		if step % 3 == 0 then table.insert(pts, p) end
	end
	return pts, bounces, p, normal
end

RunService.RenderStepped:Connect(function()
	if not hands or not handParts then return end
	local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	local now = os.clock()
	local L, R
	if holding then
		local held = now - t0
		if held >= FUSE then clear(); return end -- it went off in the hand (server explodes it)
		local up = ease(held / 0.3)
		L = Vector3.new(-0.55, -2.0, -1.2):Lerp(Vector3.new(-0.45, -0.75, -1.6), up)  -- left hand points at the target
		R = Vector3.new(0.6, -2.0, -1.0):Lerp(Vector3.new(0.55, -0.45, -1.05), up)  -- right hand cocked back
		-- arc
		local pts, bounces, land, n = simulate(FUSE - held)
		for i, d in ipairs(dots) do d.CFrame = pts[i] and CFrame.new(pts[i]) or HIDE end
		for i, m in ipairs(marks) do m.CFrame = bounces[i] and CFrame.new(bounces[i]) or HIDE end
		ring.CFrame = CFrame.new(land, land + n) * CFrame.Angles(0, math.rad(90), 0)
		-- the fuse speeds up the pulse as it runs down
		ring.Transparency = 0.45 + 0.25 * math.sin(held * (4 + held * 3))
	else
		local k = ease(((now - (throwT or now)) / 0.25))
		L = Vector3.new(-0.45, -0.75, -1.6):Lerp(Vector3.new(-0.6, -1.6, -1.1), k)
		R = Vector3.new(0.55, -0.45, -1.05):Lerp(Vector3.new(0.2, -0.5, -2.0), k) -- follow-through
	end
	for _, e in ipairs(handParts) do
		local p, side, off = e[1], e[2], e[3]
		local pitch = side > 0 and math.rad(20) or math.rad(5)
		p.CFrame = cam.CFrame * CFrame.new(side < 0 and L or R) * CFrame.Angles(pitch, side * math.rad(-10), 0) * CFrame.new(off)
	end
	if nade and nadeList then
		G.Place(nadeList, cam.CFrame * CFrame.new(R + Vector3.new(0, 0.12, -0.6)) * CFrame.Angles(0, math.rad(-20), 0))
		for _, e in ipairs(nadeList) do
			if e[1].Name:sub(1, 4) == "Ring" then e[1].Transparency = (now - t0 > 0.15) and 1 or 0 end -- pin pulled
		end
	end
end)

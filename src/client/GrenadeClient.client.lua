-- Grenades + flashbangs (keys from Binds: Grenade = X, Flash = middle mouse).
-- Hold the key to take it out, release to throw; Aim (right-click) while holding puts it away.
-- Frag: the pin comes out when you press, so it's cooking - it goes off 3.5 s later wherever it is,
-- and the crosshair blinks faster as the fuse runs down (GunClient reads the CookStart attribute).
-- Flashbang: same throw, but the fuse only starts when it leaves your hand (no cooking).
-- While held, a solid white line shows the flight path with its bounces up to where it goes off.
-- The server (MechanicsServer) owns fuse, flight and explosion; both use the shared Grenade.Step.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local G = require(RS:WaitForChild("Guns"):WaitForChild("Grenade"))
local Binds = require(RS:WaitForChild("Binds"))
local remotes = RS:WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

local FUSE = G.FUSE
local KINDS = {Frag = {bind = "Grenade", attr = "HUD_Gadget", cook = true}, Flash = {bind = "Flash", attr = "HUD_Special", cook = false}}

local holding, kind, t0, stowed, throwT
local hands, handParts, nade, nadeList
local preview = Instance.new("Folder"); preview.Name = "GrenadeArc"
local segs = {}
local function newPart(size, color, shape, parent)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Size = size; p.Color = color; p.Material = Enum.Material.Neon
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
for i = 1, 120 do segs[i] = newPart(Vector3.new(0.05, 0.05, 1), Color3.new(1, 1, 1), nil, preview) end
local endDot = newPart(Vector3.new(0.22, 0.22, 0.22), Color3.new(1, 1, 1), Enum.PartType.Ball, preview)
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
	plr:SetAttribute("CookStart", nil)
	preview.Parent = nil
	if nade then nade:Destroy(); nade = nil end
	if hands then
		local h = hands
		if keepHandsFor then task.delay(keepHandsFor, function() h:Destroy(); if hands == h then hands = nil end end)
		else h:Destroy(); hands = nil end
	end
	reEquip()
end

local function start(k)
	local hum = myHum()
	if holding or not hum or hum.Health <= 0 or _G.MechMenuOpen then return end
	if plr:GetAttribute(KINDS[k].attr) == 0 then return end
	if throwT and os.clock() - throwT < 0.35 then return end
	holding, kind, t0, throwT = true, k, os.clock(), nil
	remotes:WaitForChild("Grenade"):FireServer("Cook", k)
	if KINDS[k].cook then plr:SetAttribute("CookStart", t0) end
	local tool = plr.Character:FindFirstChildOfClass("Tool")
	if tool then stowed = tool; hum:UnequipTools() end
	if hands then hands:Destroy() end
	hands, handParts = makeHands(); hands.Parent = cam
	nade, nadeList = G.Build(true, k); nade.Parent = hands
	preview.Parent = cam
end

local function throw()
	if not holding then return end
	remotes.Grenade:FireServer("Throw", cam.CFrame.Position, cam.CFrame.LookVector, kind)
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
	if Binds.is(i, "Grenade") then start("Frag")
	elseif Binds.is(i, "Flash") then start("Flash")
	elseif holding and Binds.is(i, "Aim") then cancel() end
end)
UIS.InputEnded:Connect(function(i)
	if holding and Binds.is(i, KINDS[kind].bind) then throw() end
end)
local function hookChar(char)
	char.ChildAdded:Connect(function(c)
		-- switching to a weapon while holding puts the grenade away
		if holding and c:IsA("Tool") then stowed = nil; cancel() end
	end)
end
plr.CharacterAdded:Connect(function(char)
	if holding then clear() end
	stowed = nil
	hookChar(char)
end)
if plr.Character then hookChar(plr.Character) end

-- ===== arc preview: the same steps the server flies the grenade with =====
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local function simulate(timeLeft)
	params.FilterDescendantsInstances = {plr.Character, cam}
	local p, v = G.Launch(cam.CFrame.Position, cam.CFrame.LookVector)
	local pts, t, step = {p}, 0, 0
	while t < timeLeft do
		local bounced
		p, v = G.Step(p, v, params)
		t += G.DT; step += 1
		if step % 2 == 0 and #pts <= #segs then table.insert(pts, p) end
		if v == Vector3.zero then break end
	end
	table.insert(pts, p)
	return pts
end

RunService.RenderStepped:Connect(function()
	if not hands or not handParts then return end
	local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	local now = os.clock()
	local L, R
	if holding then
		local held = now - t0
		if KINDS[kind].cook and held >= FUSE then clear(); return end -- went off in the hand (server explodes it)
		local up = ease(held / 0.3)
		L = Vector3.new(-0.55, -2.0, -1.2):Lerp(Vector3.new(-0.45, -0.75, -1.6), up)  -- left hand points at the target
		R = Vector3.new(0.6, -2.0, -1.0):Lerp(Vector3.new(0.55, -0.45, -1.05), up)  -- right hand cocked back
		local pts = simulate(KINDS[kind].cook and (FUSE - held) or FUSE)
		for i, sg in ipairs(segs) do
			local a, b = pts[i], pts[i + 1]
			if a and b and (b - a).Magnitude > 1e-3 then
				local len = (b - a).Magnitude
				sg.Size = Vector3.new(0.05, 0.05, len + 0.03)
				sg.CFrame = CFrame.lookAt((a + b) / 2, b)
			else
				sg.CFrame = HIDE
			end
		end
		endDot.CFrame = CFrame.new(pts[#pts])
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
		G.Place(nadeList, cam.CFrame * CFrame.new(R + Vector3.new(0.2, -0.05, -0.55)) * CFrame.Angles(0, math.rad(-20), 0))
		for _, e in ipairs(nadeList) do
			if e[1].Name:sub(1, 4) == "Ring" then e[1].Transparency = (now - t0 > 0.15) and 1 or 0 end -- pin pulled
		end
	end
end)

-- ===== flashbang effect: white-out if you can see it go off =====
local flashGui = Instance.new("ScreenGui"); flashGui.Name = "FlashEffect"; flashGui.IgnoreGuiInset = true
flashGui.DisplayOrder = 40; flashGui.ResetOnSpawn = false; flashGui.Parent = plr:WaitForChild("PlayerGui")
local white = Instance.new("Frame"); white.Size = UDim2.fromScale(1, 1); white.BackgroundColor3 = Color3.new(1, 1, 1)
white.BackgroundTransparency = 1; white.BorderSizePixel = 0; white.Parent = flashGui
remotes:WaitForChild("FlashBang").OnClientEvent:Connect(function(pos)
	local from = cam.CFrame.Position
	local to = pos - from
	local d = to.Magnitude
	if d > 60 then return end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = {plr.Character, cam}; rp.RespectCanCollide = true
	local hit = workspace:Raycast(from, to * 0.98, rp)
	if hit then return end -- behind cover
	local facing = cam.CFrame.LookVector:Dot(to.Unit)
	local k = math.clamp(1 - d / 60, 0, 1) * (facing > 0.4 and 1 or (facing > -0.2 and 0.5 or 0.2))
	if k < 0.05 then return end
	white.BackgroundTransparency = 1 - math.min(1, k * 1.6)
	TweenService:Create(white, TweenInfo.new(0.8 + 3.5 * k, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {BackgroundTransparency = 1}):Play()
end)

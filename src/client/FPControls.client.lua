-- First person controls for the test range.
-- M: free / lock the cursor. Q / E: lean (toggle). V: melee. C: crouch (toggle). Ctrl: prone (toggle).
-- Movement: walk normally; hold W and tap Shift to sprint (stays on until you let go of W);
-- hold Alt to slow walk.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local remotes = RS:WaitForChild("MechRemotes")
local Binds = require(RS:WaitForChild("Binds"))
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
-- First person holds the mouse in the middle, and can go on holding it after a menu frees it. So the full-screen menus
-- (MainMenu, TestMenu) stand the camera back instead, from the very first frame, and first person starts as they close.
local menuView
local minZoom, maxZoom = plr.CameraMinZoomDistance, plr.CameraMaxZoomDistance
local function setMenuView(on)
	if on == menuView then return end
	menuView = on
	if on then
		plr.CameraMode = Enum.CameraMode.Classic
		plr.CameraMaxZoomDistance = 10; plr.CameraMinZoomDistance = 10
	else
		plr.CameraMinZoomDistance = minZoom; plr.CameraMaxZoomDistance = maxZoom
		plr.CameraMode = Enum.CameraMode.LockFirstPerson
	end
end
setMenuView(true)

-- HUD
local gui = Instance.new("ScreenGui"); gui.Name = "MechHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.Parent = plr:WaitForChild("PlayerGui")
local function frame(size, pos, color)
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5,0.5); f.Size = size; f.Position = pos
	f.BackgroundColor3 = color or Color3.new(1,1,1); f.BorderSizePixel = 0; f.Parent = gui; return f
end
local cross = {}
for _, d in ipairs({{0,-9,2,8},{0,9,2,8},{-9,0,8,2},{9,0,8,2}}) do
	table.insert(cross, frame(UDim2.fromOffset(d[3], d[4]), UDim2.new(0.5, d[1], 0.5, d[2])))
end
table.insert(cross, frame(UDim2.fromOffset(2,2), UDim2.fromScale(0.5,0.5)))
local hit = {}
for _, r in ipairs({45, -45}) do
	local f = frame(UDim2.fromOffset(16,2), UDim2.fromScale(0.5,0.5), Color3.fromRGB(255,255,255)); f.Rotation = r; f.Visible = false
	table.insert(hit, f)
end
local function text(pos, anchor, align, size)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = anchor; t.Position = pos
	t.Size = size; t.Font = Enum.Font.GothamMedium; t.TextSize = 16; t.TextColor3 = Color3.fromRGB(240,235,225)
	t.TextStrokeTransparency = 0.5; t.TextXAlignment = align; t.Parent = gui; return t
end
local ammo = text(UDim2.new(1,-24,1,-24), Vector2.new(1,1), Enum.TextXAlignment.Right, UDim2.fromOffset(240,28)); ammo.TextSize = 24; ammo.Text = ""
local help = text(UDim2.new(0,24,1,-24), Vector2.new(0,1), Enum.TextXAlignment.Left, UDim2.fromOffset(700,40))
help.TextSize = 14; help.TextYAlignment = Enum.TextYAlignment.Bottom
local function helpText()
	local L = Binds.label
	help.Text = string.format("%s fire · %s reload · %s/%s lean · %s crouch · %s prone · %s melee · %s, %s and %s gadgets (hold %s to set up) · %s cameras / drones · %s throw a drone · hold %s at an outside wall to rappel · %s inspect · %s/%s or wheel: weapons · %s ping · %s settings · W + tap %s sprint · hold %s slow walk · %s cursor",
		L("Fire"), L("Reload"), L("LeanLeft"), L("LeanRight"), L("Crouch"), L("Prone"), L("Melee"), L("Grenade"), L("Flash"), L("Breach"), L("Fire"),
		L("Drone"), L("DroneThrow"), L("Vault"), L("Inspect"), L("Primary"), L("Secondary"), L("Ping"), L("Settings"), L("Sprint"), L("SlowWalk"), L("Cursor"))
end
helpText()
plr.AttributeChanged:Connect(function(a) if a:sub(1, 5) == "Bind_" then helpText() end end)
local status = text(UDim2.new(0.5,0,0,16), Vector2.new(0.5,0), Enum.TextXAlignment.Center, UDim2.fromOffset(400,24))

local function refreshAmmo() ammo.Text = plr:GetAttribute("AmmoText") or "" end
plr:GetAttributeChangedSignal("AmmoText"):Connect(refreshAmmo)

remotes.Hit.OnClientEvent:Connect(function(head)
	for _, f in ipairs(hit) do f.Visible = true; f.BackgroundColor3 = head and Color3.fromRGB(255,80,60) or Color3.new(1,1,1) end
	task.delay(0.12, function() for _, f in ipairs(hit) do f.Visible = false end end)
end)

-- cursor toggle
local free = false
local lean = 0
local LEAN_DIST = 1.2   -- how far the view slides when leaning (studs)
local LEAN_SPEED = 12   -- higher = snappier (12 = over in about 0.22 s, as in Mark's Siege clip)
local VIEW_ROLL, GUN_ROLL = math.rad(7), math.rad(11) -- the whole view tilts this far, and the gun this much further (same clip)
local stance = "Stand"
-- ===== movement speeds =====
-- Walk and sprint are studs/s and can be tuned live in the Settings menu (P -> Dev tuning), which sets the
-- player attributes WalkSpeed / SprintSpeed; the numbers here are the defaults. The rest multiply walk speed.
local MOVE = {
	Walk = 12,      -- normal walking speed (studs/s); Roblox default was 16, Mark found that too fast
	Sprint = 18,    -- W + tap Shift
	Slow = 0.5,     -- hold Alt
	Crouch = 0.55,
	Prone = 0.25,
}
local function setting(name, default) local v = plr:GetAttribute(name); return (type(v) == "number") and v or default end
local sprinting = false
-- Eye height above the floor. Everyone's head sits at the same heights (MechanicsServer STANCE, Guns/Operator), so with the
-- view level the crosshair is on the heads of whoever is in the same stance.
local EYE = {Stand = 4.7, Crouch = 2.65, Prone = 1.25}
_G.MechStance = function() return stance end
local function updateStatus()
	local s = {}
	if free then table.insert(s, "CURSOR FREE (M to lock)") end
	-- (no lean / sprint / stance text: Mark asked for those messages to go; stance is on the HUD)
	status.Text = table.concat(s, "   ")
	for _, f in ipairs(cross) do f.Visible = false end -- GunClient draws the crosshair
end
updateStatus()

-- ===== stance headroom + leg guard (barricades are solid slats now) =====
-- The character's collision is its real body parts: R15 limbs don't collide, the root (HumanoidRootPart),
-- LowerTorso, UpperTorso and Head do, and they all ride on the root, which the server lowers by the stance's
-- HipHeight drop. So crouched / prone you fit through any hole as tall as your lowered body (doorway
-- barricade: the bottom gap plus enough bottom slats shot away), and you can't get up under what's left.
local STANCE_DROP = {Stand = 0, Crouch = 1.0, Prone = 1.2} -- mirror of MechanicsServer STANCE[*].drop
local MIN_HIP = 0.6                                        -- and its MIN_HIP
local TOP = {Stand = 5.3, Crouch = 3.3, Prone = 2}          -- top of the head above the floor
local RANK = {Prone = 0, Crouch = 1, Stand = 2}
local roomParams = OverlapParams.new()
roomParams.FilterType = Enum.RaycastFilterType.Exclude; roomParams.RespectCanCollide = true
-- is there room for the body in stance `target` right here? (only checked when getting up)
local function roomFor(target)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or RANK[target] <= RANK[stance] then return true end
	local base = hum:GetAttribute("BaseHipHeight") or hum.HipHeight
	local hip = math.max(MIN_HIP, base - STANCE_DROP[target])
	local floorY = root.Position.Y - root.Size.Y / 2 - hum.HipHeight
	local y0 = floorY + hip + 0.1                           -- just above the root's bottom in that stance
	local y1 = floorY + TOP[target]
	if y1 <= y0 then return true end
	roomParams.FilterDescendantsInstances = {char, cam}
	local cf = CFrame.new(root.Position.X, (y0 + y1) / 2, root.Position.Z) * root.CFrame.Rotation
	local size = Vector3.new(root.Size.X * 0.9, y1 - y0, root.Size.Z * 0.9)
	return #workspace:GetPartBoundsInBox(cf, size, roomParams) == 0
end

-- R15 legs don't collide, so the Humanoid would step up onto a low slat remnant (knee / waist high) as if it
-- were a stair. The LegGuard is an invisible box from just above the floor up to the root, welded to the
-- root, in collision group "LegGuard", which collides with barricade slats ONLY (MechanicsServer sets the
-- groups): never with floors, grenades or default raycasts. Client-side only: this client simulates its own
-- character, so that's all the physics needs.
local function setupBody(char)
	local hum = char:WaitForChild("Humanoid", 10)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root then return end
	local g = Instance.new("Part")
	g.Name = "LegGuard"; g.Transparency = 1; g.CanTouch = false; g.CastShadow = false; g.Massless = true
	g.CollisionGroup = "LegGuard"
	local w = Instance.new("Weld"); w.Part0 = root; w.Part1 = g; w.Parent = g
	local function fit()
		local h = hum.HipHeight - 0.25 -- from 0.25 above the floor up to the root's bottom
		if h < 0.2 then g.Parent = nil; return end -- R6 (HipHeight 0): its legs collide themselves
		g.Size = Vector3.new(root.Size.X + 0.1, h, root.Size.Z + 0.1)
		w.C0 = CFrame.new(0, -root.Size.Y / 2 - h / 2, 0)
		g.Parent = char
	end
	fit()
	hum:GetPropertyChangedSignal("HipHeight"):Connect(fit)
	-- The Humanoid keeps the Head non-colliding, so standing you'd slip your head through a hole that only
	-- fits your torso. HeadGuard: an invisible head-sized box welded to the Head (follows the crouch / prone
	-- pose), same "LegGuard" group, so it collides with barricade slats only.
	local head = char:WaitForChild("Head", 10)
	if head then
		local hg = Instance.new("Part")
		hg.Name = "HeadGuard"; hg.Transparency = 1; hg.CanTouch = false; hg.CanQuery = false; hg.CastShadow = false
		hg.Massless = true; hg.CollisionGroup = "LegGuard"; hg.Size = head.Size + Vector3.new(0.05, 0.05, 0.05)
		hg.CFrame = head.CFrame
		local hw = Instance.new("Weld"); hw.Part0 = head; hw.Part1 = hg; hw.Parent = hg
		hg.Parent = char
	end
end
plr.CharacterAdded:Connect(setupBody)
if plr.Character then task.spawn(setupBody, plr.Character) end

-- Remove prompt on a barricade: builder's side only. The intact slats hide it from the far side (line of
-- sight), but through a shot-out hole you'd see it, so hide it locally on the far side (the server checks too).
local removePrompts = {}
local function trackPrompt(d) if d:IsA("ProximityPrompt") and d.Name == "BarricadeRemovePrompt" then removePrompts[d] = true end end
for _, d in ipairs(workspace:GetDescendants()) do trackPrompt(d) end
workspace.DescendantAdded:Connect(trackPrompt)
task.spawn(function()
	while true do
		task.wait(0.2)
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		for pr in pairs(removePrompts) do
			local m = pr:IsDescendantOf(workspace) and pr:FindFirstAncestorOfClass("Model")
			if not m then removePrompts[pr] = nil
			elseif root then
				local top, bottom, tW = m:GetAttribute("Top"), m:GetAttribute("Bottom"), m:GetAttribute("T")
				if top and bottom and tW then
					local ok = (root.Position - (top + bottom) / 2):Dot(tW) > 0
					if pr.Enabled ~= ok then pr.Enabled = ok end
				end
			end
		end
	end
end)

UIS.InputBegan:Connect(function(input, gp)
	local k = input.KeyCode
	if Binds.is(input, "Cursor") and not gp and not _G.CamsOpen then
		free = not free; updateStatus(); return
	end
	if gp then return end
	if Binds.is(input, "Ping") then
		local rp = RaycastParams.new(); rp.FilterDescendantsInstances = {plr.Character, cam, _G.CamsOpen and workspace:FindFirstChild("Gadgets") or nil}; rp.FilterType = Enum.RaycastFilterType.Exclude -- (not the drone you look out of)
		local res = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 400, rp)
		if res then remotes:WaitForChild("Ping"):FireServer(res.Position) end
		return
	end
	if _G.CamsOpen or _G.GadgetBusy then return end -- watching a camera / setting something up
	if _G.Rappelling and (Binds.is(input, "Sprint") or Binds.is(input, "Crouch") or Binds.is(input, "Prone")) then return end -- RappelClient's
	if Binds.is(input, "Sprint") then
		-- Siege-style: tap Shift while holding W. Sprinting from a crouch stands you up; not from prone.
		if UIS:IsKeyDown(Enum.KeyCode.W) and stance ~= "Prone" and roomFor("Stand") then
			if stance == "Crouch" then stance = "Stand"; plr:SetAttribute("Stance", stance); remotes:WaitForChild("Stance"):FireServer(stance) end
			sprinting = true
			if lean ~= 0 then lean = 0; remotes.Lean:FireServer(0) end -- sprinting cancels the lean at once
			updateStatus()
		end
		return
	end
	if Binds.is(input, "Crouch") or Binds.is(input, "Prone") then
		sprinting = false
		local want = Binds.is(input, "Crouch") and "Crouch" or "Prone"
		local new = (stance == want) and "Stand" or want
		if not roomFor(new) then return end -- under a barricade remnant / low ceiling: no room to get up
		stance = new
		if stance == "Prone" and lean ~= 0 then lean = 0; remotes.Lean:FireServer(0) end -- no leaning while prone
		plr:SetAttribute("Stance", stance) -- HUD updates instantly; the server sets the same value
		remotes:WaitForChild("Stance"):FireServer(stance); updateStatus(); return
	end
	local isL, isR = Binds.is(input, "LeanLeft"), Binds.is(input, "LeanRight")
	if stance == "Prone" and (isL or isR) then return end
	if sprinting and (isL or isR) then return end -- no leaning while sprinting
	-- grenade / flashbang live in GrenadeClient: hold to take out, release to throw
	if isL then lean = (lean == -1) and 0 or -1; updateStatus(); remotes.Lean:FireServer(lean)
	elseif isR then lean = (lean == 1) and 0 or 1; updateStatus(); remotes.Lean:FireServer(lean)
	end -- (melee is in MeleeClient)
end)

-- in locked first person Roblox itself holds the mouse in the middle; only a visible Modal button lets it go
local unlock = Instance.new("TextButton"); unlock.Name = "FreeMouse"; unlock.Modal = true; unlock.Text = ""; unlock.BackgroundTransparency = 1
unlock.Size = UDim2.fromOffset(1, 1); unlock.Selectable = false; unlock.Visible = false; unlock.Parent = gui
-- ===== how the view moves between stances =====
-- Down to a crouch is one smooth dip. Going prone takes longer and has weight: you drop to a knee, tip forward onto your
-- hands and land; getting up is a push and then a rise. nod / tip / push are the view's pitch, tilt and slide forward on the way.
local function ss(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local MOVES = {
	crouch = {time = 0.3, path = ss, nod = 1.2, tip = 0, push = 0, land = 0.5},
	down = {time = 0.62, path = function(u) return 0.35 * ss(u / 0.55) + 0.65 * ss((u - 0.28) / 0.72) end, nod = 5, tip = 2.5, push = 0.45, land = 1.5},
	up = {time = 0.7, path = function(u) return 0.4 * ss(u / 0.55) + 0.6 * ss((u - 0.3) / 0.7) end, nod = 3, tip = -2, push = 0.25, land = 0.3},
}
local view = {y = EYE.Stand, from = EYE.Stand, to = EYE.Stand, stance = "Stand", u = 1, time = 0.3, move = MOVES.crouch, nod = 0, tip = 0, push = 0, b = 0, bv = 0}
local function viewStep(dt)
	if view.stance ~= stance then
		local a, b = view.stance, stance
		view.move = b == "Prone" and MOVES.down or a == "Prone" and MOVES.up or MOVES.crouch
		view.from, view.to = view.y, EYE[b]
		-- turned round half way, or between crouched and prone: less far to go, so quicker
		view.time = view.move.time * math.clamp(math.abs(view.to - view.from) / (view.move == MOVES.crouch and 2.05 or 3.45), 0.55, 1)
		view.u, view.landed, view.stance = 0, false, b
	end
	local m = view.move
	view.u = math.min(1, view.u + dt / view.time)
	view.y = view.from + (view.to - view.from) * m.path(view.u)
	if view.u > 0.86 and not view.landed then view.landed = true; view.bv = -m.land end
	for _ = 1, 2 do -- a short springy settle when the weight lands
		view.bv += (-300 * view.b - 20 * view.bv) * dt / 2; view.b += view.bv * dt / 2
	end
	local s = math.sin(math.pi * view.u)
	local k = 1 - math.exp(-22 * dt)
	view.nod += (-math.rad(m.nod) * s - view.nod) * k
	view.tip += (math.rad(m.tip) * s - view.tip) * k
	view.push += (m.push * s - view.push) * k
end
-- how high the camera would be over the floor without any offset. While a stance changes the body drops at its own pace, so
-- it's measured then; the rest of the time it's known (stairs and kerbs would make a measured one jump).
local measureUntil = 0
local function restHeight(char, hum, root)
	local r15 = hum.RigType == Enum.HumanoidRigType.R15
	local head = not r15 and 1.5 or hum.AutomaticScalingEnabled == false and 2 or 1.5 + (root.Size.Y - 2) / 2 -- as in Roblox's camera script
	local rest = hum.HipHeight + root.Size.Y / 2 + (r15 and 0 or 2)
	if os.clock() < measureUntil and not _G.Rappelling and not plr:GetAttribute("Vaulting") then
		local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.RespectCanCollide = true; p.FilterDescendantsInstances = {char, cam}
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -6, 0), p)
		local h = hit and root.Position.Y - hit.Position.Y
		if h and h > rest - 1.6 and h < rest + 1.6 then rest = h end
	end
	return rest + head
end
plr:GetAttributeChangedSignal("Stance"):Connect(function() measureUntil = os.clock() + 0.9 end)

-- a value that sets off gently, moves fast and settles without overshooting (critically damped spring)
local function glide(s, to, w, dt)
	local d = s.x - to
	local t = (s.v + w * d) * dt
	local e = math.exp(-w * dt)
	s.v = (s.v - w * t) * e; s.x = to + (d + t) * e
	return s.x
end
local slide, tilt = {x = 0, v = 0}, {x = 0, v = 0} -- the lean: sideways in studs, and over (-1 right to 1 left)

RunService:BindToRenderStep("MechCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local loose = (free or _G.MechMenuOpen) and not _G.CamsOpen and true or false
	if unlock.Visible ~= loose then unlock.Visible = loose end
	setMenuView(_G.TestMenuOpen == true)
	if loose then
		UIS.MouseBehavior = Enum.MouseBehavior.Default; UIS.MouseIconEnabled = true
	else
		UIS.MouseBehavior = Enum.MouseBehavior.LockCenter; UIS.MouseIconEnabled = false
	end
	dt = math.min(dt, 0.1)
	local speed = setting("LeanSpeed", LEAN_SPEED)
	local LEAN_DIST = setting("LeanDist", LEAN_DIST)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	-- Siege-style lean: the view slides sideways and tilts, stopping short of walls so you can't see through them
	local want = lean * LEAN_DIST
	local head = char and char:FindFirstChild("Head")
	local off = slide.x
	if lean ~= 0 and head then
		local rp = RaycastParams.new(); rp.FilterDescendantsInstances = {char, cam}; rp.FilterType = Enum.RaycastFilterType.Exclude
		local side = cam.CFrame.RightVector * lean
		local hit = workspace:Raycast(cam.CFrame.Position - side * off * lean, side * (LEAN_DIST + 0.35), rp)
		if hit then want = lean * math.max(0, (hit.Position - (cam.CFrame.Position - side * off * lean)).Magnitude - 0.35) end
	end
	off = glide(slide, want, speed * 1.75, dt)
	glide(tilt, -lean, speed * 1.9, dt)
	viewStep(dt)
	-- walk speed: sprint ends when W is released or you slow walk
	-- right-click during a sprint drops you to walking speed; GunClient brings the sights up at the slower post-sprint rate
	if sprinting and (not UIS:IsKeyDown(Enum.KeyCode.W) or Binds.down("SlowWalk") or Binds.down("Aim")) then sprinting = false; updateStatus() end
	if hum then
		local walk = setting("WalkSpeed", MOVE.Walk)
		local want = walk * ((stance == "Crouch" and MOVE.Crouch) or (stance == "Prone" and MOVE.Prone) or 1)
		if sprinting then want = setting("SprintSpeed", MOVE.Sprint)
		elseif Binds.down("SlowWalk") and not free then want *= MOVE.Slow end
		if _G.MechSlow then want = math.min(want, walk) * _G.MechSlow; sprinting = false end -- in barbed wire
		if plr:GetAttribute("MatchBusy") or _G.CamsOpen or _G.GadgetBusy then want = 0; sprinting = false end -- planting / disabling the defuser
		if math.abs(hum.WalkSpeed - want) > 0.01 then hum.WalkSpeed = want end
		-- footsteps follow how fast you're actually moving: Roblox's step loop is tuned for 16 studs/s
		-- at PlaybackSpeed 1.85, so scale its rate by speed and make slow movement quieter
		local root = char:FindFirstChild("HumanoidRootPart")
		local run = root and root:FindFirstChild("Running")
		if run and run:IsA("Sound") then
			local v = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
			run.PlaybackSpeed = math.clamp(1.85 * v / 16, 0.6, 2.4)
			run.Volume = math.clamp(0.15 + 0.5 * v / 16, 0.1, 0.65)
		end
		local land = root and root:FindFirstChild("Landing")
		if land and land:IsA("Sound") then
			local v = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
			land.Volume = math.clamp(0.2 + 0.6 * v / 16, 0.2, 0.9)
		end
	end
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root then
		local push = view.push
		if push > 0.02 then -- not into a wall
			local rp = RaycastParams.new(); rp.FilterDescendantsInstances = {char, cam}; rp.FilterType = Enum.RaycastFilterType.Exclude
			local hit = workspace:Raycast(cam.CFrame.Position, root.CFrame.LookVector * 1.2, rp)
			if hit then push = math.clamp(hit.Distance - 0.6, 0, push) end
		end
		local y = view.y + view.b - restHeight(char, hum, root)
		hum.CameraOffset = Vector3.new(off, y - (_G.GadgetKneel or 0), -push) -- (GadgetClient: bending down to set up a shield)
	end
	-- how much further than the view the gun tilts (GunClient, GadgetClient, MeleeClient; radians, right lean negative)
	_G.MechLeanRoll = tilt.x * GUN_ROLL
	-- the gun dips and tips with the body while you go down or get up (GunClient)
	_G.MechBodySway = CFrame.new(0, -math.abs(view.nod) * 2.2 + view.b * 0.5, 0) * CFrame.Angles(view.nod * 1.6, 0, view.tip * 2)
end)
-- The tilt goes on last, once recoil has turned the view, so it never pulls your aim sideways. Roblox's camera drops it again
-- every frame; the nod is added and taken away, so your aim ends up where it was.
local nodded = 0
RunService:BindToRenderStep("MechTilt", Enum.RenderPriority.Camera.Value + 4, function()
	local nod = view.nod
	if math.abs(nod) < 1e-4 then nod = 0 end
	local d = nod - nodded; nodded = nod
	if _G.CamsOpen or _G.Rappelling or _G.TestMenuOpen then return end -- (RappelClient turns the view itself)
	local r = tilt.x * VIEW_ROLL + view.tip
	if d ~= 0 or math.abs(r) > 1e-4 then cam.CFrame = cam.CFrame * CFrame.Angles(d, 0, 0) * CFrame.Angles(0, 0, r) end
end)

_G.StandUp = function() -- on your feet, if there's room (RappelClient)
	if stance == "Stand" then return true end
	if not roomFor("Stand") then return false end
	stance = "Stand"; plr:SetAttribute("Stance", stance); remotes:WaitForChild("Stance"):FireServer(stance)
	return true
end
_G.MechCursorFree = function() return free or _G.MechMenuOpen == true end
_G.MechSprinting = function() return sprinting end

-- no jumping
local function noJump(char)
	stance = "Stand"; sprinting = false; plr:SetAttribute("Stance", "Stand"); updateStatus()
	local h = char:WaitForChild("Humanoid")
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
end
plr.CharacterAdded:Connect(noJump)
if plr.Character then noJump(plr.Character) end

-- ===== REINFORCE HANDS + "(2 left)" text =====
local PPS = game:GetService("ProximityPromptService")
local function leftText(pr)
	if pr.Name == "ReinforcePrompt" then
		local n = plr:GetAttribute("ReinforcementsLeft") or 0
		pr.ActionText = (n < 0) and "Reinforce (unlimited)" or plr:GetAttribute("MatchRole") == "Attack" and "Defenders only" or ("Reinforce (" .. n .. " left)")
	end
end
PPS.PromptShown:Connect(leftText)
plr:GetAttributeChangedSignal("ReinforcementsLeft"):Connect(function()
	for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("ProximityPrompt") then leftText(d) end end
end)

local hands
local Arms = require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("Arms"))
local handRig
-- an open hand pushing on what's in front, its palm where the old glove's middle was
local function pressHand(side, pos)
	Arms.Pose(handRig, side, "Press", cam.CFrame * CFrame.new(pos + Vector3.new(0, -0.25, -0.35)) * CFrame.Angles(0, side * math.rad(-10), side * math.rad(-8)),
		Arms.Shoulder(cam.CFrame, side))
end
local holdT0, holdDur, handMode, stapler
PPS.PromptButtonHoldBegan:Connect(function(pr)
	local bar = pr.Name == "BarricadePrompt"
	if not bar and (pr.Name ~= "ReinforcePrompt" or (plr:GetAttribute("ReinforcementsLeft") or 0) == 0) then return end
	if hands then hands:Destroy() end
	hands = Instance.new("Model"); hands.Name = "ReinforceHands"; hands.Parent = cam
	handRig = Arms.New(hands)
	handMode = bar and "Barricade" or "Reinforce"
	stapler = nil
	if bar then -- placeholder staple gun: dark body, grip and orange nose
		stapler = {}
		local function sp(n, size, color, off)
			local p = Instance.new("Part"); p.Name = n; p.Size = size; p.Color = color; p.Anchored = true
			p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Material = Enum.Material.SmoothPlastic
			p.Parent = hands; table.insert(stapler, {p, off}); return p
		end
		sp("StapleBody", Vector3.new(0.18, 0.22, 0.62), Color3.fromRGB(40,40,44), CFrame.new(0, 0.12, -0.25))
		sp("StapleGrip", Vector3.new(0.14, 0.34, 0.16), Color3.fromRGB(30,30,32), CFrame.new(0, -0.08, -0.05) * CFrame.Angles(math.rad(-15), 0, 0))
		sp("StapleNose", Vector3.new(0.2, 0.08, 0.12), Color3.fromRGB(230,120,30), CFrame.new(0, 0.04, -0.58))
	end
	holdT0, holdDur = os.clock(), pr.HoldDuration
end)
local function dropHands()
	if hands then local h = hands; hands = nil; task.delay(0.25, function() h:Destroy() end) end
end
PPS.PromptButtonHoldEnded:Connect(function() dropHands() end)
PPS.PromptTriggered:Connect(function(pr) if pr.Name == "ReinforcePrompt" or pr.Name == "BarricadePrompt" then dropHands() end end)
RunService.RenderStepped:Connect(function()
	if not hands or not handRig then return end
	local k = math.clamp((os.clock() - holdT0) / holdDur, 0, 1)
	local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	if handMode == "Barricade" then
		-- same timeline (seconds) as Destruction D.BARRICADE_TIME (timed to the trimmed BarricadeBuild clip):
		-- roll up 0-0.25, pull down to 0.55, then the right hand brings up the staple gun and fires once per
		-- 4 staples: top-left, top-right, bottom-left, bottom-right
		local el = k * holdDur
		local STAPLES = {0.63, 0.99, 1.22, 1.56}
		local lift = ease(el / 0.25)
		local down = ease((el - 0.25) / 0.3)
		local y = -2.0 + 2.5 * lift - 2.0 * down
		local L = Vector3.new(-0.6, y, -1.6)
		local R = Vector3.new(0.6, y, -1.6)
		local st = ease((el - 0.4) / 0.2)
		local corners = {Vector3.new(-0.7, 0.3, -1.7), Vector3.new(0.7, 0.3, -1.7), Vector3.new(-0.7, -0.9, -1.7), Vector3.new(0.7, -0.9, -1.7)}
		local i = 1
		for j, t in ipairs(STAPLES) do if el >= t then i = j end end
		local since = el - STAPLES[i]
		local aim = corners[i]
		if el < STAPLES[1] then aim = corners[1]
		elseif i < #STAPLES then -- move to the next segment, arriving just before its hit
			local gap = STAPLES[i + 1] - STAPLES[i]
			aim = corners[i]:Lerp(corners[i + 1], ease((since - gap * 0.35) / (gap * 0.5)))
		end
		local kick = (since >= 0 and since < 0.1) and (1 - since / 0.1) * 0.1 or 0 -- recoil on each staple
		R = R:Lerp(aim + Vector3.new(0, 0, kick), st)
		L = L:Lerp(Vector3.new(-0.55, -1.2, -1.4), st) -- left hand steadies the slats
		pressHand(-1, L)
		if st > 0.5 then -- fist round the staple gun's grip
			Arms.Pose(handRig, 1, "Hold", cam.CFrame * CFrame.new(R) * CFrame.new(0, -0.08, -0.05) * CFrame.Angles(math.rad(-15), 0, 0)
				* CFrame.new(0, 0.1, -0.08), Arms.Shoulder(cam.CFrame, 1))
		else pressHand(1, R) end
		if stapler then
			for _, e in ipairs(stapler) do
				e[1].Transparency = (st > 0.05) and 0 or 1
				e[1].CFrame = cam.CFrame * CFrame.new(R) * e[2]
			end
		end
		return
	end
	-- same timeline (seconds) as the plate (see Destruction.Pose):
	-- 0-0.3 hands come up gripping the folded plate's sides; 0.3-1.2 carry it in (gentle sway);
	-- 1.2-1.6 press it to the wall; 1.6-2.6 lift as it extends; 2.6-3.6 work the jack;
	-- 3.6-4.6 right hand pushes the lever up
	local T = k * holdDur
	local sway = math.sin(T * 7) * 0.04 * (1 - ease((T - 1.2) / 0.4))
	local grab = ease(T / 0.3)
	local L = Vector3.new(-0.8, -2.2, -1.3):Lerp(Vector3.new(-0.85, -0.95 + sway, -1.45), grab)
	local R = Vector3.new(0.8, -2.2, -1.3):Lerp(Vector3.new(0.85, -0.95 + sway, -1.45), grab)
	local press = ease((T - 1.2) / 0.4)
	L = L:Lerp(Vector3.new(-0.75, -0.9, -1.85), press); R = R:Lerp(Vector3.new(0.75, -0.9, -1.85), press)
	local up = ease((T - 1.6) / 1.0)
	L = L:Lerp(Vector3.new(-0.5, -0.4, -1.8), up); R = R:Lerp(Vector3.new(0.5, -0.4, -1.8), up)
	local mid = ease((T - 2.6) / 0.3)
	local crank = math.sin(math.clamp(T - 2.9, 0, 0.7) * 18) * 0.06
	L = L:Lerp(Vector3.new(-0.35, -0.35, -1.75), mid); R = R:Lerp(Vector3.new(0.6, -0.3 + crank, -1.75), mid)
	local lever = ease((T - 3.6) / 1.0)
	local th = math.rad(20 + 70 * lever)
	R = R:Lerp(Vector3.new(0.25 + math.cos(th) * 0.9, -0.3 + math.sin(th) * 0.9, -1.75), ease((T - 3.4) / 0.3))
	pressHand(-1, L)
	if T > 3.5 then -- fist round the lever
		Arms.Pose(handRig, 1, "Hold", cam.CFrame * CFrame.new(R + Vector3.new(0, 0, -0.35)) * CFrame.Angles(0, 0, th - math.pi / 2)
			* CFrame.new(0, 0.1, -0.08), Arms.Shoulder(cam.CFrame, 1))
	else pressHand(1, R) end
end)
-- ===== VAULT =====
-- Space vaults over anything in front of you whose top is MIN_H..MAX_H above your feet: low cover, half walls,
-- window sills (through the window), blasted holes, or climbs onto a deep ledge. It only needs CLEAR_MIN studs of
-- space above the top, so low openings work: the body goes through low and the path dips to fit.
-- Walls are hollow once they've been cut and a hole's edge is ragged, so the top is felt out at several depths and
-- across the body's width, and if straight ahead is too tight it tries a little to each side.
-- Window glass in the way is smashed (server checks + breaks it via MechRemotes.VaultBreak). Barricades block.
-- Jumping stays disabled; Space does nothing when there's nothing to vault.
local CAS = game:GetService("ContextActionService")
local MIN_H, MAX_H = 0.8, 4.2     -- obstacle top above your feet
local LIP_H = 0.3                 -- the same for an opening too low to walk through upright
local REACH = 2.6                 -- how close the obstacle has to be
local CLEAR_MIN = 2.8             -- free space needed above the top (a window opening is 3.2)
local vaulting = false

local function rayParams(char, extra) -- solid things only
	local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.RespectCanCollide = true
	local list = {char, cam}
	for _, e in ipairs(extra or {}) do table.insert(list, e) end
	p.FilterDescendantsInstances = list; return p
end

local function vaultFrom(root, start, fwd, feetY, rootOff, glass, params) -- start: where the body lines up, maybe a step to the side
	local function at(xz, y) return Vector3.new(xz.X, y, xz.Z) end
	local right = fwd:Cross(Vector3.yAxis)
	-- front face: knee height, then waist height (low lips / overhangs)
	local front
	for _, hgt in ipairs({0.6, 1.2, 0.35, 0.15}) do
		local r = workspace:Raycast(at(start, feetY + hgt), fwd * (REACH + 1), params)
		if r and math.abs(r.Normal.Y) <= 0.5 then front = r; break end
	end
	if not front then return end
	local hitDist = (at(front.Position, 0) - at(start, 0)).Magnitude
	if hitDist > REACH + 1 then return end
	-- the top of the obstacle and the head of the opening over it, across the body's width and the wall's thickness
	local function feel(y)
		local lo, hi = -math.huge, math.huge
		for _, d in ipairs({0.05, 0.3, 0.55, 0.8}) do
			for _, side in ipairs({0, -0.45, 0.45}) do
				local q = at(front.Position + fwd * d + right * side, feetY + y + 0.3)
				local down = workspace:Raycast(q, Vector3.new(0, -(y + 0.3), 0), params)
				local up = workspace:Raycast(q, Vector3.new(0, 8, 0), params)
				if down then lo = math.max(lo, down.Position.Y) end
				if up then hi = math.min(hi, up.Position.Y) end
			end
		end
		return lo, math.min(hi - lo, 8)
	end
	-- lowest place you can see through that's big enough (a bullet hole under a window isn't)
	local topY, clear
	for y = LIP_H, MAX_H + 0.3, 0.15 do
		if not workspace:Raycast(at(start, feetY + y), fwd * (hitDist + 0.8), params) then
			local lo, room = feel(y)
			local h = lo - feetY
			if room >= CLEAR_MIN and h <= MAX_H and h >= (room < 5 and LIP_H or MIN_H) then topY, clear = lo, room; break end
		end
	end
	if not topY then return end
	-- depth: step along the top until it drops away for good (a cut wall is hollow in the middle)
	local depth, gap = 0.15, 0
	for d = 0.3, 4, 0.25 do
		local q = front.Position + fwd * d
		if workspace:Raycast(at(q, topY + 0.3), Vector3.new(0, -0.9, 0), params) then depth, gap = d + 0.1, 0
		else gap += 0.25; if gap >= 0.75 then break end end
	end
	-- body path: a crouched-size box carried over the top must fit; tucked in tighter for a ragged hole
	local fits = false
	for _, b in ipairs({{1.4, 3.2, 0.15}, {1.2, 2.7, 0.25}, {1, 2.4, 0.35}}) do
		local boxH = math.min(clear - b[3] - 0.1, b[2])
		local boxCF = CFrame.lookAt(Vector3.zero, fwd) + at(start, topY + b[3] + boxH / 2)
		if not workspace:Blockcast(boxCF, Vector3.new(b[1], boxH, 1.0), fwd * (hitDist + math.min(depth, 3) + 1.3), params) then fits = true; break end
	end
	if not fits then return end
	local landXZ, landY
	if depth > 3 then
		-- deep: climb onto it
		landXZ = front.Position + fwd * 1.4
		landY = topY
	else
		landXZ = front.Position + fwd * (depth + 1.3)
		local g = workspace:Raycast(Vector3.new(landXZ.X, topY + 1, landXZ.Z), Vector3.new(0, -(topY + 10 - feetY), 0), params)
		if not g then return end
		landY = g.Position.Y
		if landY < feetY - 6 then return end
		-- room to stand where you land
		if workspace:Raycast(Vector3.new(landXZ.X, landY + 0.2, landXZ.Z), Vector3.new(0, 4.8, 0), params) then return end
	end
	-- the root rides as high as the gap allows: normal height over low cover, dipped for a window
	local peakY = topY + math.clamp(clear - 2.2, 0.8, rootOff + 0.35)
	local A = root.Position
	local B = at(front.Position - fwd * 0.4, math.max(peakY, math.min(A.Y, topY + clear - 1)))
	local C = at(front.Position + fwd * math.min(depth, 1.4) + fwd * 0.2, peakY + 0.1)
	local Dp = at(landXZ, landY + rootOff)
	-- glass actually in the way of the body
	local smash = {}
	for _, g in ipairs(glass) do
		local l = g.CFrame:PointToObjectSpace(at(front.Position + fwd * 0.3, peakY))
		local hs = g.Size / 2 + Vector3.new(1, 1, 1)
		if math.abs(l.X) <= hs.X and math.abs(l.Y) <= hs.Y and math.abs(l.Z) <= hs.Z then table.insert(smash, g) end
	end
	return {A, B, C, Dp}, fwd, smash, clear
end

local function findVault(char, root)
	local fwd = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	if fwd.Magnitude < 0.1 then return end
	fwd = fwd.Unit
	-- glass nearby is ignored by every test (it gets smashed on the way through)
	local glass = {}
	for _, g in ipairs(workspace:GetPartBoundsInRadius(root.Position, REACH + 6)) do
		if g:GetAttribute("Glass") then table.insert(glass, g) end
	end
	local params = rayParams(char, glass)
	local down = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
	if not down then return end
	local feetY = down.Position.Y
	for _, side in ipairs({0, 0.5, -0.5, 1, -1}) do
		local step = fwd:Cross(Vector3.yAxis) * side
		if side == 0 or not workspace:Raycast(root.Position, step * 1.3, params) then
			local pts, f, smash, clear = vaultFrom(root, root.Position + step, fwd, feetY, root.Position.Y - feetY, glass, params)
			if pts then return pts, f, smash, clear end
		end
	end
end

local function doVault()
	if vaulting or stance == "Prone" or _G.CamsOpen or _G.GadgetBusy or _G.Rappelling then return end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or root.Anchored or plr:GetAttribute("MatchBusy") then return end
	local pts, fwd, smash, clear = findVault(char, root)
	if not pts then return end
	vaulting = true
	plr:SetAttribute("Vaulting", true)
	for _, g in ipairs(smash) do remotes:WaitForChild("VaultBreak"):FireServer(g, fwd) end
	local rot = CFrame.lookAt(Vector3.zero, fwd)
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	-- the body doesn't collide with the map while it follows the path (collision group "Vaulting", made by
	-- MechanicsServer), so window frames / sills can't shove it about
	local groups = {}
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then groups[p] = p.CollisionGroup; p.CollisionGroup = "Vaulting" end
	end
	local low = clear < 4.5 -- through a window: a touch slower and lower
	local segs = {{pts[1], pts[2], low and 0.22 or 0.2}, {pts[2], pts[3], low and 0.22 or 0.18}, {pts[3], pts[4], low and 0.2 or 0.17}}
	for _, sg in ipairs(segs) do
		local t0 = os.clock()
		while true do
			local a = math.clamp((os.clock() - t0) / sg[3], 0, 1)
			local e = a * a * (3 - 2 * a)
			if not root.Parent then break end
			root.CFrame = CFrame.new(sg[1]:Lerp(sg[2], e)) * rot
			root.AssemblyLinearVelocity = Vector3.zero
			if a >= 1 then break end
			RunService.RenderStepped:Wait()
		end
	end
	for p, g in pairs(groups) do if p.Parent then p.CollisionGroup = g end end
	root.AssemblyLinearVelocity = fwd * 4
	hum:ChangeState(Enum.HumanoidStateType.Running)
	plr:SetAttribute("Vaulting", nil)
	vaulting = false
end

local function bindVault()
	CAS:UnbindAction("MechVault")
	local k = Binds.keyCode("Vault") or Enum.KeyCode.Space
	CAS:BindActionAtPriority("MechVault", function(_, state)
		local down = state == Enum.UserInputState.Begin
		if down and _G.CamsOpen then if _G.DroneHop then _G.DroneHop() end -- driving a drone (also while you hang on a rope)
		elseif not (_G.RappelKey and _G.RappelKey(down)) and down then task.spawn(doVault) end -- on a rope, or holding to hook on
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, k)
end
bindVault()
plr:GetAttributeChangedSignal("Bind_Vault"):Connect(bindVault)

plr.CharacterAdded:Connect(function() lean = 0 -- respawn
	slide.x, slide.v, tilt.x, tilt.v = 0, 0, 0, 0
	view.y, view.from, view.to, view.stance, view.u = EYE.Stand, EYE.Stand, EYE.Stand, "Stand", 1
	_G.MechLeanRoll = 0; updateStatus() end)

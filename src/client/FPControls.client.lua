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
-- Our menus handle focus directly. Roblox's virtual cursor also turns RT into clicks.
do
	local pad = game:GetService("GamepadService")
	local function hideCursor()
		if pad.GamepadCursorEnabled then pad:DisableGamepadCursor() end
	end
	pad:GetPropertyChangedSignal("GamepadCursorEnabled"):Connect(hideCursor)
	hideCursor()
end
local Loadouts = require(RS:WaitForChild("Loadouts"))
local BodyMotion = require(RS:WaitForChild("Guns"):WaitForChild("BodyMotion"))
local body = BodyMotion.new()
local Gait = require(RS.Guns:WaitForChild("Gait")) -- your steps: the gun and the boots go by it
local vault = require(RS.Guns:WaitForChild("VaultMotion")).new()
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
	local f = frame(UDim2.fromOffset(16,2), UDim2.fromScale(0.5,0.5), Color3.fromRGB(226,32,36)); f.Rotation = r; f.Visible = false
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
	if Binds.usingPad() then
		help.Text = string.format("%s fire · %s aim · %s/%s lean while aiming · tap %s crouch / hold prone · %s vault · hold %s settings",
			L("Fire"), L("Aim"), L("LeanLeft"), L("LeanRight"), L("Crouch"), L("Vault"), L("Settings"))
		return
	end
	help.Text = string.format("%s fire · %s reload · %s/%s lean · %s crouch · %s prone · %s melee · %s, %s and %s gadgets (hold %s to set up) · %s cameras / drones · %s throw a drone · hold %s at an outside wall to rappel · %s inspect · %s/%s or wheel: weapons · %s ping · %s settings · W + tap %s sprint · hold %s slow walk · %s cursor",
		L("Fire"), L("Reload"), L("LeanLeft"), L("LeanRight"), L("Crouch"), L("Prone"), L("Melee"), L("Grenade"), L("Flash"), L("Breach"), L("Fire"),
		L("Drone"), L("DroneThrow"), L("Vault"), L("Inspect"), L("Primary"), L("Secondary"), L("Ping"), L("Settings"), L("Sprint"), L("SlowWalk"), L("Cursor"))
end
helpText()
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(helpText)
plr.AttributeChanged:Connect(function(a) if a:sub(1, 5) == "Bind_" or a:sub(1, 4) == "Pad_" then helpText() end end)
local status = text(UDim2.new(0.5,0,0,16), Vector2.new(0.5,0), Enum.TextXAlignment.Center, UDim2.fromOffset(400,24))

local function refreshAmmo() ammo.Text = plr:GetAttribute("AmmoText") or "" end
plr:GetAttributeChangedSignal("AmmoText"):Connect(refreshAmmo)

-- a red X when somebody you shot goes down, as in Siege. Nothing for a hit that doesn't kill (Mark)
local hitN = 0
remotes.Hit.OnClientEvent:Connect(function()
	hitN += 1
	local n, t0 = hitN, os.clock()
	while hitN == n do
		local t = os.clock() - t0
		local out = math.clamp((t - 0.25) / 0.2, 0, 1)
		for _, f in ipairs(hit) do
			f.Visible = out < 1; f.BackgroundTransparency = out
			f.Size = UDim2.fromOffset(20 - 6 * math.min(t / 0.07, 1), 2) -- snaps in
		end
		if out >= 1 then break end
		RunService.RenderStepped:Wait()
	end
end)

-- cursor toggle
local free = false
local lean = 0
local LEAN_DIST = 1.2   -- how far the view slides when leaning (studs)
local LEAN_SPEED = 12   -- higher = snappier (12 = over in about 0.22 s, as in Mark's Siege clip)
local VIEW_ROLL, GUN_ROLL = math.rad(7), math.rad(11) -- the whole view tilts this far, and the gun this much further (same clip)
local stance = "Stand"
-- ===== movement speeds =====
local MOVE = {
	Slow = 0.5,     -- hold Alt
	Crouch = 0.55,
	Prone = 0.25,
	Downed = 1.8,   -- studs/s, crawling with a wound (an estimate: no figure is published)
}
local function setting(name, default) if plr:GetAttribute("MatchRole") then return default end; local v = plr:GetAttribute(name); return (type(v) == "number") and v or default end
local sprinting = false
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
local STANCE_DROP, MIN_HIP = BodyMotion.DROP, BodyMotion.MIN_HIP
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
-- root, in collision group "LegGuard", which collides with barricade slats and window sills only (MechanicsServer sets the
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
		if body.hip and body.hip.x ~= body.hipTo then -- on its way: small at once going down, big again once you're up
			h = body.hipTo - 0.25
			if h > g.Size.Y then return end
		end
		if g.Parent and math.abs(h - g.Size.Y) < 0.001 then return end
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

-- Remove prompt on a barricade: defenders only, and only on the builder's side. The intact slats hide it from the far side (line of
-- sight), but through a shot-out hole you'd see it, so hide it locally on the far side (the server checks too).
local removePrompts = {}
local function trackPrompt(d) if d:IsA("ProximityPrompt") and d.Name == "BarricadeRemovePrompt" then removePrompts[d] = true end end
for _, d in ipairs(workspace:GetDescendants()) do trackPrompt(d) end
workspace.DescendantAdded:Connect(trackPrompt)
-- Putting a barricade up is only offered to defenders, and to nobody on a rope (the server checks too). Its reach goes to nothing
-- rather than the prompt off: the server turns prompts on and off itself.
local buildPrompts = {} -- prompt -> how far it reaches
local function trackBuild(d)
	if d:IsA("ProximityPrompt") and d.Name == "BarricadePrompt" and not buildPrompts[d] then buildPrompts[d] = d.MaxActivationDistance end
end
for _, d in ipairs(workspace:GetDescendants()) do trackBuild(d) end
workspace.DescendantAdded:Connect(trackBuild)
task.spawn(function()
	while true do
		task.wait(0.2)
		local can = Loadouts.CanFortify(plr)
		for pr, far in pairs(buildPrompts) do
			local reach = can and far or 0
			if not pr:IsDescendantOf(workspace) then buildPrompts[pr] = nil
			elseif pr.MaxActivationDistance ~= reach then pr.MaxActivationDistance = reach end
		end
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		for pr in pairs(removePrompts) do
			local m = pr:IsDescendantOf(workspace) and pr:FindFirstAncestorOfClass("Model")
			if not m then removePrompts[pr] = nil
			elseif root then
				local top, bottom, tW = m:GetAttribute("Top"), m:GetAttribute("Bottom"), m:GetAttribute("T")
				if top and bottom and tW then
					local ok = (root.Position - (top + bottom) / 2):Dot(tW) > 0 and can
					if pr.Enabled ~= ok then pr.Enabled = ok end
				end
			end
		end
	end
end)

local CollectionService = game:GetService("CollectionService")
local pinged, PING_AGAIN = -1, 0.35 -- when you last pinged; how soon after it a second tap counts (an estimate, nothing is published)
local function pingWord(p) -- what you're pointing at, for the marker's second line
	local m = p
	while m and m ~= workspace do
		local kind = m:GetAttribute("Gadget")
		if kind then return kind == "Drone" and "DRONE" or string.find(kind, "Cam") and "CAMERA" or "GADGET" end
		if CollectionService:HasTag(m, "Reinforcement") then return "REINFORCED" end
		if CollectionService:HasTag(m, "ObsCam") then return "CAMERA" end
		if m.Name == "Barricade" and m:IsA("Model") then return "BARRICADE" end
		m = m.Parent
	end
	if p:GetAttribute("BarricadePlank") or p:GetAttribute("Barricade") then return "BARRICADE" end
	if p:GetAttribute("Hatch") then return "HATCH" end
	if p:GetAttribute("SoftPanel") then return "SOFT WALL" end
end
local function ping()
	if os.clock() - pinged < PING_AGAIN then pinged = -1; remotes:WaitForChild("Ping"):FireServer("Danger"); return end
	local rp = RaycastParams.new(); rp.FilterDescendantsInstances = {plr.Character, cam, _G.CamsOpen and workspace:FindFirstChild("Gadgets") or nil}; rp.FilterType = Enum.RaycastFilterType.Exclude -- (not the drone you look out of)
	local res = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 400, rp)
	if res then pinged = os.clock(); remotes:WaitForChild("Ping"):FireServer(res.Position, pingWord(res.Instance)) end
end
local function changeStance(want)
	if plr:GetAttribute("Downed") or _G.CamsOpen or _G.GadgetBusy or _G.Rappelling then return end
	sprinting = false
	local new = (stance == want) and "Stand" or want
	if not roomFor(new) then return end -- under a barricade remnant / low ceiling: no room to get up
	stance = new
	plr:SetAttribute("Stance", stance) -- HUD updates instantly; the server sets the same value
	remotes:WaitForChild("Stance"):FireServer(stance); updateStatus(); return
end
UIS.InputBegan:Connect(function(input, gp)
	if Binds.is(input, "Cursor") and not gp and not _G.CamsOpen then
		free = not free; updateStatus(); return
	end
	if _G.SettingsOpen or Binds.blocked(input, gp) then return end
	if Binds.is(input, "Ping") then
		if Binds.gamepad(input) and not _G.CamsOpen then
			Binds.tapHold(input, ping, function() Binds.Board:Fire(true) end, function() Binds.Board:Fire(false) end)
		else ping() end
		return
	end
	if plr:GetAttribute("Downed") then return end -- on the floor: crawling is all there is
	if _G.CamsOpen or _G.GadgetBusy then return end -- watching a camera / setting something up
	if _G.Rappelling and (Binds.is(input, "Sprint") or Binds.is(input, "Crouch") or Binds.is(input, "Prone")) then return end -- RappelClient's
	if Binds.is(input, "Sprint") then
		-- Siege-style: tap Shift while holding W. Sprinting from a crouch stands you up; not from prone.
		if Binds.forward() and not Binds.down("Fire") and stance ~= "Prone" and roomFor("Stand") then
			if stance == "Crouch" then stance = "Stand"; plr:SetAttribute("Stance", stance); remotes:WaitForChild("Stance"):FireServer(stance) end
			sprinting = true
			if lean ~= 0 then lean = 0; remotes.Lean:FireServer(0) end -- sprinting cancels the lean at once
			updateStatus()
		end
		return
	end
	if Binds.is(input, "Crouch") or Binds.is(input, "Prone") then
		if Binds.gamepad(input) then
			Binds.tapHold(input, function() changeStance("Crouch") end, function() changeStance("Prone") end)
		else changeStance(Binds.is(input, "Crouch") and "Crouch" or "Prone") end
		return
	end
	if plr:GetAttribute("MatchBusy") then return end -- both hands and eyes on the defuser, or on a teammate
	local isL, isR = Binds.is(input, "LeanLeft"), Binds.is(input, "LeanRight")
	if sprinting and (isL or isR) then return end -- no leaning while sprinting
	-- grenade / flashbang live in GrenadeClient: hold to take out, release to throw
	if isL then lean = (lean == -1) and 0 or -1; updateStatus(); remotes.Lean:FireServer(lean)
	elseif isR then lean = (lean == 1) and 0 or 1; updateStatus(); remotes.Lean:FireServer(lean)
	end -- (melee is in MeleeClient)
end)

-- in locked first person Roblox itself holds the mouse in the middle; only a visible Modal button lets it go
local unlock = Instance.new("TextButton"); unlock.Name = "FreeMouse"; unlock.Modal = true; unlock.Text = ""; unlock.BackgroundTransparency = 1
unlock.Size = UDim2.fromOffset(1, 1); unlock.Selectable = false; unlock.Visible = false; unlock.Parent = gui
-- how high the camera would be over the root without any offset, as in Roblox's camera script
local function headOver(hum, root)
	return hum.RigType ~= Enum.HumanoidRigType.R15 and 1.5 or hum.AutomaticScalingEnabled == false and 2 or 1.5 + (root.Size.Y - 2) / 2
end
local glide = BodyMotion.glide
local eyes, vaultStep -- further down
local slide, tilt = {x = 0, v = 0}, {x = 0, v = 0} -- the lean: sideways in studs, and over (-1 right to 1 left)

-- ===== where your eyes are =====
-- This runs just before Roblox's camera reads the character, so the offset it adds belongs to where the body is now, not to
-- where it was a frame ago. That was the jitter in a crouch: the body dropped about a stud in a tenth of a second, a network trip
-- after the view had set off, and every frame the camera made up for the wrong bit of it (up to a quarter of a stud).
local hip -- {hum, base, set, till = 2 s after it last moved}: this player's own HipHeight while a stance is changing or low
local function bodyHeight(hum, dt)
	if hip and hip.hum ~= hum then hip = nil end
	if not hip then
		if stance == "Stand" then body.hip = nil; return hum.HipHeight end
		local base = hum:GetAttribute("BaseHipHeight") or hum.HipHeight
		hip = {hum = hum, base = base, set = hum.HipHeight, till = 0}
		body.hip = {x = hum.HipHeight, v = 0}
	end
	local was = hip.set -- what the body has been riding at since the last frame
	body.hipTo = math.max(MIN_HIP, hip.base - STANCE_DROP[stance])
	hip.set = body:Hip(hip.base, stance, dt)
	if hum.HipHeight ~= hip.set then hum.HipHeight = hip.set end -- (also when the server's late word on it comes in)
	if body.hip.x ~= body.hipTo then hip.till = os.clock() + 2 elseif stance == "Stand" and os.clock() > hip.till then hip = nil end
	return was
end
-- The body moves in physics steps, 240 a second, so in one frame it covers three of them and in the next five: the ground went by
-- a quarter faster and slower from frame to frame, and walking looked jittery at a steady 60 FPS (measured: 0.15 to 0.35 studs a frame).
-- The view moves at the body's speed instead and is drawn gently to where the body really is, a few hundredths of a stud away.
local calm = {dt = 1 / 60} -- {at (without height), root, dt = how long a frame usually takes}
local CALM, CALM_MAX = 8, 0.3
local function steady(root, v, dt, off) -- how far the view is from the body, along the ground
	local at = Vector3.new(root.Position.X, 0, root.Position.Z)
	if dt < calm.dt * 1.6 then calm.dt += (dt - calm.dt) * 0.08; dt = calm.dt end -- (frames are shown evenly, whatever each one took)
	if off or calm.root ~= root or (calm.at - at).Magnitude > 2 then calm.at = at; calm.root = root; return Vector3.zero end
	calm.at += v * dt
	calm.at += (at - calm.at) * (1 - math.exp(-CALM * dt))
	local gap = calm.at - at
	if gap.Magnitude > CALM_MAX then gap = gap.Unit * CALM_MAX; calm.at = at + gap end
	return gap
end
local aimK = {x = 0, v = 0}
function eyes(char, hum, root, dt)
	local ride = bodyHeight(hum, dt)
	body:Move(stance, dt)
	local v = root.AssemblyLinearVelocity
	local busy = vault.going or _G.Rappelling
	local aim = glide(aimK, Binds.down("Aim") and not sprinting and 1 or 0, 14, dt)
	body:Walk(stance, busy and 0 or Vector3.new(v.X, 0, v.Z).Magnitude, dt, aim, setting("GunBob", 1))
	local push = body.push
	if push > 0.02 then -- not into a wall
		local rp = RaycastParams.new(); rp.FilterDescendantsInstances = {char, cam}; rp.FilterType = Enum.RaycastFilterType.Exclude
		local hit = workspace:Raycast(cam.CFrame.Position, root.CFrame.LookVector * 1.2, rp)
		if hit then push = math.clamp(hit.Distance - 0.6, 0, push) end
	end
	local under = root.Size.Y / 2 + (hum.RigType == Enum.HumanoidRigType.R15 and 0 or 2) + ride
	local at, look = root.Position.Y - under, false
	-- On its way between stances the body trails behind HipHeight, and riding that low it keeps bobbing a little as it goes along:
	-- crouched, the view rests on the floor itself, not on the body
	if not busy and (stance == "Crouch" or hip and os.clock() < hip.till - 1.7) then
		local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.RespectCanCollide = true; p.FilterDescendantsInstances = {char, cam}
		local sum, n = 0, 0
		for i = -2, 2 do -- (across the body, so a flight of stairs is a slope and not a row of jumps)
			local hit = workspace:Raycast(root.Position + root.CFrame.LookVector * i * 0.25, Vector3.new(0, -6, 0), p)
			if hit and math.abs(hit.Position.Y - at) < 1.6 then sum += hit.Position.Y; n += 1 end
		end
		if n > 0 then at = sum / n; look = true end
	end
	local floor = body:Floor(at, dt, busy, look)
	local y = floor + body.y + body.b + vault.y - root.Position.Y - headOver(hum, root)
	-- (GadgetKneel: GadgetClient, bending down to set up a shield; RopeDip: RappelClient, landing and running on a rope;
	-- ReviveKneel: DownedClient, beside a teammate)
	hum.CameraOffset = Vector3.new(slide.x, y - (_G.GadgetKneel or 0) - (_G.RopeDip or 0) - (_G.ReviveKneel or 0), -push) + body.gait.cam
		+ root.CFrame:VectorToObjectSpace(steady(root, Vector3.new(v.X, 0, v.Z), dt, busy or root.Anchored))
end
RunService:BindToRenderStep("MechEyes", Enum.RenderPriority.Camera.Value - 1, function(dt)
	dt = math.min(dt, 0.1)
	local char = plr.Character
	local hum, root = char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then return end
	vaultStep(char, hum, root, dt)
	if not _G.Rappelling then eyes(char, hum, root, dt) end
end)

RunService:BindToRenderStep("MechCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local loose = (_G.TestMenuOpen or (free or _G.MechMenuOpen) and not _G.CamsOpen) and true or false
	if unlock.Visible ~= loose then unlock.Visible = loose end
	setMenuView(_G.TestMenuOpen == true)
	if loose then
		UIS.MouseBehavior = Enum.MouseBehavior.Default; UIS.MouseIconEnabled = not Binds.usingPad()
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
	-- walk speed: sprint ends when W is released or you slow walk
	-- right-click during a sprint drops you to walking speed; GunClient brings the sights up at the slower post-sprint rate
	if sprinting and (not Binds.forward() or Binds.down("SlowWalk") or Binds.down("Aim")) then sprinting = false; updateStatus() end
	if hum then
		local op = Loadouts.ById[hum.Parent:GetAttribute("OperatorReady")]
		local speeds = Loadouts.SpeedTiers[op and op.Speed or 2]
		local grip = plr:GetAttribute("GunMove") or 1
		local walk = speeds.Walk * grip
		local want = walk * ((stance == "Crouch" and MOVE.Crouch) or (stance == "Prone" and MOVE.Prone) or 1)
		if sprinting then want = speeds.Sprint * grip
		elseif Binds.down("SlowWalk") and not free then want *= MOVE.Slow end
		if _G.MechSlow then want = math.min(want, walk) * _G.MechSlow; sprinting = false end -- in barbed wire
		if plr:GetAttribute("Downed") then want = _G.HoldingWound and 0 or MOVE.Downed; sprinting = false
		elseif plr:GetAttribute("MatchBusy") or _G.CamsOpen or _G.GadgetBusy then want = 0; sprinting = false end -- planting / disabling the defuser, reviving
		if _G.SettingsOpen then
			want, sprinting = 0, false
			hum:Move(Vector3.zero)
		end
		if not vault.going and not _G.Rappelling then want = Gait.Pace(want, hum.MoveDirection, sprinting, dt) end -- nobody is at a run in one frame
		if math.abs(hum.WalkSpeed - want) > 0.01 then hum.WalkSpeed = want end
		-- your own boots, one at a time, as each one lands (Guns/Gait) and in time with the gun
		local root = char:FindFirstChild("HumanoidRootPart")
		local run = root and root:FindFirstChild("Running") -- Roblox's step loop keeps its own time: ours instead
		if run and run:IsA("Sound") and run.Volume ~= 0 then run.Volume = 0 end
		if _G.RopeRun then Gait.Go(15, "Stand", dt)
		elseif root and hum.Health > 0 and not vault.going and not _G.Rappelling and not root.Anchored and hum.FloorMaterial ~= Enum.Material.Air then
			local lands = Gait.Go(Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude, stance, dt)
			if lands and _G.OwnStep then _G.OwnStep(char, root, lands) end
		end
		local land = root and root:FindFirstChild("Landing")
		if land and land:IsA("Sound") then
			local v = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
			land.Volume = math.clamp(0.2 + 0.6 * v / 16, 0.2, 0.9)
		end
	end
	if _G.Rappelling and hum and char:FindFirstChild("HumanoidRootPart") then eyes(char, hum, char.HumanoidRootPart, dt) end -- (RappelLean turns it round next)
	-- how much further than the view the gun tilts (GunClient, GadgetClient, MeleeClient; radians, right lean negative)
	_G.MechLeanRoll = tilt.x * GUN_ROLL
	-- the gun dips and tips with the body while you go down or get up (GunClient)
	-- (and goes along with your steps when you crouch-walk or crawl)
	_G.MechBodySway = CFrame.new(0, -math.abs(body.nod) * 2.2 + body.b * 0.5, 0) * CFrame.Angles(body.nod * 1.6, 0, body.tip * 2) * body.gait.gun
end)
-- The tilt goes on last, once recoil has turned the view, so it never pulls your aim sideways. Roblox's camera drops it again
-- every frame; the nod is added and taken away, so your aim ends up where it was.
local nodded = 0
RunService:BindToRenderStep("MechTilt", Enum.RenderPriority.Camera.Value + 4, function()
	local nod = body.nod + vault.nod
	if math.abs(nod) < 1e-4 then nod = 0 end
	local d = nod - nodded; nodded = nod
	if _G.CamsOpen or _G.Rappelling or _G.TestMenuOpen then return end -- (RappelClient turns the view itself)
	local r = tilt.x * VIEW_ROLL + body.tip + vault.roll + body.gait.roll
	if d ~= 0 or math.abs(r) > 1e-4 then cam.CFrame = cam.CFrame * CFrame.Angles(d, 0, 0) * CFrame.Angles(0, 0, r) end
end)

-- the server sets the same attribute a network trip later; tapping crouch quickly, that would put an old stance back
plr:GetAttributeChangedSignal("Stance"):Connect(function() if plr:GetAttribute("Stance") ~= stance then plr:SetAttribute("Stance", stance) end end)

_G.CrouchDown = function() -- back down after standing up for something (ReinforceClient)
	if stance ~= "Stand" or sprinting then return end
	stance = "Crouch"; plr:SetAttribute("Stance", stance); remotes:WaitForChild("Stance"):FireServer(stance)
end
-- down but not out (Downed on the server): flat on the floor, then up into a crouch once you're helped
plr:GetAttributeChangedSignal("Downed"):Connect(function()
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	if plr:GetAttribute("Downed") then stance = "Prone"; sprinting = false; lean = 0
	elseif roomFor("Crouch") then stance = "Crouch" end
	plr:SetAttribute("Stance", stance); updateStatus()
	if not plr:GetAttribute("Downed") then remotes:WaitForChild("Stance"):FireServer(stance) end -- (going down, the server does it)
end)
_G.StandUp = function() -- on your feet, if there's room (RappelClient)
	if plr:GetAttribute("Downed") then return false end
	if stance == "Stand" then return true end
	if not roomFor("Stand") then return false end
	stance = "Stand"; plr:SetAttribute("Stance", stance); remotes:WaitForChild("Stance"):FireServer(stance)
	return true
end
_G.MechCursorFree = function() return free or _G.MechMenuOpen == true end
_G.MechSprinting = function() return sprinting end
_G.MechStopSprint = function() if sprinting then sprinting = false; updateStatus() end end -- pulling the trigger (GunClient)

-- no jumping
local function noJump(char)
	stance = "Stand"; sprinting = false; plr:SetAttribute("Stance", "Stand"); updateStatus()
	local h = char:WaitForChild("Humanoid")
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	h:SetStateEnabled(Enum.HumanoidStateType.Climbing, false) -- or Roblox climbs anything with gaps like rungs: torn walls, studs, shelves
end
plr.CharacterAdded:Connect(noJump)
if plr.Character then noJump(plr.Character) end

-- ===== BARRICADE HANDS + "(2 left)" text (reinforcing is in ReinforceClient) =====
local PPS = game:GetService("ProximityPromptService")
local function leftText(pr)
	if pr.Name == "ReinforcePrompt" then
		local n = plr:GetAttribute("ReinforcementsLeft") or 0
		pr.ActionText = (n < 0) and "Reinforce (unlimited)" or ("Reinforce (" .. n .. " left)")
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
local holdT0, holdDur, stapler
PPS.PromptButtonHoldBegan:Connect(function(pr)
	if pr.Name ~= "BarricadePrompt" then return end
	if hands then hands:Destroy() end
	hands = Instance.new("Model"); hands.Name = "BarricadeHands"; hands.Parent = cam
	handRig = Arms.New(hands)
	do -- placeholder staple gun: dark body, grip and orange nose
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
PPS.PromptTriggered:Connect(function(pr) if pr.Name == "BarricadePrompt" then dropHands() end end)
RunService.RenderStepped:Connect(function()
	if not hands or not handRig then return end
	local k = math.clamp((os.clock() - holdT0) / holdDur, 0, 1)
	local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	do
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
	end
end)
-- ===== VAULT =====
-- Space vaults over anything in front of you whose top is too high to step over and up to MAX_H above your feet: low cover, half walls,
-- window sills (through the window), blasted holes, or climbs onto a deep ledge. It only needs CLEAR_MIN studs of
-- space above the top, so low openings work: the body goes through low and the path dips to fit.
-- Walls are hollow once they've been cut and a hole's edge is ragged, so the top is felt out at several depths and
-- across the body's width, and if straight ahead is too tight it tries a little to each side.
-- Window glass in the way is smashed (server checks + breaks it via MechRemotes.VaultBreak). Barricades block.
-- Jumping stays disabled; Space does nothing when there's nothing to vault.
local CAS = game:GetService("ContextActionService")
local MAX_H = 4.2                 -- obstacle top above your feet
local STEP_H = 0.1                -- anything lower than your hips, less this, you walk over without a vault (steps, kerbs, rubble)
local LIP_H = 0.3                 -- the same for an opening too low to walk through upright
local REACH = 2.6                 -- how close the obstacle has to be
local MAX_DROP = 12               -- how far down you'll go on the other side: a floor (10), so over a landing's railing (13 is where falls start to hurt)
local CLEAR_MIN = 2.8             -- free space needed above the top (a window opening is 3.2)
local vaulting = false
local vaultBody -- {char, hum, root, groups} while you're on your way over

local function rayParams(char, extra) -- solid things only
	local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.RespectCanCollide = true
	local list = {char, cam}
	for _, e in ipairs(extra or {}) do table.insert(list, e) end
	p.FilterDescendantsInstances = list; return p
end

local function vaultFrom(root, start, fwd, feetY, rootOff, glass, params) -- start: where the body lines up, maybe a step to the side
	local function at(xz, y) return Vector3.new(xz.X, y, xz.Z) end
	local right = fwd:Cross(Vector3.yAxis)
	local minH = math.max(0.8, rootOff - root.Size.Y / 2 - STEP_H)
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
			if room >= CLEAR_MIN and h <= MAX_H and h >= (room < 5 and LIP_H or minH) then topY, clear = lo, room; break end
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
		local g = workspace:Raycast(Vector3.new(landXZ.X, topY + 1, landXZ.Z), Vector3.new(0, -(topY + 1 - feetY + MAX_DROP), 0), params)
		if not g then return end
		landY = g.Position.Y
		-- room to stand where you land
		if workspace:Raycast(Vector3.new(landXZ.X, landY + 0.2, landXZ.Z), Vector3.new(0, 4.8, 0), params) then return end
	end
	-- the body goes over low, hips just clear of the top; lower still for a window, and never lower than you already stand
	local peakY = math.max(topY + math.clamp(clear - 2.2, 0.8, 1.35), math.min(feetY + rootOff + 0.1, topY + clear - 2.2))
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
	return {A, B, C, Dp, ledge = at(front.Position, topY)}, fwd, smash, clear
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
	if _G.SettingsOpen or vaulting or stance == "Prone" or _G.CamsOpen or _G.GadgetBusy or _G.Rappelling then return end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or root.Anchored or plr:GetAttribute("MatchBusy") then return end
	local pts, fwd, smash, clear = findVault(char, root)
	if not pts then return end
	vaulting = true
	plr:SetAttribute("Vaulting", true)
	for _, g in ipairs(smash) do remotes:WaitForChild("VaultBreak"):FireServer(g, fwd) end
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	-- the body doesn't collide with the map while it follows the path (collision group "Vaulting", made by
	-- MechanicsServer), so window frames / sills can't shove it about
	local groups = {}
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then groups[p] = p.CollisionGroup; p.CollisionGroup = "Vaulting" end
	end
	local tool = char:FindFirstChildOfClass("Tool")
	vault:Start(root.CFrame, pts, fwd, {speed = root.AssemblyLinearVelocity:Dot(fwd), room = clear, armed = tool and tool:GetAttribute("GunId") ~= nil,
		keep = Binds.forward() and math.min(hum.WalkSpeed, 9) or 3})
	vaultBody = {char = char, hum = hum, root = root, groups = groups}
	local tell = remotes:FindFirstChild("VaultMove") -- so the others see it (MechanicsServer)
	if tell then tell:FireServer(vault.t3) end
end
local function endVault(b, landed)
	vaultBody = nil
	for p, g in pairs(b.groups) do if p.Parent then p.CollisionGroup = g end end
	if landed then b.root.AssemblyLinearVelocity = vault.fwd * vault.out else vault:Cancel() end
	if b.hum.Health > 0 then b.hum:ChangeState(Enum.HumanoidStateType.Running) end
	plr:SetAttribute("Vaulting", nil)
	vaulting = false
end
-- every frame, before the camera: the body is always exactly where the view is drawn from
function vaultStep(char, hum, root, dt)
	local b = vaultBody
	if b and (b.char ~= char or not b.root.Parent or hum.Health <= 0) then endVault(b, false); return end
	vault:Step(dt)
	if b then
		root.CFrame = vault.at
		root.AssemblyLinearVelocity = vault.vel; root.AssemblyAngularVelocity = Vector3.zero
		if not vault.going then endVault(b, true) end
	end
	_G.VaultFree = vault:Free()
	_G.VaultPose = vault.gun -- the gun, pulled in out of the way (GunClient, times MechBodySway)
end
-- the hand on the ledge. GunClient takes the left hand off the gun while _G.VaultHand is set.
local vaultHand, vaultRig
RunService:BindToRenderStep("VaultHand", Enum.RenderPriority.Camera.Value + 5, function()
	local pose, cf = vault:Hand(cam.CFrame)
	if not pose and _G.RopeHand then pose, cf = "Open", _G.RopeHand end -- on the roof's edge (RappelClient)
	_G.VaultHand = pose and true or nil
	if not pose or _G.CamsOpen then
		if vaultHand then vaultHand:Destroy(); vaultHand, vaultRig = nil, nil end
		return
	end
	if not vaultHand then
		vaultHand = Instance.new("Model"); vaultHand.Name = "VaultHand"; vaultHand.Parent = cam
		vaultRig = Arms.New(vaultHand)
	end
	Arms.Pose(vaultRig, -1, pose, cf, Arms.Shoulder(cam.CFrame, -1))
end)

local function bindVault()
	CAS:UnbindAction("MechVault")
	local k = Binds.keyCode("Vault") or Enum.KeyCode.Space
	CAS:BindActionAtPriority("MechVault", function(_, state, input)
		if Binds.gamepad(input) and Binds.blocked(input) then return Enum.ContextActionResult.Pass end
		if state == Enum.UserInputState.Change then return Enum.ContextActionResult.Sink end
		local down = state == Enum.UserInputState.Begin
		if down and _G.CamsOpen then if _G.DroneHop then _G.DroneHop() end -- driving a drone (also while you hang on a rope)
		elseif not (_G.RappelKey and _G.RappelKey(down)) and down then task.spawn(doVault) end -- on a rope, or holding to hook on
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, k, Binds.padCode("Vault"))
end
bindVault()
plr:GetAttributeChangedSignal("Pad_Vault"):Connect(bindVault)
plr:GetAttributeChangedSignal("Bind_Vault"):Connect(bindVault)

-- nobody plants, smashes a defuser or revives while leaning: you straighten up as you start
local function straighten() if lean ~= 0 then lean = 0; updateStatus(); remotes.Lean:FireServer(0) end end
plr:GetAttributeChangedSignal("MatchBusy"):Connect(function() if plr:GetAttribute("MatchBusy") then straighten() end end)
game:GetService("ProximityPromptService").PromptButtonHoldBegan:Connect(function(pr) -- (at once, without waiting for the server)
	if pr.Name == "DefuserPlant" or pr.Name == "DefuserDisable" or pr.Name == "RevivePrompt" then straighten() end
end)
plr.CharacterAdded:Connect(function() lean = 0 -- respawn
	slide.x, slide.v, tilt.x, tilt.v = 0, 0, 0, 0
	body:Reset(); vault:Cancel(); hip = nil
	_G.MechLeanRoll = 0; updateStatus() end)

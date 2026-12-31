-- Draws an operator (Guns/Operator) over every other player, match bot and target, and hides the blocks or avatar underneath.
-- Only looks: what bullets hit is the same pose worked out on the server (Guns/Hitbox). Attackers and defenders look different.
-- Whoever dies goes limp (Operator.Fall) and is gone 5 seconds later. Bodies are only drawn: nothing in the game can touch one,
-- and the character underneath is out of the way from the moment it dies. When it's you, the camera steps back to show it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Operator = require(Guns:WaitForChild("Operator"))
local Hitbox = require(Guns:WaitForChild("Hitbox"))
local Skin = require(Guns:WaitForChild("Skin"))
local GunCfg = require(Guns:WaitForChild("Config"))
local RopeKit = require(Guns:WaitForChild("RopeKit"))
local extra = {} -- movements that live in modules of their own, picked up once they're there
local function motion(name)
	local m = not extra[name] and Guns:FindFirstChild(name)
	if m then extra[name] = require(m) end
	return extra[name]
end
local plr = Players.LocalPlayer
local folder = Instance.new("Folder"); folder.Name = "Operators"; folder.Parent = workspace
local FAR = 260 -- studs: further away they aren't moved
local LIE, MOST = 5, 10 -- how long (s) the fallen stay, and how many at once
local FADE = 0.4 -- the last of that, on the way out
local bodies = {} -- {o, gone = when to clear it away, at = where he died}, oldest first
local actors = {} -- character -> {o, root, hum, phase, ...}
local LOOK = {Attack = "Attacker", Defense = "Defender"}

for _, name in ipairs({"SleeveDefense", "SleeveAttack", "Hands", "Ridgeback", "Attacker", "Defender", "Hornet"}) do Skin.Get(name) end -- in the background; the arms jump the queue (Skin)

local function lookOf(char)
	local p = Players:GetPlayerFromCharacter(char)
	local side = p and p:GetAttribute("TestSide") or char:GetAttribute("Side")
	if not side then side = plr:GetAttribute("TestSide") == "Defense" and "Attack" or "Defense" end -- a target: the other side from you
	return LOOK[side] or "Attacker"
end
local Attach = require(Guns:WaitForChild("Models")).Attach
local function kitOf(char) -- a player's attachments; nobody else has any
	local p, tool = Players:GetPlayerFromCharacter(char), char:FindFirstChildOfClass("Tool")
	local id = p and tool and tool:GetAttribute("GunId")
	return id and Attach.Kit(p, id) or nil
end
local function gunOf(char)
	if char:GetAttribute("DefuserWork") or char:GetAttribute("Downed") or char:GetAttribute("Reviving") then return nil end -- both hands on something else
	if not Players:GetPlayerFromCharacter(char) then return char:GetAttribute("BotGun") or "Ridgeback" end
	local tool = char:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("GunId") or nil
end
-- everything that is the old body: limbs, clothes and hats, the held gun, the bots' block rifle
local function hidden(char, d)
	if not (d:IsA("BasePart") or d:IsA("Decal")) then return false end
	local p = d.Parent
	if p == char or p.Parent == char and (p:IsA("Accessory") or p:IsA("BasePart") or p.Name == "Rifle") then return true end
	if d:FindFirstAncestorOfClass("Accessory") then return true end
	local tool = d:FindFirstAncestorOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("GunId") ~= nil
end
local function hide(a, on)
	for _, d in ipairs(a.char:GetDescendants()) do
		if hidden(a.char, d) then d.LocalTransparencyModifier = on and 1 or 0 end
	end
end
-- the dead character itself: no weight in the way of anyone's feet, bullets or view. The server does the same (MechanicsServer);
-- here it doesn't wait for that, and it reaches what only this client has (the leg and head guards)
local function clearOut(d)
	if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CollisionGroup = "Corpse" end
end
local function drop(char)
	local a = actors[char]
	if not a then return end
	actors[char] = nil
	for _, c in ipairs(a.conns) do c:Disconnect() end
	if a.o and not a.dead then Operator.Remove(a.o) end -- (the fallen are in bodies)
	if a.gear then RopeKit.Remove(a.gear); a.gear = nil end
end
local function add(char)
	if actors[char] or not char:IsA("Model") then return end
	local a = {char = char, phase = math.random() * 6, conns = {}}
	actors[char] = a
	table.insert(a.conns, char.DescendantAdded:Connect(function(d)
		if a.o and not a.me then task.defer(function() if d.Parent and hidden(char, d) then d.LocalTransparencyModifier = 1 end end) end
	end))
	table.insert(a.conns, char.AncestryChanged:Connect(function() if not char:IsDescendantOf(workspace) then drop(char) end end))
end
local function player(p)
	p.CharacterAdded:Connect(add)
	if p.Character then add(p.Character) end
end
Players.PlayerAdded:Connect(player)
for _, p in ipairs(Players:GetPlayers()) do player(p) end
-- a new round or drill starts on a clean floor
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local function sweep() for _, b in ipairs(bodies) do Operator.Remove(b.o) end table.clear(bodies) end
MS:GetAttributeChangedSignal("Mode"):Connect(sweep)
MS:GetAttributeChangedSignal("Phase"):Connect(function() if MS:GetAttribute("Phase") == "Prep" then sweep() end end)
-- match bots are tagged (they sit in the round's folder); targets are put straight into the workspace
CS:GetInstanceAddedSignal("MatchBot"):Connect(add)
for _, m in ipairs(CS:GetTagged("MatchBot")) do add(m) end
local function dummy(m) -- by name: the body can arrive from the server a moment after the model
	if m:IsA("Model") and (m.Name == "TestDummy" or m.Name == "Target") then add(m) end
end
workspace.ChildAdded:Connect(dummy)
for _, m in ipairs(workspace:GetChildren()) do dummy(m) end

-- blasts, as they arrive from the server: who dies next to one is thrown away from it
local blast = {t = -9}
workspace.ChildAdded:Connect(function(e) if e:IsA("Explosion") then blast.t, blast.at = os.clock(), e.Position end end)
-- which way he's knocked, from whoever hit him last (GunServer leaves their name on the Humanoid) -> push, in the head?, blown up?
local SHOT, BLOWN, REACH = 4.5, 11, 20
local function pushFrom(char, hum, root)
	local gun = hum:GetAttribute("LastHitGun")
	if gun ~= "Melee" and not GunCfg.Guns[gun or ""] and os.clock() - blast.t < 0.4 then
		local d = root.Position - blast.at
		if d.Magnitude < REACH then
			local out = d * Vector3.new(1, 0, 1)
			out = out.Magnitude > 0.3 and out.Unit or -root.CFrame.LookVector
			local k = 1 - 0.7 * d.Magnitude / REACH
			return out * BLOWN * k + Vector3.new(0, 5.5 * k, 0), false, true
		end
	end
	local by = Players:GetPlayerByUserId(hum:GetAttribute("LastHitBy") or 0)
	local from = by and by ~= Players:GetPlayerFromCharacter(char) and by.Character
	if not from and hum:GetAttribute("LastHitName") then
		for _, m in ipairs(CS:GetTagged("MatchBot")) do if m.Name == hum:GetAttribute("LastHitName") then from = m end end
	end
	local r = from and from:FindFirstChild("HumanoidRootPart")
	local d = r and (root.Position - r.Position) * Vector3.new(1, 0, 1)
	if not d or d.Magnitude < 0.5 then return root.CFrame.LookVector * -2, char:GetAttribute("GunFlip") ~= nil end -- (an F2 that turned round on him)
	return d.Unit * SHOT, hum:GetAttribute("LastHitHead") == true
end
local fallParams = RaycastParams.new(); fallParams.FilterType = Enum.RaycastFilterType.Exclude; fallParams.RespectCanCollide = true
local function fallStep(dt)
	if #bodies == 0 then return end
	local skip = {folder, workspace.CurrentCamera} -- they fall on the map, not on people
	for char in pairs(actors) do table.insert(skip, char) end
	fallParams.FilterDescendantsInstances = skip
	local now = os.clock()
	while #bodies > MOST or bodies[1] and now > bodies[1].gone do Operator.Remove(table.remove(bodies, 1).o) end
	for _, b in ipairs(bodies) do
		Operator.FallStep(b.o, dt, fallParams)
		local out = 1 - (b.gone - now) / FADE
		if out > 0 then Operator.Fade(b.o, math.min(out, 1)) end
	end
end

-- on a rope: the gear on his belt, and the rope comes out of it (the rope itself is RappelServer's)
local function rope(a, root)
	local waist = a.rope and a.rope > 0 and a.o and a.o.joints and root:FindFirstChild("RopeWaist")
	if not waist then
		if a.gear then RopeKit.Remove(a.gear); a.gear = nil end
		return
	end
	a.gear = a.gear or RopeKit.New(folder)
	local n = a.wallN or -root.CFrame.LookVector
	local beam = a.hook and a.hook.Parent and a.hook
	if not beam then -- the hook over the roof's edge that this rope hangs from
		for _, h in ipairs(workspace:GetChildren()) do
			local b = h.Name == "RopeHook" and h:FindFirstChildOfClass("Beam")
			if b and b.Attachment1 == waist then a.hook = h; beam = h end
		end
	end
	-- The rope hangs straight down onto the belt: the arm it hangs from ends right above it. Your own is clipped to your left hip, not the
	-- middle, so it goes up past your shoulder instead of down the sights
	local hips = a.o.joints.pelvis * (a.o.legsOnly and CFrame.new(-0.42, 0, 0.12) or CFrame.identity)
	local out = RopeKit.Place(a.gear, hips, hips.Position + Vector3.new(0, 50, 0))
	waist.WorldPosition = out
	if beam then
		local d = out:Dot(n) - (a.wallD or out:Dot(n))
		local reach = math.clamp(d, 0.3, 2.8) -- (kicked off the wall he swings out past it)
		local tip = Vector3.new(out.X, beam.Position.Y, out.Z) + n * (reach - d)
		local long = reach + 1
		beam.Size = Vector3.new(0.22, 0.16, long); beam.CFrame = CFrame.lookAt(tip - n * (long / 2), tip)
		local b = beam:FindFirstChildOfClass("Beam")
		if b then
			b.Attachment0.Position = Vector3.new(0, 0, -long / 2)
			if a.o.legsOnly then b.Width0 = 0.045; b.Width1 = 0.045 end
		end
	end
end

local mine -- your own body after you die: {o, t, look}
local function step(a, dt, eye)
	local char = a.char
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return end
	local me = char == plr.Character
	a.me = me
	if a.dead then
		if me then hide(a, true) end
		return
	end
	if hum.Health <= 0 then
		if not a.out then
			a.out = true
			for _, d in ipairs(char:GetDescendants()) do clearOut(d) end
			table.insert(a.conns, char.DescendantAdded:Connect(clearOut))
		end
		if a.o and a.o.legsOnly then Operator.Remove(a.o); a.o = nil end
		if a.gear then RopeKit.Remove(a.gear); a.gear = nil end
		if not a.o then
			if a.shown == nil and not me then return end -- never drawn: too far away
			a.o = Operator.New(lookOf(char), folder, gunOf(char) or me and a.gun, kitOf(char))
			if not a.o then return end
			hide(a, true)
			Operator.Pose(a.o, a.ground or root.CFrame * CFrame.new(0, -root.Size.Y / 2 - hum.HipHeight, 0), {move = Vector3.zero, phase = a.phase, crouch = a.crouch or 0, prone = a.prone or 0, lean = 0})
		end
		a.dead = os.clock()
		local push, head, blown = pushFrom(char, hum, root)
		Operator.Fall(a.o, a.vel or Vector3.zero, push, head, blown)
		table.insert(bodies, {o = a.o, gone = a.dead + LIE, at = root.Position})
		if me then mine = {o = a.o, t = a.dead, look = workspace.CurrentCamera.CFrame.LookVector, char = char} end
		return
	end
	if me then a.gun = gunOf(char) or a.gun end
	a.follow = not me
	Operator.Advance(a, char, root, hum, dt)
	if me and not _G.CamsOpen then -- you, from your own eyes: nothing to draw, but on a rope your hips and legs, with the rope on your belt
		if a.o and not (a.o.legsOnly and _G.Rappelling) then Operator.Remove(a.o); a.o = nil end
		if _G.Rappelling then
			if not a.o then
				a.o = Operator.New(lookOf(char), folder)
				if not a.o then return end
				a.o.legsOnly = true
			end
			Operator.Stand(a.o, a, char)
		end
		rope(a, root)
		return
	end
	if a.o and a.o.legsOnly then Operator.Remove(a.o); a.o = nil end
	if (root.Position - eye).Magnitude > FAR then return end
	local who = lookOf(char)
	if a.o and a.o.who ~= who then Operator.Remove(a.o); a.o = nil end
	if not a.o then
		a.o = Operator.New(who, folder, gunOf(char), kitOf(char))
		if not a.o then return end
		if not a.shown and not me and not Players:GetPlayerFromCharacter(char) then -- a target back on its spot: not on top of its own body
			for i = #bodies, 1, -1 do
				if (bodies[i].at - root.Position).Magnitude < 3 then Operator.Remove(table.remove(bodies, i).o) end
			end
		end
		a.shown = true
		if not me then hide(a, true) end
	end
	if me then hide(a, true) end -- the camera scripts keep turning your own body back on
	Operator.SetGun(a.o, gunOf(char), kitOf(char))
	local at = Operator.Stand(a.o, a, char, _G.DefuserHands and _G.DefuserHands[char] or _G.HeldItems and _G.HeldItems[char])
	local MeleeBody = motion("MeleeBody")
	if MeleeBody then MeleeBody.Pose(a.o, char, at) end
	rope(a, root)
end
-- after you die: a step back from your own body, until you watch a teammate or come back
local function deathView(dt)
	if not mine then return end
	local cam = workspace.CurrentCamera
	local hum = mine.char:FindFirstChildOfClass("Humanoid")
	if plr.Character ~= mine.char or not hum or (cam.CameraSubject ~= hum or cam.CameraType == Enum.CameraType.Scriptable) and os.clock() - mine.t > 1.5 or _G.CamsOpen or _G.TestMenuOpen then
		if mine.inside and not _G.KillcamOn then for _, p in ipairs(mine.o.parts) do p.LocalTransparencyModifier = 0 end end
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + mine.look) -- not left staring at the floor
		mine = nil; return
	end
	local f = mine.o.fall
	local at = f and f.p.neck:Lerp(f.p.hip1, 0.5)
	if not at then return end
	mine.at = mine.at and mine.at:Lerp(at, 1 - math.exp(-6 * dt)) or at
	local k = math.clamp((os.clock() - mine.t) / 0.7, 0, 1); k = k * k * (3 - 2 * k)
	local back = -mine.look * Vector3.new(1, 0, 1)
	back = back.Magnitude > 0.1 and back.Unit or Vector3.zAxis
	local go = (back * 5.5 + Vector3.new(0, 3.6, 0)) * k + Vector3.new(0, 0.6, 0)
	local hit = workspace:Spherecast(mine.at, 0.25, go, fallParams)
	local eye = mine.at + (hit and go.Unit * math.max(0, hit.Distance - 0.05) or go)
	local inside = (eye - mine.at).Magnitude < 1.7 -- the view starts out inside your own body: it's only drawn once you're clear of it
	if inside ~= mine.inside and not _G.KillcamOn then
		mine.inside = inside
		for _, p in ipairs(mine.o.parts) do p.LocalTransparencyModifier = inside and 1 or 0 end
		for _, e in ipairs(mine.o.gunList) do e[1].LocalTransparencyModifier = inside and 1 or 0 end
	end
	local from = CFrame.lookAt(eye, eye + mine.look)
	cam.CFrame = from:Lerp((mine.at - eye).Magnitude > 0.8 and CFrame.lookAt(eye, mine.at) or from, k)
end
-- A lamp draws its shadows again whenever something near it moves, even someone breathing two rooms away. So whoever stands still where
-- you can't see them is only posed four times a second; the moment they move, or could be in sight, it's every frame again.
local REST, LOOK = 0.25, 0.1
local sightParams = RaycastParams.new(); sightParams.FilterType = Enum.RaycastFilterType.Exclude; sightParams.RespectCanCollide = true
local function inSight(root)
	local cam = workspace.CurrentCamera
	local eye, at = cam.CFrame, root.Position
	if (at - eye.Position).Magnitude < 12 then return true end
	local p, size = cam:WorldToViewportPoint(at), cam.ViewportSize
	if p.Z < 0 or p.X < -0.15 * size.X or p.X > 1.15 * size.X or p.Y < -0.3 * size.Y or p.Y > 1.3 * size.Y then return false end
	local side = eye.RightVector * 1.6
	for _, to in ipairs({at + Vector3.new(0, 1.8, 0), at - Vector3.new(0, 2, 0), at + side, at - side}) do
		local hit = workspace:Raycast(eye.Position, to - eye.Position, sightParams)
		if not hit or hit.Instance.Transparency > 0.05 or hit.Instance:FindFirstAncestorOfClass("Model") == root.Parent then return true end
	end
	return false
end
local function resting(a, dt) -- true: leave him as he is this frame; otherwise how long it's been since he was posed
	local root, hum = a.char:FindFirstChild("HumanoidRootPart"), a.char:FindFirstChildOfClass("Humanoid")
	a.idle = (a.idle or 0) + dt
	local now = os.clock()
	if root and hum and hum.Health > 0 and a.o and not a.dead and a.char ~= plr.Character and a.restAt and (root.Position - a.restAt).Magnitude < 0.02 then
		if now >= (a.lookT or 0) then a.lookT = now + LOOK; a.seen = inSight(root) end
		if not a.seen and a.idle < REST then return true end
	else a.lookT = nil end
	a.restAt = root and root.Position
	local passed = a.idle
	a.idle = 0
	return false, passed
end
RunService:BindToRenderStep("Operators", Enum.RenderPriority.Last.Value + 1, function(dt)
	if _G.HoldBodies then return end -- (MapLook's F7, measuring)
	local eye = workspace.CurrentCamera.CFrame.Position
	sightParams.FilterDescendantsInstances = {folder, workspace.CurrentCamera, plr.Character}
	for char, a in pairs(actors) do
		if not char:IsDescendantOf(workspace) then drop(char); continue end
		local rest, passed = resting(a, dt)
		if rest then continue end
		local ok, err = pcall(step, a, passed, eye)
		if not ok and not a.warned then a.warned = true; warn("OperatorClient: " .. tostring(err)) end
	end
	fallStep(dt)
	deathView(dt)
end)

-- Compact pose snapshots for local, match-only replays.
_G.ReplayActors = function()
	local poses = {}
	for char,a in pairs(actors) do
		if a.ground and a.lean and not a.dead and char.Parent then
			local held = _G.DefuserHands and _G.DefuserHands[char] or _G.HeldItems and _G.HeldItems[char]
			local ground, s = Operator.State(a, char, held)
			s.held = held and {[1]=held[1], [-1]=held[-1]} or nil -- (the live one goes on moving)
			s.ground, s.who, s.gun, s.kit, s.op = ground, lookOf(char), gunOf(char), kitOf(char), char:GetAttribute("OperatorReady")
			poses[char] = s
		end
	end
	return poses
end

-- where the barrel you see is (GunClient's flash and tracer for other people's shots)
_G.OperatorMuzzle = function(char)
	local a = actors[char]
	return a and a.o and not a.dead and Operator.Muzzle(a.o) or nil
end

-- the first body along a line, standing or fallen, as drawn: distance, or nil (blood, GunClient)
_G.OperatorHit = function(origin, dir, max, skip)
	local best
	local function try(o, at)
		if o and o.joints and Hitbox.Near(at, origin, dir) then best = Hitbox.Cast(o.joints, origin, dir, best or max) or best end
	end
	for char, a in pairs(actors) do
		local root = not a.dead and char ~= skip and char:FindFirstChild("HumanoidRootPart")
		if root then try(a.o, root.Position) end
	end
	for _, b in ipairs(bodies) do if b.o.fall then try(b.o, b.o.fall.p.hip1) end end
	return best
end
_G.OperatorBody = function(char) local a = actors[char]; return a and a.o and not a.dead and a.o or nil end -- the drawn body (DevTools)
_G.OperatorAt = function(char) local a = actors[char]; return a and a.at end -- where he's drawn (MapLook's report)
_G.OperatorChars = function() local l = {folder}; for char in pairs(actors) do table.insert(l, char) end return l end

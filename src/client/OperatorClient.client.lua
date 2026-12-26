-- Draws an operator (Guns/Operator) over every other player, match bot and target, and hides the blocks or avatar underneath.
-- Only looks: what bullets hit is still the character on the server. Attackers and defenders look different.
-- Whoever dies goes limp (Operator.Fall) and is gone 5 seconds later. Bodies are only drawn: nothing in the game can touch one,
-- and the character underneath is out of the way from the moment it dies. When it's you, the camera steps back to show it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Operator = require(Guns:WaitForChild("Operator"))
local Skin = require(Guns:WaitForChild("Skin"))
local GunCfg = require(Guns:WaitForChild("Config"))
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
	if not Players:GetPlayerFromCharacter(char) then return "Ridgeback" end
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
	if not d or d.Magnitude < 0.5 then return root.CFrame.LookVector * -2, false end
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
	a.vel = root.AssemblyLinearVelocity
	if me then a.gun = gunOf(char) or a.gun end
	-- how far into a crouch or prone, and the lean: paced like the view of whoever is doing it (FPControls)
	local stance = char:GetAttribute("Stance")
	local function go(v, to, time) return v + math.clamp(to - v, -dt / time, dt / time) end
	a.crouch = go(a.crouch or 0, stance == "Crouch" and 1 or 0, 0.3)
	a.prone = go(a.prone or 0, stance == "Prone" and 1 or 0, 0.65)
	-- the floor under the feet; HipHeight is lower when crouched
	local legs = hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0 -- an old six-part body (the targets) stands on its legs, not on HipHeight
	a.hip = (a.hip or hum.HipHeight) + (hum.HipHeight - (a.hip or hum.HipHeight)) * (1 - math.exp(-14 * dt)) -- (the body takes a moment to follow it)
	local ground = root.CFrame * CFrame.new(0, -root.Size.Y / 2 - a.hip - legs, 0)
	a.ground = ground
	if me and not _G.CamsOpen then -- you, from your own eyes: nothing to draw
		if a.o then Operator.Remove(a.o); a.o = nil end
		return
	end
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
	local move = root.CFrame:VectorToObjectSpace(Vector3.new(a.vel.X, 0, a.vel.Z))
	local k = 1 - math.exp(-12 * dt)
	a.move = (a.move or Vector3.zero):Lerp(move, k)
	a.phase += dt * math.min(a.move.Magnitude, 20) * Operator.Pace(a.crouch, a.prone)
	local lean = a.lean or {x = 0, v = 0}; a.lean = lean -- (the same spring as the view)
	local w = 21
	local d = lean.x - (char:GetAttribute("Lean") or 0)
	local t, e = (lean.v + w * d) * dt, math.exp(-w * dt)
	lean.v = (lean.v - w * t) * e; lean.x += (d + t) * e - d
	local at, low = ground, a.crouch
	local VaultMotion, MeleeBody = motion("VaultMotion"), motion("MeleeBody")
	if VaultMotion then at, low = VaultMotion.Body(char, ground, a.crouch) end
	Operator.Pose(a.o, at, {move = a.move, phase = a.phase, crouch = low, prone = a.prone, lean = lean.x, held = _G.HeldItems and _G.HeldItems[char]})
	if MeleeBody then MeleeBody.Pose(a.o, char, at) end
end
-- after you die: a step back from your own body, until you watch a teammate or come back
local function deathView(dt)
	if not mine then return end
	local cam = workspace.CurrentCamera
	local hum = mine.char:FindFirstChildOfClass("Humanoid")
	if plr.Character ~= mine.char or not hum or cam.CameraSubject ~= hum and os.clock() - mine.t > 1.5 or _G.CamsOpen or _G.TestMenuOpen then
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
	local from = CFrame.lookAt(eye, eye + mine.look)
	cam.CFrame = from:Lerp((mine.at - eye).Magnitude > 0.8 and CFrame.lookAt(eye, mine.at) or from, k)
end
RunService:BindToRenderStep("Operators", Enum.RenderPriority.Last.Value + 1, function(dt)
	local eye = workspace.CurrentCamera.CFrame.Position
	for char, a in pairs(actors) do
		if not char:IsDescendantOf(workspace) then drop(char); continue end
		local ok, err = pcall(step, a, dt, eye)
		if not ok and not a.warned then a.warned = true; warn("OperatorClient: " .. tostring(err)) end
	end
	fallStep(dt)
	deathView(dt)
end)

-- where the barrel you see is (GunClient's flash and tracer for other people's shots)
_G.OperatorMuzzle = function(char)
	local a = actors[char]
	return a and a.o and not a.dead and Operator.Muzzle(a.o) or nil
end

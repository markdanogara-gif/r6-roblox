-- Bots for bomb mode: how one bot sees, hears, aims, shoots and walks. What it should be doing (hold a spot,
-- plant, disable) is decided by MatchServer, which gives it goals. Difficulty is the BOT table in MatchRules.
-- They can't see through walls, barricades or smoke, are slowed by barbed wire, need a moment to react, and their first shots are wild.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PFS = game:GetService("PathfindingService")
local CS = game:GetService("CollectionService")
local D = require(script.Parent:WaitForChild("Destruction"))
local Guns = RS:WaitForChild("Guns")
local C = require(Guns:WaitForChild("Config"))
local GunModels = require(Guns:WaitForChild("Models"))
local Grenade = require(Guns:WaitForChild("Grenade"))
local B = require(script.Parent:WaitForChild("MatchRules")).BOT

local M = {}
local brains = {} -- bot model -> its state
local rng = Random.new()
local arsenal = require(game.ReplicatedStorage:WaitForChild("Loadouts")).Arsenal
local UP = Vector3.yAxis
local FOV = math.cos(math.rad(B.ViewAngle / 2))
local SHIRT = {Attack = Color3.fromRGB(62, 74, 92), Defense = Color3.fromRGB(98, 74, 54)}
local TROUSERS = Color3.fromRGB(44, 46, 50)

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function alive(char)
	local h = char and char:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0 and char.Parent ~= nil
end

-- ===== body =====
-- Turns a target dummy (loose anchored blocks) into one that can walk and carries a rifle. Starts held still.
function M.add(model, role)
	local GUN = arsenal[role].Primary[1]
	model:SetAttribute("BotGun", GUN)
	local hum, root = model:FindFirstChildOfClass("Humanoid"), model.HumanoidRootPart
	hum.RigType = Enum.HumanoidRigType.R15 -- with this type HipHeight alone sets how high the body rides
	hum.HipHeight = 2; hum.WalkSpeed = B.WalkSpeed; hum.AutoRotate = false; hum.BreakJointsOnDeath = false
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff -- or their names would show through walls
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p ~= root then
			local w = Instance.new("Weld"); w.Name = "Joint"; w.Part0 = root; w.Part1 = p
			w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			p.CanCollide = p.Name == "Torso" or p.Name == "Head"
			if p.Name:find("Leg") then p.Color = TROUSERS elseif p.Name ~= "Head" then p.Color = SHIRT[role] end
			p.Anchored = false
		end
	end
	-- The Humanoid looks for the floor from the bottom of the root down. The chest stops above that, so a bot that dropped a little
	-- (being let go, a step) came to rest on it with the root in the floor, found no floor and waded on, waist deep: no stairs, no
	-- paths. This block, only for the feet's sake, always lands first.
	local foot = Instance.new("Part"); foot.Name = "Belly"; foot.Size = Vector3.new(1.5, 1.6, 1); foot.Transparency = 1; foot.Massless = true
	foot.CanQuery = false; foot.CanTouch = false; foot.CastShadow = false; foot.CFrame = root.CFrame * CFrame.new(0, -0.6, 0)
	local fw = Instance.new("Weld"); fw.Name = "Joint"; fw.Part0 = root; fw.Part1 = foot; fw.C0 = CFrame.new(0, -0.6, 0); fw.Parent = foot
	foot.Parent = model
	local gun, list = GunModels.Build(GUN, false)
	gun.Name = "Rifle"
	local grip = CFrame.new(0.55, 0.35, -1.25)
	for _, e in ipairs(list) do
		local w = Instance.new("Weld"); w.Part0 = root; w.Part1 = e[1]; w.C0 = grip * e[2]; w.Parent = e[1]
	end
	local muzzle = Instance.new("Attachment"); muzzle.Name = "Muzzle"
	muzzle.CFrame = grip * CFrame.new(GunModels.Specs[GUN].Muzzle); muzzle.Parent = root
	gun.Parent = model
	local att = Instance.new("Attachment"); att.Name = "Turn"; att.Parent = root
	local al = Instance.new("AlignOrientation"); al.Mode = Enum.OrientationAlignmentMode.OneAttachment
	al.Attachment0 = att; al.MaxTorque = 1e6; al.Responsiveness = 22; al.CFrame = root.CFrame.Rotation; al.Parent = root
	root.Anchored = true
	local safe = Instance.new("ForceField"); safe.Name = "PrepSafe"; safe.Visible = false; safe.Parent = model -- can't be hurt while held
	CS:AddTag(model, "MatchBot") -- MatchClient swings their legs
	local b = {
		model = model, hum = hum, root = root, turn = al, role = role, team = model:GetAttribute("HUDTeam"),
		gun = GUN, look = root.CFrame.LookVector, nextSense = 0, nextShot = 0, burst = 0, mag = C.Guns[GUN].Mag,
		blindUntil = 0, react = 0, moveT = 0, movePos = root.Position, nextPath = 0, nextSmash = 0,
	}
	brains[model] = b
	hum.HealthChanged:Connect(function(hp) -- being shot gives the shooter away
		if hp < (b.hp or 100) and hp > 0 then
			local by = Players:GetPlayerByUserId(hum:GetAttribute("LastHitBy") or 0)
			local r = by and by.Character and by.Character:FindFirstChild("HumanoidRootPart")
			if r and os.clock() >= b.blindUntil then b.heard = r.Position; b.heardT = os.clock() end
		end
		b.hp = hp
	end)
	hum.Died:Connect(function() al.Enabled = false; brains[model] = nil end)
end

-- let go at the start (attackers wait for prep to end)
function M.release(model)
	local b = brains[model]
	if not b or not b.root.Anchored then return end
	b.root.Anchored = false
	local safe = model:FindFirstChild("PrepSafe")
	if safe then safe:Destroy() end
	b.root:SetNetworkOwner(nil)
	b.moveT = os.clock(); b.movePos = b.root.Position
end

-- ===== orders from MatchServer =====
-- goal = {pos, reach (how close is there), look (point to watch once there), push (don't stop to fight)}
function M.goal(model, pos, reach, look, push)
	local b = brains[model]
	if not b then return end
	if not b.goal or (b.goal.pos - pos).Magnitude > 1 then b.path = nil; b.nextPath = 0; b.moveT = os.clock(); b.movePos = b.root.Position end
	b.goal = {pos = pos, reach = reach or 2, look = look, push = push}
end
function M.there(model)
	local b = brains[model]
	if not b or not b.goal then return false end
	local d = b.goal.pos - b.root.Position
	return flat(d).Magnitude <= b.goal.reach and math.abs(d.Y) < 5
end
function M.fighting(model) local b = brains[model]; return b ~= nil and b.target ~= nil end
function M.busy(model, on, look) -- planting / disabling: hands full
	local b = brains[model]
	if b then b.isBusy = on; b.busyLook = look end
end

-- ===== senses =====
local function clear(from, to, skip) -- can you see from one point to the other? Glass doesn't count
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	for _ = 1, 6 do
		rp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(from, to - from, rp)
		if not hit then return true end
		if not (hit.Instance:GetAttribute("Glass") or hit.Instance.Transparency >= 0.9) then return false end
		table.insert(skip, hit.Instance)
	end
	return false
end
local function visiblePart(b, char)
	local eye = b.model.Head.Position
	for _, n in ipairs({"UpperTorso", "HumanoidRootPart", "Head"}) do -- (the chest goes down with you when you crouch or lie down; dummies have none)
		local p = char:FindFirstChild(n)
		if p and clear(eye, p.Position, {b.model, char}) and not (_G.Gadgets and _G.Gadgets.smoked(eye, p.Position)) then return p end
	end
end
local function sense(b, now, enemies)
	local best, bestD
	if now >= b.blindUntil then
		for _, char in ipairs(enemies) do
			local r = alive(char) and char:FindFirstChild("HumanoidRootPart")
			if r then
				local to = r.Position - b.root.Position
				local d = to.Magnitude
				local ahead = d > 0.1 and b.root.CFrame.LookVector:Dot(to.Unit) or 1
				if d <= B.ViewRange and (ahead >= FOV or d < 5) and (not bestD or d < bestD) then
					local p = visiblePart(b, char)
					if p then best, bestD = {char = char, part = p}, d end
				end
			end
		end
	end
	if best then
		if not b.target or b.target.char ~= best.char then
			b.firstSeen = now; b.react = rng:NextNumber(B.React[1], B.React[2]); b.burst = 0
		end
		b.target = best; b.lastSeenT = now; b.lastSeen = best.part.Position
	elseif b.target and now - b.lastSeenT > 0.5 then
		b.target = nil
	end
	b.sees = best ~= nil
end

-- a gunshot nearby turns heads
function M.noise(plr, pos, loud) -- loud = share of the usual distance it carries (a suppressor)
	local team, now = plr:GetAttribute("HUDTeam"), os.clock()
	for _, b in pairs(brains) do
		if b.team ~= team and now >= b.blindUntil and (b.root.Position - pos).Magnitude <= B.HearRange * (loud or 1) then
			b.heard = pos; b.heardT = now
		end
	end
end
function M.flashed(pos)
	for _, b in pairs(brains) do
		local eye = b.model.Head.Position
		if (eye - pos).Magnitude <= Grenade.FLASH_FULL * Grenade.METRE and clear(eye, pos, {b.model}) then
			b.blindUntil = os.clock() + B.Blind; b.target = nil; b.sees = false; b.heard = nil; b.lastSeenT = nil
		end
	end
end

-- ===== shooting =====
local function shoot(b, now)
	local t = b.target
	if not t or not b.sees or b.isBusy or now < b.nextShot or now - b.firstSeen < b.react then return end
	if not t.part.Parent then return end
	local to = t.part.Position - b.model.Head.Position
	if flat(b.root.CFrame.LookVector):Dot(flat(to).Unit) < 0.9 then return end -- still turning
	if b.mag <= 0 then b.mag = C.Guns[b.gun].Mag; b.nextShot = now + B.Reload; b.burst = 0; return end
	if b.burst <= 0 then b.burst = rng:NextInteger(B.Burst[1], B.Burst[2]) end
	-- settles onto you the longer it sees you; moving targets and moving while shooting make it worse
	local k = math.clamp((now - b.firstSeen - b.react) / B.SettleTime, 0, 1)
	local err = B.SpreadFirst + (B.SpreadSettled - B.SpreadFirst) * k
	err += flat(t.part.AssemblyLinearVelocity).Magnitude * B.SpreadPerSpeed
	err += flat(b.root.AssemblyLinearVelocity).Magnitude * B.SpreadPerSpeed
	local dir = to.Unit + rng:NextUnitVector() * math.tan(math.rad(err)) * math.sqrt(rng:NextNumber())
	_G.GunShot(b.model, b.gun, b.model.Head.Position, dir.Unit, {damage = B.Damage, headMult = B.HeadMult, team = b.team, name = b.model.Name})
	b.mag -= 1; b.burst -= 1
	b.nextShot = now + (b.burst > 0 and C.Guns[b.gun].Rate * B.RateMult or rng:NextNumber(B.Pause[1], B.Pause[2]))
end

-- ===== walking =====
local AGENT = {AgentRadius = 1.3, AgentHeight = 5.4, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 5}
local function findPath(b)
	b.finding = true
	local goal = b.goal
	task.spawn(function()
		local path = PFS:CreatePath(AGENT)
		local ok = pcall(function() path:ComputeAsync(b.root.Position - UP * 2.5, goal.pos + UP * 0.5) end)
		b.finding = false
		if b.goal and b.goal.pos == goal.pos then
			if ok and path.Status == Enum.PathStatus.Success then b.path = path:GetWaypoints(); b.at = 2
			else b.path = nil; b.nextPath = os.clock() + 1.5 end
		end
	end)
end
-- stuck on something that breaks (a barricade, a window): hit it until it gives
local function smash(b, dir, now)
	if now < b.nextSmash then return end
	b.nextSmash = now + B.SmashEvery
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {b.model}
	for _, y in ipairs({0.8, -0.6, -2}) do
		local hit = workspace:Raycast(b.root.Position + UP * y, dir * 4, rp)
		if hit and (hit.Instance:GetAttribute("BarricadePlank") or hit.Instance:GetAttribute("Glass")) then
			D.Damage(hit.Instance, hit.Position, "melee", dir)
			return
		end
		if hit and _G.Gadgets and _G.Gadgets.ram(hit.Instance, b.role) then return end
	end
end
local function walk(b, now)
	local g = b.goal
	local hold = b.isBusy or b.root.Anchored or not g or M.there(b.model)
		or now < b.blindUntil or (b.target and not g.push)
	if hold then
		b.hum:Move(Vector3.zero); b.moving = nil; b.moveT = now; b.movePos = b.root.Position
		return
	end
	if not b.path then
		if not b.finding and now >= b.nextPath then findPath(b) end
		b.hum:Move(Vector3.zero); b.moving = nil; b.moveT = now
		return
	end
	local wp = b.path[b.at]
	while wp and flat(wp.Position - b.root.Position).Magnitude < 1.2 do b.at += 1; wp = b.path[b.at] end
	local to = flat((wp and wp.Position or g.pos) - b.root.Position)
	if to.Magnitude < 0.3 then b.path = nil; return end
	b.hum.WalkSpeed = B.WalkSpeed * (_G.Gadgets and _G.Gadgets.slow(b.root.Position, b.role) or 1)
	b.moving = to.Unit
	b.hum:Move(b.moving)
	if flat(b.root.Position - b.movePos).Magnitude > 1 then b.moveT = now; b.movePos = b.root.Position end
	if now - b.moveT > 0.6 then smash(b, b.moving, now) end
	if now - b.moveT > 5 then b.path = nil; b.nextPath = now; b.moveT = now end -- try another way
end

-- where to face: the enemy, then where one was just seen or heard, then the way it's going, then its post
local function face(b, now)
	local p, dir = b.root.Position, nil
	if b.isBusy then dir = b.busyLook and b.busyLook - p
	elseif b.target then dir = b.target.part.Position - p
	elseif b.heardT and now - b.heardT < 2.5 then dir = b.heard - p
	elseif b.lastSeenT and now - b.lastSeenT < 3 then dir = b.lastSeen - p
	elseif b.moving then dir = b.moving
	elseif b.goal and b.goal.look then
		dir = b.goal.look - p
		dir = CFrame.Angles(0, math.sin(now * 0.7 + p.X) * 0.6, 0) * dir -- looks around a little
	end
	if dir and flat(dir).Magnitude > 0.2 then b.look = flat(dir).Unit end
	b.turn.CFrame = CFrame.lookAt(Vector3.zero, b.look)
end

-- run every bot until keepGoing() says stop. enemies(team) -> the characters it may shoot
function M.run(keepGoing, enemies)
	task.spawn(function()
		while keepGoing() do
			local now = os.clock()
			for model, b in pairs(table.clone(brains)) do
				if not alive(model) then brains[model] = nil; continue end
				local ok, err = pcall(function()
					if now >= b.nextSense then b.nextSense = now + 0.12; sense(b, now, enemies(b.team)) end
					walk(b, now); face(b, now); shoot(b, now)
				end)
				if not ok and not b.warned then b.warned = true; warn("MatchBots: " .. tostring(err)) end
			end
			task.wait(0.05)
		end
	end)
end
function M.clear() table.clear(brains) end

_G.MatchBots = M -- GunServer (shots) and MechanicsServer (flashbangs) tell the bots what they'd notice
return M

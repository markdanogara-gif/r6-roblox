-- Placed and thrown gadgets, wall cameras and drones: where they are, who they belong to, what sets them off and what
-- breaks them. Models, numbers and placing rules: ReplicatedStorage.Guns.Gadgets. The same in the testing ground and in
-- live matches, where you only get so many (TestGround hands them out) and every round starts clean.
--
-- Everything that's out is a model in workspace.Gadgets with attributes Gadget (kind), Side, Owner (UserId), Label, and
-- Disabled (EMP) or Dead (a shot wall camera). Clients read those: tag ObsCam = can be looked through, BarbedWire = slows.
-- Things belong to the side that put them down and stay when you respawn or change side, so you can set something up as
-- a defender and then walk into it as an attacker. The Reset pedestal and a new round clear the lot.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local D = require(script.Parent:WaitForChild("Destruction"))
local Guns = RS:WaitForChild("Guns")
local Melee = require(Guns:WaitForChild("Melee"))
local Gd = require(Guns:WaitForChild("Gadgets"))
local Grenade = require(Guns:WaitForChild("Grenade"))
local L = require(RS:WaitForChild("Loadouts"))
local Sfx = require(RS:WaitForChild("Sfx"))
local remotes = RS:WaitForChild("MechRemotes")
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local INFO = Gd.INFO
local V = Vector3.new

local function remote(name) local r = Instance.new("RemoteEvent"); r.Name = name; r.Parent = remotes; return r end
local use, droneRemote, scan = remote("Gadget"), remote("Drone"), remote("Scan")
local folder = Instance.new("Folder"); folder.Name = "Gadgets"; folder.Parent = workspace

local items = {} -- model -> {kind, model, side, owner (Player), pos(), ...}
local order = 0

local function training() return MS:GetAttribute("Mode") ~= "Match" end
local function sideOf(plr) return not plr:GetAttribute("InMenu") and plr:GetAttribute("TestSide") or nil end
local function alive(char) local h = char and char:FindFirstChildOfClass("Humanoid"); return h ~= nil and h.Health > 0 end
local function able(char) return alive(char) and not char:GetAttribute("Downed") end -- (Downed: nothing in their hands)
local function chars()
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(t, p.Character) end end
	return t
end
-- the people this side's traps are for: players and match bots on the other side, and the practice targets
local function foes(side)
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local s = sideOf(p)
		if s and s ~= side and alive(p.Character) then table.insert(t, p.Character) end
	end
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and (m.Name == "Target" or m.Name == "TestDummy") and alive(m) then table.insert(t, m) end
	end
	for _, m in ipairs(CS:GetTagged("MatchBot")) do
		if m:IsDescendantOf(workspace) and m:GetAttribute("Side") ~= side and alive(m) then table.insert(t, m) end
	end
	return t
end

local function person(part) local m = part:FindFirstAncestorOfClass("Model"); return m ~= nil and m:FindFirstChildOfClass("Humanoid") ~= nil end
local function rayParams(...) -- solid things only, never people
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	local skip = foes("?"); for _, c in ipairs(chars()) do table.insert(skip, c) end
	for _, x in ipairs({...}) do table.insert(skip, x) end
	rp.FilterDescendantsInstances = skip
	return rp
end
-- what clients send: a real, finite vector; and a start point that's near their head with no wall in between
local function finite(v) return typeof(v) == "Vector3" and v.Magnitude < 1e6 end
local function handOf(char, origin)
	local head = char:FindFirstChild("Head")
	if not head then return nil end
	local to = origin - head.Position
	if to.Magnitude > 8 or to.Magnitude > 0.01 and workspace:Raycast(head.Position, to, rayParams(folder)) then return head.Position end
	return origin
end

-- ===== effects =====
local function anchor(pos, life)
	local p = Instance.new("Part"); p.Name = "Fx"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Transparency = 1
	p.Size = V(0.2, 0.2, 0.2); p.Position = pos; p.Parent = folder
	Debris:AddItem(p, life)
	return p
end
local function sparks(pos, n, color, speed, size, life)
	local a = anchor(pos, 2)
	local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color); e.LightEmission = 1; e.Size = NumberSequence.new(size or 0.16, 0); e.Lifetime = NumberRange.new(0.1, life or 0.4)
	e.Speed = NumberRange.new(speed * 0.4, speed); e.SpreadAngle = Vector2.new(180, 180); e.Drag = 3; e.Acceleration = V(0, -20, 0); e.Enabled = false; e.Parent = a
	e:Emit(n)
	return a
end
local function bits(it) -- pieces of a broken gadget
	local list = it.model:GetChildren()
	for _ = 1, math.min(9, #list) do
		local src = list[math.random(#list)]
		if src:IsA("BasePart") and src.Transparency < 0.9 then
			local p = Instance.new("Part"); p.Size = Vector3.new(math.clamp(src.Size.X, 0.05, 0.5), math.clamp(src.Size.Y, 0.05, 0.35), math.clamp(src.Size.Z, 0.05, 0.5))
			p.CFrame = src.CFrame; p.Color = src.Color:Lerp(Color3.new(0, 0, 0), 0.3); p.Material = src.Material; p.CanQuery = false; p.CanTouch = false; p.CollisionGroup = "Projectile"
			p.AssemblyLinearVelocity = V(math.random(-9, 9), math.random(4, 12), math.random(-9, 9)); p.AssemblyAngularVelocity = V(math.random(-9, 9), math.random(-9, 9), 0)
			p.Parent = folder; Debris:AddItem(p, 4)
		end
	end
end
local function light(model, color) -- status lights are the parts called Light
	for _, p in ipairs(model:GetDescendants()) do if p:IsA("BasePart") and p.Name == "Light" then p.Color = color or p:GetAttribute("On") or p.Color end end
end

-- ===== putting things down and taking them away =====
local dronesUsed = {} -- plr -> thrown this round: in a match a lost drone doesn't come back
local inAir = {} -- plr -> takes their nitro cell out of the air (MechanicsServer flies it)
local function refreshOwner(plr)
	if not plr then return end
	local n = {}
	for _, it in pairs(items) do if it.owner == plr and not it.model:GetAttribute("Laser") then n[it.kind] = (n[it.kind] or 0) + 1 end end
	plr:SetAttribute("C4Planted", (n.C4 or 0) > 0 or inAir[plr] ~= nil)
	plr:SetAttribute("HUD_Drones", INFO.Drone.keep - (training() and n.Drone or not training() and dronesUsed[plr] or 0))
end
local function penalize(it,shooter)
	if not shooter or not shooter:IsA("Player") or not shooter.Parent then return end
	if it.owner~=shooter and it.side~=sideOf(shooter) then return end
	if MS:GetAttribute("Mode")=="Match" then
		shooter:SetAttribute("MatchPoints",(shooter:GetAttribute("MatchPoints") or 0)-10)
	end
	RS.HUD.Score:FireClient(shooter,-10,it.kind=="Drone" and "Team Gadget" or "Friendly Gadget Destroyed")
end
local function reward(it,shooter) -- something of the other side's
	if not shooter or not shooter:IsA("Player") or not shooter.Parent then return end
	local side = sideOf(shooter)
	if not side or side==it.side or it.owner==shooter then return end
	if MS:GetAttribute("Mode")=="Match" then
		shooter:SetAttribute("MatchPoints",(shooter:GetAttribute("MatchPoints") or 0)+10)
	end
	RS.HUD.Score:FireClient(shooter,10,it.kind=="Drone" and "Drone Destroyed" or "Gadget Destroyed")
end
local function remove(it, how, shooter) -- how: "pickup", "broken" or nil (just gone)
	if items[it.model] ~= it then return end
	items[it.model] = nil
	if how=="broken" then penalize(it,shooter); reward(it,shooter) end
	if it.triggerOwner then it.triggerOwner:SetAttribute("RemoteReady",nil) end
	if it.lasers then it.lasers:Destroy() end
	if how == "broken" then
		bits(it); sparks(it.pos(), it.electronic and 24 or 8, Color3.fromRGB(255, 200, 120), 12)
		Sfx.Play(it.kind == "Shield" and "ShieldBreak" or it.kind == "Wire" and "WireBreak" or "GadgetBreak", it.pos())
	elseif how == "pickup" then Sfx.Play("GadgetPickup", it.pos()) end
	it.model:Destroy()
	refreshOwner(it.owner)
end
local devices = { Static={electronic=true,keep=4}, Dynamo={electronic=true,keep=4},
	Kiln={electronic=true,keep=1}, Fume={electronic=true,keep=1}, Null = {electronic=true,keep=3}, Rookery = {electronic=true,keep=2},
	Wren={electronic=true,keep=2}, Bracken={keep=3}, Cobalt={electronic=true,keep=3} }
local function register(kind, model, side, owner, label)
	local laser = model:GetAttribute("Laser")==true
	order += 1
	local it = {kind = kind, model = model, side = side, owner = owner, n = order, electronic = (INFO[kind] or devices[kind]).electronic, off = 0}
	it.pos = function() return model:GetPivot().Position end
	model.Name = kind
	model:SetAttribute("Gadget", kind); model:SetAttribute("Side", side); model:SetAttribute("Owner", owner and owner.UserId or 0); model:SetAttribute("Label", label)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p:SetAttribute("GadgetPart", true)
			p.CanQuery = kind ~= "Wire"; p.CanCollide = p:GetAttribute("Solid") == true and kind == "Shield"
			if p.CanCollide then -- match bots plan through a shield and knock it down (they can't climb over)
				local pass = Instance.new("PathfindingModifier"); pass.PassThrough = true; pass.Parent = p
			end
			if p.Name == "Light" then p:SetAttribute("On", p.Color) end
		end
	end
	if (INFO[kind] or devices[kind]).pickup and owner then
		local att = Instance.new("Attachment"); att.Name = "PromptAtt"; att.Parent = model.PrimaryPart
		local pr = Instance.new("ProximityPrompt"); pr.Name = "GadgetPickup"; pr.ActionText = "Pick up"; pr.ObjectText = ""; pr.HoldDuration = 0.5
		pr.KeyboardKeyCode = Enum.KeyCode.F; pr.MaxActivationDistance = kind == "Wire" and 7 or 5; pr.RequiresLineOfSight = false; pr.Style = Enum.ProximityPromptStyle.Custom
		pr:SetAttribute("Owner", owner.UserId); pr.Parent = att -- (GadgetClient hides it from everyone else)
		pr.Triggered:Connect(function(plr)
			if plr ~= owner or items[model] ~= it then return end
			if kind=="Drone" and model:GetAttribute("Laser") then
				local char=plr.Character
				if char then char:SetAttribute("LaserUsed",math.max(0,(char:GetAttribute("LaserUsed") or 0)-1)) end
			elseif kind == "Drone" and dronesUsed[plr] then dronesUsed[plr] = math.max(0, dronesUsed[plr] - 1) end
			local a = L.CountAttr(kind)
			local left = plr:GetAttribute(a)
			if left and left >= 0 and table.find(L.Kit(plr), kind) then plr:SetAttribute(a, left + 1) end -- back in the bag, where they're counted
			remove(it, "pickup")
		end)
	end
	model.Parent = folder
	items[model] = it
	if owner then -- only so many of each: the oldest goes
		local mine = {}
		for _, o in pairs(items) do if o.owner == owner and o.kind == kind and (o.model:GetAttribute("Laser")==true)==laser then table.insert(mine, o) end end
		if #mine > (INFO[kind] or devices[kind]).keep then
			table.sort(mine, function(a, b) return a.n < b.n end)
			remove(mine[1])
		end
	end
	refreshOwner(owner)
	return it
end
-- What it stands on or is stuck to can be blown away. Walls and floors get cut into new pieces all the time, so this looks
-- for anything solid behind it instead of following one part (the watching loop asks four times a second).
local LANDED = {C4 = "C4Stick", Alarm = "AlarmStick", Claymore = "ClaymoreSettle", Shield = "ShieldSet", Wire = "WireSet"}
local function held(it, rp) -- (only a shield is solid itself)
	return workspace:Raycast(it.at + it.normal * 0.3, it.normal * -0.6, it.kind == "Shield" and rayParams(it.model) or rp) ~= nil
end
local function standOn(it, hit)
	it.at, it.normal = hit.Position, hit.Normal
end
local function fall(it) -- drops to the floor below; things screwed to a wall break
	if not LANDED[it.kind] then remove(it, "broken"); return end
	local hit = workspace:Raycast(it.at + it.normal * 0.3, V(0, -60, 0), rayParams(it.model))
	if not hit then remove(it); return end
	local f = it.frame and it.frame.Rotation + hit.Position or Gd.SurfaceFrame(hit.Position, hit.Normal, it.look)
	if it.frame then it.frame = f end
	it.model:PivotTo(f * it.rest)
	standOn(it, hit)
	Sfx.Play(LANDED[it.kind], hit.Position)
end

-- ===== breaking them =====
function D.GadgetHit(part, pos, kind, dir, shooter) -- a bullet or a melee hit something of ours. true = it goes on through
	local m = part
	while m and not items[m] do m = m.Parent end
	local it = m and items[m]
	if not it then return true end
	if it.kind == "Shield" then
		D.spark(pos); Sfx.Play("ShieldHit", pos, 0.8)
		return false
	elseif it.kind == "BPCam" and kind == "bullet" and dir and dir:Dot(m:GetAttribute("Front")) < -0.35 then
		D.spark(pos); Sfx.Play("ShieldHit", pos, 0.8) -- the glass front stops bullets; the sides and back don't
		return false
	elseif it.kind == "SecCam" then
		if not it.dead then
			penalize(it,shooter)
			it.dead = true; it.model:SetAttribute("Dead", true)
			if kind == "bullet" and shooter and sideOf(shooter)=="Attack" then
				local hud = game.ReplicatedStorage.HUD
				if hud.MatchState:GetAttribute("Mode") == "Match" then
					shooter:SetAttribute("MatchPoints", (shooter:GetAttribute("MatchPoints") or 0) + 10)
				end
				hud.Score:FireClient(shooter, 10, "Camera Destroyed")
			end
			sparks(pos, 30, Color3.fromRGB(255, 200, 120), 14); Sfx.Play("GadgetBreak", pos)
			light(it.model, Color3.fromRGB(30, 30, 30))
			Gd.Pose("SecCam", it.list, it.frame, 1, it.head * CFrame.Angles(math.rad(38), 0, math.rad(14))) -- hangs down
			for _, e in ipairs(it.list) do if e[1].Name == "Lens" or e[1].Name == "Face" then e[1].Color = Color3.fromRGB(16, 16, 16); e[1].Material = Enum.Material.Slate end end
		end
		return true
	end
	remove(it, "broken", shooter)
	return true
end
local SOFT = {"Plank", "SoftPanel", "SoftFloor", "Hatch", "Glass", "Barricade", "BarricadePlank"}
local function shut(a, b, rp) -- a reinforced or hard wall between two points (soft ones don't stop a blast)
	local dir = (b - a).Magnitude > 0.01 and (b - a).Unit or V(0, 1, 0)
	for _ = 1, 8 do
		local hit = workspace:Raycast(a, b - a, rp)
		if not hit then return false end
		local soft = false
		for _, n in ipairs(SOFT) do soft = soft or hit.Instance:GetAttribute(n) ~= nil end
		if not soft or hit.Instance:GetAttribute("Reinforced") then return true end
		a = hit.Position + dir * 0.02
		if (b - a):Dot(dir) <= 0 then return false end
	end
	return false
end
function D.GadgetBlast(pos, radius, shooter)
	local hit = {}
	local rp = rayParams(folder)
	for m, it in pairs(items) do
		local at = it.pos()
		local reach = radius * 1.6 + (it.kind == "Wire" and INFO.Wire.Radius * 0.7 or it.kind == "Shield" and 1.5 or 0)
		if (at - pos).Magnitude < reach and not shut(pos, at, rp) then table.insert(hit, it) end
	end
	for _, it in ipairs(hit) do
		if it.kind == "SecCam" then D.GadgetHit(it.model.PrimaryPart, it.pos(), "blast", nil, shooter) else remove(it, "broken", shooter) end
	end
end
local api = {}
-- wire has no solid parts to hit, so a melee is checked against the coils here. true = it hit the wire
function api.melee(origin, dir, res, shooter)
	local solid = res and (res.Instance.CanCollide and res.Normal.Y < 0.7 or person(res.Instance))
	for _, it in pairs(items) do
		if it.kind == "Wire" then
			for d = 0.5, 5, 0.5 do
				if solid and d > res.Distance then break end
				local p = it.model:GetPivot():PointToObjectSpace(origin + dir * d)
				if p.Y > -0.6 and p.Y < 1.6 and V(p.X, 0, p.Z).Magnitude < INFO.Wire.Radius then
					it.hits = (it.hits or 0) + 1
					Sfx.Play("WireHit", origin + dir * d)
					if it.hits >= INFO.Wire.Hits then remove(it, "broken", shooter) else sparks(origin + dir * d, 10, Color3.fromRGB(230, 220, 200), 8) end
					return true
				end
			end
		end
	end
	return false
end

-- ===== what match bots notice (MatchBots) =====
function api.smoked(a, b) -- smoke between two points
	for _, c in ipairs(CS:GetTagged("SmokeCloud")) do
		if c:IsDescendantOf(workspace) and not c:GetAttribute("Over") then
			local up = V(1, INFO.Smoke.Radius / INFO.Smoke.Height, 1) -- (a dome: measured with its height stretched to its width)
			local mid, a, b = c.Position * up, a * up, b * up
			local d = b - a
			local near = a + d * math.clamp((mid - a):Dot(d) / math.max(d:Dot(d), 1e-4), 0, 1)
			if (near - mid).Magnitude < INFO.Smoke.Radius * 0.8 then return true end
		end
	end
	return false
end
function api.slow(pos, side) -- share of their walking speed left: 1, or less in the other side's barbed wire
	for _, it in pairs(items) do
		if it.kind == "Wire" and it.side ~= side then
			local p = it.model:GetPivot():PointToObjectSpace(pos)
			if p.Y > -1 and p.Y < 5.5 and V(p.X, 0, p.Z).Magnitude < INFO.Wire.Radius + 0.4 then return INFO.Wire.Slow end
		elseif it.kind == "Bracken" and it.side ~= side then
			local d = pos - it.pos()
			if d.Y > -1.5 and d.Y < 5.5 and V(d.X, 0, d.Z).Magnitude < 5 then return .65 end
		end
	end
	return 1
end
function api.ram(part, side) -- a bot in the way of the other side's shield knocks it down in a few hits
	for m, it in pairs(items) do
		if it.kind == "Shield" and it.side ~= side and part:IsDescendantOf(m) then
			it.hits = (it.hits or 0) + 1
			if it.hits >= 4 then remove(it, "broken") else D.spark(part.Position); Sfx.Play("ShieldHit", part.Position, 0.8) end
			return true
		end
	end
	return false
end

-- ===== EMP =====
local function working(it) return os.clock() >= it.off end
function api.jammed(pos)
	for _,device in items do
		if device.kind=="Static" and working(device) and (device.pos()-pos).Magnitude<10 then return true end
	end
	return false
end
local function setOff(it, secs)
	it.off = os.clock() + secs
	it.model:SetAttribute("Disabled", true); light(it.model, Color3.fromRGB(35, 38, 42))
	if it.lasers then it.lasers:Destroy(); it.lasers = nil end
	local stamp = it.off
	task.spawn(function()
		while items[it.model] == it and os.clock() < stamp and it.off == stamp do
			sparks(it.pos(), 7, Color3.fromRGB(110, 190, 255), 5, 0.12, 0.3); task.wait(math.min(0.35 + math.random() * 0.5, math.max(0, stamp - os.clock())))
		end
		if items[it.model] == it and it.off == stamp and not it.dead then it.model:SetAttribute("Disabled", nil); light(it.model) end
	end)
end
local function emp(pos, side)
	local I = INFO.EMP
	Sfx.Play("EMPBurst", pos)
	local ball = Instance.new("Part"); ball.Shape = Enum.PartType.Ball; ball.Anchored = true; ball.CanCollide = false; ball.CanQuery = false; ball.CanTouch = false; ball.CastShadow = false
	ball.Material = Enum.Material.ForceField; ball.Color = Color3.fromRGB(90, 180, 255); ball.Size = V(0.4, 0.4, 0.4); ball.Position = pos; ball.Parent = folder
	TweenService:Create(ball, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = V(2, 2, 2) * I.Radius, Transparency = 1}):Play()
	Debris:AddItem(ball, 0.6)
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(110, 190, 255); l.Range = 16; l.Brightness = 5; l.Parent = sparks(pos, 60, Color3.fromRGB(120, 200, 255), 30, 0.22, 0.5)
	TweenService:Create(l, TweenInfo.new(0.4), {Brightness = 0}):Play()
	for _ = 1, 7 do -- crooked arcs to random points of the ball
		local to = V(math.random() - 0.5, math.random() - 0.4, math.random() - 0.5).Unit * I.Radius * (0.5 + math.random() * 0.4)
		local last = pos
		for i = 1, 5 do
			local p = pos + to * i / 5 + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.9
			local s = Instance.new("Part"); s.Anchored = true; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false; s.CastShadow = false
			s.Material = Enum.Material.Neon; s.Color = Color3.fromRGB(170, 220, 255); s.Size = V(0.05, 0.05, (p - last).Magnitude); s.CFrame = CFrame.lookAt((p + last) / 2, p); s.Parent = folder
			TweenService:Create(s, TweenInfo.new(0.22), {Transparency = 1}):Play(); Debris:AddItem(s, 0.25)
			last = p
		end
	end
	for _, it in pairs(items) do -- through walls, but not your own side's things
		if it.electronic and it.side ~= side and not it.dead and (it.pos() - pos).Magnitude <= I.Radius + 0.5 then setOff(it, I.Time) end
	end
end

-- ===== smoke =====
local clouds = {} -- plr -> their clouds, oldest first
local function smoke(pos, plr)
	local I, over = INFO.Smoke, false
	Sfx.Play("SmokeDeploy", pos)
	local can = Grenade.Build(true, "Smoke"); can.Name = "SmokeCan"
	can:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.random() * 6, math.pi / 2)); can.Parent = folder
	local cloud = anchor(pos, I.Time + 6); cloud.Name = "SmokeCloud"
	CS:AddTag(cloud, "SmokeCloud") -- bulletproof cameras see through it (CameraClient)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {folder, unpack(chars())}; rp.RespectCanCollide = true
	-- a dome: rounded shoulders, its top just above a doorway (6.5 studs), and wide open floor under it. Each puff stays on this
	-- side of the walls and under the ceiling, so in a corridor or a corner it fills what's there.
	local from = pos + V(0, 0.6, 0)
	local PUFF, TOP = 2.2, I.Height - 2.2 -- how far a full-grown puff reaches from its middle, how high the highest middle is
	local spots = {}
	for _, l in ipairs({{0.18, {{0, 1}, {0.45, 6}, {0.95, 11}}}, {0.62, {{0, 1}, {0.55, 6}, {1, 8}}}, {1, {{0, 1}, {0.8, 5}}}}) do -- how high up, {how far out, puffs}
		local high = l[1]
		local wide = (I.Radius - PUFF) * math.sqrt(1 - (high * 0.86) ^ 2)
		for _, ring in ipairs(l[2]) do
			for i = 1, ring[2] do
				local a = (i + high * 0.7 + ring[1]) / ring[2] * 2 * math.pi
				local out = V(math.cos(a), 0, math.sin(a)) * wide * ring[1]
				if ring[1] > 0 then
					local hit = workspace:Raycast(from, out.Unit * (out.Magnitude + 2), rp)
					if hit then out = out.Unit * math.clamp(hit.Distance - 2, 0, out.Magnitude) end
				end
				local up = TOP * high + 0.4
				local lid = workspace:Raycast(from + out, V(0, up + 1.6, 0), rp)
				if lid then up = math.min(up, math.max(0.3, lid.Distance + 0.6 - 1.8)) end
				table.insert(spots, out + V(0, up, 0))
			end
		end
	end
	local list = {}
	for _, off in ipairs(spots) do
		local at = Instance.new("Attachment"); at.Position = off; at.Parent = cloud
		local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(116, 118, 121), Color3.fromRGB(94, 96, 100)); e.LightEmission = 0; e.LightInfluence = 1
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(0.25, 4.6), NumberSequenceKeypoint.new(1, 5.4)})
		e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.15, 0.06), NumberSequenceKeypoint.new(0.7, 0.12), NumberSequenceKeypoint.new(1, 1)})
		e.Lifetime = NumberRange.new(2.4, 3.4); e.Rate = 5; e.Speed = NumberRange.new(0.1, 0.35); e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-14, 14); e.Enabled = false; e.Parent = at
		table.insert(list, {e, off.Magnitude})
	end
	do -- the first second: it bursts out of the can and billows up
		local at = Instance.new("Attachment"); at.Position = V(0, 0.4, 0); at.Parent = cloud
		local e = list[1][1]:Clone(); e.Rate = 26; e.Speed = NumberRange.new(5, 12); e.Drag = 3.2; e.SpreadAngle = Vector2.new(75, 75); e.Lifetime = NumberRange.new(1.1, 1.7)
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 3), NumberSequenceKeypoint.new(1, 4)}); e.Parent = at
		e.Enabled = true; task.delay(1.1, function() e.Rate = 5; e.Speed = NumberRange.new(2, 5) end); table.insert(list, {e, 0})
	end
	local mine = clouds[plr] or {}; clouds[plr] = mine
	local function stop()
		if over then return end
		over = true; cloud:SetAttribute("Over", true)
		for _, s in ipairs(list) do s[1].Enabled = false end
		can:Destroy(); Debris:AddItem(cloud, 6)
		local i = table.find(mine, stop); if i then table.remove(mine, i) end
		if #mine == 0 and clouds[plr] == mine then clouds[plr] = nil end
	end
	for _, s in ipairs(list) do -- rolls outwards over the first second
		task.delay(s[2] / I.Radius * 0.9, function() if not over then s[1].Enabled = true; s[1]:Emit(5) end end)
	end
	table.insert(mine, stop)
	if #mine > I.keep then mine[1]() end -- only so many at once: the oldest thins out
	task.delay(I.Time, stop)
end

-- ===== what thrown gadgets do where they land (MechanicsServer flies them) =====
function api.airborne(plr, grab) inAir[plr] = grab; refreshOwner(plr) end
function api.land(kind, plr, pos, hit, dir)
	if kind == "C4" then api.airborne(plr, nil) end
	local side = plr:GetAttribute("TestSide")
	if kind == "Smoke" then smoke(pos, plr)
	elseif kind == "EMP" then emp(pos, side)
	elseif kind == "Impact" then
		local I = INFO.Impact
		local n = hit and hit.Normal or V(0, 1, 0)
		Sfx.Play("ImpactBlast", pos)
		D.Blast(pos - n * 0.1, I.Hole, {noHurt = true, normal = n, by=plr})
		D.Hurt(pos + n * 0.3, I, plr, "Impact")
	elseif hit and side and plr.Parent then -- nitro cell, alarm: stick
		local m = hit.Instance:FindFirstAncestorOfClass("Model")
		if person(hit.Instance) then -- doesn't stick to people: drops at their feet
			hit = workspace:Raycast(pos, V(0, -60, 0), rayParams(m))
			if not hit then return end
		end
		local model, list = Gd.Build(kind, true)
		dir = (typeof(dir) == "Vector3" and dir.Magnitude > 0.1) and dir or V(0, 0, 1)
		local f = Gd.SurfaceFrame(hit.Position, hit.Normal, dir)
		Gd.Pose(kind, list, f, 1)
		local it = register(kind, model, side, plr)
		it.rest, it.look = f:ToObjectSpace(model:GetPivot()), dir
		standOn(it, hit)
		Sfx.Play(kind == "C4" and "C4Stick" or "AlarmStick", hit.Position)
	end
end

-- ===== nitro cell =====
local lastSet = {}
local function setOffC4(plr)
	if not sideOf(plr) or not able(plr.Character) then return end -- nobody left to press it
	if lastSet[plr] and os.clock() - lastSet[plr] < 0.25 then return end
	lastSet[plr] = os.clock()
	local grab = inAir[plr]
	if grab then -- still in the air: it goes off there
		local pos = grab(); api.airborne(plr, nil)
		if pos then Sfx.Play("C4Blast", pos); D.Blast(pos, INFO.C4.Hole, {noHurt = true, by=plr}); D.Hurt(pos, INFO.C4, plr, "C4") end
		return
	end
	for _, it in pairs(items) do
		if it.kind == "C4" and it.owner == plr then
			if not working(it) then Sfx.Play("GadgetDud", it.pos()); return end
			local I, pos, n = INFO.C4, it.pos(), it.model:GetPivot().ZVector
			remove(it)
			Sfx.Play("C4Blast", pos)
			D.Blast(pos, I.Hole, {noHurt = true, normal = n, by=plr})
			D.Hurt(pos + n * 0.4, I, plr, "C4")
			return
		end
	end
end

-- ===== placing =====
local START = {}
function START.HardBreach(it, frame)
	local I = INFO.HardBreach
	Sfx.Play("HardBreachArm", frame.Position)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < I.Fuse do -- the igniter light blinks, faster and faster
			task.wait(math.min(math.max(0.07, 0.2 * (1 - (os.clock() - t0) / I.Fuse)), math.max(0, t0 + I.Fuse - os.clock())))
			if items[it.model] ~= it then return end
			while items[it.model] == it and (not working(it) or api.jammed(frame.Position)) do task.wait(.15) end
			if items[it.model] ~= it then return end
			it.blink = not it.blink; light(it.model, it.blink and Color3.fromRGB(60, 14, 10) or nil)
		end
		local burn = Sfx.Play("HardBreachBurn", frame.Position)
		local trims = {}
		for _, e in ipairs(it.list) do if e[1].Name == "Trim" and e[2].Position.Magnitude < 1.3 then table.insert(trims, e[1]) end end
		local glow = Instance.new("PointLight"); glow.Color = Color3.fromRGB(255, 150, 60); glow.Range = 14; glow.Brightness = 3; glow.Parent = it.model.PrimaryPart
		t0 = os.clock()
		for i, p in ipairs(trims) do -- it burns round the hole
			while os.clock() - t0 < I.Burn * i / #trims do task.wait() end
			if items[it.model] ~= it then Sfx.Stop(burn); return end
			p.Material = Enum.Material.Neon; p.Color = Color3.fromRGB(255, 170, 80)
			if i % 2 == 0 then sparks(p.Position + frame.ZVector * 0.15, 12, Color3.fromRGB(255, 180, 90), 16, 0.14, 0.5) end
		end
		Sfx.Stop(burn) -- the recording is longer than the burn
		if items[it.model] ~= it then return end
		local owner = it.owner
		remove(it)
		Sfx.Play("HardBreachBlast", frame.Position)
		local n = frame.ZVector
		local face = workspace:Raycast(frame.Position + n * 0.1, n * -0.8, rayParams(folder)) -- the solid face under the ribs and boards it lies on
		local at = face and face.Position or frame.Position
		if D.HardBreach(at - n * 0.1, n, I.Hole) then
			local e = Instance.new("Explosion"); e.Position = at; e.BlastRadius = 0; e.BlastPressure = 0; e.DestroyJointRadiusPercent = 0; e.Parent = workspace
			D.GadgetBlast(at, I.Hole, owner)
		else D.Blast(at - n * 0.3, I.Hole, {noHurt = true, normal = n, square = true, by=owner}) end
		-- once, from inside the hole, so nobody is hit from both sides of the wall; from the front if nothing opened
		local through = not workspace:Raycast(at + n * 0.3, n * -1.6, rayParams(folder))
		D.Hurt(at + n * (through and -0.3 or 0.3), I, owner, "HardBreach")
	end)
end
function START.Claymore(it)
	it.armAt = os.clock() + INFO.Claymore.Arm
	task.delay(INFO.Claymore.Arm, function() if items[it.model] == it then Sfx.Play("ClaymoreArm", it.pos()) end end)
end
function START.Wire(it)
	CS:AddTag(it.model, "BarbedWire")
	local t0, last = os.clock(), 0
	local c; c = RunService.Heartbeat:Connect(function()
		local u = (os.clock() - t0) / 0.7
		if items[it.model] ~= it then c:Disconnect(); return end
		if u < 1 and os.clock() - last < 0.09 then return end -- hundreds of pieces to send, so not every frame
		last = os.clock()
		Gd.Pose("Wire", it.list, it.frame, math.min(1, u))
		if u >= 1 then c:Disconnect() end
	end)
end
function START.BPCam(it, frame)
	it.model:SetAttribute("Front", frame.ZVector)
	it.model:SetAttribute("Eye", frame * CFrame.new(0, 0.05, 0.45) * CFrame.Angles(0, math.pi, 0)); it.model:SetAttribute("Turn", 40)
	CS:AddTag(it.model, "ObsCam")
end

local lastPlace = {}
use.OnServerEvent:Connect(function(plr, what, kind, origin, dir)
	if what == "C4" then setOffC4(plr); return end
	local body = plr.Character
	if what == "Hold" or what == "Start" or what == "Stop" then -- only for what the others see (GadgetBodies): nothing is placed here
		if not body then return end
		if what ~= "Start" then body:SetAttribute("PlaceAt", nil) end
		if what == "Stop" then return end
		local ok = type(kind) == "string" and INFO[kind] and INFO[kind].way == "Place" and sideOf(plr) and alive(body) and (plr:GetAttribute(L.CountAttr(kind)) or 0) ~= 0
		body:SetAttribute("HeldGadget", ok and kind or nil)
		if what == "Start" and ok and finite(origin) and finite(dir) and dir.Magnitude > 0.5 then
			local from = handOf(body, origin)
			local frame = from and Gd.Find(kind, from, dir, chars())
			body:SetAttribute("PlaceAt", frame or nil)
		end
		return
	end
	if what ~= "Place" or not INFO[kind] or INFO[kind].way ~= "Place" then return end
	local side, char = sideOf(plr), plr.Character
	if not side or not able(char) or plr:GetAttribute("MatchFrozen") or (plr:GetAttribute(L.CountAttr(kind)) or 0) == 0 then return end
	if lastPlace[plr] and os.clock() - lastPlace[plr] < INFO[kind].Time * 0.7 then return end -- it takes that long to set up
	if not finite(origin) or not finite(dir) or dir.Magnitude < 0.5 then return end
	origin = handOf(char, origin)
	if not origin then return end
	local frame, hit = Gd.Find(kind, origin, dir, chars())
	if not frame then return end
	lastPlace[plr] = os.clock()
	char:SetAttribute("HeldGadget", nil); char:SetAttribute("PlaceAt", nil)
	local a = L.CountAttr(kind)
	if plr:GetAttribute(a) > 0 then plr:SetAttribute(a, plr:GetAttribute(a) - 1) end
	local model, list = Gd.Build(kind, true)
	Gd.Pose(kind, list, frame, kind == "Wire" and 0 or 1)
	local it = register(kind, model, side, plr, kind == "BPCam" and "BULLETPROOF CAM" or nil)
	it.list, it.frame = list, frame
	it.rest = frame:ToObjectSpace(model:GetPivot())
	if kind == "Shield" then it.pos = function() return it.frame * V(0, 1.7, 0) end -- the middle, not the first plate's
	elseif kind == "HardBreach" then it.pos = function() return frame.Position end end
	standOn(it, hit)
	if START[kind] then START[kind](it, frame) end
	Sfx.Play(kind == "Claymore" and "ClaymoreSettle" or kind .. "Set", frame.Position)
end)

-- ===== watching: claymore lasers, alarms =====
local LASERS = {0, 30, -30}
local function beams(it) -- three red lines out of the eye
	local m = Instance.new("Model"); m.Name = "Lasers"
	for i in ipairs(LASERS) do
		local p = Instance.new("Part"); p.Name = "Beam" .. i; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.Neon; p.Color = Color3.fromRGB(255, 40, 30); p.Transparency = 0.35; p.Parent = m
	end
	m.Parent = folder
	return m
end
local function claymore(it, solid, foesOf)
	local I = INFO.Claymore
	if os.clock() < it.armAt or not working(it) or it.tripped then return end
	if not it.lasers then it.lasers = beams(it) end
	local eye = it.frame * CFrame.new(0, 0.79, -0.13)
	local ignore = RaycastParams.new(); ignore.FilterType = Enum.RaycastFilterType.Include; ignore.FilterDescendantsInstances = foesOf(it.side)
	for i, a in ipairs(LASERS) do
		local dir = (eye * CFrame.Angles(0, math.rad(a), 0)).LookVector
		local wall = workspace:Raycast(eye.Position, dir * I.Laser, solid)
		local len = wall and wall.Distance or I.Laser
		local p = it.lasers["Beam" .. i]
		p.Size = V(0.025, 0.025, len); p.CFrame = CFrame.lookAt(eye.Position + dir * len / 2, eye.Position + dir * len)
		if workspace:Spherecast(eye.Position - dir * 0.2, 0.12, dir * (len + 0.1), ignore) then
			it.tripped = true
			Sfx.Play("ClaymoreTrip", eye.Position)
			task.delay(I.Delay, function()
				if items[it.model] ~= it or not working(it) then it.tripped = nil; return end
				local pos, look, owner = it.pos() + V(0, 0.2, 0), it.frame.LookVector, it.owner
				remove(it)
				Sfx.Play("ClaymoreBlast", pos)
				D.Blast(pos + look * 0.6, 2, {noHurt = true, noHatch = true, by=owner})
				D.Hurt(pos, I, owner, "Claymore", look)
			end)
			return
		end
	end
end
local function alarm(it, now, foesOf)
	local I = INFO.Alarm
	if not working(it) then return end
	it.seen = it.seen or {}
	local on, pos = false, it.pos()
	local here = {}
	for _, ch in ipairs(foesOf(it.side)) do
		local root = ch:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - pos).Magnitude <= I.Radius then
			here[ch] = true
			it.seen[ch] = it.seen[ch] or now
			local plr = Players:GetPlayerFromCharacter(ch)
			if plr or CS:HasTag(ch, "MatchBot") then on = true elseif now - it.seen[ch] < 3 then on = true end -- a target just standing there only sets it off for a moment
		end
	end
	for ch in pairs(it.seen) do if not here[ch] then it.seen[ch] = nil end end
	if on and now >= (it.nextBeep or 0) then
		it.nextBeep = now + I.Beep
		Sfx.Play("AlarmBeep", pos)
		light(it.model, Color3.fromRGB(255, 50, 40)); task.delay(I.Beep * 0.5, function() if items[it.model] == it and working(it) then light(it.model) end end)
	end
end
local acc, nextCheck = 0, 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 1 / 20 then return end
	acc = 0
	if not next(items) then return end
	local now = os.clock()
	local solid, near -- worked out once a tick, and only when something needs them
	local function foesOf(side)
		near = near or {}; near[side] = near[side] or foes(side)
		return near[side]
	end
	local check = now >= nextCheck
	if check then nextCheck = now + 0.25 end
	for _, it in pairs(table.clone(items)) do
		local trap = it.kind == "Claymore"
		if check or trap then solid = solid or rayParams() end
		if check and it.at then
			it.loose = not held(it, solid) and (it.loose or 0) + 1 or 0
			if it.loose > 1 then it.loose = 0; fall(it); continue end -- twice running: a wall being cut can be gone for a moment
		elseif check and it.kind == "Drone" and it.ready and now - it.driven > 1 then
			local at = it.pos()
			if not workspace:Raycast(at, V(0, -1.1, 0), solid) then -- (it bridges the steps of a stair)
				local hit = workspace:Raycast(at, V(0, -60, 0), solid)
				if hit then it.place(it.model.PrimaryPart.CFrame + V(0, hit.Position.Y + INFO.Drone.Size - at.Y, 0)); Sfx.Play("DroneLand", hit.Position) else remove(it) end
			end
		end
		if trap then claymore(it, solid, foesOf) elseif it.kind == "Alarm" then alarm(it, now, foesOf) end
	end
end)

-- ===== default cameras =====
-- {name, where the bracket goes, what it looks at, the wall's outward direction}
local CAMERAS = {
	{"1F WEST ROOM", V(-15.5, 8.1, -38.2), V(-5, 2.5, -25), V(1, 0, 0)},
	{"1F EAST ROOM", V(15.5, 8.1, -21), V(5, 2.5, -35), V(-1, 0, 0)},
	{"2F WEST ROOM", V(-15.5, 18.1, -21.5), V(-4, 12.5, -28), V(1, 0, 0)},
	{"2F LANDING", V(15.5, 18.1, -39), V(2, 12.5, -27), V(-1, 0, 0)},
	{"FRONT YARD", V(3, 8.2, -19.5), V(-3, 1, 6), V(0, 0, 1)},
	{"STAIRS", V(16.5, 8.2, -39), V(27, 3, -25), V(1, 0, 0)},
}
function api.cameras()
	for _, it in pairs(table.clone(items)) do if it.kind == "SecCam" then remove(it) end end
	local spots, range = CAMERAS, workspace:FindFirstChild("MechanicsRange")
	if range and range:FindFirstChild("Cameras") then -- a map with its own: parts facing out of the wall, attributes Label and Target
		spots = {}
		for _, p in ipairs(range.Cameras:GetChildren()) do table.insert(spots, {p:GetAttribute("Label"), p.Position, p:GetAttribute("Target"), p.CFrame.LookVector}) end
	end
	for i, c in ipairs(spots) do
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {folder, unpack(chars())}
		local hit = workspace:Raycast(c[2] + c[4] * 1.5, -c[4] * 3, rp) -- sit right on the wall
		local at = hit and hit.Position or c[2]
		local frame = CFrame.lookAt(at, at - c[4])
		local pivot = (frame * Gd.HEAD).Position
		local aim = CFrame.lookAt(pivot, c[3])
		local model, list = Gd.Build(c[1]:match("^OUTSIDE ") and "PoleCam" or "SecCam", true)
		local head = frame.Rotation:Inverse() * (aim.Rotation * CFrame.Angles(0, math.pi, 0)) -- the head looks along its +Z
		Gd.Pose("SecCam", list, frame, 1, head)
		local it = register("SecCam", model, "Defense", nil, c[1])
		it.list, it.frame, it.head = list, frame, head
		if hit then standOn(it, hit) end
		model:SetAttribute("Order", i)
		model:SetAttribute("Eye", aim * CFrame.new(0, 0, -0.78)); model:SetAttribute("Turn", 55)
		CS:AddTag(model, "ObsCam")
	end
end

-- ===== drones =====
-- One anchored body with everything else welded to it, so moving it is one position to send. The player driving it
-- works out its movement (CameraClient) and sends the result; here it's only checked for speed.
local function buildDrone()
	local model, list = Gd.Build("Drone", true)
	local body, hubs = model.PrimaryPart, {}
	Gd.Pose("Drone", list, CFrame.identity, 1)
	for _, e in ipairs(list) do if e[1].Name == "Hub" then hubs[e[3]] = e[1] end end
	for _, e in ipairs(list) do
		if e[1] ~= body then
			local to = (e[1].Name ~= "Hub") and hubs[e[3]] or body
			local w = Instance.new("Weld"); w.Name = to == body and e[1].Name == "Hub" and "Axle" or "Weld"
			w.Part0 = to; w.Part1 = e[1]; w.C0 = to.CFrame:ToObjectSpace(e[1].CFrame); w.Parent = e[1]
			e[1].Anchored = false
		end
	end
	return model, body
end
-- no driving through walls. Straight there, or round one corner: a drone hugging an edge can cut it between two messages
local function clearWay(from, to, people)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true; rp.CollisionGroup = Grenade.GROUP
	rp.FilterDescendantsInstances = people
	local function open(p, q) return (q - p).Magnitude < 0.001 or not workspace:Raycast(p, q - p, rp) end
	if open(from, to) then return true end
	for _, m in ipairs({V(to.X, from.Y, from.Z), V(from.X, from.Y, to.Z), V(from.X, to.Y, from.Z), V(to.X, from.Y, to.Z)}) do
		if open(from, m) and open(m, to) then return true end
	end
	return false
end
-- Where a drone is now, and when it was there: a part that a script moves arrives on other screens in uneven jumps, so they play its
-- path back smoothly by this time (GadgetClient). The last bit of the path is kept for shotDrone
local TRAIL = 0.8
local function place(it, cf, at)
	local now = workspace:GetServerTimeNow()
	it.stamp = math.clamp(at or now, math.max(now - 0.5, it.stamp or 0), math.max(now, it.stamp or 0)) -- (the driver's own clock, within reason)
	it.model:SetAttribute("At", it.stamp)
	it.model.PrimaryPart.CFrame = cf
	it.trail = it.trail or {}
	table.insert(it.trail, {now, cf.Position})
	while it.trail[2] and it.trail[2][1] < now - TRAIL do table.remove(it.trail, 1) end
end
-- Somebody's bullet met a drone on their own screen, where it's a moment behind. It counts if the drone really was on that line just
-- now, with nothing in between. dirs: the bullet, or each pellet
function api.shotDrone(plr, model, origin, dirs)
	local it = items[model]
	if not it or it.kind ~= "Drone" or it.owner == plr then return end
	local now, spots = workspace:GetServerTimeNow(), {it.pos()}
	for i, s in ipairs(it.trail or {}) do
		local after = it.trail[i + 1]
		if not after or after[1] > now - TRAIL then
			table.insert(spots, s[2])
			if after and (after[2] - s[2]).Magnitude < 4 then table.insert(spots, s[2]:Lerp(after[2], 0.5)) end
		end
	end
	local rp = rayParams(folder); rp.RespectCanCollide = true
	for _, dir in ipairs(dirs) do
		for _, at in ipairs(spots) do
			local along = (at - origin):Dot(dir)
			local on = origin + dir * along
			if along > 0 and (at - on).Magnitude < 0.9 and not workspace:Raycast(origin, dir * math.max(0, along - 0.4), rp) then
				D.GadgetHit(model.PrimaryPart, at, "bullet", dir, plr)
				return true
			end
		end
	end
end
local function readyDrone(it)
	it.ready = true; it.driven = os.clock(); it.budget = 26
	it.model:SetAttribute("Turn", 0)
	CS:AddTag(it.model, "ObsCam")
end

function api.prepDrone(plr, floor, facing)
	if (dronesUsed[plr] or 0) > 0 then return end
	local model, body = buildDrone()
	body.Anchored = true
	body.CFrame = CFrame.new(floor + V(0, INFO.Drone.Size, 0)) * facing
	model:SetAttribute("PrepDrone", true)
	dronesUsed[plr] = 1
	local it = register("Drone", model, "Attack", plr, "DRONE")
	it.pos = function() return body.Position end
	it.place = function(cf, at) place(it, cf, at) end
	readyDrone(it)
	return body
end
local lastDrone = {}
local function throwDrone(plr, what, a, b, laser, at)
	local I = INFO.Drone
	if what == "Throw" then
		local char = plr.Character
		if sideOf(plr) ~= "Attack" or not able(char) or not finite(a) or not finite(b) or b.Magnitude < 0.5 then return end
		if lastDrone[plr] and os.clock() - lastDrone[plr] < 0.8 then return end
		if laser and (char:GetAttribute("LaserUsed") or 0)>=2 then return end
		if not laser and not training() and (dronesUsed[plr] or 0) >= I.keep then return end
		lastDrone[plr] = os.clock()
		a = handOf(char, a); if not a then return end
		if laser then char:SetAttribute("LaserUsed",(char:GetAttribute("LaserUsed") or 0)+1) else dronesUsed[plr] = (dronesUsed[plr] or 0) + 1 end
		local dir = b.Unit
		local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.RespectCanCollide = true; params.CollisionGroup = Grenade.GROUP
		params.FilterDescendantsInstances = {char} -- shields stop it, nothing else of ours is solid
		local pos, vel = a + dir * 1.4, dir * 34 + V(0, 7, 0)
		if workspace:Raycast(a, dir * 1.8, params) then pos = a end
		local model, body = buildDrone()
		local yaw = CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0)
		body.CFrame = CFrame.new(pos) * yaw
		model:SetAttribute("Laser",laser)
		if laser then model:SetAttribute("ZapAmmo",2) end
		local it = register("Drone", model, "Attack", plr, laser and "LASER DRONE" or "DRONE")
		body.Anchored = true
		it.pos = function() return body.Position end
		it.place = function(cf, at) place(it, cf, at) end
		local t0, steps, spin, lastHit = os.clock(), 0, 0, 0
		local c; c = RunService.Heartbeat:Connect(function()
			if items[model] ~= it then c:Disconnect(); return end
			local still = false
			while steps * Grenade.DT < os.clock() - t0 do
				steps += 1
				local bounced, contact, _, pane
				pos, vel, bounced, contact, _, pane = Grenade.Step(pos, vel, params, I.Size)
				if pane then D.Damage(pane.Instance, pane.Position, "melee", vel.Unit) end
				if bounced and os.clock() - lastHit > 0.12 then lastHit = os.clock(); Sfx.Play("DroneLand", pos) end
				if contact and vel.Magnitude < 1.5 then still = true end
				if contact then spin *= 0.8 else spin += Grenade.DT * 9 end
			end
			it.place(CFrame.new(pos) * yaw * CFrame.Angles(-spin, 0, 0))
			if still or os.clock() - t0 > 5 then
				c:Disconnect()
				if pos.Y < -50 then remove(it); return end
				it.place(CFrame.new(pos) * yaw)
				readyDrone(it)
			end
		end)
	elseif what == "Smash" and typeof(a) == "Instance" and typeof(b) == "Instance" then -- driven through a window
		local it = items[a]
		if not it or it.kind ~= "Drone" or it.owner ~= plr or not it.ready or not b:IsA("BasePart") or not b:GetAttribute("Glass") or not b:IsDescendantOf(workspace) then return end
		local at = a.PrimaryPart.Position
		local l, h = b.CFrame:PointToObjectSpace(at), b.Size / 2
		local near = b.CFrame:PointToWorldSpace(V(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z)))
		if (near - at).Magnitude > 4 then return end
		D.Damage(b, near, "melee", (near - at).Magnitude > 0.01 and (near - at).Unit or a.PrimaryPart.CFrame.LookVector)
	elseif what == "Drive" and typeof(a) == "Instance" and typeof(b) == "CFrame" then
		local it = items[a]
		if not it or it.kind ~= "Drone" or it.owner ~= plr or not it.ready or not working(it) or sideOf(plr) ~= it.side or b ~= b or not finite(b.Position) then return end
		local now = os.clock()
		local body = a.PrimaryPart
		local from, to = body.Position, b.Position
		local go = to - from
		-- a little faster than it can drive or hop, saved up for a second so a slow connection doesn't matter; falling is free
		it.budget = math.min(26, it.budget + (now - it.driven) * I.Boost * 1.3)
		it.driven = now
		local cost = math.max((go * V(1, 0, 1)).Magnitude, go.Y)
		if cost > it.budget + 0.5 or not clearWay(from, to, chars()) then
			it.snaps = ((it.snaps or 0) + 1) % 2 -- a hair different each time, so the client sees it change
			it.model:SetAttribute("SnapBack", body.CFrame + V(0, it.snaps * 0.001, 0)) -- where CameraClient should carry on from
			return
		end
		it.budget = math.max(0, it.budget - cost)
		it.place(b, at)
	end
end
droneRemote.OnServerEvent:Connect(function(plr,what,a,b,at)
	throwDrone(plr,what,a,b,false,type(at)=="number" and at==at and math.abs(at)<math.huge and at or nil)
end)

-- ===== scanning from a camera: marks the enemies in view for everyone on your side =====
local function seenBy(side, target) -- a working camera or drone of theirs has a clear line to it
	local rp = rayParams(folder)
	for m, it in pairs(items) do
		if it.side == side and CS:HasTag(m, "ObsCam") and not it.dead and working(it) then
			local eye = m:GetAttribute("Eye")
			local from = eye and eye.Position or it.pos() + V(0, 0.1, 0)
			for _, n in ipairs({"HumanoidRootPart", "Head"}) do
				local p = target:FindFirstChild(n)
				if p then
					local at, hit = from, nil
					for _ = 1, 4 do -- glass doesn't hide anyone
						hit = workspace:Raycast(at, p.Position - at, rp)
						if not (hit and hit.Instance:GetAttribute("Glass")) then break end
						at = hit.Position + (p.Position - at).Unit * 0.05
					end
					if not hit then return true end
				end
			end
		end
	end
	return false
end
local lastScan = {}
local counted = {} -- plr -> {target = when it last earned them points}
scan.OnServerEvent:Connect(function(plr, targets)
	local side = sideOf(plr)
	if not side or not alive(plr.Character) or type(targets) ~= "table" then return end
	if lastScan[plr] and os.clock() - lastScan[plr] < 0.8 then return end
	lastScan[plr] = os.clock()
	local all, done = foes(side), {}
	for i = 1, math.min(#targets, 12) do
		local target = targets[i]
		if typeof(target) == "Instance" and not done[target] and table.find(all, target) and alive(target) and seenBy(side, target) then
			done[target] = true
			counted[plr] = counted[plr] or setmetatable({}, {__mode = "k"})
			if MS:GetAttribute("Mode") == "Match" and os.clock() - (counted[plr][target] or -99) > 15 then
				counted[plr][target] = os.clock()
				plr:SetAttribute("MatchPoints", (plr:GetAttribute("MatchPoints") or 0) + 10)
				RS.HUD.Score:FireClient(plr, 10, "Enemy Scanned")
			end
			for _, p in ipairs(Players:GetPlayers()) do if sideOf(p) == side then scan:FireClient(p, target, 5) end end
		end
	end
end)

-- ===== resets =====
-- Operator abilities share the gadget registry so bullets, EMP and round resets work normally.
local ability = remote("OperatorAbility")
local Downed = require(script.Parent:WaitForChild("Downed"))
local function mark(side, target)
	for _, p in Players:GetPlayers() do
		if sideOf(p) == side then scan:FireClient(p, target, 3) end
	end
end
local function team(side)
	local allies = {}
	for _, p in Players:GetPlayers() do
		if sideOf(p) == side and able(p.Character) then table.insert(allies,p.Character) end
	end
	for _, c in CS:GetTagged("MatchBot") do
		if c:GetAttribute("Side") == side and able(c) then table.insert(allies,c) end
	end
	return allies
end

local function beacon(id, pos, owner)
	local jammer = id == "Null" or id == "Static"
	local m = Instance.new("Model")
	local function piece(name, offset, size, color, mat)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name,size,color,mat
		p.Anchored, p.CanCollide, p.Position = true,false,pos+offset
		p.Parent = m
		return p
	end
	local dark = Color3.fromRGB(38,44,52)
	m.PrimaryPart = piece("Base",V(0,.15,0),V(1.25,.3,.86),dark,Enum.Material.Metal)
	piece("Light",V(0,.32,0),V(.8,.06,.16),jammer and Color3.fromRGB(91,208,255) or Color3.fromRGB(255,158,49),Enum.Material.Neon)
	for _,x in {-0.5,0.5} do piece("Aerial",V(x,.55,0),V(.08,.7,.08),dark,Enum.Material.Metal) end
	local it = register(id,m,"Defense",owner,id)
	task.spawn(function()
		while items[m] == it do
			if not workspace:Raycast(pos+V(0,.2,0),V(0,-.55,0),rayParams(folder)) then remove(it); break end
			if working(it) then
				if jammer then
					for _, device in items do
						local block = id=="Static" and (device.kind=="Kiln" or device.kind=="HardBreach")
						if (device.kind=="Drone" or block) and (device.pos()-pos).Magnitude < (id=="Static" and 10 or 16) and device.off < os.clock()+.35 then
							setOff(device,1.1)
						end
					end
				else
					for _, c in foes("Defense") do
						local delta = c:GetPivot().Position-it.pos()
						if delta.Magnitude <= 22 and not workspace:Raycast(it.pos(),delta,rayParams(folder)) then mark("Defense",c) end
					end
				end
			end
			task.wait(jammer and .25 or 1.5)
		end
	end)
end

-- Wren's, Bracken's and Cobalt's floor devices. Each is broken by a hit like any other gadget, and Wren's and Cobalt's are electronic.
local function sentry(id, pos, owner)
	local m = Instance.new("Model")
	local function piece(name, offset, size, color, mat, turn)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name, size, color, mat or Enum.Material.Metal
		p.Anchored, p.CanCollide, p.CanTouch, p.CFrame = true, false, false, CFrame.new(pos + offset) * (turn or CFrame.new())
		p.Parent = m
		return p
	end
	local dark, NEON = Color3.fromRGB(41, 44, 47), Enum.Material.Neon
	if id == "Wren" then -- a tripod with an open ear on it
		m.PrimaryPart = piece("Base", V(0, .55, 0), V(.3, .34, .3), dark)
		for i = 0, 2 do local a = CFrame.Angles(0, i * math.pi * 2 / 3, 0); piece("Leg", a * V(0, .24, .26), V(.07, .6, .07), dark, nil, a * CFrame.Angles(-.75, 0, 0)) end
		for i = 0, 5 do local a = CFrame.Angles(0, i * math.pi / 3, 0); piece("Dish", a * V(0, .92, .24), V(.27, .36, .04), Color3.fromRGB(176, 150, 98), nil, a * CFrame.Angles(.5, 0, 0)) end
		piece("Light", V(0, .82, 0), V(.12, .2, .12), Color3.fromRGB(255, 196, 92), NEON)
	elseif id == "Bracken" then -- a ring of sprung hoops with bells hung on them
		m.PrimaryPart = piece("Base", V(0, .1, 0), V(.5, .2, .5), dark)
		for i = 0, 9 do
			local a = CFrame.Angles(0, i * math.pi / 5, 0)
			piece("Hoop", a * V(0, .3, i % 2 == 0 and 2.2 or 3.6), V(1.5, .06, .06), Color3.fromRGB(98, 84, 60), nil, a * CFrame.Angles(0, 0, i % 2 == 0 and .2 or -.2))
			if i % 2 == 0 then piece("Bell", a * V(0, .2, 2.9), V(.16, .18, .16), Color3.fromRGB(196, 146, 62), nil, a) end
		end
	else -- Cobalt: a flat puck with a lens
		m.PrimaryPart = piece("Base", V(0, .09, 0), V(.8, .18, .8), dark)
		piece("Rim", V(0, .2, 0), V(.62, .06, .62), Color3.fromRGB(60, 92, 178)); piece("Light", V(0, .25, 0), V(.26, .06, .26), Color3.fromRGB(110, 160, 255), NEON)
	end
	local it = register(id, m, "Defense", owner, id)
	local rung = {}
	task.spawn(function()
		task.wait(id == "Cobalt" and 1 or .3) -- a moment to arm
		while items[m] == it do
			if not workspace:Raycast(pos + V(0, .2, 0), V(0, -.55, 0), rayParams(folder)) then remove(it); break end
			if working(it) then
				local eye = pos + V(0, 1, 0)
				for _, c in foes("Defense") do
					local root = c:FindFirstChild("HumanoidRootPart")
					local delta = root and root.Position - eye
					local far = delta and delta.Magnitude or 1e9
					if id == "Wren" then -- crouching past goes unheard
						local v = root and root.AssemblyLinearVelocity or V()
						if far <= 22 and V(v.X, 0, v.Z).Magnitude > 7 and not workspace:Raycast(eye, delta, rayParams(folder)) then mark("Defense", c) end
					elseif id == "Bracken" then
						if far <= 5.5 and os.clock() - (rung[c] or -9) > 2.5 then rung[c] = os.clock(); Sfx.Play("AlarmBeep", pos); mark("Defense", c) end
					elseif far <= 7 and not it.dead and not workspace:Raycast(eye, delta, rayParams(folder)) then
						Sfx.Play("FlashBang", eye); sparks(eye, 40, Color3.fromRGB(150, 190, 255), 14)
						for _, near in foes("Defense") do
							local p, r = Players:GetPlayerFromCharacter(near), near:FindFirstChild("HumanoidRootPart")
							if p and r and (r.Position - eye).Magnitude < 14 and not workspace:Raycast(eye, r.Position - eye, rayParams(folder)) then remotes.FlashBang:FireClient(p, eye) end
						end
						remove(it, "broken"); return
					end
				end
			end
			task.wait(id == "Wren" and 1.2 or .2)
		end
	end)
end

local function gas(pos,plr)
	local cloud = anchor(pos,8)
	local mist = Instance.new("ParticleEmitter")
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.fromRGB(193,188,69))
	mist.Size = NumberSequence.new(10,17)
	mist.Transparency = NumberSequence.new(.58,1)
	mist.Lifetime = NumberRange.new(1.2,2)
	mist.Speed, mist.SpreadAngle, mist.Rate = NumberRange.new(1,4), Vector2.new(180,180),32
	mist.Parent = cloud
	mist:Emit(25)
	task.spawn(function()
		while cloud.Parent do
			local rp = rayParams(folder)
			for _, c in foes("Defense") do
				local diff = c:GetPivot().Position-pos
				if diff.Magnitude <= 10 and not workspace:Raycast(pos,diff,rp) then
					local h = c:FindFirstChildOfClass("Humanoid")
					h:SetAttribute("LastHitBy",plr.UserId)
					h:SetAttribute("LastHitGun","Gas")
					h:SetAttribute("LastHitHead",false)
					Downed.hurt(h,10,false)
				end
			end
			task.wait(.5)
		end
	end)
end

-- The second press triggers an existing device, including the final charge.
local function remoteDevice(c)
	for _, it in items do
		if it.triggerOwner == c then return it end
	end
end
local function mount(op, plr, hit)
	local id, n = op.Id, hit.Normal
	local frame = CFrame.lookAt(hit.Position+n*.14,hit.Position,math.abs(n.Y)>.98 and V(0,0,1) or V(0,1,0))
	local m = Instance.new("Model")
	local mat = id=="Kiln"
	local size = mat and V(2.8,3.9,.22) or id=="Dynamo" and V(1.1,.77,.25) or V(.44,.86,.26)
	local function piece(name, offset, dimensions, color)
		local p=Instance.new("Part")
		p.Name,p.Size,p.Color=name,dimensions,color
		p.CFrame=frame*CFrame.new(offset)
		p.Anchored,p.CanCollide,p.CanTouch=true,false,false
		p.Material=Enum.Material.Metal
		p.Parent=m
		return p
	end
	m.PrimaryPart=piece("Case",V(),size,Color3.fromRGB(43,48,51))
	local accent=id=="Dynamo" and Color3.fromRGB(251,177,51) or id=="Fume" and Color3.fromRGB(153,192,67) or Color3.fromRGB(207,91,54)
	for _,s in {-1,1} do
		piece("Band",V(0,size.Y*.35*s,.13),V(size.X,.08,.05),accent)
		if mat then piece("Rail",V(s*1.27,0,.13),V(.12,3.85,.1),accent) end
	end
	piece("Light",V(0,0,.16),V(.25,.12,.04),accent).Material=Enum.Material.Neon
	local it=register(id,m,op.Side,plr,id)
	it.surface,it.normal=hit.Position,n
	it.onSteel=mat and D.ReinforcementAt(hit.Instance)
	if id~="Dynamo" then
		it.triggerOwner=plr.Character
		it.triggerOwner:SetAttribute("RemoteReady",true)
	end
	task.spawn(function()
		while items[m]==it do
			local support=workspace:Raycast(it.surface+n*.55,-n*1.4,rayParams(folder))
			if not support then remove(it,"broken"); break end
			if id=="Dynamo" and working(it) then
				sparks(it.pos(),3,Color3.fromRGB(103,183,255),5)
				for _,other in table.clone(items) do
					if other.side=="Attack" and (other.kind=="HardBreach" or other.kind=="Kiln" or other.kind=="Drone")
						and (it.pos()-other.pos()).Magnitude<6 then remove(other,"broken") end
				end
				for _,enemy in foes("Defense") do
					if (enemy:GetPivot().Position-it.pos()).Magnitude<3 then
						Downed.hurt(enemy:FindFirstChildOfClass("Humanoid"),4,false)
					end
				end
			end
			task.wait(.35)
		end
	end)
end

local function stimShot(origin,target)
	local dest=target:GetPivot().Position
	local delta=dest-origin
	if delta.Magnitude<.2 then return end
	local dart=Instance.new("Part")
	dart.Name="Stim"
	dart.Size=V(.045,.045,.38)
	dart.Material=Enum.Material.Neon
	dart.Color=Color3.fromRGB(88,255,198)
	dart.Anchored,dart.CanCollide,dart.CanTouch,dart.CanQuery=true,false,false,false
	dart.CFrame=CFrame.lookAt(origin,dest)
	dart.Parent=folder
	local duration=math.clamp(delta.Magnitude/230,.06,.25)
	game:GetService("TweenService"):Create(dart,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame=dart.CFrame+delta}):Play()
	game:GetService("Debris"):AddItem(dart,duration)
end

local function medicalLink(plr,origin,dir)
	local c=plr.Character
	local target,best=c,.975
	local function consider(ally)
		if ally==c or not alive(ally) then return end
		local delta=ally:GetPivot().Position-origin
		local dot=delta.Unit:Dot(dir)
		if dot>best then
			local rp=RaycastParams.new()
			rp.FilterDescendantsInstances={c}
			local obstruction=workspace:Raycast(origin,delta,rp)
			if not obstruction or obstruction.Instance:IsDescendantOf(ally) then target,best=ally,dot end
		end
	end
	for _,p in Players:GetPlayers() do if sideOf(p)=="Defense" then consider(p.Character) end end
	for _,ally in CS:GetTagged("MatchBot") do if ally:GetAttribute("Side")=="Defense" then consider(ally) end end
	local h=target:FindFirstChildOfClass("Humanoid")
	if Downed.is(target) then Downed.up(target)
	elseif h.Health>=h.MaxHealth then return "Aim toward an injured ally" end
	if target~=c then stimShot(origin,target) end
	task.spawn(function()
		for i=1,6 do
			if not able(target) or plr.Character~=c then break end
			h.Health=math.min(h.MaxHealth,h.Health+10)
			task.wait(.75)
		end
	end)
end

local function softStrike(plr,hit,hammer)
	local p=hit.Instance
	if hammer and p:GetAttribute("BarricadePlank") then
		plr.Character:SetAttribute("StrikeTime",workspace:GetServerTimeNow())
		D.HitBarricade(p,hit.Position,"hammer",-hit.Normal)
		return
	end
	if hammer and (p:GetAttribute("PropIndex") or p:GetAttribute("GadgetPart")) then
		D.Damage(p,hit.Position,"melee",-hit.Normal,nil,plr)
		return
	end
	if D.ReinforcementAt(p) or not (p:GetAttribute("SoftPanel") or p:GetAttribute("SoftFloor")
		or p:GetAttribute("Hatch") or p:GetAttribute("BarricadePlank") or p:GetAttribute("Glass")
		or p:GetAttribute("Plank")) then return "Aim at a soft surface" end
	local c=plr.Character
	c:SetAttribute("StrikeTime",workspace:GetServerTimeNow())
	if not hammer then
		local round=Instance.new("Part")
		round.Name="BreachRound"
		round.Size=V(.2,.2,.52)
		round.Material=Enum.Material.Metal
		round.Color=Color3.fromRGB(221,112,53)
		round.Anchored,round.CanCollide,round.CanQuery=true,false,false
		round.CFrame=CFrame.lookAt(hit.Position+hit.Normal*.19,hit.Position)
		round.Parent=folder
		game:GetService("Debris"):AddItem(round,.55)
	end
	task.delay(hammer and .16 or .55,function()
		if not p:IsDescendantOf(workspace) or D.ReinforcementAt(p) then return end
		D.Blast(hit.Position,hammer and 2.7 or 3.5,{normal=hit.Normal,noHurt=hammer,by=plr,gun=hammer and "Hammer" or "Breach round"})
		Sfx.Play(hammer and "BarricadeMelee" or "HardBreachBlast",hit.Position)
	end)
end

-- All origins, hit tests, charges and cooldowns belong to the server.
local function activate(plr, op, dir, camera)
	local id, side = op.Id, op.Side
	local c = plr.Character
	local origin = c.Head.Position
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = {c}
	if id=="Flare" then
		c:SetAttribute("GuardUntil",workspace:GetServerTimeNow()+4)
		Sfx.Play("FlashBang",origin)
		for _,enemy in foes(side) do
			local head=enemy:FindFirstChild("Head")
			local delta=head and head.Position-origin
			if delta and delta.Magnitude<16 and delta.Unit:Dot(dir)>.55 and not workspace:Raycast(origin,delta,rayParams(folder)) then
				local victim=Players:GetPlayerFromCharacter(enemy)
				if victim then remotes.FlashBang:FireClient(victim,origin) end
			end
		end
	elseif id=="Relay" then return medicalLink(plr,origin,dir)
	elseif id=="Kestrel" or id=="Crag" then
		if id=="Crag" then
			local teamId=plr:GetAttribute("HUDTeam")
			local function friendly(m)
				local owner=Players:GetPlayerFromCharacter(m)
				return (teamId and (owner or m):GetAttribute("HUDTeam")==teamId)
					or (owner and sideOf(owner)==side) or m:GetAttribute("Side")==side
			end
			local h=Melee.Find(origin,dir,{c},friendly)
			if h and not h.Parent:GetAttribute("Downed") and not friendly(h.Parent) then
				c:SetAttribute("StrikeTime",workspace:GetServerTimeNow())
				h:SetAttribute("LastHitBy",plr.UserId)
				h:SetAttribute("LastHitGun","Melee")
				h:SetAttribute("LastHitHead",false)
				h:TakeDamage(h.Health+1)
				Sfx.Play("BarricadeMelee",origin)
				return
			end
		end
		local hit=workspace:Raycast(origin,dir*(id=="Crag" and 6 or 145),rp)
		if not hit then return "Aim at a soft surface" end
		return softStrike(plr,hit,id=="Crag")
	elseif id=="Kiln" or id=="Fume" or id=="Dynamo" then
		local hit=workspace:Raycast(origin,dir*(id=="Fume" and 45 or 7),rp)
		if not hit or not hit.Instance.Anchored or hit.Instance:GetAttribute("GadgetPart") then return "Aim at a solid surface" end
		if id=="Dynamo" and not D.ReinforcementAt(hit.Instance) then return "Aim at a reinforcement" end
		mount(op,plr,hit)
	elseif id == "Titch" then
		local drone = items[camera]
		if not drone or not camera:GetAttribute("Laser") or drone.kind ~= "Drone" or drone.owner ~= plr or not drone.ready or drone.dead or not working(drone) then
			return "Use your own laser drone"
		end
		local ammo=camera:GetAttribute("ZapAmmo") or 0
		if ammo<=0 then return "Laser recharging" end
		camera:SetAttribute("ZapAmmo",ammo-1)
		if ammo==2 then
			task.spawn(function()
				while camera.Parent and (camera:GetAttribute("ZapAmmo") or 2)<2 do
					camera:SetAttribute("ZapReady",workspace:GetServerTimeNow()+3)
					task.wait(3)
					if not camera.Parent then return end
					camera:SetAttribute("ZapAmmo",camera:GetAttribute("ZapAmmo")+1)
				end
				if camera.Parent then camera:SetAttribute("ZapReady",nil) end
			end)
		end
		origin = drone.pos()+V(0,.1,0)
		rp:AddToFilter(camera)
		local hit = workspace:Raycast(origin,dir*64,rp)
		local m = hit and hit.Instance
		while m and not items[m] do m = m.Parent end
		local target = items[m]
		local endpoint=hit and hit.Position or origin+dir*64
		local beam = Instance.new("Part")
		beam.Name="Laser"; beam.Anchored=true; beam.CanCollide=false; beam.CanTouch=false; beam.CanQuery=false
		beam.Size=V(.035,.035,math.max(.01,(endpoint-origin).Magnitude)); beam.Material=Enum.Material.Neon; beam.Color=Color3.fromRGB(81,198,255)
		beam.CFrame=CFrame.lookAt(origin,origin+dir)*CFrame.new(0,0,-beam.Size.Z/2)
		beam.Parent=folder; game:GetService("Debris"):AddItem(beam,.12)
		if hit then sparks(hit.Position,18,Color3.fromRGB(81,198,255),8) end
		if target and target.electronic and not target.dead and target.side~=side then
			D.GadgetHit(hit.Instance,hit.Position,"blast",dir)
		end
	elseif id == "Null" or id=="Static" or id == "Rookery" then
		local floor = workspace:Raycast(origin,V(0,-8,0),rayParams(folder))
		if not floor or floor.Normal.Y < .85 then return "Stand on a level surface" end
		beacon(id,floor.Position,plr)
	elseif id == "Wren" or id == "Bracken" or id == "Cobalt" then
		local floor = workspace:Raycast(origin + V(dir.X, 0, dir.Z) * 2.2, V(0,-8,0), rayParams(folder))
		if not floor or floor.Normal.Y < .85 then return "Stand on a level surface" end
		sentry(id, floor.Position, plr)
	elseif id == "Morrow" then -- three cans, one after the other, stopping at the first wall
		local flat = V(dir.X, 0, dir.Z)
		if flat.Magnitude < .2 then return "Aim ahead of you" end
		flat = flat.Unit
		local wall = workspace:Raycast(origin, flat * 30, rayParams(folder))
		local reach = wall and wall.Distance - 1.5 or 30
		if reach < 6 then return "Too close to a wall" end
		for i = 1, 3 do
			local far = 7 + (i - 1) * 10
			if far <= reach or i == 1 then
				task.delay((i - 1) * .35, function()
					local down = workspace:Raycast(origin + flat * math.min(far, reach), V(0, -14, 0), rayParams(folder))
					if down then smoke(down.Position + V(0, .2, 0), plr) end
				end)
			end
		end
	elseif id == "Tern" then
		local hit = workspace:Raycast(origin, dir * 7, rp)
		if not hit or not hit.Instance.Anchored then return "Get close to a surface" end
		c:SetAttribute("StrikeTime", workspace:GetServerTimeNow()); Sfx.Play("AlarmStick", hit.Position)
		for i = 0, 2 do
			task.delay(i * .7, function() -- listens for a moment: standing still or crawling isn't heard
				for _, enemy in foes(side) do
					local root = enemy:FindFirstChild("HumanoidRootPart")
					local delta = root and root.Position - hit.Position
					if delta and delta.Magnitude < 28 and delta:Dot(-hit.Normal) > 0 and root.AssemblyLinearVelocity.Magnitude > 4 then mark(side, enemy) end
				end
			end)
		end
	elseif id == "Quarry" then
		local hit = workspace:Raycast(origin, dir * 7, rp)
		if not hit or math.abs(hit.Normal.Y) > .3 or D.ReinforcementAt(hit.Instance) or not (hit.Instance:GetAttribute("SoftPanel") or hit.Instance:GetAttribute("BarricadePlank")) then return "Aim at a soft wall" end
		local n, at = hit.Normal, hit.Position
		local ground = workspace:Raycast(origin, V(0, -9, 0), rayParams(folder))
		local low = ground and ground.Position.Y or origin.Y - 4.7
		c:SetAttribute("StrikeTime", workspace:GetServerTimeNow())
		for i = 1, 3 do
			task.delay(.5 + i * .16, function()
				local p = V(at.X, low + i * 1.75, at.Z)
				D.Blast(p, 1.9, {normal = n, by = plr, gun = "Seam charge"}); Sfx.Play("HardBreachBlast", p)
			end)
		end
	elseif id == "Trace" then
		for _, enemy in foes(side) do
			local root = enemy:FindFirstChild("HumanoidRootPart")
			if root and (root.Position-origin).Magnitude < 65 and root.AssemblyLinearVelocity.Magnitude > 1 then mark(side,enemy) end
		end
	elseif id == "Patch" or id == "Bastion" or id == "Holt" then
		local allies, changed = team(side), false
		local hit = workspace:Raycast(origin,dir*35,rp)
		if id == "Patch" then
			local target = c
			for _, ally in allies do if hit and hit.Instance:IsDescendantOf(ally) then target = ally end end
			local h = target:FindFirstChildOfClass("Humanoid")
			if h.Health >= h.MaxHealth then return "Aim at an injured teammate" end
			if target~=c then stimShot(origin,target) end
			h.Health = math.min(h.Health+40,h.MaxHealth)
		else
			for _, ally in allies do
				if (ally:GetPivot().Position-origin).Magnitude <= 26 and not ally:GetAttribute("Plated") then
					local h = ally:FindFirstChildOfClass("Humanoid")
					ally:SetAttribute("Plated",true)
					h.MaxHealth += 20
					h.Health += 20
					changed = true
				end
			end
			if not changed then return "Already plated" end
		end
	else
		local hit = workspace:Raycast(origin,dir*(id=="Forge" and 8 or 65),rp)
		if not hit then return "Aim at a nearby surface" end
		local at = hit.Position+hit.Normal*.25
		if id == "Forge" then
			for _,it in items do
				if it.kind=="Dynamo" and working(it) and (it.pos()-at).Magnitude<6 then return "Electrified wall" end
			end
			if not D.HardBreach(hit.Position-hit.Normal*.1,hit.Normal,4) then return "Move closer to a reinforcement" end
			Sfx.Play("HardBreachBlast",at)
		elseif id == "Vega" or id == "Ferrous" then emp(at,side)
		elseif id == "Hush" then smoke(at,plr)
		elseif id == "Vapor" then gas(at,plr) end
	end
end
local nextUse = setmetatable({}, {__mode="k"})
ability.OnServerEvent:Connect(function(plr,dir,camera)
	local now = workspace:GetServerTimeNow()
	if now < (nextUse[plr] or 0) then return end
	nextUse[plr] = now+.2
	local c, op = plr.Character,L.ById[plr:GetAttribute("Operator")]
	if not op or not op.Ability or not able(c) or not c:FindFirstChild("Head") or c:GetAttribute("OperatorReady") ~= op.Id
		or sideOf(plr) ~= op.Side or L.Role(plr) ~= op.Side or plr:GetAttribute("MatchFrozen")
		or plr:GetAttribute("MatchBusy") or c:GetAttribute("GunFlip") or L.OnRope(plr)
		or not finite(dir) or dir.Magnitude < .9 then return end
	local phase = MS:GetAttribute("Phase")
	if not training() and phase ~= "Action" and phase ~= "Planted" and not (phase=="Prep" and op.Side=="Defense") then return end
	if op.Id=="Titch" then
		if camera==nil then
			throwDrone(plr,"Throw",c.Head.Position,dir,true)
		else
			local reason=activate(plr,op,dir.Unit,camera)
			if reason then ability:FireClient(plr,reason) end
		end
		return
	end
	local device = remoteDevice(c)
	if device then
		if not working(device) then ability:FireClient(plr,"Signal jammed"); return end
		local at,n = device.surface,device.normal
		if op.Id=="Kiln" then
			for _,it in items do
				if working(it) and it.kind=="Static" and (it.pos()-at).Magnitude<10 then ability:FireClient(plr,"Signal jammed"); return end
				if working(it) and it.kind=="Dynamo" and (it.pos()-at).Magnitude<6 then remove(device,"broken"); return end
			end
		end
		remove(device)
		if op.Id=="Kiln" then
			local center=at-n*.1
			if not device.onSteel or not D.HardBreach(center,n,4.6) then
				D.Blast(center,4.6,{normal=n,square=true,noHurt=true,by=plr})
			end
			Sfx.Play("HardBreachBlast",at)
		else gas(at+n*.4,plr) end
		c:SetAttribute("AbilityNext",now+op.Cooldown)
		return
	end
	local left = c:GetAttribute("AbilityUses") or 0
	if left <= 0 or now < (c:GetAttribute("AbilityNext") or 0) then return end
	local reason = activate(plr,op,dir.Unit,camera)
	if reason then ability:FireClient(plr,reason); return end
	c:SetAttribute("AbilityUses",left-1)
	c:SetAttribute("AbilityNext",now+op.Cooldown)
end)

function api.reset()
	for p in pairs(table.clone(inAir)) do api.airborne(p, nil) end
	for _, it in pairs(table.clone(items)) do remove(it) end
	folder:ClearAllChildren()
	table.clear(dronesUsed)
	for _, p in ipairs(Players:GetPlayers()) do refreshOwner(p) end
end
Players.PlayerRemoving:Connect(function(plr)
	for _, it in pairs(table.clone(items)) do if it.owner == plr then it.owner = nil; remove(it) end end
	lastPlace[plr], lastDrone[plr], lastScan[plr], lastSet[plr], dronesUsed[plr], counted[plr] = nil, nil, nil, nil, nil, nil
end)
local function hook(p) refreshOwner(p); p.CharacterAdded:Connect(function() refreshOwner(p) end) end
Players.PlayerAdded:Connect(hook)
for _, p in ipairs(Players:GetPlayers()) do hook(p) end
_G.Gadgets = api
while not _G.MechRange do task.wait(0.1) end -- the map is up
api.cameras() -- (after this MechRange.reset clears everything and puts them back, for each round too)

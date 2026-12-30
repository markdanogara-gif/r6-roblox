local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local REINFORCEMENTS = 2
local INFINITE_REINFORCEMENTS = true -- test map: Mark asked for unlimited
local MIN_INTEGRITY = 0.5 -- a soft wall with more than half its cells gone can't be reinforced

-- Reinforcement sound: original soundalike of Mark's reference clip, built from free
-- Creator Store SFX (ProSoundEffects), timed to the stages of the 4.5 s hold (Guns/Plate TIME).
-- t = seconds into the hold; start skips the silent lead-in of each file.
local REINFORCE_CUES = {
	{t = 0.10, id = 9116785204, vol = 0.5, pitch = 1.0, start = 0.08},  -- picked up
	{t = 0.80, id = 9116673944, vol = 0.7, pitch = 0.75, start = 0.0},  -- set against the wall
	{t = 1.00, id = 9113451892, vol = 0.8, pitch = 0.6, start = 0.10},  -- springs up
	{t = 1.62, id = 9113451892, vol = 0.8, pitch = 0.7, start = 0.10},  -- and on to the top
	{t = 2.05, id = 9116673944, vol = 1.0, pitch = 0.9, start = 0.0},   -- hits the top
	{t = 2.55, id = 9118047781, vol = 0.6, pitch = 1.3, start = 0.08},  -- first stroke of the lever
	{t = 3.15, id = 9118047781, vol = 0.7, pitch = 1.4, start = 0.08},  -- second stroke
	{t = 3.70, id = 9116673771, vol = 1.0, pitch = 0.85, start = 0.0},  -- the anchors fire through the wall
}
local REINFORCE_LOCK_CUE = {id = 9116673944, vol = 0.45, pitch = 1.2, start = 0.0} -- done

local function playCue(parent, c)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. c.id
	s.Volume = c.vol; s.PlaybackSpeed = c.pitch; s.TimePosition = c.start
	s.RollOffMinDistance = c.rollMin or 8; s.RollOffMaxDistance = c.rollMax or 90
	s.Parent = parent
	s:Play()
	s.Ended:Connect(function() s:Destroy() end)
end
local D = require(script.Parent.Destruction)
local Fair = require(script.Parent:WaitForChild("Fair")) -- friendly fire
local Plate = require(RS:WaitForChild("Guns"):WaitForChild("Plate"))
local Loadouts = require(RS:WaitForChild("Loadouts")) -- who may do what (Loadouts.CanFortify)
local Sfx = require(RS:WaitForChild("Sfx")) -- event-driven sound cues (preloaded on every client)
local remotes = RS:WaitForChild("MechRemotes")
local MatchState = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local function inMatch() return MatchState:GetAttribute("Mode") == "Match" end -- MatchServer runs rounds and limits
local function frozen(p) return p:GetAttribute("MatchFrozen") == true end -- attackers during the prep phase

local RANGE = 600
local BODY, HEAD = 34, 100

-- ===== map setup + reset =====
local backup
local function addPrompt(part, action, object, hold)
	local att = Instance.new("Attachment"); att.Name = "PromptAtt"; att.Parent = part
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action; pr.ObjectText = object; pr.HoldDuration = hold
	pr.KeyboardKeyCode = Enum.KeyCode.F; pr.MaxActivationDistance = 6; pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Custom -- GameHUD draws a small clean indicator instead of the black box
	pr.Parent = att
	return pr
end

-- Barricades: hold Interact on a doorway (DoorSlot), a window, or any part tagged BarricadeSlot.
-- Hold animation (timeline in Destruction D.BARRICADE_TIME, timed to Mark's "Barricade Build" recording, cue
-- BarricadeBuild, played from the start of the hold and stopped if you let go): a roll of slats comes up,
-- unrolls down the opening, then six hammer hits fasten the rail segments (top to bottom, left then right).
-- A finished barricade can be torn down from the side it was built from: hold Interact on it ("Remove",
-- D.BARRICADE_REMOVE, cue BarricadeRemove) and a crowbar pries the slats off from the top down.
local BT = D.BARRICADE_TIME
local BARRICADE_HOLD = BT.Done
local BR = D.BARRICADE_REMOVE
local REMOVE_HOLD = BR.Done
-- placeholder sounds (old free SFX) only while the BarricadeBuild recording isn't imported yet (no Sfx ids)
local BARRICADE_CUES = {{t = BT.Up - 0.01, id = 9113451892, vol = 0.6, pitch = 0.55, start = 0.10}} -- roll pulled down
for i, t in ipairs(BT.Staples) do
	table.insert(BARRICADE_CUES, {t = t, id = 9116673944, vol = 0.5, pitch = 2.3 + 0.1 * (i % 3), start = 0.0})
end
local buildRecorded = #Sfx.idsOf("BarricadeBuild") > 0

local function anchorAt(pos)
	local anchor = Instance.new("Part")
	anchor.Anchored = true; anchor.CanCollide = false; anchor.CanQuery = false; anchor.CanTouch = false; anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2,0.2,0.2); anchor.Position = pos; anchor.Parent = workspace
	game:GetService("Debris"):AddItem(anchor, 3)
	return anchor
end

-- "Remove" prompt on a finished barricade, on the builder's side only: it sits just in front of the slats
-- with RequiresLineOfSight, so from the far side the slats themselves (solid, raycastable) hide it. Once holes
-- are shot through, the server's side check still refuses far-side players and FPControls hides it for them.
local function addRemovePrompt(m)
	local top, bottom, tW = m:GetAttribute("Top"), m:GetAttribute("Bottom"), m:GetAttribute("T")
	local centre = (top + bottom) / 2
	local holder = Instance.new("Part")
	holder.Name = "RemovePromptHolder"; holder.Anchored = true; holder.CanCollide = false; holder.CanQuery = false
	holder.CanTouch = false; holder.Transparency = 1; holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Position = centre + tW * (D.BARRICADE.Thick / 2 + 0.35)
	holder.Parent = m
	local pr = addPrompt(holder, "Remove", "Barricade", REMOVE_HOLD)
	pr.Name = "BarricadeRemovePrompt"; pr.RequiresLineOfSight = true
	local pend
	local function builderSide(plr)
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		return root and (root.Position - centre):Dot(tW) > 0
	end
	pr.PromptButtonHoldBegan:Connect(function(plr)
		if pend or not m.Parent or not builderSide(plr) or Loadouts.OnRope(plr) then return end
		local crow = D.BarricadeRemoveStart(m)
		local snd = Sfx.Play("BarricadeRemove", centre)
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			if not m.Parent then -- shot away mid-teardown
				conn:Disconnect(); crow:Destroy(); Sfx.Stop(snd); pend = nil
				return
			end
			D.BarricadeRemovePose(m, os.clock() - t0, crow)
		end)
		pend = {plr = plr, conn = conn, crow = crow, snd = snd}
	end)
	pr.PromptButtonHoldEnded:Connect(function(plr)
		task.delay(0.15, function()
			if pend and pend.plr == plr and not pend.done then
				pend.conn:Disconnect(); Sfx.Stop(pend.snd)
				D.BarricadeRemoveCancel(m, pend.crow) -- every slat back as it was
				pend = nil
			end
		end)
	end)
	pr.Triggered:Connect(function(plr)
		if not pend or pend.plr ~= plr then return end
		pend.done = true; pend.conn:Disconnect()
		D.BarricadeRemovePose(m, math.huge, pend.crow) -- any slat not off yet comes off now
		D.BarricadeRemoveFinish(m, pend.crow) -- frees the slot: its BarricadePrompt comes back
		pend = nil
	end)
end

local function addBarricadePrompt(slot, label)
	local pr = addPrompt(slot, "Barricade", label, BARRICADE_HOLD)
	pr.Name = "BarricadePrompt"
	local pend
	pr.PromptButtonHoldBegan:Connect(function(plr)
		if pend or not Loadouts.CanFortify(plr) then return end
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local m = D.BarricadeStart(slot, root.Position)
		local t0, cue, staple = os.clock(), 1, 1
		local top, bottom = m:GetAttribute("Top"), m:GetAttribute("Bottom")
		-- the build recording (hammering only, Mark's footsteps cut out) starts once the roll is up and unrolled
		local entry = {plr = plr, m = m}
		local conn = RunService.Heartbeat:Connect(function()
			local el = os.clock() - t0
			D.BarricadePose(m, el)
			if not entry.snd and el >= BT.AudioStart and pend == entry then
				entry.snd = Sfx.Play("BarricadeBuild", (top + bottom) / 2)
			end
			if not buildRecorded then
				while BARRICADE_CUES[cue] and el >= BARRICADE_CUES[cue].t do
					playCue(anchorAt((top + bottom) / 2), BARRICADE_CUES[cue]); cue += 1
				end
			end
			while BT.Staples[staple] and el >= BT.Staples[staple] do -- hammer hit: spark on that rail segment
				D.spark(D.BarricadeStaplePos(m, staple)); staple += 1
			end
		end)
		entry.conn = conn
		pend = entry
	end)
	pr.PromptButtonHoldEnded:Connect(function(plr)
		task.delay(0.15, function()
			if pend and pend.plr == plr and not pend.done then
				pend.conn:Disconnect(); pend.m:Destroy(); Sfx.Stop(pend.snd); pend = nil
			end
		end)
	end)
	pr.Triggered:Connect(function(plr)
		if not pend or pend.plr ~= plr then return end
		pend.done = true; pend.conn:Disconnect()
		local m = pend.m; pend = nil
		D.BarricadeFinish(m)
		addRemovePrompt(m)
		pr.Enabled = false
		m.Destroying:Connect(function() if slot.Parent then pr.Enabled = true end end)
	end)
end

-- Windows take the same barricade as a doorway (Mark's picture, references/window-barricade-dec24-ref.png): it hangs
-- on the wall over the opening, and its bottom buckle lines up with the sill, so the last quarter of it covers wall.
-- The sill is just under a crouched player's eyes (about 2.6 studs, measured in Studio): crouched, you see out through the bottom slit.
-- Works on any window made of a Glass part with a Frame part and wall under and over it.
local W_SILL, W_OPEN, W_JAMB = 2.4, 3.4, 0.35 -- sill height above the floor, opening width, side frame width
local function fitWindows(map)
	for _, g in ipairs(map:GetDescendants()) do
		if g:IsA("BasePart") and g:GetAttribute("Glass") then
			local parent, rot = g.Parent, g.CFrame.Rotation
			local along = rot.XVector -- the wall's direction
			local function near(frame, test) -- a part in the glass's own column, or beside it
				for _, p in ipairs(parent:GetChildren()) do
					if p:IsA("BasePart") and p ~= g and (p:GetAttribute("Frame") == true) == frame then
						local d = p.Position - g.Position
						local u = d:Dot(along)
						if (d - along * u - Vector3.new(0, d.Y, 0)).Magnitude < 0.3 and test(p, u) then return p end
					end
				end
			end
			local function edge(p, k) return p.Position.Y + k * p.Size.Y / 2 end
			local function column(frame, k, y) return near(frame, function(p, u) return math.abs(u) < 0.3 and math.abs(edge(p, -k) - y) < 0.1 end) end
			local wide = g.Size.X
			local sill, head = column(true, -1, edge(g, -1)), column(true, 1, edge(g, 1))
			local under, over = sill and column(false, -1, edge(sill, -1)), head and column(false, 1, edge(head, 1))
			local function post(k) return near(true, function(p, u) return p.Size.Y > 6 and math.abs(u - k * (wide / 2 + p.Size.X / 2)) < 0.1 end) end
			local posts = {[-1] = post(-1), [1] = post(1)}
			if under and over and posts[-1] and posts[1] and wide > W_OPEN + 0.1 then
				local floorY, ceilY, top, headTop = edge(under, -1), edge(over, 1), edge(g, 1), edge(head, 1) - 0.2 -- the barricade's top covers the frame
				local function put(p, u, w, y0, y1)
					p.Size = Vector3.new(w, y1 - y0, p.Size.Z)
					p.CFrame = rot + Vector3.new(g.Position.X, (y0 + y1) / 2, g.Position.Z) + along * u
				end
				local outer = W_OPEN + 2 * W_JAMB
				local s0, s1 = floorY + W_SILL - 0.4, floorY + W_SILL
				local bay = wide > 6 -- a test bay keeps its posts and gets soft wall beside the window; a house wall gets brick
				local brick = near(false, function(p) return p.Name == "Brick" end)
				for _, k in ipairs({-1, 1}) do
					local p = posts[k]
					local out = bay and wide / 2 or wide / 2 + p.Size.X
					local fill = (bay and under or brick or under):Clone()
					put(fill, k * (out + outer / 2) / 2, out - outer / 2, floorY, ceilY)
					fill.Parent = parent
					local jamb = bay and p:Clone() or p
					put(jamb, k * (outer / 2 - W_JAMB / 2), W_JAMB, s0, headTop)
					jamb.Parent = parent
				end
				put(under, 0, outer, floorY, s0); put(over, 0, outer, headTop, ceilY)
				under:SetAttribute("UnderWindow", s1) -- the sill's top (setupMap)
				put(sill, 0, W_OPEN, s0, s1); put(head, 0, W_OPEN, top, headTop)
				put(g, 0, W_OPEN, s1, top)
			end
		end
	end
end

-- The upstairs floor is all soft (boards on steel beams, ceiling below) apart from its hatches, and hatches are a bit bigger than
-- the 4 studs the map was built with. The floor around a hatch is cut back to make room.
local HATCH = 4.6 -- studs, about 1.4 m (estimate)
local function fitFloors(map)
	local house = map:FindFirstChild("TestHouse")
	local upstairs = house and house:FindFirstChild("FloorSlab2F")
	for _, p in ipairs(upstairs and upstairs:GetChildren() or {}) do
		if p:IsA("BasePart") and p.Name == "Floor" then p.Name = "SoftFloor"; p:SetAttribute("SoftFloor", true) end
	end
	for _, p in ipairs(map:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("SoftFloor") then p:SetAttribute("Boards", "X") end
	end
	for _, h in ipairs(map:GetDescendants()) do
		if h:IsA("BasePart") and h:GetAttribute("Hatch") and h.Size.X < HATCH and h.Size.Z < HATCH then
			h.Size = Vector3.new(HATCH, h.Size.Y, HATCH)
			local a = HATCH / 2
			for _, q in ipairs(h.Parent:GetChildren()) do
				if q ~= h and q:IsA("BasePart") and (q.Name == "Floor" or q.Name == "SoftFloor") then
					local l, s = h.CFrame:ToObjectSpace(q.CFrame), q.Size
					local x0, x1, z0, z1 = l.X - s.X / 2, l.X + s.X / 2, l.Z - s.Z / 2, l.Z + s.Z / 2
					if math.abs(l.Y) < 0.5 and l.Rotation == CFrame.identity and x0 < a - 0.01 and x1 > -a + 0.01 and z0 < a - 0.01 and z1 > -a + 0.01 then
						local function keep(u0, u1, v0, v1) -- what's left of it on one side of the hatch
							if u1 - u0 < 0.01 or v1 - v0 < 0.01 then return end
							local k = q:Clone()
							k.Size = Vector3.new(u1 - u0, s.Y, v1 - v0); k.CFrame = h.CFrame * CFrame.new((u0 + u1) / 2, l.Y, (v0 + v1) / 2)
							k.Parent = q.Parent
						end
						keep(x0, math.min(x1, -a), z0, z1); keep(math.max(x0, a), x1, z0, z1)
						local m0, m1 = math.max(x0, -a), math.min(x1, a)
						keep(m0, m1, z0, math.min(z1, -a)); keep(m0, m1, math.max(z0, a), z1)
						q:Destroy()
					end
				end
			end
		end
	end
end

-- A broken window isn't a doorway. The sill is lower than a standing player's hips, so the Humanoid would step over it like a stair;
-- a block nobody sees or shoots, up to the sill's top, stops the legs (FPControls' LegGuard) and nothing else. You vault it.
-- It's gone once a good piece of the wall under the window is.
local SILL_GROUP, SILL_HOLDS = "WindowSill", 0.8 -- how much of that wall has to be left
do
	local PS = game:GetService("PhysicsService")
	if not PS:IsCollisionGroupRegistered(SILL_GROUP) then PS:RegisterCollisionGroup(SILL_GROUP) end
end
local function guardSill(under)
	local top, low = under:GetAttribute("UnderWindow"), under.Position.Y - under.Size.Y / 2 + 0.3
	local g = Instance.new("Part")
	g.Name = "SillGuard"; g.Anchored = true; g.Transparency = 1; g.CanQuery = false; g.CanTouch = false; g.CastShadow = false
	g.CollisionGroup = SILL_GROUP
	g.Size = Vector3.new(under.Size.X, top - low, under.Size.Z)
	g.CFrame = under.CFrame.Rotation + Vector3.new(under.Position.X, (top + low) / 2, under.Position.Z)
	g.Parent = under.Parent
	under:GetAttributeChangedSignal("Integrity"):Connect(function() g.CanCollide = (under:GetAttribute("Integrity") or 1) >= SILL_HOLDS end)
end

local function setupMap(map)
	for _, p in ipairs(map:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("UnderWindow") then guardSill(p) end
	end
	-- every window gets an invisible barricade slot over its glass (the glass itself can shatter)
	for _, g in ipairs(map:GetDescendants()) do
		if g:IsA("BasePart") and g:GetAttribute("Glass") then
			local slot = Instance.new("Part")
			slot.Name = "WindowSlot"; slot.Anchored = true; slot.Transparency = 1
			slot.CanCollide = false; slot.CanQuery = false; slot.CanTouch = false
			slot.Size = g.Size; slot.CFrame = g.CFrame
			slot:SetAttribute("BarricadeSlot", true); slot:SetAttribute("Window", true); slot:SetAttribute("WallFace", g:GetAttribute("WallFace"))
			slot.Parent = g.Parent
		end
	end
	for _, p in ipairs(map:GetDescendants()) do
		if p:IsA("BasePart") and (p:GetAttribute("SoftPanel") or p:GetAttribute("SoftFloor")) and not p:GetAttribute("Hatch") then D.Prepare(p) end
	end
	for _, p in ipairs(map:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("Reinforceable") then
			local pr = addPrompt(p, "Reinforce", p:GetAttribute("Hatch") and "Hatch" or "Wall", Plate.HOLD)
			pr.Name = "ReinforcePrompt"
			-- damaged walls can still be reinforced, unless more than half the panel is gone
			p:GetAttributeChangedSignal("Integrity"):Connect(function()
				if not p:GetAttribute("Reinforced") then pr.Enabled = (p:GetAttribute("Integrity") or 1) >= MIN_INTEGRITY end
			end)
			local pend
			pr.PromptButtonHoldBegan:Connect(function(plr)
				if pend or p:GetAttribute("Reinforced") or (p:GetAttribute("Integrity") or 1) < MIN_INTEGRITY then return end
				if not Loadouts.CanFortify(plr) or (plr:GetAttribute("ReinforcementsLeft") or 0) == 0 then return end -- below 0 = unlimited (training)
				local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if not root or p:GetAttribute("Hatch") and root.Position.Y < p.Position.Y then return end -- hatches from above only
				local cf, w, h, isHatch = D.PlateFrame(p, root.Position)
				local m = D.BuildPlate(w, h, isHatch and p.Size.Y or p.Size.Z, D.PlateSeed(p), isHatch)
				-- starts carried in front of the player, then goes to the wall (on a hatch: down onto the floor)
				m:SetAttribute("Carry", math.clamp((root.Position - cf.Position):Dot(cf.ZVector) - 1.3, 0.8, 3.5))
				D.PlateStart(m, cf, w, h, isHatch, plr.UserId)
				m.Parent = p.Parent
				local anchor = Instance.new("Part")
				anchor.Name = "SoundAnchor"; anchor.Anchored = true; anchor.CanCollide = false; anchor.CanQuery = false
				anchor.Transparency = 1; anchor.Size = Vector3.new(0.2, 0.2, 0.2); anchor.CFrame = cf
				-- kept outside the plate model, which is only plate pieces
				anchor.Parent = workspace
				m.Destroying:Connect(function() anchor:Destroy() end)
				local t0 = os.clock()
				local cue = 1
				local conn = RunService.Heartbeat:Connect(function()
					local el = os.clock() - t0
					while REINFORCE_CUES[cue] and el >= REINFORCE_CUES[cue].t do
						playCue(anchor, REINFORCE_CUES[cue]); cue += 1
					end
				end)
				pend = {plr = plr, m = m, conn = conn, cf = cf, w = w, h = h, anchor = anchor}
			end)
			pr.PromptButtonHoldEnded:Connect(function(plr)
				task.delay(0.15, function()
					if pend and pend.plr == plr and not pend.done then
						pend.conn:Disconnect(); pend.m:Destroy(); pend = nil
					end
				end)
			end)
			pr.Triggered:Connect(function(plr)
				if not pend or pend.plr ~= plr then return end
				pend.done = true; pend.conn:Disconnect()
				D.Repair(p) -- patch any holes before the plate locks
				D.LockPlate(pend.m, pend.cf, p, pend.w, pend.h)
				playCue(pend.anchor, REINFORCE_LOCK_CUE)
				local a = pend.anchor; task.delay(3, function() a:Destroy() end)
				D.Attach(p, pend.m)
				if not INFINITE_REINFORCEMENTS then plr:SetAttribute("ReinforcementsLeft", (plr:GetAttribute("ReinforcementsLeft") or 1) - 1) end
				pr.Enabled = false
				pend = nil
			end)
		elseif p:IsA("BasePart") and (p:GetAttribute("DoorSlot") or p:GetAttribute("BarricadeSlot")) then
			addBarricadePrompt(p, p:GetAttribute("DoorSlot") and "Doorway" or "Window")
		end
	end
end

-- ===== dummies =====
-- These blocks are what bullets hit; players see an operator standing in them (OperatorClient), so they follow its shape:
-- both hands forward on a rifle.
local function makeDummy()
	local m = Instance.new("Model"); m.Name = "TestDummy"
	local function part(name, size, cf)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.Anchored = true
		p.CFrame = cf; p.Color = Color3.fromRGB(150,150,155); p.Parent = m; return p
	end
	local V, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
	local root = part("HumanoidRootPart", V(2,2,1), CF(0, 3, 0)); root.Transparency = 1; root.CanCollide = false
	part("Torso", V(1.75,2.05,1.2), CF(0, 3.48, 0))
	part("Head", V(.9,1.05,1), CF(0, 4.9, 0)).Color = Color3.fromRGB(200,170,140)
	part("Left Leg", V(.75,2.5,.8), CF(-.42, 1.25, 0)); part("Right Leg", V(.75,2.5,.8), CF(.42, 1.25, 0))
	part("Left Arm", V(.42,1.8,.42), CF(-.2, 4.0, -1.1) * A(rad(84), 0, rad(-26))); part("Right Arm", V(.42,1.3,.42), CF(.62, 3.95, -.4) * A(rad(75), 0, rad(8)))
	local h = Instance.new("Humanoid"); h.RequiresNeck = false; h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer; h.Parent = m
	m.PrimaryPart = root
	return m
end
local template = makeDummy()
local function spawnDummy(spot)
	local d = template:Clone()
	d:PivotTo(spot.CFrame * CFrame.new(0, 3, 0))
	d.Parent = workspace
	d.Humanoid.Died:Connect(function()
		task.wait(5) -- as long as his body lies there (OperatorClient)
		d:Destroy()
		if spot:IsDescendantOf(workspace) and not inMatch() then spawnDummy(spot) end
	end)
end
local inHouse = function(p) return math.abs(p.X) < 16 and p.Z > -40 and p.Z < -20 end -- those are TestGround's targets
local function spawnDummies(map)
	for _, d in ipairs(workspace:GetChildren()) do if d.Name == "TestDummy" then d:Destroy() end end
	local spots = map:FindFirstChild("DummySpots")
	if spots then for _, s in ipairs(spots:GetChildren()) do if not inHouse(s.Position) then spawnDummy(s) end end end
end

local map = workspace:WaitForChild("MechanicsRange")
fitWindows(map)
fitFloors(map)
backup = map:Clone()
setupMap(map)
spawnDummies(map)
workspace:SetAttribute("Map", "House")

-- The other maps wait in ServerStorage.Maps (maps/*.rbxm in the repository; Umbra comes from umbra-observatory/build_game.py). Each is a
-- model holding MechanicsRange (everything that can break, already the right size) and the scenery, which goes in once and stays.
-- The testing ground's own things are put away meanwhile: the basement of another map would be under its baseplate.
local backups, scenery = {House = backup}, {}
local HOUSE_ONLY = {"RangeControls", "Baseplate", "SpawnLocation", "HUDMarkers"}
local away = Instance.new("Folder"); away.Name = "HousePutAway"; away.Parent = SS
local function useMap(name) -- then call resetRange to have it built
	local now = workspace:GetAttribute("Map")
	if name == now then return true end
	local maps = SS:FindFirstChild("Maps")
	if not backups[name] then
		local model = maps and maps:FindFirstChild(name)
		if not model or not model:FindFirstChild("MechanicsRange") then warn("MechanicsServer: there's no map called " .. tostring(name)); return false end
		backups[name] = model.MechanicsRange:Clone()
		scenery[name] = {}
		for _, m in ipairs(model:GetChildren()) do if m.Name ~= "MechanicsRange" then table.insert(scenery[name], m) end end
		for _, m in ipairs(scenery[name]) do
			-- no room names on boards over the doors (Mark); an Umbra imported before they came out of the build still has them
			for _, d in ipairs(m:GetDescendants()) do if d.Name == "Sign" and d:IsA("BasePart") then d:Destroy() end end
			pcall(function() m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent end) -- the whole of it, for every player
			m:SetAttribute("Pieces", #m:GetDescendants()) -- so a client can tell when all of it has arrived (MapLook)
			-- the lamps' lights and the haze sit in invisible blocks (Umbra has hundreds, most of them 6 studs up in the middle of a room):
			-- they stopped bullets, and the lean and placing rays, in thin air
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency >= 0.9 and not p.CanCollide then p.CanQuery = false; p.CanTouch = false end
			end
		end
	end
	for _, m in ipairs(scenery[now] or {}) do m.Parent = away end
	if name == "House" then
		for _, n in ipairs(HOUSE_ONLY) do local m = away:FindFirstChild(n); if m then m.Parent = workspace end end
	else
		for _, n in ipairs(HOUSE_ONLY) do local m = workspace:FindFirstChild(n); if m then m.Parent = away end end
	end
	for _, m in ipairs(scenery[name] or {}) do m.Parent = workspace end
	backup = backups[name]
	-- somebody without a body (in a lobby, picking a loadout, watching) still gets the map: it's sent around this part
	local focus = workspace:FindFirstChild("MapFocus")
	if not focus then
		focus = Instance.new("Part"); focus.Name = "MapFocus"; focus.Size = Vector3.one; focus.Transparency = 1; focus.Anchored = true
		focus.CanCollide = false; focus.CanQuery = false; focus.CanTouch = false; focus.Parent = workspace
		-- only while they have no body: Roblox sends movement less often the further it is from the focus, so with everybody's focus
		-- left in the middle of Umbra, the players and bots right beside you moved in jerks. None = around your own body
		local function watch(p)
			p.CharacterAdded:Connect(function() p.ReplicationFocus = nil end)
			p.CharacterRemoving:Connect(function() p.ReplicationFocus = focus end)
			p.ReplicationFocus = not p.Character and focus or nil
		end
		Players.PlayerAdded:Connect(watch)
		for _, p in ipairs(Players:GetPlayers()) do watch(p) end
	end
	focus.Position = backup:IsA("Model") and backup:GetPivot().Position or Vector3.new(0, 5, -30)
	workspace:SetAttribute("Map", name)
	return true
end

local charges = {} -- plr -> their placed breach charge
local flying = {} -- thrown things still in the air
local function resetRange(withDummies)
	for p, c in pairs(charges) do c:Destroy(); p:SetAttribute("ChargePlanted", false) end
	table.clear(charges)
	for m in pairs(flying) do m:Destroy() end
	table.clear(flying)
	if _G.Gadgets then _G.Gadgets.reset() end
	local cur = workspace:FindFirstChild("MechanicsRange"); if cur then cur:Destroy() end
	map = backup:Clone(); map.Parent = workspace
	setupMap(map)
	if _G.Gadgets then _G.Gadgets.cameras() end
	if withDummies then spawnDummies(map)
	else for _, d in ipairs(workspace:GetChildren()) do if d.Name == "TestDummy" then d:Destroy() end end end
end
-- for MatchServer: a fresh map every round, and target dummies as stand-in players
_G.MechRange = {reset = resetRange, use = useMap, dummy = function() return template:Clone() end}

local ctl = workspace:FindFirstChild("RangeControls")
if ctl and ctl:FindFirstChild("ResetButton") then
	local pr = addPrompt(ctl.ResetButton, "Reset range", "Walls, hatches, dummies", 0.6)
	pr.Triggered:Connect(function()
		if inMatch() then return end
		resetRange(true)
		if _G.TestGround then _G.TestGround.restart() end
		for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("ReinforcementsLeft", INFINITE_REINFORCEMENTS and -1 or REINFORCEMENTS) end
	end)
end

-- ===== shooting =====
local lastFire, lastMelee = {}, {}
local function charParams(char)
	local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.FilterDescendantsInstances = {char}
	return p
end
local function validOrigin(char, origin)
	local head = char and char:FindFirstChild("Head")
	if not head or typeof(origin) ~= "Vector3" then return nil end
	if (origin - head.Position).Magnitude > 8 then return head.Position end
	return origin
end
local function alive(char)
	local h = char and char:FindFirstChildOfClass("Humanoid"); return h and h.Health > 0 and not char:GetAttribute("Downed")
end


-- while vaulting, the player's parts go in group "Vaulting" (set by FPControls) so they slide over sills/frames
-- (and over what's left of a barricade: the vault's own Blockcast already checked the path is clear).
-- "LegGuard": an invisible box under each player's root (made by FPControls, client-side) standing in for the
-- legs, which don't collide: it collides with barricade slats, so nobody steps up onto a low slat
-- remnant, and the block in a window's sill (guardSill). Not with Default, so it never touches floors and default raycasts /
-- grenade sweeps pass it.
do
	local PS = game:GetService("PhysicsService")
	for _, g in ipairs({"Vaulting", "LegGuard", D.SLAT_GROUP}) do
		if not PS:IsCollisionGroupRegistered(g) then PS:RegisterCollisionGroup(g) end
	end
	for _, g in ipairs({"Default", "Projectile", D.SLAT_GROUP}) do
		if PS:IsCollisionGroupRegistered(g) then PS:CollisionGroupSetCollidable("Vaulting", g, false) end
	end
	for _, g in ipairs(PS:GetRegisteredCollisionGroups()) do
		PS:CollisionGroupSetCollidable(SILL_GROUP, g.name, false)
		PS:CollisionGroupSetCollidable("LegGuard", g.name, g.name == D.SLAT_GROUP)
	end
	PS:CollisionGroupSetCollidable("LegGuard", SILL_GROUP, true)
end
-- vaulting through a window smashes its glass (client finds it, server checks it's real glass right by the player)
local vaultBreak = remotes:FindFirstChild("VaultBreak")
if not vaultBreak then vaultBreak = Instance.new("RemoteEvent"); vaultBreak.Name = "VaultBreak"; vaultBreak.Parent = remotes end
vaultBreak.OnServerEvent:Connect(function(plr, glass, dir)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not alive(char) or not root or typeof(glass) ~= "Instance" or not glass:IsA("BasePart") or not glass.Parent then return end
	if not glass:GetAttribute("Glass") or not glass:IsDescendantOf(workspace) then return end
	local l = glass.CFrame:PointToObjectSpace(root.Position)
	local hs = glass.Size / 2 + Vector3.new(4, 4, 4)
	if math.abs(l.X) > hs.X or math.abs(l.Y) > hs.Y or math.abs(l.Z) > hs.Z then return end
	dir = (typeof(dir) == "Vector3" and dir.Magnitude > 0.1) and dir.Unit or root.CFrame.LookVector
	D.Damage(glass, glass.Position, "melee", dir)
end)

-- somebody vaults: marked on the body with when and how long, for whoever draws it (VaultMotion.Body)
local vaultMove = remotes:FindFirstChild("VaultMove")
if not vaultMove then vaultMove = Instance.new("RemoteEvent"); vaultMove.Name = "VaultMove"; vaultMove.Parent = remotes end
vaultMove.OnServerEvent:Connect(function(plr, long)
	local char = plr.Character
	if not alive(char) or type(long) ~= "number" or long ~= long then return end
	char:SetAttribute("VaultTime", math.clamp(long, 0.3, 2)); char:SetAttribute("VaultAt", workspace:GetServerTimeNow())
end)

-- One call when the swing starts (its kind: others see it, a reload stops) and one when it lands (where from, which way).
local Melee = require(RS:WaitForChild("Guns"):WaitForChild("Melee"))
local swings = {} -- player -> when the last swing started
remotes.Melee.OnServerEvent:Connect(function(plr, origin, dir)
	local char = plr.Character
	if not alive(char) or frozen(plr) then return end
	local now = os.clock()
	if type(origin) == "string" then
		if not Melee.Swings[origin] or swings[plr] and now - swings[plr] < Melee.COOLDOWN - 0.15 then return end
		swings[plr] = now
		if _G.GunCancelReload then _G.GunCancelReload(plr) end -- swinging the gun stops a reload
		char:SetAttribute("MeleeKind", origin); char:SetAttribute("MeleeSwing", (char:GetAttribute("MeleeSwing") or 0) + 1) -- (Guns/MeleeBody)
		return
	end
	if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 then return end
	if lastMelee[plr] and now - lastMelee[plr] < 0.5 then return end; lastMelee[plr] = now
	if _G.GunCancelReload then _G.GunCancelReload(plr) end
	origin = validOrigin(char, origin); if not origin then return end
	local team = plr:GetAttribute("HUDTeam")
	local h, res = Melee.Find(origin, dir, {char}, function(m) -- someone beside the crosshair counts too, but not a teammate
		local p = Players:GetPlayerFromCharacter(m)
		return team ~= nil and (p or m):GetAttribute("HUDTeam") == team
	end)
	if not h and _G.Gadgets and _G.Gadgets.melee(origin, dir.Unit, res) then return end -- barbed wire (a person standing in it comes first)
	if h then
		-- melee is a one-hit kill (Mark); tagged for the kill feed / +10 Melee Bonus in HUDServer
		h:SetAttribute("LastHitBy", plr.UserId); h:SetAttribute("LastHitGun", "Melee"); h:SetAttribute("LastHitHead", false)
		h:TakeDamage(h.Health + 1)
		local torso = h.Parent:FindFirstChild("HumanoidRootPart")
		if Sfx.CUES.KnifeHit and torso then Sfx.Play("KnifeHit", torso.Position) end
		return
	end
	if not res then return end
	local m = res.Instance:FindFirstAncestorOfClass("Model")
	if m and m:FindFirstChildOfClass("Humanoid") then return end -- already dead
	D.Damage(res.Instance, res.Position, "melee", dir.Unit)
end)

-- ===== breach charge =====
-- Placed by holding Fire for BreachCharge.PLACE_TIME with the charge out; the client plays the
-- fold-out animation in your hands, then this puts the unfolded charge flat on the surface.
local BC = require(RS:WaitForChild("Guns"):WaitForChild("BreachCharge"))
local Gd = require(RS.Guns:WaitForChild("Gadgets"))
remotes.Plant.OnServerEvent:Connect(function(plr, origin, dir)
	local char = plr.Character
	if not alive(char) or frozen(plr) or typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 then return end
	local left = plr:GetAttribute("Has_Breach") or 0 -- below 0 = endless
	if left == 0 or charges[plr] and charges[plr].Parent then return end
	origin = validOrigin(char, origin); if not origin then return end
	local frame, res = Gd.FindBreach(origin, dir, {char})
	if not frame then return end
	if left > 0 then plr:SetAttribute("Has_Breach", left - 1) end
	local n = res.Normal
	local c, list = BC.Build(true)
	c.Name = "BreachCharge"
	BC.Pose(list, frame, 1)
	local led = c:FindFirstChild("Bot_Light")
	if led then
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 40, 40); l.Range = 3; l.Brightness = 1.5; l.Parent = led
	end
	c:SetAttribute("Normal", n)
	c:SetAttribute("Center", res.Position)
	c.Parent = workspace
	charges[plr] = c
	plr:SetAttribute("ChargePlanted", true)
end)

remotes.Detonate.OnServerEvent:Connect(function(plr)
	local c = charges[plr]; charges[plr] = nil
	plr:SetAttribute("ChargePlanted", false)
	if not c or not c.Parent then return end
	local n = c:GetAttribute("Normal") or Vector3.zero
	local center = c:GetAttribute("Center") or c:GetPivot().Position
	local pos = center - n * 0.6
	if D.BeforeSteel(center) then pos = center + n * 0.05 end -- steel behind the plaster: it goes off against it, not past it
	c:Destroy()
	Sfx.Play("BreachBlast", center + n * 0.5) -- the detonator click was already played by the owner's key press
	D.Blast(pos, 3.6, {normal = n, by = plr, gun = "Breach"})
end)

Players.PlayerRemoving:Connect(function(plr)
	if charges[plr] then charges[plr]:Destroy() end
	charges[plr], lastFire[plr], lastMelee[plr], swings[plr] = nil, nil, nil, nil
end)

local function refill(p)
	if inMatch() then return end -- the defending team shares a pool then (MatchServer)
	p:SetAttribute("ReinforcementsLeft", INFINITE_REINFORCEMENTS and -1 or REINFORCEMENTS)
end
Players.PlayerAdded:Connect(function(p) refill(p); p.CharacterAdded:Connect(function() refill(p) end) end)
for _, p in ipairs(Players:GetPlayers()) do refill(p); p.CharacterAdded:Connect(function() refill(p) end) end

-- ===== the dead are in nobody's way =====
-- The body you see falls on each player's own screen (OperatorClient) and is only drawn. The character it came from is taken out
-- of the world the moment it dies: fixed where it is, and nothing touches it, stands on it, is stopped by it or sees it: people,
-- bots, bullets, grenades, gadgets, drones. It gets a collision group of its own because a dying Humanoid turns its limbs' CanCollide
-- back on. Players', match bots' and targets' characters alike.
do
	local PS = game:GetService("PhysicsService")
	if not PS:IsCollisionGroupRegistered("Corpse") then PS:RegisterCollisionGroup("Corpse") end
	local function apart()
		for _, g in ipairs(PS:GetRegisteredCollisionGroups()) do PS:CollisionGroupSetCollidable("Corpse", g.name, false) end
	end
	apart()
	local function layDown(h)
		local char = h.Parent
		if not char then return end
		apart() -- (a group may have been added since)
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff; h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local block = not Players:GetPlayerFromCharacter(char) -- targets and bots are plain blocks underneath: never seen, even by who's too far off to be shown the fall
		local function out(d)
			if not d:IsA("BasePart") then return end
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CollisionGroup = "Corpse"
			if block then d.Transparency = 1 end
		end
		for _, d in ipairs(char:GetDescendants()) do out(d) end
		char.DescendantAdded:Connect(out)
	end
	local function watch(d) if d:IsA("Humanoid") then d.Died:Connect(function() layDown(d) end) end end
	workspace.DescendantAdded:Connect(watch)
	for _, d in ipairs(workspace:GetDescendants()) do watch(d) end
end

-- ===== lean + stance (body pose) =====
-- Players don't see this body (OperatorClient draws an operator over it), but it's what bullets hit and what bumps into things.
-- So its head is put where the player's eyes are and where the operator's head is drawn: at eye height for the stance, and out to
-- the side when leaning. Stance (C crouch, Ctrl prone) also lowers the whole body via HipHeight.
local TweenService = game:GetService("TweenService")
-- eye = middle of the head above the floor (the same numbers as EYE in FPControls), out = how far it is in front of the root
local STANCE = {
	Stand  = {drop = 0,   pitch = 0,  eye = 4.7,  out = 0,   time = 0.2},
	Crouch = {drop = 1.0, pitch = 22, eye = 2.65, out = 0.6, time = 0.25},
	Prone  = {drop = 1.2, pitch = 78, eye = 1.25, out = 1.1, time = 0.5}, -- walk speeds per stance live in FPControls (MOVE)
}
-- Camera jitter fix: below about 0.5 HipHeight the Humanoid's root part skims the floor and the
-- controller bounces it every step (measured: 0 bounce at 0.6, constant bounce at 0.3, big at 0.1).
-- So the body never goes below MIN_HIP; the rest of the drop is done with the waist here and the camera offset in FPControls.
local MIN_HIP = 0.6
local stanceRemote = remotes:FindFirstChild("Stance")
if not stanceRemote then stanceRemote = Instance.new("RemoteEvent"); stanceRemote.Name = "Stance"; stanceRemote.Parent = remotes end

-- Everyone is the same size, whatever avatar they have (as in Siege): 5.3 studs tall, with the eyes at 4.7. What others
-- see (Guns/Operator) is drawn slightly taller than that, and bulkier: Mark wants other players to look bigger without doorways feeling low.
local BODY = {BodyHeightScale = 1.05, BodyWidthScale = 1, BodyDepthScale = 1, HeadScale = 1, BodyTypeScale = 0, BodyProportionScale = 0}
local function sameSize(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then return end
	for name, v in pairs(BODY) do
		local n = hum:WaitForChild(name, 2)
		if n and n.Value ~= v then n.Value = v end
	end
end

local LEAN_TILT = 30 -- degrees the upper body tilts when leaning
local function applyPose(char)
	local dir = char:GetAttribute("Lean") or 0
	local st = STANCE[char:GetAttribute("Stance") or "Stand"]
	local root, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return end
	local low, ut, head = char:FindFirstChild("LowerTorso"), char:FindFirstChild("UpperTorso"), char:FindFirstChild("Head")
	local joint = ut and ut:FindFirstChild("Waist")             -- R15
	if not joint then joint = root:FindFirstChild("RootJoint") end -- R6
	if not joint then return end
	-- newer avatars use AnimationConstraint joints (C0 read-only): tilt via the joint's Attachment0 instead
	local target, prop = joint, "C0"
	if joint:IsA("AnimationConstraint") then target, prop = joint.Attachment0, "CFrame" end
	if not target then return end
	local base = target:GetAttribute("BaseLeanCF")
	if not base then base = target[prop]; target:SetAttribute("BaseLeanCF", base) end
	local tilt
	if joint.Name == "RootJoint" then
		tilt = CFrame.Angles(math.rad(st.pitch), -dir * math.rad(LEAN_TILT), 0)
	else
		tilt = CFrame.Angles(-math.rad(st.pitch), 0, -dir * math.rad(LEAN_TILT))
		-- then slide the upper body so the head lands where it should be. The joints' own attachments say where things are
		local function at(part, name) local a = part and part:FindFirstChild(name); return a and a.Position end
		local r0, r1, w1, n0, n1 = at(root, "RootRigAttachment"), at(low, "RootRigAttachment"), at(ut, "WaistRigAttachment"), at(ut, "NeckRigAttachment"), at(head, "NeckRigAttachment")
		if r0 and r1 and w1 and n0 and n1 and (dir ~= 0 or st.pitch ~= 0) then
			local waist = r0 - r1 + base.Position      -- from the root's middle
			local up = n0 - w1 - n1                    -- the head's middle, from the waist
			local floor = -(math.max(MIN_HIP, (hum:GetAttribute("BaseHipHeight") or hum.HipHeight) - st.drop) + root.Size.Y / 2)
			local plr = Players:GetPlayerFromCharacter(char)
			local side = plr and plr:GetAttribute("LeanDist") or 1.2 -- as far as the view slides (FPControls)
			local want = Vector3.new(dir * side, floor + st.eye - math.abs(dir) * 0.1, -st.out)
			tilt = CFrame.new(want - waist - tilt * up) * tilt
		end
	end
	TweenService:Create(target, TweenInfo.new(dir ~= 0 and 0.16 or st.time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {[prop] = base * tilt}):Play()
end

remotes.Lean.OnServerEvent:Connect(function(plr, dir)
	if dir ~= -1 and dir ~= 0 and dir ~= 1 then return end
	local char = plr.Character; if not char or char:GetAttribute("Downed") then return end
	char:SetAttribute("Lean", dir)
	applyPose(char)
end)

local function setStance(plr, name)
	local st = STANCE[name]; if not st then return end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	local baseHip = hum:GetAttribute("BaseHipHeight") or hum.HipHeight
	hum:SetAttribute("BaseHipHeight", baseHip)
	hum.HipHeight = math.max(MIN_HIP, baseHip - st.drop)
	char:SetAttribute("Stance", name); plr:SetAttribute("Stance", name)
	if name == "Prone" then char:SetAttribute("Lean", 0) end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root then root.CanQuery = name ~= "Prone" end -- the invisible middle block stays upright: no hits on it above someone lying down
	applyPose(char)
end
stanceRemote.OnServerEvent:Connect(function(plr, name)
	if plr.Character and plr.Character:GetAttribute("Downed") then return end -- stays on the floor
	setStance(plr, name)
end)
_G.SetStance = setStance
local function stanceReset(p, char)
	p:SetAttribute("Stance", "Stand")
	if char then sameSize(char) end
end
local function onStancePlayer(p)
	stanceReset(p, p.Character)
	p.CharacterAdded:Connect(function(char) stanceReset(p, char) end)
	p.CharacterAppearanceLoaded:Connect(sameSize) -- the avatar can bring its own sizes along late
end
Players.PlayerAdded:Connect(onStancePlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onStancePlayer, p) end

-- ===== grenades + flashbangs =====
-- Frag (Grenade bind, X): hold to pull the pin and cook, release to throw; goes off 3.5 s after the pin
-- was pulled (Grenade.FRAG_COOK), in your hand if you hold too long. Damage: Grenade.FRAG_* (142 within
-- 3 m, quadratic falloff to 0 at 6 m, armour classes), blocked by solid cover; also blasts soft walls/glass.
-- Flashbang (Flash bind, middle mouse): goes off 2 s after first touching a surface, or 3 s after the throw
-- (Grenade.IMPACT_FUSE / AIR_FUSE). Blind/deafen effects are worked out by each client (GrenadeClient).
-- Each one makes its Impact/Bounce/Roll sounds (Sfx cues) and is tagged "LiveProjectile" while in flight so
-- clients can draw the nearby-grenade warning arrows. Both unlimited in the testing ground.
-- Flight is the shared Grenade.Step simulation (ReplicatedStorage.Guns.Grenade), same as the arc preview.
local Grenade = require(RS:WaitForChild("Guns"):WaitForChild("Grenade"))
local GRENADES = -1          -- -1 = unlimited (HUD shows infinity)
local FLASHBANGS = -1
local GRENADE_FUSE = Grenade.FUSE
local GRENADE_RADIUS = 3     -- destruction radius
local grenadeRemote = remotes:FindFirstChild("Grenade")
if not grenadeRemote then grenadeRemote = Instance.new("RemoteEvent"); grenadeRemote.Name = "Grenade"; grenadeRemote.Parent = remotes end
local flashRemote = remotes:FindFirstChild("FlashBang")
if not flashRemote then flashRemote = Instance.new("RemoteEvent"); flashRemote.Name = "FlashBang"; flashRemote.Parent = remotes end
-- the gadgets that are thrown like a grenade: what they do on landing is in GadgetServer (_G.Gadgets.land)
local LANDS = {Smoke = true, EMP = true, Impact = true, C4 = true, Alarm = true}
local COUNT = Loadouts.CountAttr
local function kindOf(k) return (k == "Flash" or LANDS[k]) and k or "Frag" end
local cooking = {}   -- plr -> {t0, kind}
local lastThrow = {}
local function explode(pos, thrower)
	Sfx.Play("FragExplode", pos)
	-- damage: full within FRAG_FULL m, quadratic falloff to 0 at FRAG_MAX m, unless solid cover is in the way
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local chars = {}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(chars, p.Character) end end
	for _, m in ipairs(workspace:GetDescendants()) do
		if m:IsA("Humanoid") and m.Parent and not table.find(chars, m.Parent) then table.insert(chars, m.Parent) end
	end
	rp.FilterDescendantsInstances = chars; rp.RespectCanCollide = true -- small gadgets on the floor aren't cover
	for _, ch in ipairs(chars) do
		local h = ch:FindFirstChildOfClass("Humanoid")
		local root = ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso")
		local d = root and (root.Position - pos).Magnitude
		local maxD = Grenade.FRAG_MAX * Grenade.METRE
		if h and root and h.Health > 0 and d <= maxD then
			local blocked = workspace:Raycast(pos, root.Position - pos, rp)
			if not blocked then
				local owner = Players:GetPlayerFromCharacter(ch)
				local armor = h:GetAttribute("Armor") or (owner and owner:GetAttribute("Armor")) or 1
				local full = Grenade.FRAG_DAMAGE[math.clamp(math.floor(armor), 1, #Grenade.FRAG_DAMAGE)]
				local x = math.clamp((d - Grenade.FRAG_FULL * Grenade.METRE) / ((Grenade.FRAG_MAX - Grenade.FRAG_FULL) * Grenade.METRE), 0, 1)
				local dmg = full * (1 - x) ^ 2 * Fair.share(thrower, ch)
				if dmg >= 1 then
					if thrower then h:SetAttribute("LastHitBy", thrower.UserId); h:SetAttribute("LastHitGun", "Frag"); h:SetAttribute("LastHitHead", false) end
					h:TakeDamage(dmg)
				end
			end
		end
	end
	D.Blast(pos, GRENADE_RADIUS, {noHatch = true, by = thrower, gun = "Frag"})
end
local function flash(pos)
	Sfx.Play("FlashBang", pos)
	flashRemote:FireAllClients(pos)
	if _G.MatchBots then _G.MatchBots.flashed(pos) end
end
local function handPos(char)
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("Head")
	return hand and hand.Position
end
grenadeRemote.OnServerEvent:Connect(function(plr, action, a1, a2, a3)
	local char = plr.Character
	if action == "Cancel" then cooking[plr] = nil; return end
	if char and char:GetAttribute("Downed") then return end -- (a frag already cooking goes off in their hand)
	if not alive(char) or frozen(plr) then cooking[plr] = nil; return end
	if action == "Cook" then
		local kind = kindOf(a1)
		local left = plr:GetAttribute(COUNT(kind)) or 0
		if left == 0 then return end
		local c = {t0 = os.clock(), kind = kind}; cooking[plr] = c
		if kind == "Frag" and Grenade.FRAG_COOK then
			task.delay(GRENADE_FUSE, function()
				-- held too long: goes off in the hand
				if cooking[plr] ~= c then return end
				cooking[plr] = nil
				local ch = plr.Character
				local pos = ch and handPos(ch)
				if pos then explode(pos, plr) end
			end)
		end
		return
	end
	if action ~= "Throw" then return end
	local origin, dir, kind = a1, a2, kindOf(a3)
	if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 then return end
	local now = os.clock()
	if lastThrow[plr] and now - lastThrow[plr] < 0.3 then return end
	-- a throw without a matching Cook (lost or late) still counts, starting the fuse now
	local c = cooking[plr]
	if not c or c.kind ~= kind then c = {t0 = now, kind = kind} end
	cooking[plr] = nil
	origin = validOrigin(char, origin); if not origin then return end
	lastThrow[plr] = now
	local attr = COUNT(kind)
	local left = plr:GetAttribute(attr) or 0
	if left == 0 then return end
	if left > 0 then plr:SetAttribute(attr, left - 1) end
	local pos, vel = Grenade.Launch(origin, dir)
	local m, list = Grenade.Build(true, kind)
	for _, e in ipairs(list) do
		e[1].CanCollide = false; e[1].CastShadow = true
		if e[1].Name:sub(1, 4) == "Ring" then e[1]:Destroy() end
	end
	local alive2 = {}
	for _, e in ipairs(list) do if e[1].Parent then table.insert(alive2, e) end end
	list = alive2
	m:SetAttribute("Projectile", kind)
	if not LANDS[kind] then game:GetService("CollectionService"):AddTag(m, "LiveProjectile") end
	m.Parent = workspace
	flying[m] = true
	-- Surface sounds, each played at the exact sim step it happens (Sfx cues, preloaded on clients):
	-- first touch = <kind>Impact, every later bounce = <kind>Bounce, sliding/rolling = <kind>Roll.
	local lastClank, lastRoll = 0, 0
	local function playClank(at, speed, rolling, first)
		local t = os.clock()
		if rolling then
			if t - lastRoll < 0.16 - math.min(0.08, speed * 0.01) or t - lastClank < 0.1 then return end
			lastRoll = t
		else
			if t - lastClank < 0.06 then return end
			lastClank = t
		end
		local k = rolling and math.clamp(speed / 12, 0.12, 0.3) or math.clamp(speed / 30, 0.25, 1)
		Sfx.Play(kind .. (rolling and "Roll" or first and "Impact" or "Bounce"), at, k * 0.8)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.CollisionGroup = Grenade.GROUP
	params.FilterDescendantsInstances = {char, m}
	local spin, rot, acc = CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0, 0
	local spoonOff = false
	local done = false
	local function boom()
		if done or not m.Parent then return end
		done = true
		m:Destroy()
		if kind == "Flash" then flash(pos) elseif LANDS[kind] then _G.Gadgets.land(kind, plr, pos) else explode(pos, plr) end
	end
	if kind == "C4" then _G.Gadgets.airborne(plr, function() if done or not m.Parent then return nil end; done = true; m:Destroy(); return pos end) end
	local touched = false
	local fuse = kind == "Smoke" and require(RS.Guns.Gadgets).INFO.Smoke.Fuse or Grenade.IMPACT_FUSE
	local cookTimer = kind == "Frag" and Grenade.FRAG_COOK -- old cookable frag: only the pin-pull fuse counts
	local flight
	flight = RunService.Heartbeat:Connect(function(dt)
		if not m.Parent then flight:Disconnect(); return end
		acc = math.min(acc + dt, 0.25)
		while acc >= Grenade.DT do
			acc -= Grenade.DT
			local contact, bounced, hit, pane
			local before = vel.Magnitude
			pos, vel, bounced, contact, hit, pane = Grenade.Step(pos, vel, params)
			if pane then D.Damage(pane.Instance, pane.Position, "melee", vel.Unit) end
			local first = contact and not touched
			if bounced or first then playClank(pos, before, false, first) -- a soft first landing still makes a sound
			elseif contact and vel.Magnitude > 1.5 then playClank(pos, vel.Magnitude, true) end
			if first and LANDS[kind] and kind ~= "Smoke" then -- these go off or stick at the first thing they touch
				done = true; m:Destroy(); flight:Disconnect()
				_G.Gadgets.land(kind, plr, pos, hit, dir)
				return
			end
			if first then
				touched = true
				if not cookTimer then task.delay(fuse, boom) end -- 2 s after first touching a surface
			end
		end
		rot += vel.Magnitude * dt * 0.6 / Grenade.RADIUS -- spin rate tracks body size (was 2.5 at radius 0.24)
		local axis = vel.Magnitude > 0.1 and Vector3.yAxis:Cross(vel).Unit or Vector3.xAxis
		if axis.Magnitude < 0.5 then axis = Vector3.xAxis end
		local cf = CFrame.new(pos) * CFrame.fromAxisAngle(axis, rot) * spin
		for _, e in ipairs(list) do if e[1].Parent == m then e[1].CFrame = cf * e[2] end end
		if not spoonOff and os.clock() - now > 0.08 then
			spoonOff = true -- the spoon flies off a moment after release
			for _, e in ipairs(list) do
				local p = e[1]
				if p.Name:sub(1, 5) == "Spoon" then
					p.Anchored = false; p.Massless = false; p.Parent = workspace
					p.AssemblyLinearVelocity = vel * 0.3 + Vector3.new(math.random() * 6 - 3, 9, math.random() * 6 - 3)
					game:GetService("Debris"):AddItem(p, 2)
				end
			end
		end
	end)
	m.Destroying:Connect(function() flight:Disconnect(); flying[m] = nil end)
	if cookTimer then
		task.delay(math.max(0.05, GRENADE_FUSE - (now - c.t0)), boom) -- cookable frag: what's left of the fuse
	else
		task.delay(Grenade.AIR_FUSE, function() if not touched then boom() end end) -- never touched anything: 3 s
	end
end)
local function refillGrenades(p)
	cooking[p] = nil
	if inMatch() then return end -- counted then (TestGround.matchKit)
	p:SetAttribute("HUD_Gadget", GRENADES); p:SetAttribute("HUD_Special", FLASHBANGS)
end
Players.PlayerAdded:Connect(function(p) refillGrenades(p); p.CharacterAdded:Connect(function() refillGrenades(p) end) end)
for _, p in ipairs(Players:GetPlayers()) do refillGrenades(p); p.CharacterAdded:Connect(function() refillGrenades(p) end) end
Players.PlayerRemoving:Connect(function(p) lastThrow[p] = nil; cooking[p] = nil end)

-- ===== player settings (FOV) =====
-- The client's Settings menu sends {FOV = n}; we keep it as the player's FOV attribute and save it in a
-- DataStore so it comes back next session. DataStores only work once the place is published (and
-- "Enable Studio Access to API Services" is on); until then the setting lasts for the session.
local DSS = game:GetService("DataStoreService")
local okStore, settingsStore = pcall(function() return DSS:GetDataStore("PlayerSettings_v1") end)
local settingsRemote = remotes:FindFirstChild("SaveSettings")
if not settingsRemote then settingsRemote = Instance.new("RemoteEvent"); settingsRemote.Name = "SaveSettings"; settingsRemote.Parent = remotes end
-- every tunable the Settings menu can send, with its allowed range (dev mode on the test map)
local SETTING_RANGES = {
	FOV = {60, 100}, WalkSpeed = {4, 24}, SprintSpeed = {6, 32},
	LeanDist = {0.4, 2.0}, LeanSpeed = {4, 30}, GunBob = {0, 2},
	SensX = {0.1, 3}, SensY = {0.1, 3}, AdsSens = {0.1, 2},
}
local Binds = require(RS:WaitForChild("Binds"))
local function applySetting(p, k, v)
	local r = SETTING_RANGES[k]
	if r and type(v) == "number" and v == v then p:SetAttribute(k, math.clamp(v, r[1], r[2])); return end
	local pad = type(k) == "string" and k:match("^Pad_(%w+)$")
	if pad and Binds.PadDefault[pad] then
		if v == false then p:SetAttribute(k, nil)
		elseif type(v) == "string" and Binds.PadButtons[v] then p:SetAttribute(k, v) end
		return
	end
	-- key binds: "Bind_<Action>" = KeyCode / UserInputType name (or false to reset to default)
	local action = type(k) == "string" and k:match("^Bind_(%w+)$")
	if action and Binds.Default[action] then
		if v == false then p:SetAttribute(k, nil)
		elseif type(v) == "string" and Binds.valid(v) then p:SetAttribute(k, v) end
	end
end
local function settingsData(p)
	local data = {}
	for k in pairs(SETTING_RANGES) do data[k] = p:GetAttribute(k) end
	for id in pairs(Binds.PadDefault) do data["Pad_" .. id] = p:GetAttribute("Pad_" .. id) end
	for action in pairs(Binds.Default) do data["Bind_" .. action] = p:GetAttribute("Bind_" .. action) end
	return data
end
local function loadSettings(p)
	if not okStore then return end
	local ok, data = pcall(function() return settingsStore:GetAsync("u" .. p.UserId) end)
	if ok and type(data) == "table" then for k, v in pairs(data) do applySetting(p, k, v) end end
	-- binds saved before cameras (5) and drones (6) were in the game keep their key: the new action moves to a free one
	for _, a in ipairs({"Drone", "DroneThrow"}) do
		local function taken(key)
			for b, def in pairs(Binds.Default) do if b ~= a and (p:GetAttribute("Bind_" .. b) or def) == key then return true end end
			return false
		end
		if not p:GetAttribute("Bind_" .. a) and taken(Binds.Default[a]) then
			for _, k in ipairs({"Six", "Seven", "Eight", "Nine", "Zero"}) do
				if not taken(k) then p:SetAttribute("Bind_" .. a, k); break end
			end
		end
	end
end
local pendingSave = {}
settingsRemote.OnServerEvent:Connect(function(p, t)
	if type(t) ~= "table" then return end
	for k, v in pairs(t) do applySetting(p, k, v) end
	if okStore and not pendingSave[p] then -- save at most every 6 s
		pendingSave[p] = true
		task.delay(6, function()
			pendingSave[p] = nil
			if not p.Parent then return end
			pcall(function() settingsStore:SetAsync("u" .. p.UserId, settingsData(p)) end)
		end)
	end
end)
Players.PlayerAdded:Connect(loadSettings)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(loadSettings, p) end

-- ===== ping (Z) =====
-- One-player lobby: the pinger is always slot 1. Clients draw a yellow "1" marker for a few seconds. "Danger" instead of a place turns
-- the player's newest ping into a warning, where it is.
local pingRemote = remotes:FindFirstChild("Ping")
if not pingRemote then pingRemote = Instance.new("RemoteEvent"); pingRemote.Name = "Ping"; pingRemote.Parent = remotes end
local lastPing = {}
pingRemote.OnServerEvent:Connect(function(p, pos)
	local last = lastPing[p]
	local danger = pos == "Danger"
	if danger then
		if not last or last.danger or os.clock() - last.t > 1.5 then return end
		last.danger = true; pos = last.pos
	else
		if typeof(pos) ~= "Vector3" or not (pos.Magnitude < 1e5) then return end
		if last and os.clock() - last.t < 0.5 then return end
		lastPing[p] = {t = os.clock(), pos = pos}
	end
	local team = p:GetAttribute("HUDTeam") -- clients keep one marker per player (a new ping moves it)
	for _, other in ipairs(Players:GetPlayers()) do if other:GetAttribute("HUDTeam") == team then pingRemote:FireClient(other, pos, 1, p, danger) end end
end)
Players.PlayerRemoving:Connect(function(p) lastPing[p] = nil end)

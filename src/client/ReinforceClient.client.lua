-- Reinforcing, as everyone sees it. The server builds a plate from plain parts (tag "Reinforcement", see Guns/Plate) and says when
-- it started; here it gets its textured meshes and is moved every frame until it's locked. For whoever is doing it: a step up to
-- the wall, the view on the work, and hands that stay on the thing they push. Also the dents bullets leave in the steel.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")
local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
local Guns = RS:WaitForChild("Guns")
local Loadouts = require(Guns.Parent:WaitForChild("Loadouts"))
local Plate = require(Guns:WaitForChild("Plate"))
local Skin = require(Guns:WaitForChild("Skin"))
local Arms = require(Guns:WaitForChild("Arms"))
local plr = game:GetService("Players").LocalPlayer
local V, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local T = Plate.TIME
local function sm(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

local hold -- my own hold: {t0, frame, w, h, hatch, ...} (see "whoever is doing it")

-- ===== the plate =====
local plates = {} -- model -> {recs = {part -> record}, ...}
local SMALL = {Clamp = true, Bolt = true, BoltStar = true, Anchor = true}
local function dress(p, rec)
	local key = p:GetAttribute("Mesh")
	local set = key and Skin.Get("Plate")
	local e = set and set[key]
	if not e or p:FindFirstChild("Look") then return end
	local l = e.part:Clone()
	l.Name = "Look"; l.Anchored = true; l.CanCollide = false; l.CanQuery = false; l.CanTouch = false
	l.CastShadow = not SMALL[p.Name]
	l.Size = p.Size; l.CFrame = p.CFrame; l.Transparency = p.Transparency
	l.Parent = p
	p.LocalTransparencyModifier = 1; p.CastShadow = false
	if rec then rec.look = l end
end

local function puff(at, size, n, speed, color, life)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1; a.CastShadow = false
	a.Size = size; a.CFrame = at; a.Parent = workspace
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"; pe.LightEmission = 0; pe.Color = ColorSequence.new(color)
	pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.1)})
	pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1)})
	pe.Lifetime = NumberRange.new(life * 0.6, life); pe.Speed = NumberRange.new(speed * 0.4, speed); pe.SpreadAngle = Vector2.new(60, 60)
	pe.Drag = 4; pe.EmissionDirection = Enum.NormalId.Back; pe.Enabled = false; pe.Parent = a
	pe:Emit(n)
	Debris:AddItem(a, life + 0.2)
end
local function sparks(at, n)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1; a.Size = V(0.1, 0.1, 0.1); a.CFrame = at; a.Parent = workspace
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"; pe.LightEmission = 1; pe.Color = ColorSequence.new(Color3.fromRGB(255, 196, 110))
	pe.Size = NumberSequence.new(0.07, 0); pe.Lifetime = NumberRange.new(0.12, 0.3); pe.Speed = NumberRange.new(5, 13); pe.SpreadAngle = Vector2.new(70, 70)
	pe.Acceleration = V(0, -30, 0); pe.EmissionDirection = Enum.NormalId.Back; pe.Enabled = false; pe.Parent = a
	pe:Emit(n)
	Debris:AddItem(a, 0.6)
end
local DUST = Color3.fromRGB(150, 142, 128)

local function pose(o, t)
	local f, base = Plate.Height(t), o.frame * Plate.Base(o.h, t, o.carry)
	local parts, cfs = o.parts, o.cfs
	table.clear(parts); table.clear(cfs)
	local n = 0
	for p, rec in pairs(o.recs) do
		local L, size, clear = Plate.Place(rec, o.h, t, f)
		local at = base * L
		n += 1; parts[n], cfs[n] = p, at
		if size and rec.now ~= size then rec.now = size; p.Size = size end
		if rec.clear ~= clear then rec.clear = clear; p.Transparency = clear end
		local l = rec.look
		if l then
			n += 1; parts[n], cfs[n] = l, at
			if size then l.Size = size end
			if l.Transparency ~= clear then l.Transparency = clear end
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
-- dust and sparks as each stage passes
local function effects(o, was, t)
	local function passed(x) return was < x and t >= x end
	if passed(T.Set) then puff(o.frame * CF(0, -o.h / 2 + 0.2, 0.3), V(o.w, 0.2, 0.2), 10, 3, DUST, 0.7) end
	if passed(T.Top) then puff(o.frame * CF(0, o.h / 2 - 0.2, 0.3), V(o.w, 0.2, 0.2), 14, 3, DUST, 0.8) end
	for p, rec in pairs(o.recs) do
		if rec.role == "Star" and passed(T.Fire + (rec.row - 1) * T.Rows) then
			local out = o.frame * CF(rec.L.X, rec.L.Y, rec.L.Z) * A(0, math.pi, 0)
			puff(out, V(0.3, 0.3, 0.1), 7, 7, DUST, 0.7)
			sparks(o.frame * CF(rec.L.X, rec.L.Y, 0.3), 5)
		end
	end
end

local running = {} -- plates going up
local function start(m)
	if plates[m] or not m:IsA("Model") then return end
	local o = {m = m, recs = {}, parts = {}, cfs = {}, frame = m:GetAttribute("Frame"), w = m:GetAttribute("W"), h = m:GetAttribute("H"), carry = m:GetAttribute("Carry"), t = 0}
	if not o.frame then return end
	plates[m] = o
	local locked = m:GetAttribute("Locked")
	local function add(p)
		if not p:IsA("BasePart") then return end
		local rec = Plate.Record(p)
		if rec and not o.done then o.recs[p] = rec end
		dress(p, rec)
	end
	for _, p in ipairs(m:GetChildren()) do add(p) end
	m.ChildAdded:Connect(add) -- what a hard breach leaves of a slat is new parts
	m.Destroying:Connect(function() plates[m] = nil; running[m] = nil end)
	if locked then o.done = true; table.clear(o.recs); return end
	running[m] = o
	m:GetAttributeChangedSignal("Locked"):Connect(function()
		if o.done then return end
		o.done = true; running[m] = nil
		effects(o, o.t, Plate.HOLD); pose(o, Plate.HOLD)
		table.clear(o.recs)
	end)
end
CS:GetInstanceAddedSignal("Reinforcement"):Connect(start)
for _, m in ipairs(CS:GetTagged("Reinforcement")) do start(m) end
Skin.OnReady("Plate", function()
	for m, o in pairs(plates) do for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") then dress(p, o.recs[p]) end end end
end)

-- ===== whoever is doing it =====
local PALM = 0.16        -- how far the wrist is from what the palm is on
local STAND = 2.05       -- how far from the wall you stand
local REACH = 2.9        -- the hands never go further than this from the shoulders

local function drop()
	if not hold then return end
	local h = hold; hold = nil
	h.att.CFrame = h.attAt
	if h.crouched and _G.CrouchDown then _G.CrouchDown() end
	if h.busy then _G.GadgetBusy = nil end
	local v = h.view
	if v then task.delay(0.12, function() v:Destroy() end) end
end
-- the same sums as the server's D.PlateFrame, so nothing waits for it to answer
local function begin(pr)
	drop()
	local part = pr.Parent and pr.Parent.Parent
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if not root or not part or not part:IsA("BasePart") then return end
	local view = Instance.new("Model"); view.Name = "ReinforceHands"; view.Parent = cam
	hold = {t0 = os.clock(), part = part, view = view, rig = Arms.New(view), from = root.Position, att = pr.Parent, attAt = pr.Parent.CFrame}
	if _G.MechStance and _G.MechStance() == "Crouch" and _G.StandUp() then hold.crouched = true end -- the jack is at chest height: up to work it, down again after
	if not _G.GadgetBusy then hold.busy = true; _G.GadgetBusy = true end -- you stand still while you do it
end
PPS.PromptButtonHoldBegan:Connect(function(pr)
	if pr.Name ~= "ReinforcePrompt" or not Loadouts.CanFortify(plr) or (plr:GetAttribute("ReinforcementsLeft") or 0) == 0 or (pr.Parent and pr.Parent.Parent:GetAttribute("Reinforced")) then return end
	begin(pr)
end)
PPS.PromptButtonHoldEnded:Connect(function(pr) if pr.Name == "ReinforcePrompt" then drop() end end)
PPS.PromptTriggered:Connect(function(pr) if pr.Name == "ReinforcePrompt" then drop() end end)
PPS.PromptHidden:Connect(function(pr) if hold and pr.Parent == hold.att then drop() end end)

-- The prompt sits where you're looking on the wall or hatch, not in its middle: up close, and crouched most of all, the middle is
-- off the screen, and a prompt off the screen can't be used. Not offered lying down or from under a hatch.
local prompts = {} -- prompt -> how far it reaches
local function known(d)
	if d:IsA("ProximityPrompt") and d.Name == "ReinforcePrompt" and not prompts[d] then
		prompts[d] = d.MaxActivationDistance
		d.MaxActivationDistance = 0
		d.Destroying:Once(function() prompts[d] = nil end)
	end
end
workspace.DescendantAdded:Connect(known)
for _, d in ipairs(workspace:GetDescendants()) do known(d) end
RunService.Heartbeat:Connect(function()
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if hold or not root then return end
	local eye = workspace.CurrentCamera.CFrame
	for pr, far in pairs(prompts) do
		local att = pr.Parent
		local part = att and att.Parent
		if part and part:IsA("BasePart") and pr.Enabled then
			if (part.Position - root.Position).Magnitude >= 14 then
				if pr.MaxActivationDistance ~= 0 then pr.MaxActivationDistance = 0 end
				continue
			end
			local hatch = part:GetAttribute("Hatch")
			local cf, s = part.CFrame, part.Size
			local o, d = cf:PointToObjectSpace(eye.Position), cf:VectorToObjectSpace(eye.LookVector)
			local n = hatch and "Y" or "Z"
			local side = o[n] >= 0 and 1 or -1
			local t = math.abs(d[n]) > 0.05 and (side * s[n] / 2 - o[n]) / d[n] or 0
			local p = t > 0 and t < 12 and o + d * t or o
			if not hatch then
				p = Plate.WallTarget(part, eye.Position, eye.LookVector)
				if not p or not Plate.WallTarget(part, root.Position, root.CFrame.LookVector) then
					if pr.MaxActivationDistance ~= 0 then pr.MaxActivationDistance = 0 end
					continue
				end
			end
			local function on(k) return k == n and side * s[k] / 2 or math.clamp(p[k], -s[k] / 2 + 0.3, s[k] / 2 - 0.3) end
			att.Position = V(on("X"), on("Y"), on("Z"))
			local reach = ((plr:GetAttribute("ReinforcementsLeft") or 0) == 0 or not Loadouts.CanFortify(plr) or _G.MechStance and _G.MechStance() == "Prone" or hatch and root.Position.Y < part.Position.Y) and 0 or far
			if pr.MaxActivationDistance ~= reach then pr.MaxActivationDistance = reach end
		end
	end
end)

-- where to stand: in front of the jack, close enough to work it. Nil if something is in the way
local function spot(h, o, root)
	local l = o.frame:PointToObjectSpace(root.Position)
	local want
	if h.hatch then
		want = o.frame * V(math.clamp(l.X, -1, 1), -o.h / 2 - 0.45, l.Z)
	else want = o.frame * V(h.x, l.Y, STAND) end
	want = V(want.X, root.Position.Y, want.Z)
	local way = want - root.Position
	if way.Magnitude < 0.05 then return want end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	rp.FilterDescendantsInstances = {plr.Character, workspace.CurrentCamera, o.m, h.part}
	for _, dy in ipairs({-1.6, 0, 1.4}) do
		local hit = workspace:Raycast(root.Position + V(0, dy, 0), way + way.Unit * 0.6, rp)
		if hit then return nil end
	end
	if not workspace:Raycast(want, V(0, -5, 0), rp) then return nil end
	return want
end

-- height up the wall of something that rests at `rest` (both from the floor), at this moment
local function risen(o, rest, f) return math.max(rest - o.h * (1 - f), rest * Plate.PACK) end
local HOME = {[-1] = CF(-0.75, -1.9, -0.9), [1] = CF(0.75, -1.9, -0.9)}

RunService:BindToRenderStep("ReinforceView", Enum.RenderPriority.Camera.Value - 2, function(dt) -- (before GunClient's LookStart)
	local h = hold
	local o = h and h.o
	local cam = workspace.CurrentCamera
	-- a prompt that leaves the screen ends the hold, and looking down at the jack takes it off the top: keep it in view (only here)
	if h then h.att.WorldPosition = cam.CFrame * V(0, -0.5, -1.5) end
	if not o then return end
	local t = os.clock() - h.t0
	-- look at the pack, follow the top up, then the jack
	local f = Plate.Height(t)
	local y = 3.4 - 1.0 * sm(t / 0.5)
	y += (math.min(o.h * f, h.eye + 0.9) - y) * sm((t - 0.85) / 0.3)
	y += (o.h / 2 + (h.hatch and 0.1 or 0.36) - y) * sm((t - T.Top - 0.05) / 0.4)
	local at = o.frame * V(h.x, y - o.h / 2, 0.2)
	local here = cam.CFrame.Position
	if (at - here).Magnitude < 0.3 then return end
	local want = CFrame.lookAt(here, at)
	cam.CFrame = CF(here) * cam.CFrame.Rotation:Lerp(want.Rotation, (1 - math.exp(-dt * 8)) * sm(t / 0.25))
end)

RunService:BindToRenderStep("Reinforce", Enum.RenderPriority.Camera.Value + 8, function()
	local h = hold
	local now = workspace:GetServerTimeNow()
	for m, o in pairs(running) do
		local mine = h and m:GetAttribute("By") == plr.UserId and h.part.Parent == m.Parent and (not h.o or h.o == o)
		if mine and not h.o then
			h.o, h.hatch = o, m:GetAttribute("Hatch") == true
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			local l = root and o.frame:PointToObjectSpace(root.Position) or Vector3.zero
			h.x = o.w > Plate.DOUBLE_WIDTH and (l.X < 0 and -1 or 1) * (o.w - 0.3) / 4 or 0
			h.eye = h.hatch and o.h / 2 or h.crouched and 4.69 or math.clamp(workspace.CurrentCamera.CFrame.Position.Y - (o.frame.Position.Y - o.h / 2), 1, 5)
			h.to = root and spot(h, o, root)
			h.from = root and root.Position; h.moved = os.clock()
		end
		local t = math.clamp(mine and os.clock() - h.t0 or now - m:GetAttribute("T0"), 0, Plate.HOLD - 0.01)
		pose(o, t); effects(o, o.t, t)
		o.t = t
	end
	if not h then return end
	local cam = workspace.CurrentCamera
	local t = os.clock() - h.t0
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if t > Plate.HOLD + 0.5 or not root or not hum or hum.Health <= 0 then drop(); return end
	local o = h.o
	if o and h.to then -- step up to it
		local k = (os.clock() - h.moved) / 0.55
		if k < 1.1 then
			local p = h.from:Lerp(h.to, sm(k))
			root.CFrame = CF(p.X, root.Position.Y, p.Z) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = V(0, root.AssemblyLinearVelocity.Y, 0)
		end
	end
	local rel = {}
	if o then
		-- bend down to set it, feel each knock
		local kneel = h.hatch and h.to and sm((t - 0.1) / 0.6) * (1 - sm((t - 4.1) / 0.38)) or 0
		local dip = h.hatch and 2.3 * kneel or 0.75 * sm((t - 0.1) / 0.5) * (1 - sm((t - 1.0) / 0.6))
		local knock = 0
		for _, k in ipairs({{T.Set, 0.05}, {T.Top, 0.05}, {T.Fire, 0.11}}) do
			local d = t - k[1]
			if d > 0 and d < 0.6 then knock += k[2] * math.exp(-d * 11) * math.sin(d * 55) end
		end
		cam.CFrame = CF(o.frame.YVector * (h.hatch and 1.45 * kneel or 0)) * CF(0, -(h.hatch and dip or math.min(dip, math.max(0, h.eye - 1.2))) + knock, 0) * cam.CFrame * CF(0, 0, -knock * 0.6)

		local f, base = Plate.Height(t), o.frame * Plate.Base(o.h, t, o.carry)
		local top = risen(o, o.h - 0.28, f) - o.h / 2
		local jackY = risen(o, o.h / 2, f) - o.h / 2
		local eyeY = o.frame:PointToObjectSpace(cam.CFrame.Position).Y
		local onTop = math.min(top, eyeY + 0.95) -- hands go up with it as far as they reach, then the springs do the rest
		local letGo = sm((t - T.Up2 - 0.25) / 0.25)
		for _, s in ipairs({-1, 1}) do
			local strain = t > T.Up1 and t < T.Top and math.sin(t * 31 + s) * 0.008 or 0
			rel[s] = base * CF(h.x + s * 0.62, onTop - 0.22 - 0.25 * letGo, 0.3 + PALM + 0.1 * letGo + strain) * A(0, 0, s * rad(-6))
		end
		-- left palm on the gear case, right fist round the lever
		local toJack = sm((t - T.Top - 0.02) / 0.36)
		local theta = Plate.Lever(t)
		local push = 0.05 * sm((t - T.Crank1) / 0.2)
		rel[-1] = rel[-1]:Lerp(base * CF(h.x - 0.5, jackY - 0.3, 0.45 + PALM - push) * A(0, 0, rad(8)), toJack)
		local grip = base * CF(h.x, jackY, 0.56) * A(0, 0, theta) * CF(Plate.GRIP, 0, 0) * A(0, 0, -math.pi / 2)
		local fist = grip * A(0, rad(-14), 0) * CF(0, 0.1, -0.08)
		rel[1] = rel[1]:Lerp(fist, toJack)
		-- done: a slap on the case, and away
		local off = sm((t - T.Fire - 0.18) / 0.2)
		local slap = t - 4.1
		local palm = base * CF(h.x + 0.5, jackY - 0.3, 0.45 + PALM + 0.3 * (1 - sm(slap / 0.1)) * (slap < 0.1 and 1 or 0) + 0.02) * A(0, 0, rad(-8))
		rel[1] = rel[1]:Lerp(palm, off)
		h.fist = toJack > 0.75 and off < 0.35
		h.kneel, h.shrug = kneel, toJack * (1 - off)
	end
	local out = math.max(1 - sm(t / 0.28), sm((t - 4.22) / 0.26))
	for _, s in ipairs({-1, 1}) do
		local home = cam.CFrame * HOME[s]
		local at = rel[s] and rel[s]:Lerp(home, out) or home
		local shoulder = Arms.Shoulder(cam.CFrame, s):Lerp(cam.CFrame * V(s * 0.9, -1.2, 0.35), math.max(h.kneel or 0, s == 1 and h.shrug or 0))
		local far = at.Position - shoulder
		local reach = REACH + 0.4 * (h.kneel or 0)
		if far.Magnitude > reach then at = at.Rotation + shoulder + far.Unit * reach end
		Arms.Pose(h.rig, s, s == 1 and h.fist and "Hold" or "Press", at, shoulder)
	end
end)

-- ===== dents in the steel =====
local N = 48
local LOOKS = 5
local function paint(seed) -- a shallow dent: pushed-in grey with a lit rim below, bright bare metal scraped along +Y
	local rng = Random.new(seed * 77)
	local buf = buffer.create(N * N * 4)
	local cy, wob = rng:NextNumber(-0.08, 0.08), rng:NextNumber(0, 6.28)
	local lines = {}
	for i = 1, 7 do lines[i] = {rng:NextNumber(-0.22, 0.22), rng:NextNumber(0.35, 0.95), rng:NextNumber(0.012, 0.04)} end
	for py = 0, N - 1 do
		for px = 0, N - 1 do
			local x, y = (px + 0.5) / N * 2 - 1, 1 - (py + 0.5) / N * 2
			local dy = y - cy + 0.25
			local r = math.sqrt(x * x + dy * dy)
			local edge = 0.34 + 0.035 * math.sin(math.atan2(dy, x) * 5 + wob)
			local g, a, warm = 0, 0, 0
			if r < edge then -- the dent
				local k = r / edge
				g = 58 + 62 * k * k - 46 * (dy / edge) * k; a = 1
				if k > 0.82 then g += 70 * (k - 0.82) / 0.18 end
			else
				a = 0.55 * math.exp(-(r - edge) * 9); g = 34 -- a smudge round it
			end
			for _, l in ipairs(lines) do -- scrapes running on the way the bullet went
				local along = (dy - 0.12) / l[2]
				if along > 0 and along < 1 then
					local d = math.abs(x - l[1] * (0.35 + along)) / l[3]
					if d < 1 then local k = (1 - d) * (1 - along) * 0.9; g += (196 - g) * k; warm = math.max(warm, k); a = math.max(a, k) end
				end
			end
			local o = (py * N + px) * 4
			g = math.clamp(g, 0, 235)
			buffer.writeu8(buf, o, math.floor(math.min(255, g + 10 * warm))); buffer.writeu8(buf, o + 1, math.floor(g + 3 * warm)); buffer.writeu8(buf, o + 2, math.floor(g)); buffer.writeu8(buf, o + 3, math.floor(math.clamp(a, 0, 1) * 255))
		end
	end
	return buf
end
local pictures = {}
local function picture(i)
	if pictures[i] == nil then
		local ok, res = pcall(function()
			local img = AssetService:CreateEditableImage({Size = Vector2.new(N, N)})
			img:WritePixelsBuffer(Vector2.zero, Vector2.new(N, N), paint(i))
			return Content.fromObject(img)
		end)
		pictures[i] = ok and res or false
	end
	return pictures[i]
end
local function drawDent(p, seed)
	local pic = picture(seed % LOOKS + 1)
	if not pic then
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; g.CanvasSize = Vector2.new(100, 100)
		for i, r in ipairs({{40, 120}, {28, 66}}) do
			local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.Size = UDim2.fromOffset(r[1], r[1])
			f.BackgroundColor3 = Color3.fromRGB(r[2], r[2], r[2]); f.BorderSizePixel = 0; f.ZIndex = i
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f; f.Parent = g
		end
		g.Parent = p; return
	end
	local d = Instance.new("Decal"); d.Face = Enum.NormalId.Front; d.ColorMapContent = pic; d.Parent = p
end
local mine = {} -- my own shots, drawn at once; dropped when the server's identical one is here
local function dent(p)
	if not p:IsA("BasePart") then return end
	local seed = p:GetAttribute("Shot") or 1
	drawDent(p, seed)
	local e = mine[seed]
	if e then mine[seed] = nil; task.delay(0.2, e.Destroy, e) end
end
CS:GetInstanceAddedSignal("SteelDent"):Connect(dent)
for _, p in ipairs(CS:GetTagged("SteelDent")) do dent(p) end
task.spawn(function() -- HoleClient draws the shooter's own holes; on steel it's a dent instead
	while not _G.BulletHole do task.wait(0.2) end
	for i = 1, LOOKS do picture(i); task.wait() end
	local plain = _G.BulletHole
	_G.BulletHole = function(res, dir, seed, ...)
		local part = res.Instance
		if not (part:GetAttribute("Reinforced") and part.Parent and part.Parent.Name == "Reinforcement") then return plain(res, dir, seed, ...) end
		sparks(CFrame.lookAt(res.Position + res.Normal * 0.05, res.Position - res.Normal), 6)
		if not seed or part.Name == "BoltStar" then return end
		local p = Instance.new("Part")
		p.Name = "SteelDent"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Transparency = 1
		p.Size = V(0.24, 0.24, 0.01); p.CFrame = Plate.Dent(res.Position, res.Normal, dir)
		drawDent(p, seed)
		p.Parent = workspace
		mine[seed] = p
		task.delay(0.8, function() if mine[seed] == p then mine[seed] = nil; p:Destroy() end end)
	end
end)

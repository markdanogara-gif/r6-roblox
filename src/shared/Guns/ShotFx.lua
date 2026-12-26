-- What a shot looks like: tracers, muzzle flash and smoke, spent cases, dust and sparks where it hits. Client only; everything
-- comes from pools made once. The flash pictures are painted here (Fx.paint), nothing is imported.
--   Fx.Tracer(gunId, from, to, mine)      one round in three leaves a thin streak that flies ahead of the muzzle; true if it did
--   Fx.Flash(frame, size, mine, track)    frame = the muzzle, looking down the barrel; track() keeps it on a moving one
--   Fx.Case(frame, velocity, shotgun)     a case thrown out of the port
--   Fx.Impact(pos, normal, part)
--   Fx.Blood(pos, dir)                    a bullet going into somebody
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Near = require(script.Parent:WaitForChild("Near"))
local Fx = {}
local V = Vector3.new
Fx.EVERY = 3        -- every third round shows
local SPEED = 1100  -- studs a second: a real bullet does 2900, which at 60 frames a second is gone before it's drawn
local LONG = 9      -- the streak's length
local AHEAD = 2.5   -- it starts this far in front of the muzzle

local cam = workspace.CurrentCamera
local folder = Instance.new("Folder"); folder.Name = "ShotFx"; folder.Parent = cam -- (rays leave the camera's things out)
local function ghost(name, size)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size or V(0.05, 0.05, 0.05); p.Transparency = 1; p.Anchored = true
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.CFrame = CFrame.new(0, -500, 0); p.Parent = folder
	return p
end
local anchor = ghost("Tracers"); anchor.CFrame = CFrame.new()

-- ===== tracers =====
local streaks, flying = {}, 0
for i = 1, 16 do
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent = anchor; b.Parent = anchor
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b -- tail, head
	beam.FaceCamera = true; beam.Segments = 1
	beam.LightEmission = 1; beam.LightInfluence = 0; beam.Brightness = 1.6
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 176, 96), Color3.fromRGB(255, 236, 200))
	beam.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.72), NumberSequenceKeypoint.new(0.92, 0.25), NumberSequenceKeypoint.new(1, 0.6)})
	beam.Width0, beam.Width1 = 0.004, 0.035; beam.Enabled = false; beam.Parent = anchor
	streaks[i] = {a = a, b = b, beam = beam}
end
local count = {} -- gun -> rounds since it was picked up
function Fx.Tracer(id, from, to, mine)
	count[id] = (count[id] or 0) + 1
	if count[id] % Fx.EVERY ~= 1 then return false end
	local way = to - from
	local far = way.Magnitude
	if far < AHEAD + 3 then return false end -- point blank: nothing to see
	for _, s in ipairs(streaks) do
		if not s.on then
			s.on = true; flying += 1
			s.dir = way / far; s.from = from; s.far = far
			s.head = math.min(far, AHEAD + LONG * (mine and 0.75 or 1)); s.tail = AHEAD; s.new = true
			s.beam.Width1 = mine and 0.03 or 0.045 -- the ones coming at you read a touch more clearly
			s.a.WorldPosition = from + s.dir * s.tail; s.b.WorldPosition = from + s.dir * s.head
			s.beam.Enabled = true
			return true
		end
	end
	return false
end

-- ===== the flash: ragged jets of burning gas round a hot core =====
Fx.SIZE, Fx.LOOKS = 64, 5
function Fx.paint(look)
	local rng = Random.new(look * 71 + 9)
	local N = Fx.SIZE
	local jets = {}
	local n, turn = rng:NextInteger(3, 5), rng:NextNumber(0, math.pi * 2)
	for i = 1, n do -- no two the same length or width
		jets[i] = {turn + (i + rng:NextNumber(-0.3, 0.3)) / n * math.pi * 2, rng:NextNumber(0.12, 0.46), rng:NextNumber(0.2, 0.42)}
	end
	-- cloudy noise, for torn edges and dark rifts in it
	local grid = {}
	for i = 1, 24 * 24 do grid[i] = rng:NextNumber(0, 1) end
	local function cloud(x, y)
		local ix, iy = math.floor(x), math.floor(y)
		local fx, fy = x - ix, y - iy
		fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
		local function at(a, b) return grid[b % 24 * 24 + a % 24 + 1] end
		local top = at(ix, iy) * (1 - fx) + at(ix + 1, iy) * fx
		return top * (1 - fy) + (at(ix, iy + 1) * (1 - fx) + at(ix + 1, iy + 1) * fx) * fy
	end
	local cx, cy = rng:NextNumber(-0.06, 0.06), rng:NextNumber(-0.06, 0.06)
	local buf = buffer.create(N * N * 4)
	for py = 0, N - 1 do
		for px = 0, N - 1 do
			local x, y = (px + 0.5) / N * 2 - 1 - cx, (py + 0.5) / N * 2 - 1 - cy
			local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
			local edge = 0.36
			for _, j in ipairs(jets) do
				local d = (a - j[1] + math.pi) % (math.pi * 2) - math.pi
				edge += j[2] * math.exp(-(d / j[3]) ^ 2)
			end
			local c = 0.6 * cloud(x * 5 + 9, y * 5 + 9) + 0.4 * cloud(x * 11 + 30, y * 11 + 30)
			local heat = math.clamp(1 - r / (edge * (0.55 + 0.75 * c)), 0, 1)
			heat *= 0.72 + 0.4 * c
			local o = (py * N + px) * 4
			buffer.writeu8(buf, o, 255); buffer.writeu8(buf, o + 1, math.clamp(104 + 160 * heat ^ 0.8, 0, 246) // 1); buffer.writeu8(buf, o + 2, math.clamp(38 + 215 * heat ^ 1.5, 0, 226) // 1)
			buffer.writeu8(buf, o + 3, math.floor(255 * math.clamp(heat * 2.1, 0, 1) ^ 1.25 * math.clamp((1 - r) * 6, 0, 1)))
		end
	end
	return buf
end
local pictures
local function paintAll()
	pictures = {}
	local ok, err = pcall(function()
		for i = 1, Fx.LOOKS do
			local img = AssetService:CreateEditableImage({Size = Vector2.new(Fx.SIZE, Fx.SIZE)})
			img:WritePixelsBuffer(Vector2.zero, Vector2.new(Fx.SIZE, Fx.SIZE), Fx.paint(i))
			pictures[i] = Content.fromObject(img)
			task.wait()
		end
	end)
	if not ok then warn("ShotFx: plain muzzle flash instead: " .. tostring(err)) end
end
local flashes, nextFlash = {}, 1
local function layer(p, z) -- a picture that faces you; its size is in studs
	local b = Instance.new("BillboardGui")
	b.Name = "Burst"; b.LightInfluence = 0; b.Brightness = 3; b.AlwaysOnTop = false; b.Enabled = false; b.Adornee = p
	b.StudsOffsetWorldSpace = Vector3.zero; b.ResetOnSpawn = false
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, 1); l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.fromScale(0.5, 0.5); l.Parent = b
	b.Parent = p
	return {gui = b, label = l, z = z}
end
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local function keys(...)
	local t = {}
	for i, e in ipairs({...}) do t[i] = NumberSequenceKeypoint.new(e[1], e[2]) end
	return NumberSequence.new(t)
end
for i = 1, 8 do
	local p, q = ghost("Flash"), ghost("Flash")
	local f = {p = p, q = q, core = layer(p, 0), plume = layer(q, 0.3)}
	f.light = Instance.new("PointLight"); f.light.Color = Color3.fromRGB(255, 180, 100); f.light.Shadows = false; f.light.Enabled = false; f.light.Parent = ghost("FlashLight")
	f.smoke = Instance.new("ParticleEmitter")
	f.smoke.Texture = SMOKE; f.smoke.Color = ColorSequence.new(Color3.fromRGB(190, 186, 180)); f.smoke.LightEmission = 0; f.smoke.LightInfluence = 1
	f.smoke.Rotation = NumberRange.new(0, 360); f.smoke.RotSpeed = NumberRange.new(-40, 40); f.smoke.EmissionDirection = Enum.NormalId.Front
	f.smoke.SpreadAngle = Vector2.new(9, 9); f.smoke.Drag = 5; f.smoke.Enabled = false; f.smoke.Parent = p
	flashes[i] = f
end
local LIFE = {1, 0.62, 0.3} -- how big it is, frame by frame
local function look(l, size, fade)
	local pic = pictures and pictures[math.random(1, Fx.LOOKS)]
	if pic then l.label.ImageContent = pic else l.label.Image = "rbxasset://textures/particles/fire_main.dds" end
	l.label.Rotation = math.random(0, 359); l.label.ImageTransparency = fade
	l.gui.Size = UDim2.fromScale(size, size); l.gui.Enabled = true
end
local function place(f)
	local cf = f.track and f.track() or f.cf
	if not cf then return end
	f.cf = cf
	local k = f.mine and Near.Scale() or 1
	local at, on = cf.Position, (cf * CFrame.new(0, 0, -f.size * 0.42)).Position
	if f.mine then at, on = Near.Point(at), Near.Point(on) end
	f.p.CFrame = cf.Rotation + at; f.q.CFrame = cf.Rotation + on
	f.k = k
end
function Fx.Flash(cf, size, mine, track)
	local f = flashes[nextFlash]
	nextFlash = nextFlash % #flashes + 1
	f.on, f.cf, f.size, f.mine, f.track = 1, cf, size, mine, track
	f.t0 = os.clock(); place(f)
	local s = size * f.k
	look(f.core, s * (0.85 + math.random() * 0.3), 0.05); look(f.plume, s * 0.62, 0.25)
	-- the light stays out in the room, not in your chest
	f.light.Parent.CFrame = CFrame.new(cf.Position); f.light.Range = 7 + size * 5; f.light.Brightness = 1.5; f.light.Enabled = true
	f.smoke.Size = keys({0, 0.16 * s / size}, {0.3, 0.42 * s}, {1, 1.0 * s})
	f.smoke.Transparency = keys({0, 1}, {0.12, mine and 0.86 or 0.78}, {1, 1})
	f.smoke.Lifetime = NumberRange.new(0.25, 0.5); f.smoke.Speed = NumberRange.new(3 * f.k, 6 * f.k); f.smoke.Acceleration = V(0, 1.6 * f.k, 0)
	f.smoke:Emit(2)
end

-- ===== spent cases: a body and a narrower neck, or a red shell on its brass head =====
local cases, nextCase = {rifle = {}, shell = {}}, {rifle = 1, shell = 1}
local BRASS = Color3.fromRGB(188, 150, 78)
local function tube(size, color, mat, parent)
	local p = Instance.new("Part")
	p.Name = "Case"; p.Shape = Enum.PartType.Cylinder; p.Size = size; p.Color = color; p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Anchored = true
	p.CFrame = CFrame.new(0, -500, 0); p.Parent = parent
	return p
end
local function newCase(shot)
	local m = Instance.new("Folder"); m.Name = "Case"; m.Parent = folder
	local a = tube(shot and V(0.2, 0.088, 0.088) or V(0.13, 0.042, 0.042), shot and Color3.fromRGB(142, 30, 25) or BRASS, shot and Enum.Material.SmoothPlastic or Enum.Material.Metal, m)
	local b = tube(shot and V(0.055, 0.094, 0.094) or V(0.04, 0.028, 0.028), BRASS, Enum.Material.Metal, m)
	return {a = a, b = b, off = CFrame.new(shot and 0.12 or 0.08, 0, 0)}
end
-- flown by hand (a few sums a frame) so that nothing has to be woken, welded or thrown away
function Fx.Case(cf, vel, shot)
	local kind = shot and "shell" or "rifle"
	local pool = cases[kind]
	local i = nextCase[kind]
	nextCase[kind] = i % 8 + 1
	pool[i] = pool[i] or newCase(shot)
	local c = pool[i]
	c.t0, c.from, c.rot, c.vel = os.clock(), cf.Position, cf.Rotation * CFrame.Angles(0, math.rad(90), 0), vel
	c.spin = V(math.random() * 24 - 12, math.random() * 24 - 12, 12 + math.random() * 14)
	c.on = true
	c.a.CFrame = c.rot + c.from; c.b.CFrame = c.a.CFrame * c.off
end

-- ===== where it hits =====
local hits, nextHit = {}, 1
for i = 1, 10 do
	local p = ghost("Hit")
	local dust, spark = Instance.new("ParticleEmitter"), Instance.new("ParticleEmitter")
	dust.Texture = SMOKE; dust.LightEmission = 0; dust.LightInfluence = 1; dust.Drag = 6; dust.Rotation = NumberRange.new(0, 360)
	dust.Size = keys({0, 0.12}, {1, 0.75}); dust.Transparency = keys({0, 0.55}, {1, 1}); dust.Lifetime = NumberRange.new(0.25, 0.55)
	dust.Speed = NumberRange.new(2, 7); dust.SpreadAngle = Vector2.new(22, 22); dust.EmissionDirection = Enum.NormalId.Front
	spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"; spark.LightEmission = 1; spark.LightInfluence = 0
	spark.Color = ColorSequence.new(Color3.fromRGB(255, 226, 170), Color3.fromRGB(255, 130, 50)); spark.Size = keys({0, 0.07}, {1, 0})
	spark.Lifetime = NumberRange.new(0.06, 0.2); spark.Speed = NumberRange.new(10, 26); spark.SpreadAngle = Vector2.new(55, 55)
	spark.Acceleration = V(0, -60, 0); spark.EmissionDirection = Enum.NormalId.Front
	for _, e in ipairs({dust, spark}) do e.Enabled = false; e.Parent = p end
	hits[i] = {p = p, dust = dust, spark = spark}
end
local SPARKS = {[Enum.Material.Metal] = true, [Enum.Material.DiamondPlate] = true, [Enum.Material.CorrodedMetal] = true}
function Fx.Impact(pos, normal, part)
	local m = part and part:FindFirstAncestorOfClass("Model")
	if m and m:FindFirstChildOfClass("Humanoid") or part and part:GetAttribute("Glass") then return end
	local h = hits[nextHit]
	nextHit = nextHit % #hits + 1
	h.p.CFrame = CFrame.lookAt(pos + normal * 0.03, pos + normal)
	local steel = part and (SPARKS[part.Material] or part:GetAttribute("Reinforced"))
	h.dust.Color = ColorSequence.new((part and part.Color or Color3.new(0.6, 0.6, 0.6)):Lerp(Color3.fromRGB(176, 168, 156), 0.55))
	h.dust:Emit(steel and 1 or 3)
	if steel then h.spark:Emit(7) end
end

-- ===== blood: a small dark puff back out of where it went in, and a few drops, most of them thrown on the way it was going =====
-- The puff has to come back at the shooter: what goes on through is hidden by the body itself.
local wounds, nextWound = {}, 1
for i = 1, 8 do
	local p = ghost("Blood")
	local function spray(tex, life, speed, angle, drag)
		local e = Instance.new("ParticleEmitter")
		e.Texture = tex; e.Lifetime = life; e.Speed = speed; e.SpreadAngle = Vector2.new(angle, angle); e.Drag = drag
		e.Rotation = NumberRange.new(0, 360); e.LightInfluence = 1; e.LightEmission = 0; e.EmissionDirection = Enum.NormalId.Front
		e.Enabled = false; e.Parent = p
		return e
	end
	local mist = spray("rbxasset://textures/particles/smoke_main.dds", NumberRange.new(0.25, 0.45), NumberRange.new(1.5, 4), 32, 5)
	mist.EmissionDirection = Enum.NormalId.Back
	mist.Color = ColorSequence.new(Color3.fromRGB(96, 8, 10), Color3.fromRGB(58, 6, 8))
	mist.Size = keys({0, 0.2}, {1, 0.85}); mist.Transparency = keys({0, 0.3}, {1, 1})
	local drops = spray("rbxasset://textures/particles/smoke_main.dds", NumberRange.new(0.25, 0.5), NumberRange.new(5, 13), 22, 1)
	drops.Color = ColorSequence.new(Color3.fromRGB(84, 4, 6)); drops.Size = keys({0, 0.07}, {1, 0.03}); drops.Transparency = keys({0, 0}, {0.8, 0.1}, {1, 1})
	drops.Acceleration = V(0, -32, 0)
	local back = drops:Clone(); back.EmissionDirection = Enum.NormalId.Back; back.Speed = NumberRange.new(3, 7); back.SpreadAngle = Vector2.new(38, 38)
	back.Size = keys({0, 0.1}, {1, 0.05}); back.Parent = p
	wounds[i] = {p = p, mist = mist, drops = drops, back = back}
end
function Fx.Blood(pos, dir)
	local w = wounds[nextWound]
	nextWound = nextWound % #wounds + 1
	w.p.CFrame = CFrame.lookAt(pos - dir * 0.12, pos + dir)
	w.mist:Emit(3); w.drops:Emit(4); w.back:Emit(4)
end

-- ===== every frame: after the gun has been drawn =====
RunService:BindToRenderStep("ShotFx", Enum.RenderPriority.Camera.Value + 7, function(dt)
	if flying > 0 then
		for _, s in ipairs(streaks) do
			if not s.on then continue end
			if s.new then s.new = false; continue end -- its first frame is where it was fired
			s.head = math.min(s.far, s.head + SPEED * dt); s.tail += SPEED * dt
			if s.tail >= s.far then s.on = false; s.beam.Enabled = false; flying -= 1; continue end
			s.a.WorldPosition = s.from + s.dir * s.tail; s.b.WorldPosition = s.from + s.dir * s.head
		end
	end
	local now = os.clock()
	for _, f in ipairs(flashes) do
		if not f.on then continue end
		local i = 1 + math.floor((now - f.t0) / 0.0155)
		if i > #LIFE then
			f.on = nil; f.track = nil; f.core.gui.Enabled = false; f.plume.gui.Enabled = false; f.light.Enabled = false
		else
			place(f)
			if i ~= f.on then
				f.on = i
				look(f.core, f.size * f.k * LIFE[i], 0.05 + 0.2 * (i - 1)); look(f.plume, f.size * f.k * LIFE[i] * 0.8, 0.25 + 0.2 * (i - 1))
				f.light.Brightness = 1.5 * LIFE[i]
			end
		end
	end
	for _, pool in pairs(cases) do
		for _, c in ipairs(pool) do
			if not c.on then continue end
			local t = now - c.t0
			if t > 0.8 then c.on = false; c.a.CFrame = CFrame.new(0, -500, 0); c.b.CFrame = c.a.CFrame; continue end
			local at = c.from + c.vel * t + V(0, -40 * t * t, 0)
			c.a.CFrame = CFrame.Angles(c.spin.X * t, c.spin.Y * t, 0) * c.rot * CFrame.Angles(0, 0, c.spin.Z * t) + at
			c.b.CFrame = c.a.CFrame * c.off
		end
	end
end)
task.spawn(function() -- painted before the first shot, then shown once, tiny and faint, so they're loaded
	paintAll()
	for i = 1, Fx.LOOKS do
		local f = flashes[i]
		if pictures[i] and not f.on then f.core.label.ImageContent = pictures[i]; f.core.label.ImageTransparency = 0.98; f.core.gui.Size = UDim2.fromScale(0.02, 0.02); f.core.gui.Enabled = true end
	end
	local till = os.clock() + 2
	while os.clock() < till do
		for i = 1, Fx.LOOKS do if not flashes[i].on then flashes[i].p.CFrame = cam.CFrame * CFrame.new(i * 0.05, -0.6, -4) end end
		task.wait()
	end
	for i = 1, Fx.LOOKS do if not flashes[i].on then flashes[i].core.gui.Enabled = false end end
end)
return Fx

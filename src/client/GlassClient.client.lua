-- Window glass on this player's screen: cracks from the first bullets, then the pane bursting into falling shards.
-- The server (Destruction "glass") keeps the hits in the pane's "Cracks" attribute and says when it breaks
-- (ReplicatedStorage.GlassRemote). Shapes and pictures: Guns/GlassArt.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")
local Art = require(RS:WaitForChild("Guns"):WaitForChild("GlassArt"))
local remote = RS:WaitForChild("GlassRemote")

local GRAVITY = 48     -- studs/s2: a little heavier than life at this scale, so it drops with a snap
local STAY = 8         -- seconds the pieces lie on the floor before they fade
local THICK = 0.05

local function ghost(class)
	local p = Instance.new(class or "Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- ===== cracks =====
-- An overlay is an invisible sheet over the pane with a crack picture on each side. A few are made up front
-- (a brand new picture takes a moment to show) and reused.
local spare, made = {}, 0
local canDraw = true
local function overlay()
	local o = table.remove(spare)
	if o then return o end
	if not canDraw then return nil end
	local ok, res = pcall(function()
		local p = ghost(); p.Name = "GlassCrack"; p.Transparency = 1
		local imgs = {}
		for i, face in ipairs({Enum.NormalId.Front, Enum.NormalId.Back}) do
			imgs[i] = AssetService:CreateEditableImage({Size = Vector2.new(Art.W, Art.H)})
			local d = Instance.new("Decal"); d.Face = face; d.ColorMapContent = Content.fromObject(imgs[i]); d.Parent = p
		end
		return {part = p, imgs = imgs}
	end)
	if not ok then canDraw = false; warn("GlassClient: plain cracks instead: " .. tostring(res)); return nil end
	made += 1
	return res
end

local panes = {} -- glass part -> {mine = {hits not confirmed yet}, o = overlay, lines = plain cracks}
local function serverHits(glass)
	local hits = {}
	for x, y, s in string.gmatch(glass:GetAttribute("Cracks") or "", "([^,;]+),([^,;]+),([^,;]+)") do
		table.insert(hits, {tonumber(x), tonumber(y), tonumber(s)})
	end
	return hits
end
local function clear(glass)
	local st = panes[glass]
	if not st then return end
	panes[glass] = nil
	if st.o then st.o.part.Parent = nil; table.insert(spare, st.o) end
	if st.lines then st.lines:Destroy() end
end
local function pane(glass)
	local st = panes[glass]
	if not st then
		st = {mine = {}}; panes[glass] = st
		local gone
		gone = glass.AncestryChanged:Connect(function()
			if not glass:IsDescendantOf(workspace) then gone:Disconnect(); clear(glass) end
		end)
	end
	return st
end
local function redraw(glass)
	local st = pane(glass)
	local hits, known = serverHits(glass), {}
	for _, h in ipairs(hits) do known[h[3]] = true end
	for i = #st.mine, 1, -1 do
		if known[st.mine[i][3]] or os.clock() - st.mine[i].t > 0.8 then table.remove(st.mine, i) end
	end
	for _, h in ipairs(st.mine) do table.insert(hits, h) end
	local w, h = glass.Size.X, glass.Size.Y
	st.o = st.o or overlay()
	if st.o then
		local p = st.o.part
		-- draw only what's new, unless a hit already drawn turned out not to count
		local wanted = {}
		for _, hit in ipairs(hits) do wanted[hit[3]] = true end
		for seed in pairs(st.drawn or {}) do if not wanted[seed] then st.sheet = nil end end
		if not st.sheet then st.sheet = Art.sheet(w, h); st.drawn = {} end
		local new = st.sheet.hits == 0
		for _, hit in ipairs(hits) do
			if not st.drawn[hit[3]] then st.drawn[hit[3]] = true; Art.add(st.sheet, hit); new = true end
		end
		if new then
			local all = Vector2.new(Art.W, Art.H)
			st.o.imgs[1]:WritePixelsBuffer(Vector2.zero, all, st.sheet.buf)
			if not st.turning then -- the other side a frame later, to spread the work
				st.turning = true
				task.defer(function()
					task.wait()
					st.turning = nil
					if panes[glass] == st then st.o.imgs[2]:WritePixelsBuffer(Vector2.zero, all, Art.mirror(st.sheet.buf)) end
				end)
			end
		end
		p.Size = Vector3.new(w, h, glass.Size.Z + 0.02); p.CFrame = glass.CFrame
		p.Parent = workspace
	else -- no pictures on this device: thin strips
		if st.lines then st.lines:Destroy() end
		st.lines = Instance.new("Folder"); st.lines.Name = "GlassCrack"
		for _, s in ipairs(Art.cracks(w, h, hits)) do
			local a, b = Vector3.new(s[1], s[2], 0), Vector3.new(s[3], s[4], 0)
			if (b - a).Magnitude > 0.02 then
				local l = ghost(); l.Color = Color3.fromRGB(232, 243, 246); l.Material = Enum.Material.SmoothPlastic; l.Transparency = 0.3
				l.Size = Vector3.new(0.012, glass.Size.Z + 0.02, (b - a).Magnitude)
				l.CFrame = glass.CFrame * CFrame.lookAt((a + b) / 2, b, Vector3.zAxis); l.Parent = st.lines
			end
		end
		st.lines.Parent = workspace
	end
end

-- my own shot: crack it at once, the server's copy (same seed) then takes over
_G.GlassHit = function(glass, pos, seed)
	local l = glass.CFrame:PointToObjectSpace(pos)
	table.insert(pane(glass).mine, {l.X, l.Y, seed, t = os.clock()})
	redraw(glass)
	task.delay(0.9, function() if panes[glass] and #panes[glass].mine > 0 then redraw(glass) end end)
end

local function watch(p)
	if not p:IsA("BasePart") or not p:GetAttribute("Glass") then return end
	p:GetAttributeChangedSignal("Cracks"):Connect(function() redraw(p) end)
	if p:GetAttribute("Cracks") then redraw(p) end
end
workspace.DescendantAdded:Connect(watch)
for _, p in ipairs(workspace:GetDescendants()) do watch(p) end

-- ===== shards =====
-- a triangle (pane coordinates) as two thin wedges: {{size, cframe}, ...}
local function wedges(a, b, c)
	local ab, ac, bc = b - a, c - a, c - b
	local x, y, z = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if x > y and x > z then c, a = a, c elseif y > z and y > x then a, b = b, a end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-4 then return {} end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	return {
		{Vector3.new(THICK, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back)},
		{Vector3.new(THICK, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back)},
	}
end
local function wedgeParts(list, look, clear, parent, cf)
	local parts, offs = {}, {}
	for _, w in ipairs(list) do
		if w[1].Y > 0.012 and w[1].Z > 0.012 then
			local p = ghost("WedgePart"); p.Name = "GlassShard"
			p.Size = w[1]; p.CFrame = cf * w[2]
			p.Color = look; p.Material = Enum.Material.SmoothPlastic; p.Transparency = clear; p.Reflectance = 0.04
			p.Parent = parent
			table.insert(parts, p); table.insert(offs, w[2])
		end
	end
	return parts, offs
end

local flying = {}
local conn
local function step(dt)
	dt = math.min(dt, 0.05)
	local parts, cfs = {}, {}
	for i = #flying, 1, -1 do
		local s = flying[i]
		s.wait -= dt
		if s.wait <= 0 then
			s.v -= Vector3.new(0, GRAVITY * dt, 0)
			s.pos += s.v * dt
			s.rot = CFrame.fromAxisAngle(s.axis, s.spin * dt) * s.rot
			s.life -= dt
			if s.pos.Y <= s.floor or s.life <= 0 then
				table.remove(flying, i)
				if s.life <= 0 then
					for _, p in ipairs(s.parts) do p:Destroy() end
				else
					-- it lands flat; a big piece breaks apart where it hits
					local flat = CFrame.new(s.pos.X, s.floor + 0.02 + math.random() * 0.02, s.pos.Z) * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.Angles(math.pi / 2, 0, 0)
					local spread = s.area > 0.12 and 0.7 or 0.15
					for k, p in ipairs(s.parts) do
						local o = s.offs[k]
						p.CFrame = flat * CFrame.new(o.X * spread * math.random(), o.Y * spread * math.random(), 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * spread * 1.5) * o
					end
				end
			else
				local cf = CFrame.new(s.pos) * s.rot
				for k, p in ipairs(s.parts) do table.insert(parts, p); table.insert(cfs, cf * s.offs[k]) end
			end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	if #flying == 0 then conn:Disconnect(); conn = nil end
end

local function glitter(cf, size, push, n)
	local a = ghost(); a.Name = "GlassShard"; a.Transparency = 1; a.Size = size; a.CFrame = cf
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(225, 240, 245)); pe.LightEmission = 0.35
	pe.Size = NumberSequence.new(0.07, 0.03); pe.Transparency = NumberSequence.new(0.15, 0.7)
	pe.Lifetime = NumberRange.new(0.35, 0.8); pe.Speed = NumberRange.new(0.5, 3); pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = push * 6 - Vector3.new(0, GRAVITY * 0.7, 0); pe.Rotation = NumberRange.new(0, 360); pe.Enabled = false
	pe.Parent = a; a.Parent = workspace
	pe:Emit(n)
	task.delay(1.2, a.Destroy, a)
end

-- b: {parent, cf, size, color, x, y, dir, power, seed}
local function shatter(b)
	local w, h = b.size.X, b.size.Y
	local rng = Random.new(b.seed)
	local look = b.color:Lerp(Color3.fromRGB(214, 228, 226), 0.8)
	local folder = Instance.new("Folder"); folder.Name = "GlassShards"; folder.Parent = workspace
	local push = b.dir.Magnitude > 0.1 and b.dir.Unit or b.cf.LookVector
	local n = b.cf.LookVector
	if n:Dot(push) < 0 then n = -n end -- the side it's knocked towards
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude; ray.RespectCanCollide = true
	local people = {}
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do if p.Character then table.insert(people, p.Character) end end
	ray.FilterDescendantsInstances = people
	for _, s in ipairs(Art.shards(w, h, b.x, b.y, b.seed)) do
		local list = {}
		for k = 2, #s.pts - 1 do
			local function v(p) return Vector3.new(p[1], p[2], 0) end
			for _, wd in ipairs(wedges(v(s.pts[1]), v(s.pts[k]), v(s.pts[k + 1]))) do table.insert(list, wd) end
		end
		local cf = b.cf * CFrame.new(s.x, s.y, 0)
		local parts, offs = wedgeParts(list, look, rng:NextNumber(0.35, 0.6), folder, cf)
		if #parts > 0 then
			local out = Vector3.new(s.x - b.x, s.y - b.y, 0)
			local dist = out.Magnitude
			local near = math.exp(-dist * 1.1) -- the hit throws what's close; the rest loses its hold and drops
			local side = rng:NextNumber() < 0.2 and -0.6 or 1 -- some always comes back at you
			local vel = n * side * (rng:NextNumber(1.2, 3.2) + near * b.power * rng:NextNumber(0.5, 1.1))
				+ b.cf:VectorToWorldSpace(dist > 0.01 and out.Unit or Vector3.zero) * (near * b.power * 0.35 + rng:NextNumber(0, 0.8))
			-- barricade slats still in the way: it bounces off them and drops on its own side
			local flat = Vector3.new(vel.X, 0, vel.Z)
			local wall = workspace:Raycast(cf.Position, flat.Unit * (flat.Magnitude * 0.45 + 0.6), ray)
			if wall and wall.Instance:GetAttribute("BarricadePlank") then vel -= flat * 1.35 end
			-- where it will come down
			local floor, at = cf.Position.Y - 60, cf.Position
			local fall = 0.45
			for _ = 1, 2 do
				local hit = workspace:Raycast(cf.Position + Vector3.new(vel.X, 0, vel.Z) * fall, Vector3.new(0, -60, 0), ray)
				if hit then
					floor = hit.Position.Y
					fall = math.sqrt(2 * math.max(0.1, at.Y - floor) / GRAVITY)
				end
			end
			table.insert(flying, {parts = parts, offs = offs, area = s.area, pos = cf.Position, rot = cf.Rotation, v = vel, floor = floor, life = 2.5,
				axis = rng:NextUnitVector(), spin = rng:NextNumber(1, 4) + near * rng:NextNumber(4, 14),
				wait = dist < 0.7 and 0 or math.min(0.3, dist * 0.05) + rng:NextNumber(0, 0.1)})
		end
	end
	-- jagged bits left in the frame, gone when the map is rebuilt
	local home = b.parent and b.parent:IsDescendantOf(workspace) and b.parent or folder
	for _, t in ipairs(Art.stubs(w, h, b.seed)) do
		wedgeParts(wedges(Vector3.new(t[1][1], t[1][2], 0), Vector3.new(t[2][1], t[2][2], 0), Vector3.new(t[3][1], t[3][2], 0)), look, 0.4, home, b.cf)
	end
	glitter(b.cf * CFrame.new(math.clamp(b.x, -w / 2 + 0.5, w / 2 - 0.5), math.clamp(b.y, -h / 2 + 0.5, h / 2 - 0.5), 0), Vector3.new(1, 1, 0.1), n, 45)
	glitter(b.cf, Vector3.new(w, h, 0.1), n, 35)
	if not conn then conn = RunService.Heartbeat:Connect(step) end
	task.delay(STAY, function()
		for k = 1, 10 do
			for _, p in ipairs(folder:GetChildren()) do p.Transparency += (1 - p.Transparency) / (11 - k) end
			task.wait(0.1)
		end
		folder:Destroy()
	end)
end
remote.OnClientEvent:Connect(shatter)

-- get three overlays ready, shown tiny in front of the camera for a moment so their pictures are loaded
task.spawn(function()
	local warm = {}
	for i = 1, 3 do local o = overlay(); if o then warm[i] = o; o.part.Size = Vector3.new(0.02, 0.02, 0.02); o.part.Parent = workspace end; task.wait() end
	local till = os.clock() + 4
	while os.clock() < till do
		for i, o in ipairs(warm) do o.part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(i * 0.1, -1.1, -6) end
		task.wait()
	end
	for _, o in ipairs(warm) do o.part.Parent = nil; table.insert(spare, o) end
end)

-- The map's looks on this player's screen. A map like Umbra carries a script of its own (MeshProps) that builds its models, wall
-- skins and lighting on each client once all of the map has arrived.
-- Tells the server when it's done (MechRemotes.Lobby "MapReady"), so a match waits for slower computers, and shows how far it is.
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local plr = game:GetService("Players").LocalPlayer
local remote = RS:WaitForChild("MechRemotes"):WaitForChild("Lobby")
local WAIT = 45 -- seconds for the parts to arrive; after that it's dressed with what is there

local FIELDS = {"Ambient", "OutdoorAmbient", "Brightness", "ClockTime", "ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
	"ExposureCompensation", "FogColor", "FogEnd", "FogStart", "GeographicLatitude", "GlobalShadows", "ShadowSoftness"}
local function own(c) return c.Name ~= "FlashBlur" end -- GrenadeClient's: it holds on to it, so it's never swapped
local function snapshot() -- {fields, children}: the lighting as it is now
	local s = {fields = {}, children = {}}
	for _, f in ipairs(FIELDS) do pcall(function() s.fields[f] = Lighting[f] end) end
	for _, c in ipairs(Lighting:GetChildren()) do if own(c) then table.insert(s.children, c:Clone()) end end
	return s
end
local function show(s)
	for f, v in pairs(s.fields) do pcall(function() Lighting[f] = v end) end
	for _, c in ipairs(Lighting:GetChildren()) do if own(c) then c:Destroy() end end
	for _, c in ipairs(s.children) do c:Clone().Parent = Lighting end
end
local sight, sightOf -- which lamps this player can see (LampSight), and the scene it's for
-- the map built last: {scene, look = its lighting, done}. A map that goes and comes back quickly can still be the same scene, its
-- models in place: then only the lighting has to go on again
local built
local current -- the one standing now

local lowShadows = false -- at the lowest graphics settings Roblox draws no lamp shadows: light goes through walls, so no lamp may go off
-- Keep gameplay effects (flash, smoke, camera filters) independent of quality.
local authored = setmetatable({}, {__mode="k"})
local detailShadows = setmetatable({}, {__mode="k"})
local lastScene, lastQuality
local lamps={}
local shadowSources=setmetatable({}, {__mode="k"})
local nextLampCheck=0
local function updateLampShadows()
	if not lastQuality then return end
	local eye=workspace.CurrentCamera.CFrame.Position
	local range=lastQuality==1 and 0 or 42
	for _,lamp in lamps do
		local p=lamp.Parent
		if p then
			local at=p:IsA("Attachment") and p.WorldPosition or p.Position
			local shadows=lastQuality==3 or (at-eye).Magnitude<range
			if lamp.Shadows~=shadows then lamp.Shadows=shadows end
		end
	end
end
local function readQuality()
	local quality = plr:GetAttribute("Graphics") or 3
	if lastScene ~= sightOf or lastQuality ~= quality then
		if lastScene~=sightOf then
			table.clear(lamps)
			if sightOf then
				for _,d in sightOf:GetDescendants() do
					if d:IsA("Light") and (d.Shadows or shadowSources[d]) and d.Parent and (d.Parent:IsA("BasePart") or d.Parent:IsA("Attachment")) then
						shadowSources[d]=true
						table.insert(lamps,d)
					end
				end
			end
		end
		lastScene, lastQuality = sightOf, quality
		updateLampShadows()
		if sightOf then
			for _, part in ipairs(sightOf:GetDescendants()) do
				if part:IsA("BasePart") and not part.CanCollide then
					local tier=part:GetAttribute("DetailTier")
					if tier then part.LocalTransparencyModifier=quality<tier and 1 or 0 end
					if detailShadows[part] == nil then detailShadows[part] = part.CastShadow end
					part.CastShadow = quality == 3 and detailShadows[part]
				end
			end
		end
	end
	for _, effect in ipairs(Lighting:GetChildren()) do
		if effect:IsA("BloomEffect") or effect:IsA("SunRaysEffect") or effect:IsA("DepthOfFieldEffect") then
			if authored[effect] == nil then authored[effect] = effect.Enabled end
			effect.Enabled = authored[effect] and (quality == 3 or quality == 2 and effect:IsA("BloomEffect"))
		end
	end
	local ok, level = pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value end)
	lowShadows = ok and level >= 1 and level <= 4 -- 0 is automatic
end
local function startSight(scene)
	if sightOf == scene then return end
	sight, sightOf = nil, scene
	local ok, err = pcall(function()
		local guns = RS:WaitForChild("Guns", 5)
		sight = require(guns:WaitForChild("LampSight", 5)).new(scene, require(guns:WaitForChild("UmbraLamps", 5)))
	end)
	if not ok then warn("MapLook: every lamp stays on: " .. tostring(err)) end
end
local holdLamps = false -- while the cost is being measured
RunService:BindToRenderStep("LampSight", Enum.RenderPriority.Last.Value + 2, function()
	if lastQuality==2 and os.clock()>=nextLampCheck then
		nextLampCheck=os.clock()+.5
		updateLampShadows()
	end
	if not sight or holdLamps then return end
	if not sightOf:IsDescendantOf(workspace) then return end
	if lowShadows and lastQuality==3 then
		if sight.lit < sight.count then sight.off() end
	else
		sight.look(workspace.CurrentCamera.CFrame.Position, os.clock())
	end
end)
plr:GetAttributeChangedSignal("Graphics"):Connect(readQuality)
task.spawn(function() while true do readQuality(); task.wait(2) end end)

local run = 0
local function dress()
	run += 1
	local mine = run
	local name = workspace:GetAttribute("Map")
	if not name then return end
	current = nil
	local scene = workspace:FindFirstChild("UmbraObservatory")
	local t0 = os.clock()
	while run == mine do -- all of it here?
		scene = scene and scene.Parent == workspace and scene or workspace:FindFirstChild("UmbraObservatory")
		local pieces = scene and scene:GetAttribute("Pieces")
		if pieces then
			local have = #scene:GetDescendants()
			plr:SetAttribute("MapLoad", math.clamp(have / pieces, 0, 1) * 0.7)
			if have >= pieces then break end
		end
		if os.clock() - t0 > WAIT then break end
		task.wait(0.25)
	end
	if run ~= mine then return end
	local look = scene and scene:FindFirstChild("MeshProps")
	local b = scene and built and built.scene == scene and built or nil
	if b then
		show(b.look)
	elseif look then
		local ok, make = pcall(require, look)
		if run ~= mine then return end
		local grade = Lighting:FindFirstChild("Grade") or Instance.new("ColorCorrectionEffect") -- MeshProps sets the numbers
		grade.Name = "Grade"; grade.Parent = Lighting
		for _, c in ipairs(Lighting:GetChildren()) do if c:IsA("SunRaysEffect") or c:IsA("DepthOfFieldEffect") then c.Enabled = false end end
		plr:SetAttribute("MapLoad", 0.8)
		b = {scene = scene}; built = b
		task.spawn(require(script.Parent:WaitForChild("UmbraLandscape")), scene)
		task.spawn(function() -- sets the lighting first, then builds for 15 to 25 seconds
			local err = make
			if ok then ok, err = pcall(make) end
			if not ok then warn("MapLook: the map stays plain: " .. tostring(err)) end
			b.done = true
		end)
		b.look = snapshot()
	else
		warn("MapLook: " .. name .. " came without its models and lighting")
	end
	current = b
	if scene then startSight(scene) end
	while b and not b.done and run == mine do task.wait(0.1) end
	if run ~= mine then return end
	lastScene = nil
	readQuality()
	plr:SetAttribute("MapLoad", nil)
	remote:FireServer("MapReady", name)
end
workspace:GetAttributeChangedSignal("Map"):Connect(function() task.spawn(dress) end)
task.spawn(dress)
-- the map's lighting stays on for as long as the map does, whatever else touches it
task.spawn(function()
	while true do
		task.wait(1)
		local look = current and current.look
		if look and (math.abs(Lighting.ClockTime - look.fields.ClockTime) > 0.01 or not Lighting:FindFirstChild("Grade")) then
			warn("MapLook: something changed the map's lighting (ClockTime " .. Lighting.ClockTime .. "); putting it back")
			show(look)
		end
	end
end)

-- Does it run evenly? In Studio press F8 while playing (or set the attribute FrameReport on workspace to a number of seconds) and
-- keep moving: the Output then says how long the frames took, and how evenly the body, the view and other bodies moved. An average
-- of 60 FPS can hide a stutter every second, and even frames can still show a view that shakes.
local measuring = false
local function uneven(track) -- how far each frame's place is from the middle of its neighbours', in hundredths of a stud
	local sum, top, n, at = 0, 0, 0, nil
	for i = 2, #track - 1 do
		local a, b, c = track[i - 1], track[i], track[i + 1]
		local off = (b - a:Lerp(c, 0.5)) * 100
		local d = off.Magnitude
		sum += d; n += 1
		if d > top then top, at = d, i end
	end
	return n > 0 and sum / n or 0, top, at
end
local function measure(secs)
	if measuring then return end
	measuring = true
	local ms, times, tracks = {}, {}, {}
	local function put(name, v) tracks[name] = tracks[name] or {}; table.insert(tracks[name], v) end
	local t = 0
	RunService:BindToRenderStep("FrameReport", Enum.RenderPriority.Last.Value + 5, function(dt)
		t += dt
		table.insert(ms, dt * 1000); table.insert(times, t)
		local cam = workspace.CurrentCamera.CFrame
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		local at = root and root.Position or Vector3.zero
		put("body, along the ground", at * Vector3.new(1, 0, 1)); put("body, up and down", at * Vector3.yAxis)
		put("view, along the ground", cam.Position * Vector3.new(1, 0, 1)); put("view, up and down", cam.Position * Vector3.yAxis)
		put("view against the body", cam.Position - at)
		put("where you look", cam.LookVector * 10)
		for _, m in ipairs(game:GetService("CollectionService"):GetTagged("MatchBot")) do
			local r = m:IsDescendantOf(workspace) and m:FindFirstChild("HumanoidRootPart")
			local drawn = r and _G.OperatorAt and _G.OperatorAt(m)
			if r then put("bot " .. m.Name, r.Position) end
			if drawn then put("bot " .. m.Name .. " as drawn", drawn) end
		end
	end)
	task.wait(secs)
	RunService:UnbindFromRenderStep("FrameReport")
	measuring = false
	local sorted, long = table.clone(ms), 0
	table.sort(sorted)
	for _, v in ipairs(ms) do if v > 25 then long += 1 end end
	print(string.format("[even] %d frames in %.1f s: middle %.1f ms, slowest 1 in 100 %.1f, slowest %.1f, over 25 ms: %d",
		#ms, t, sorted[#sorted // 2 + 1], sorted[math.max(1, math.ceil(#sorted * 0.99))], sorted[#sorted], long))
	for name, track in pairs(tracks) do
		if #track == #times then
			local mean, top, at = uneven(track)
			local far = (track[#track] - track[1]).Magnitude
			if top > 0.05 then
				local steps = {}
				for i = math.max(2, at - 6), math.min(#track, at + 6) do table.insert(steps, string.format("%.0f", (track[i] - track[i - 1]).Magnitude * 100)) end
				print(string.format("[even] %s: went %.1f studs, off by %.2f on average and %.1f at worst (hundredths); steps there %s", name, far, mean, top, table.concat(steps, " ")))
			end
		end
	end
end
workspace:GetAttributeChangedSignal("FrameReport"):Connect(function()
	local secs = tonumber(workspace:GetAttribute("FrameReport"))
	if secs and secs > 0 then measure(secs) end
end)
-- What does the picture cost? In Studio press F7 in a round and stand still: it draws a few seconds without each thing in turn, puts
-- everything back and says in the Output how long a frame took each time. "as it is" comes twice, to show how steady the numbers are.
local function cost()
	local scene = sightOf
	if measuring or not scene or not scene:IsDescendantOf(workspace) then return end
	measuring = true
	local function frame() -- the middle frame, in ms
		task.wait(1)
		local ms, t = {}, 0
		while t < 2 do local dt = RunService.RenderStepped:Wait(); t += dt; table.insert(ms, dt * 1000) end
		table.sort(ms)
		return ms[#ms // 2 + 1]
	end
	local function report(name, count)
		local ms = frame()
		print(string.format("[cost] %-34s %5.2f ms, %4.0f FPS (%d things)", name, ms, 1000 / ms, count))
	end
	local function without(name, list, field, value)
		local old = {}
		for _, d in ipairs(list) do old[d] = d[field]; d[field] = value end
		report(name, #list)
		for d, v in pairs(old) do d[field] = v end
	end
	local function pick(from, test)
		local out = {}
		for _, d in ipairs(from and from:GetDescendants() or {}) do if test(d) then table.insert(out, d) end end
		return out
	end
	local at = workspace.CurrentCamera.CFrame.Position
	local function away(l) local p = l.Parent; return ((p:IsA("Attachment") and p.WorldPosition or p.Position) - at).Magnitude end
	print(string.format("[cost] from %.0f, %.0f, %.0f: %d of %d lamps on", at.X, at.Y, at.Z, sight and sight.lit or 0, sight and sight.count or 0))
	without("as it is", {}, "", nil)
	holdLamps = true
	local lamps = pick(scene, function(d) return d:IsA("Light") and d.Shadows and d.Enabled end) -- nearest first
	table.sort(lamps, function(x, y) return away(x) < away(y) end)
	local function some(test) local out = {}; for i, l in ipairs(lamps) do if test(i, l) then table.insert(out, l) end end return out end
	-- anything that moves near a lamp has its shadows drawn again: who's to blame?
	local tracks = {}
	local function still(others, gun, body)
		_G.HoldBodies = others or nil; _G.HoldGun = gun or nil -- (OperatorClient, GunClient)
		for t in pairs(tracks) do t:AdjustSpeed(1) end
		table.clear(tracks)
		local char = plr.Character
		local animator = body and char and char:FindFirstChildWhichIsA("Animator", true)
		for _, t in ipairs(animator and animator:GetPlayingAnimationTracks() or {}) do t:AdjustSpeed(0); tracks[t] = true end
	end
	still(true); report("others held still", 0)
	still(false, true); report("your gun held still", 0)
	still(false, false, true); report("your own body held still", 0)
	still(true, true, true); report("everything held still", 0)
	without("everything still, no lamp shadows", lamps, "Shadows", false)
	still()
	without("no lamp shadows", lamps, "Shadows", false)
	for _, n in ipairs({1, 2, 4}) do without("only the nearest " .. n .. " cast shadows", some(function(i) return i > n end), "Shadows", false) end
	still(true, true, true)
	without("still, only the nearest 8", some(function(i) return i > 8 end), "Shadows", false)
	still()
	without("no shadows from wall lamps", some(function(_, l) return l:IsA("PointLight") end), "Shadows", false)
	without("no models", pick(scene:FindFirstChild("BlenderProps"), function(d) return d:IsA("BasePart") and d.LocalTransparencyModifier < 1 end), "LocalTransparencyModifier", 1)
	holdLamps = false
	without("as it is", {}, "", nil)
	measuring = false
end
if RunService:IsStudio() then
	game:GetService("UserInputService").InputBegan:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.F8 then measure(8) elseif i.KeyCode == Enum.KeyCode.F7 then cost() end
	end)
end

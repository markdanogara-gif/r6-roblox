-- The map's looks on this player's screen. A map like Umbra carries a script of its own (MeshProps) that builds its models, wall
-- skins and lighting on each client once all of the map has arrived. When the map goes away the lighting it changed goes back.
-- Tells the server when it's done (MechRemotes.Lobby "MapReady"), so a match waits for slower computers, and shows how far it is.
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local plr = game:GetService("Players").LocalPlayer
local remote = RS:WaitForChild("MechRemotes"):WaitForChild("Lobby")
local WAIT = 45 -- seconds for the parts to arrive; after that it's dressed with what is there

local FIELDS = {"Ambient", "OutdoorAmbient", "Brightness", "ClockTime", "ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
	"ExposureCompensation", "FogColor", "FogEnd", "FogStart", "GeographicLatitude", "GlobalShadows", "ShadowSoftness"}
local before -- {fields, children}: the lighting as the place has it
local function keep()
	if before then return end
	before = {fields = {}, children = {}}
	for _, f in ipairs(FIELDS) do pcall(function() before.fields[f] = Lighting[f] end) end
	for _, c in ipairs(Lighting:GetChildren()) do table.insert(before.children, c:Clone()) end
end
local function putBack()
	if not before then return end
	for f, v in pairs(before.fields) do pcall(function() Lighting[f] = v end) end
	Lighting:ClearAllChildren()
	for _, c in ipairs(before.children) do c.Parent = Lighting end
	before = nil
end

local run = 0
local function dress()
	run += 1
	local mine = run
	local name = workspace:GetAttribute("Map")
	if not name then return end
	if name == "House" then putBack(); plr:SetAttribute("MapLoad", nil); remote:FireServer("MapReady", name); return end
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
	if look and not scene:FindFirstChild("BlenderProps") then
		keep()
		local grade = Lighting:FindFirstChild("Grade") or Instance.new("ColorCorrectionEffect") -- MeshProps sets the numbers
		grade.Name = "Grade"; grade.Parent = Lighting
		for _, c in ipairs(Lighting:GetChildren()) do if c:IsA("SunRaysEffect") or c:IsA("DepthOfFieldEffect") then c.Enabled = false end end
		plr:SetAttribute("MapLoad", 0.8)
		local ok, err = pcall(function() require(look)() end)
		if not ok then warn("MapLook: the map stays plain: " .. tostring(err)) end
	end
	if run ~= mine then if workspace:GetAttribute("Map") == "House" then putBack() end return end
	plr:SetAttribute("MapLoad", nil)
	remote:FireServer("MapReady", name)
end
workspace:GetAttributeChangedSignal("Map"):Connect(function() task.spawn(dress) end)
task.spawn(dress)

-- Does it run evenly? In Studio press F8 while playing (or set the attribute FrameReport on workspace to a number of seconds) and
-- keep moving: the Output then says how long the frames took, and how evenly the body, the view and other bodies moved. An average
-- of 60 FPS can hide a stutter every second, and even frames can still show a view that shakes.
local RunService = game:GetService("RunService")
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
if RunService:IsStudio() then
	game:GetService("UserInputService").InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.F8 then measure(8) end end)
end

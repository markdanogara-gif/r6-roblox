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

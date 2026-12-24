-- The rope you see on someone rappelling, and what they smash swinging in. The player moves themselves (RappelClient).
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local D = require(script.Parent:WaitForChild("Destruction"))
local remotes = RS:WaitForChild("MechRemotes")
local remote = Instance.new("RemoteEvent"); remote.Name = "Rappel"; remote.Parent = remotes

local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local ropes = {} -- player -> {anchor, waist, point, n, top, root}
local function legs(char, on) -- hips bent so the feet are on the wall, for everyone watching
	for side, deg in pairs({Left = 44, Right = 34}) do
		local leg = char and char:FindFirstChild(side .. "UpperLeg")
		local j, prop = leg and leg:FindFirstChild(side .. "Hip"), "C0"
		if j and j:IsA("AnimationConstraint") then j, prop = j.Attachment0, "CFrame" end
		if j then
			local base = j:GetAttribute("BaseHipCF") or j[prop]
			j:SetAttribute("BaseHipCF", base)
			j[prop] = on and base * CFrame.Angles(math.rad(deg), 0, 0) or base
		end
	end
end
local function stop(plr)
	local r = ropes[plr]
	if r then ropes[plr] = nil; r.anchor:Destroy(); r.waist:Destroy(); legs(r.root.Parent, false) end
end
local function rootOf(plr)
	local c = plr.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and c:FindFirstChild("HumanoidRootPart") or nil
end
remote.OnServerEvent:Connect(function(plr, what, a, b, c)
	local root = rootOf(plr)
	if what == "Stop" or not root then stop(plr); return end
	if what == "Start" then
		if plr:GetAttribute("TestSide") ~= "Attack" or typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" or type(c) ~= "number" then return end
		if MS:GetAttribute("Mode") == "Match" or plr:GetAttribute("InMenu") then return end
		b = Vector3.new(b.X, 0, b.Z)
		if not ((a - root.Position).Magnitude < 16 and b.Magnitude > 0.5 and c > a.Y - 1 and c < a.Y + 80) then return end -- (NaN fails too)
		b = b.Unit
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true; rp.FilterDescendantsInstances = {plr.Character}
		if not workspace:Raycast(a + b, b * -2, rp) then return end -- no wall there
		if ropes[plr] and os.clock() - ropes[plr].at < 0.3 then return end
		stop(plr)
		local hook = Instance.new("Part"); hook.Name = "RopeHook"; hook.Anchored = true; hook.CanCollide = false; hook.CanQuery = false; hook.CanTouch = false
		hook.Size = Vector3.new(0.35, 0.16, 1.2); hook.Color = Color3.fromRGB(60, 63, 66); hook.Material = Enum.Material.Metal
		local at = Instance.new("Attachment"); at.Position = Vector3.new(0, 0, -0.6); at.Parent = hook
		local waist = Instance.new("Attachment"); waist.Name = "RopeWaist"; waist.Position = Vector3.new(0, -0.5, -0.6); waist.Parent = root
		local rope = Instance.new("Beam"); rope.Attachment0 = at; rope.Attachment1 = waist; rope.Width0 = 0.06; rope.Width1 = 0.06; rope.FaceCamera = true; rope.Segments = 1
		rope.Color = ColorSequence.new(Color3.fromRGB(38, 40, 44)); rope.Transparency = NumberSequence.new(0); rope.LightInfluence = 1; rope.Parent = hook
		hook.Parent = workspace
		ropes[plr] = {anchor = hook, waist = waist, point = a, n = b, top = c, root = root, at = os.clock()}
		legs(plr.Character, true)
	elseif what == "Break" and ropes[plr] and typeof(a) == "Instance" and a:IsA("BasePart") and a:IsDescendantOf(workspace) then
		if (a.Position - root.Position).Magnitude > 12 then return end
		local dir = typeof(b) == "Vector3" and b.Magnitude > 0.1 and b.Unit or root.CFrame.LookVector
		if a:GetAttribute("Glass") then D.Damage(a, a.Position, "melee", dir)
		elseif a.CollisionGroup == D.SLAT_GROUP then D.HurtPlank(a, math.huge, dir) end
	end
end)
RunService.Heartbeat:Connect(function()
	for plr, r in pairs(ropes) do
		if not r.root.Parent or not rootOf(plr) then stop(plr)
		else -- the hook slides along the top as they move sideways
			local side = r.n:Cross(Vector3.yAxis)
			local p = r.point + side * (r.root.Position - r.point):Dot(side)
			local at = Vector3.new(p.X, r.top + 0.08, p.Z) - r.n * 0.35 -- lies over the roof's edge, the rope leaves its outer end
			r.anchor.CFrame = CFrame.lookAt(at, at + r.n)
		end
	end
end)
Players.PlayerRemoving:Connect(stop)

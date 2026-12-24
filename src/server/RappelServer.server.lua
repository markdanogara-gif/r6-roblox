-- The rope you see on someone rappelling, and what they smash swinging in. The player moves themselves (RappelClient).
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local D = require(script.Parent:WaitForChild("Destruction"))
local remotes = RS:WaitForChild("MechRemotes")
local remote = Instance.new("RemoteEvent"); remote.Name = "Rappel"; remote.Parent = remotes

local ropes = {} -- player -> {anchor, point, n, top, root}
local function stop(plr)
	local r = ropes[plr]
	if r then ropes[plr] = nil; r.anchor:Destroy(); r.waist:Destroy() end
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
		if (a - root.Position).Magnitude > 60 or b.Magnitude < 0.5 or c ~= c then return end
		stop(plr)
		local hook = Instance.new("Part"); hook.Name = "RopeHook"; hook.Anchored = true; hook.CanCollide = false; hook.CanQuery = false; hook.CanTouch = false
		hook.Size = Vector3.new(0.35, 0.16, 0.5); hook.Color = Color3.fromRGB(60, 63, 66); hook.Material = Enum.Material.Metal
		local at = Instance.new("Attachment"); at.Parent = hook
		local waist = Instance.new("Attachment"); waist.Name = "RopeWaist"; waist.Position = Vector3.new(0, -0.5, -0.6); waist.Parent = root
		local rope = Instance.new("Beam"); rope.Attachment0 = at; rope.Attachment1 = waist; rope.Width0 = 0.1; rope.Width1 = 0.1; rope.FaceCamera = true; rope.Segments = 1
		rope.Color = ColorSequence.new(Color3.fromRGB(38, 40, 44)); rope.Transparency = NumberSequence.new(0); rope.LightInfluence = 1; rope.Parent = hook
		hook.Parent = workspace
		ropes[plr] = {anchor = hook, waist = waist, point = a, n = b.Unit, top = c, root = root}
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
			local at = Vector3.new(p.X, r.top + 0.08, p.Z) - r.n * 0.1
			r.anchor.CFrame = CFrame.lookAt(at, at + r.n)
		end
	end
end)
Players.PlayerRemoving:Connect(stop)

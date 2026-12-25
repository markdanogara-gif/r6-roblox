-- Draws an operator (Guns/Operator) over every other player, match bot and target, and hides the blocks or avatar underneath.
-- Only looks: what bullets hit is still the character on the server. Attackers and defenders look different.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Operator = require(Guns:WaitForChild("Operator"))
local Skin = require(Guns:WaitForChild("Skin"))
local plr = Players.LocalPlayer
local folder = Instance.new("Folder"); folder.Name = "Operators"; folder.Parent = workspace
local FAR = 260 -- studs: further away they aren't moved
local actors = {} -- character -> {o, root, hum, phase, ...}
local LOOK = {Attack = "Attacker", Defense = "Defender"}

for _, name in ipairs({"Hands", "Ridgeback", "Attacker", "Defender", "Hornet"}) do Skin.Get(name) end -- in this order, in the background

local function lookOf(char)
	local p = Players:GetPlayerFromCharacter(char)
	local side = p and p:GetAttribute("TestSide") or char:GetAttribute("Side")
	if not side then side = plr:GetAttribute("TestSide") == "Defense" and "Attack" or "Defense" end -- a target: the other side from you
	return LOOK[side] or "Attacker"
end
local function gunOf(char)
	if not Players:GetPlayerFromCharacter(char) then return "Ridgeback" end
	local tool = char:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("GunId") or nil
end
-- everything that is the old body: limbs, clothes and hats, the held gun, the bots' block rifle
local function hidden(char, d)
	if not (d:IsA("BasePart") or d:IsA("Decal")) then return false end
	local p = d.Parent
	if p == char or p.Parent == char and (p:IsA("Accessory") or p:IsA("BasePart") or p.Name == "Rifle") then return true end
	if d:FindFirstAncestorOfClass("Accessory") then return true end
	local tool = d:FindFirstAncestorOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("GunId") ~= nil
end
local function hide(a, on)
	for _, d in ipairs(a.char:GetDescendants()) do
		if hidden(a.char, d) then d.LocalTransparencyModifier = on and 1 or 0 end
	end
end
local function drop(char)
	local a = actors[char]
	if not a then return end
	actors[char] = nil
	for _, c in ipairs(a.conns) do c:Disconnect() end
	if a.o then Operator.Remove(a.o) end
end
local function add(char)
	if actors[char] or not char:IsA("Model") then return end
	local a = {char = char, phase = math.random() * 6, conns = {}}
	actors[char] = a
	table.insert(a.conns, char.DescendantAdded:Connect(function(d)
		if a.o and not a.me then task.defer(function() if d.Parent and hidden(char, d) then d.LocalTransparencyModifier = 1 end end) end
	end))
	table.insert(a.conns, char.AncestryChanged:Connect(function() if not char:IsDescendantOf(workspace) then drop(char) end end))
end
local function player(p)
	p.CharacterAdded:Connect(add)
	if p.Character then add(p.Character) end
end
Players.PlayerAdded:Connect(player)
for _, p in ipairs(Players:GetPlayers()) do player(p) end
-- match bots are tagged (they sit in the round's folder); targets are put straight into the workspace
CS:GetInstanceAddedSignal("MatchBot"):Connect(add)
for _, m in ipairs(CS:GetTagged("MatchBot")) do add(m) end
local function dummy(m)
	if m:IsA("Model") and m ~= plr.Character and not Players:GetPlayerFromCharacter(m) and m:FindFirstChildOfClass("Humanoid") and m:FindFirstChild("Torso") then add(m) end
end
workspace.ChildAdded:Connect(function(m) task.defer(dummy, m) end)
for _, m in ipairs(workspace:GetChildren()) do dummy(m) end

local function step(a, dt, eye)
	local char = a.char
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return end
	local me = char == plr.Character
	a.me = me
	if me and not _G.CamsOpen then -- you, from your own eyes: nothing to draw
		if a.o then Operator.Remove(a.o); a.o = nil end
		return
	end
	if (root.Position - eye).Magnitude > FAR then return end
	local who = lookOf(char)
	if a.o and a.o.who ~= who and not a.dead then Operator.Remove(a.o); a.o = nil end
	if not a.o then
		a.o = Operator.New(who, folder, gunOf(char))
		if not a.o then return end
		if not me then hide(a, true) end
	end
	if me then hide(a, true) end -- the camera scripts keep turning your own body back on
	local now = os.clock()
	if hum.Health <= 0 and not a.dead then a.dead = now; a.deadAt = a.ground end
	if not a.dead then Operator.SetGun(a.o, gunOf(char)) end
	-- the floor under the feet; HipHeight is lower when crouched
	local cf = root.CFrame
	local stand = hum:GetAttribute("BaseHipHeight") or hum.HipHeight
	local legs = hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0 -- an old six-part body (the targets) stands on its legs, not on HipHeight
	local ground = cf * CFrame.new(0, -root.Size.Y / 2 - hum.HipHeight - legs, 0)
	local v = root.AssemblyLinearVelocity
	local move = cf:VectorToObjectSpace(Vector3.new(v.X, 0, v.Z))
	local k = math.min(1, dt * 12)
	a.move = (a.move or Vector3.zero):Lerp(move, k)
	a.phase += dt * math.min(a.move.Magnitude, 20) * 0.95
	local stance = char:GetAttribute("Stance")
	a.drop = (a.drop or 0) + ((stance == "Crouch" and stand - hum.HipHeight or 0) - (a.drop or 0)) * k
	a.prone = (a.prone or 0) + ((stance == "Prone" and 1 or 0) - (a.prone or 0)) * k
	a.lean = (a.lean or 0) + ((char:GetAttribute("Lean") or 0) - (a.lean or 0)) * k
	a.ground = a.dead and a.deadAt or ground
	local dead = a.dead and math.clamp((now - a.dead) / 0.55, 0, 1) or 0
	Operator.Pose(a.o, a.ground or ground, {move = a.dead and Vector3.zero or a.move, phase = a.phase, drop = a.drop, prone = a.prone, lean = a.lean, dead = dead * dead})
end
RunService:BindToRenderStep("Operators", Enum.RenderPriority.Last.Value + 1, function(dt)
	local eye = workspace.CurrentCamera.CFrame.Position
	for char, a in pairs(actors) do
		if not char:IsDescendantOf(workspace) then drop(char); continue end
		local ok, err = pcall(step, a, dt, eye)
		if not ok and not a.warned then a.warned = true; warn("OperatorClient: " .. tostring(err)) end
	end
end)

-- where the barrel you see is (GunClient's flash and tracer for other people's shots)
_G.OperatorMuzzle = function(char)
	local a = actors[char]
	return a and a.o and not a.dead and Operator.Muzzle(a.o) or nil
end

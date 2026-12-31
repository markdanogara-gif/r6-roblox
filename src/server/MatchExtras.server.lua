-- Small rules that sit on top of a round:
--   * a defender who leaves the building is warned, then marked for the attackers for as long as they stay out there
--   * a long drop hurts (one floor is free: that's a hatch). Never on a rope, held still, or when a body is only being moved
--   * the quick messages from the wheel (MatchExtras on the client), to your own team only
-- The warning time, the safe height and the damage per stud are estimates of Siege's.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local remotes = RS:WaitForChild("MechRemotes")
local Interface = require(RS:WaitForChild("Interface"))
local Downed = require(script.Parent:WaitForChild("Downed"))
local GRACE, MARK = 2.5, 2     -- seconds outside before you're marked, and how often the mark is renewed
local SAFE, PER_STUD = 13, 7   -- studs you can drop for nothing (4 m), and the damage for each one more

local function skip(char) -- what a ray for a roof or the floor goes through
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(list, p.Character) end end
	for _, b in ipairs(game:GetService("CollectionService"):GetTagged("MatchBot")) do table.insert(list, b) end
	if char then table.insert(list, char) end
	rp.FilterDescendantsInstances = list
	return rp
end

-- ===== defenders outside =====
local function outside(root)
	local scene = workspace:FindFirstChild("UmbraObservatory")
	local rooms = scene and scene:FindFirstChild("Rooms")
	if rooms and require(rooms).at(root.Position) ~= "OUTSIDE" then return false end
	return workspace:Raycast(root.Position, Vector3.new(0, 80, 0), skip()) == nil -- (a doorway belongs to no room, but it has a roof)
end
local out = {} -- player -> {since, marked}
task.spawn(function()
	while true do
		task.wait(0.25)
		local phase = MS:GetAttribute("Phase")
		local on = MS:GetAttribute("Mode") == "Match" and (phase == "Action" or phase == "Planted")
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local root, hum = char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
			if on and root and hum and hum.Health > 0 and p:GetAttribute("MatchRole") == "Defense" and outside(root) then
				local now, o = os.clock(), out[p]
				local event = remotes:FindFirstChild("Match")
				if not o then
					out[p] = {since = now, marked = 0}
					if event then event:FireClient(p, "SpottedOutside", "Warn") end
				elseif now - o.since >= GRACE and now - o.marked >= MARK then
					if o.marked == 0 and event then event:FireClient(p, "SpottedOutside", "Seen") end
					o.marked = now
					local scan = remotes:FindFirstChild("Scan")
					for _, a in ipairs(Players:GetPlayers()) do if scan and a:GetAttribute("MatchRole") == "Attack" then scan:FireClient(a, char, 2) end end
				end
			else out[p] = nil end
		end
	end
end)

-- ===== falling =====
local falls = {} -- player -> {char, top, last}
task.spawn(function() while true do
	task.wait(0.05)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root, hum = char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.Health <= 0 then falls[p] = nil; continue end
		local y, f = root.Position.Y, falls[p]
		if not f or f.char ~= char or root.Anchored or math.abs(y - f.last) > 25 or p:GetAttribute("Rappelling") or char:GetAttribute("Rope") or char:GetAttribute("Reserve") then
			falls[p] = {char = char, top = y, last = y}
			continue
		end
		f.last = y
		f.top = math.max(f.top, y)
		if not workspace:Raycast(root.Position, Vector3.new(0, -4, 0), skip()) then continue end -- still in the air
		local drop = f.top - y
		f.top = y -- standing on something (on stairs too: every step starts again)
		if drop <= SAFE then continue end
		hum:SetAttribute("LastHitBy", nil); hum:SetAttribute("LastHitName", nil); hum:SetAttribute("LastHitTeam", nil)
		hum:SetAttribute("LastHitGun", "Fall"); hum:SetAttribute("LastHitHead", false)
		Downed.hurt(hum, math.floor((drop - SAFE) * PER_STUD + 0.5), false)
	end
end end)

-- ===== quick messages =====
local quick = Instance.new("RemoteEvent"); quick.Name = "QuickMessage"; quick.Parent = remotes
local last = {}
quick.OnServerEvent:Connect(function(p, n)
	if type(n) ~= "number" or not Interface.Messages[n] or last[p] and os.clock() - last[p] < 1.5 then return end
	last[p] = os.clock()
	local function side(q) return MS:GetAttribute("Mode") == "Match" and q:GetAttribute("HUDTeam") or q:GetAttribute("TestSide") end
	local mine = side(p)
	for _, q in ipairs(Players:GetPlayers()) do if q == p or mine and side(q) == mine then quick:FireClient(q, p, n) end end
end)
Players.PlayerRemoving:Connect(function(p) out[p], falls[p], last[p] = nil, nil, nil end)

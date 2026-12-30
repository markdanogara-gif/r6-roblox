-- Down but not out, as in Siege: bullets that would kill put you on the floor instead. You bleed out unless a teammate revives you.
-- Who may go down, and what else happens then, is MatchServer's business (can, onDown, onEnd, onStop); outside a match nobody does.
-- Straight to dead, as in Siege: a headshot, melee, explosives, a second time in the same round, on a rope, or as the last one standing.
--   Downed.hurt(hum, damage, kills)   what GunServer uses instead of TakeDamage; kills = this one never leaves anyone down
--   Downed.begin(char, medic, auto)   somebody starts reviving; auto = finishes by itself (bots). Downed.stop(medic) lets go
--   Downed.up(char)                   back on their feet. Downed.kill(char) finishes them off, for whoever put them down
-- On the character, for everyone's screen: Downed, WasDowned, Holding, Treated; BleedLeft (seconds) as of BleedAt (server time) and
-- BleedRate, how fast it runs; ReviveAt (server time) and ReviveTime. On the medic's character: Reviving = the one they're helping.
-- Published by Ubisoft / the Siege wiki: 20 health left, 20 after a revive, holding the wound halves the bleeding, reviving pauses it.
-- Estimates: how long you bleed (30 s, 60 s holding), how long a revive takes (5 s).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local M = {HEALTH = 20, BLEED = 30, HOLD = 0.5, REVIVE = 5, REACH = 10}
local list = {} -- character -> {hum, left, rate, at, holding, medic, t0, auto, conn}

local remotes = RS:WaitForChild("MechRemotes")
local remote = remotes:FindFirstChild("Downed")
if not remote then remote = Instance.new("RemoteEvent"); remote.Name = "Downed"; remote.Parent = remotes end

local function humOf(char) return char and char:FindFirstChildOfClass("Humanoid") end
local function call(f, ...) if f then f(...) end end

-- the bleeding changes pace: note what's left and let every screen count on from there
local function pace(char, d)
	local now = os.clock()
	d.left -= (now - d.at) * d.rate; d.at = now
	d.rate = d.medic and 0 or d.holding and M.HOLD or 1
	char:SetAttribute("BleedLeft", d.left); char:SetAttribute("BleedRate", d.rate); char:SetAttribute("BleedAt", workspace:GetServerTimeNow())
	char:SetAttribute("Holding", d.holding and not d.medic or nil); char:SetAttribute("Treated", d.medic ~= nil or nil)
end

function M.is(char) return list[char] ~= nil end
function M.medicOf(char) local d = list[char]; return d and d.medic, d and d.t0 end

-- whoever was reviving stops (let go, was hit, or it's done)
function M.stop(medic)
	for char, d in pairs(list) do
		if d.medic == medic then
			d.medic = nil; d.auto = nil
			medic:SetAttribute("Reviving", nil)
			pace(char, d); call(M.onStop, medic)
			return
		end
	end
end
function M.begin(char, medic, auto)
	local d = list[char]
	if not d or d.medic or list[medic] then return false end
	d.medic, d.t0, d.auto = medic, os.clock(), auto
	char:SetAttribute("ReviveAt", workspace:GetServerTimeNow()); char:SetAttribute("ReviveTime", M.REVIVE)
	medic:SetAttribute("Reviving", char.Name)
	pace(char, d)
	return true
end

local function finish(char, revived)
	local d = list[char]
	if not d then return end
	if d.medic then M.stop(d.medic) end
	list[char] = nil
	d.conn:Disconnect()
	for _, a in ipairs({"Downed", "Holding", "Treated"}) do char:SetAttribute(a, nil) end
	call(M.onEnd, char, revived)
end
function M.up(char)
	local d = list[char]
	if not d or d.hum.Health <= 0 then return end
	finish(char, true)
	d.hum.Health = M.HEALTH
end
function M.kill(char)
	local hum = humOf(char)
	if hum and hum.Health > 0 then hum:TakeDamage(hum.Health + 1) end
end

local function down(char, hum)
	char:SetAttribute("WasDowned", true)
	local heal = char:FindFirstChild("Health") -- Roblox's own slow healing: not for someone who's bleeding
	if heal and heal:IsA("BaseScript") then heal:Destroy() end
	hum.Health = M.HEALTH
	local d = {hum = hum, left = M.BLEED, rate = 1, at = os.clock()}
	list[char] = d
	-- nothing in their hands until they're up again, whatever wants to put it there
	d.conn = char.ChildAdded:Connect(function(c) if c:IsA("Tool") then task.defer(function() if list[char] == d then hum:UnequipTools() end end) end end)
	hum:UnequipTools()
	char:SetAttribute("Downed", true)
	pace(char, d)
	call(M.onDown, char)
end

function M.hurt(hum, damage, kills)
	local char = hum.Parent
	if list[char] then return end
	if not kills and M.can and hum.Health > 0 and damage >= hum.Health and not char:GetAttribute("WasDowned") and not char:GetAttribute("Rope")
		and not char:FindFirstChildOfClass("ForceField") and M.can(char) then
		down(char, hum)
	else
		hum:TakeDamage(damage)
	end
end

-- the round is over: nobody bleeds or gets up any more
function M.clear()
	for char in pairs(table.clone(list)) do finish(char, false) end
end

remote.OnServerEvent:Connect(function(plr, on) -- Interact held down: a hand on the wound
	local char = plr.Character
	local d = list[char]
	if not d or type(on) ~= "boolean" or (d.holding == true) == on then return end
	d.holding = on or nil
	pace(char, d)
end)
function M.hold(char) local d = list[char]; if d then d.holding = true; pace(char, d) end end -- (bots)

local function close(a, b)
	local ra, rb = a:FindFirstChild("HumanoidRootPart"), b:FindFirstChild("HumanoidRootPart")
	return ra ~= nil and rb ~= nil and (ra.Position - rb.Position).Magnitude <= M.REACH
end
M.close = close
task.spawn(function()
	while true do
		task.wait(0.1)
		for char, d in pairs(table.clone(list)) do
			if list[char] ~= d then continue end
			if not char.Parent or d.hum.Health <= 0 then finish(char, false); continue end
			local medic = d.medic
			if medic then
				local h = humOf(medic)
				if not h or h.Health <= 0 or not medic.Parent or list[medic] or not close(char, medic) then M.stop(medic)
				elseif d.auto and os.clock() - d.t0 >= M.REVIVE then M.up(char) end
			elseif d.left - (os.clock() - d.at) * d.rate <= 0 then M.kill(char) end
		end
	end
end)
Players.PlayerRemoving:Connect(function(plr) if plr.Character then finish(plr.Character, false) end end)
return M

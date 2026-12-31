-- Server side of the gun system: checks every shot, applies damage, ammo and reloads.
-- Gun data lives in ReplicatedStorage.Guns.Config.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local D = require(script.Parent.Destruction)
local Fair = require(script.Parent:WaitForChild("Fair")) -- friendly fire
local Downed = require(script.Parent:WaitForChild("Downed")) -- down but not out
local C = require(RS.Guns.Config)
local Attach = require(RS.Guns.Models).Attach
local R = RS.Guns.Remotes
local Hitbox = require(RS.Guns:WaitForChild("Hitbox"))

local state = {}  -- state[plr][gunId] = {mag, reserve, reloadUntil, next}

local function gunState(plr, id)
	state[plr] = state[plr] or {}
	local s = state[plr][id]
	if not s then
		local g = C.Guns[id]
		s = {mag = g.Mag + (g.Chamber and 1 or 0), reserve = g.Reserve, reloadUntil = 0, next = 0}
		state[plr][id] = s
	end
	return s
end

local function publish(plr, id)
	local s = gunState(plr, id)
	R.State:FireClient(plr, id, s.mag, s.reserve)
end

local Loadouts = require(RS:WaitForChild("Loadouts"))
local function heldGun(plr)
	local char = plr.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("GunId")
	local pool = Loadouts.Arsenal[Loadouts.Role(plr)]
	if id and pool and not plr:GetAttribute("InMenu") and
		((id == plr:GetAttribute("TestPrimary") and table.find(pool.Primary, id))
		or (id == plr:GetAttribute("TestSecondary") and table.find(pool.Secondary, id))) then
		return id, char
	end
end

local CS = game:GetService("CollectionService")
local Sfx = require(RS:WaitForChild("Sfx"))
-- a gun with Flip (the F2's trial): let it climb too far from where the burst began and it turns right round in the shooter's hand
-- and goes off in their face. Everyone sees it turn by the character's GunFlip attribute (when it began, on the server's clock)
local alive
local function release(s, char)
	s.flip, s.burst = nil, nil
	if char then
		char:SetAttribute("GunFlip", nil)
		char:SetAttribute("GunRise", nil)
	end
end
local function flip(plr, char, id, g, s, aim, now)
	s.burst = s.burst or {}
	local loss = C.Loss(s.burst, g, aim, now)
	char:SetAttribute("GunRise", loss)
	if loss < 1 or s.mag < 1 then return end
	s.flip = now
	char:SetAttribute("GunFlip", workspace:GetServerTimeNow())
	Sfx.Play("GunSlam", char:FindFirstChild("Head"))
	-- The firing hand keeps squeezing during the arc. Release cancels this burst.
	task.spawn(function()
		for i = 1, g.Flip.Beats do
			local elapsed = i*g.Rate
			task.wait(math.max(0, now + elapsed - os.clock()))
			if s.flip ~= now then return end
			local head = char:FindFirstChild("Head")
			if not head or not alive(char) or plr.Character ~= char or heldGun(plr) ~= id
				or plr:GetAttribute("MatchFrozen") or s.mag <= 0 then release(s,char); return end
			s.mag -= 1
			publish(plr,id)
			local angle = math.rad(38 + 142*C.FlipPhase(g,elapsed))
			local to = head.Position + (CFrame.lookAt(Vector3.zero,aim) * CFrame.Angles(angle,0,0)).LookVector * 4
			if i == g.Flip.Beats then to = head.Position end
			for _, p in Players:GetPlayers() do R.Shot:FireClient(p,char,id,to) end
			if i == g.Flip.Beats then
				local h = char:FindFirstChildOfClass("Humanoid")
				h:SetAttribute("LastHitBy", plr.UserId)
				h:SetAttribute("LastHitName", nil)
				h:SetAttribute("LastHitTeam", nil)
				h:SetAttribute("LastHitGun", id)
				h:SetAttribute("LastHitHead", true)
				Downed.hurt(h,h.Health+1,true)
				if h.Health > 0 then release(s,char) end
				return
			end
		end
	end)
end
function alive(char)
	local h = char and char:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and not char:GetAttribute("Downed")
end


-- one bullet: from origin along dir (unit) through whatever it can get through.
-- Returns where it ended, whether it hit someone and whether that was the head.
-- plr fired it, or bot = {damage, headMult, team, name} did (see MatchBots): no one-shot headshots, no team damage
local function fireBullet(char, id, origin, dir, plr, bot, seed)
	local g = plr and Attach.Config(plr, id) or C.Guns[id]
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = Hitbox.Bodies() -- (Guns/Hitbox says who's hit, not the blocks they're made of)
	params:AddToFilter(char)
	local mult, travelled, from = 1, 0, origin
	local endPos, hit, head = origin + dir * C.Shared.MaxRange, false, false
	local through = 0
	while through <= C.Shared.MaxPenetrations do
		local left = C.Shared.MaxRange - travelled
		local res = workspace:Raycast(from, dir * left, params)
		local body = Hitbox.Hit(from, dir, res and res.Distance or left, char)
		if not res and not body then break end
		travelled += body and body.dist or res.Distance
		if body then
			local m, h = body.char, body.hum
			endPos = from + dir * body.dist
			local victim = Players:GetPlayerFromCharacter(m) or m
			local root = m:FindFirstChild("HumanoidRootPart")
			if root and (m:GetAttribute("GuardUntil") or 0)>workspace:GetServerTimeNow()
				and not m:GetAttribute("Downed") and -dir:Dot(root.CFrame.LookVector)>.65
				and endPos.Y > root.Position.Y-1.6 then
				D.spark(endPos)
				break
			end
			local friend = bot and victim:GetAttribute("HUDTeam") == bot.team
			if h.Health > 0 and not friend then
				local zone = g.Pellets and body.zone or Hitbox.Worst(body.zone, body.further)
				local isHead = zone == "Head"
				local dmg
				if isHead and C.Shared.HeadKills and not g.HeadMult and not bot then
					dmg = h.Health + 1
				else
					dmg = (bot and bot.damage * (isHead and bot.headMult or 1) or g.Damage * (isHead and g.HeadMult or 1)) * C.RangeMult(g, travelled) * mult
					if zone == "Limb" then dmg *= C.Shared.LimbMult end
					dmg = math.floor(dmg + 0.5)
				end
				if m:GetAttribute("Downed") then break end
				if plr then dmg = Fair.deal(plr, m, dmg, id) end
				if dmg <= 0 then break end
				h:SetAttribute("LastHitBy", plr and plr.UserId or 0)
				h:SetAttribute("LastHitName", bot and bot.name or nil); h:SetAttribute("LastHitTeam", bot and bot.team or nil)
				h:SetAttribute("LastHitGun", id)
				h:SetAttribute("LastHitHead", isHead)
				Downed.hurt(h, dmg, isHead)
				hit, head = true, isHead
			end
			break
		end
		endPos = res.Position
		if res.Instance:GetAttribute("PropIndex") and not res.Instance:GetAttribute("Bookshelf") then -- a pot or picture breaks and the bullet goes straight on (a full bookshelf is cover)
			D.Damage(res.Instance, res.Position, "bullet", dir, seed, plr)
			params:AddToFilter(res.Instance)
			from = res.Position
			continue
		end
		through += 1
		local bomb = res.Instance:FindFirstAncestorOfClass("Model")
		if bomb and CS:HasTag(bomb, "BombChassis") then -- thin steel and gas bottles: a mark, and on through the whole of it
			D.HardMark(res.Instance, res.Position, res.Normal, dir, seed)
			params:AddToFilter(bomb)
			seed = nil; mult *= g.Penetration; from = res.Position
			continue
		end
		D.Wear = g.Wear
		if D.Shot then D.Shot.k = C.RangeMult(g, travelled) * mult * mult end -- how hard it still hits a wall
		local soft = D.Damage(res.Instance, res.Position, "bullet", dir, seed, plr)
		D.Wear = nil
		if not soft then D.HardMark(res.Instance, res.Position, res.Normal, dir, seed); break end
		seed = nil -- only the first hole is the shooter's own; the rest are random
		mult *= g.Penetration
		from = res.Position + dir * 1.1
		travelled += 1.1
	end
	return endPos, hit, head
end

-- one pull of the trigger: a bullet, or a shotgun's pellets (spread from the seed, as on the shooter's screen).
-- A shotgun's wall hits are gathered up and cut as one hole per wall at the end (D.EndShot)
local function fireShot(char, id, origin, dir, plr, bot, seed, cone)
	local g = plr and Attach.Config(plr, id) or C.Guns[id]
	local endPos, hit, head
	if g.Blast then D.BeginShot(g) end
	if g.Pellets then
		seed = seed or math.random(1, 2 ^ 30)
		for i, d in ipairs(C.Pellets(g, dir, seed, cone)) do
			D.Quiet = i > 1
			local ok, e, h, hd = pcall(fireBullet, char, id, origin, d, plr, bot, seed + i)
			D.Quiet = nil
			if not ok then D.Wear = nil; warn("GunServer: " .. tostring(e)); break end
			endPos = endPos or e; hit = hit or h; head = head or hd
		end
	else
		local ok, e, h, hd = pcall(fireBullet, char, id, origin, dir, plr, bot, seed)
		if ok then endPos, hit, head = e, h, hd else D.Wear = nil; warn("GunServer: " .. tostring(e)) end
	end
	if g.Blast then D.EndShot() end
	-- let everyone else hear and see it
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then R.Shot:FireClient(p, char, id, endPos or origin + dir * 50) end
	end
end
_G.GunShot = function(char, id, origin, dir, bot) fireShot(char, id, origin, dir, nil, bot) end

R.Fire.OnServerEvent:Connect(function(plr, id, origin, dir, seed, cone, aim, drone)
	if id == "ReleaseF2" then release(gunState(plr,"F2"),plr.Character); return end
	local held, char = heldGun(plr)
	if held ~= id or not alive(char) or plr:GetAttribute("MatchFrozen") then return end
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 then return end
	local g = Attach.Config(plr, id)
	local s = gunState(plr, id)
	local now = os.clock()
	if now < s.reloadUntil or s.mag <= 0 or s.flip then return end
	-- shots arrive in clumps (two in one network tick is normal), so allow a short burst but not a faster gun
	if s.next - now > 0.35 then return end
	s.next = math.max(now, s.next) + g.Rate * 0.95
	if char:GetAttribute("GuardUntil") then char:SetAttribute("GuardUntil",nil) end
	s.mag -= 1
	s.loading = nil -- a shot stops shells going in
	local head = char:FindFirstChild("Head")
	if not head then return end
	if (origin - head.Position).Magnitude > 8 then origin = head.Position end
	dir = dir.Unit
	if g.Flip then
		if typeof(aim) ~= "Vector3" or not ((aim-dir).Magnitude < 0.15) then aim = dir end
		flip(plr, char, id, g, s, aim.Unit, now)
	end
	if _G.MatchBots then _G.MatchBots.noise(plr, origin, g.Quiet and 0.35 or 1) end
	seed = typeof(seed) == "number" and seed == seed and math.floor(math.clamp(seed, 1, 2 ^ 30)) or nil
	if g.Pellets then -- the shooter says how wide their cone was; never tighter than in the sights or wider than the gun goes
		cone = typeof(cone) == "number" and cone == cone and math.clamp(cone, C.Cone(g, 1, 0), C.Cone(g, 0, 1)) or g.PelletSpread
	end
	fireShot(char, id, origin, dir, plr, nil, seed, cone)
	if typeof(drone) == "Instance" and _G.Gadgets then -- on their screen it hit a drone, which has rolled on since
		_G.Gadgets.shotDrone(plr, drone, origin, g.Pellets and seed and C.Pellets(g, dir, seed, cone) or {dir})
	end
end)

R.Reload.OnServerEvent:Connect(function(plr, id)
	local held = heldGun(plr)
	if held ~= id then return end
	local g = Attach.Config(plr, id)
	local s = gunState(plr, id)
	local now = os.clock()
	if s.flip or now < s.reloadUntil or s.loading then return end
	local full = g.Mag + (g.Chamber and 1 or 0)
	if s.mag >= full or s.reserve <= 0 then return end
	local empty = s.mag <= 0
	local want = (empty or not g.Chamber) and g.Mag or full
	local take = math.min(want - s.mag, s.reserve)
	if g.ReloadShell then -- one shell at a time, until it's full, they fire, or the gun leaves their hands
		local mine = {}
		s.loading = mine
		task.spawn(function()
			task.wait(g.ReloadStart + g.ReloadShell * 0.6)
			for i = 1, take do
				if s.loading ~= mine or heldGun(plr) ~= id or not alive(plr.Character) then break end
				s.mag += 1; s.reserve -= 1
				publish(plr, id)
				if i < take then task.wait(g.ReloadShell) end
			end
			if s.loading == mine then s.loading = nil end
		end)
		return
	end
	s.reloadUntil = now + (empty and g.ReloadEmpty or g.ReloadTac) * 0.85
	local ends = s.reloadUntil
	task.delay((empty and g.ReloadEmpty or g.ReloadTac) * 0.85, function()
		if s.reloadUntil ~= ends then return end -- cancelled by a melee
		s.mag += take; s.reserve -= take
		publish(plr, id)
	end)
end)

-- melee cancels a reload: no more rounds go in, and the gun can fire what's left at once
_G.GunCancelReload = function(plr)
	for id, s in pairs(state[plr] or {}) do
		s.loading = nil
		if os.clock() < s.reloadUntil then s.reloadUntil = 0; publish(plr, id) end
	end
end

local function refill(plr)
	state[plr] = {}
	for _, id in ipairs(C.Order) do publish(plr, id) end
end
local function hook(plr)
	plr.CharacterAdded:Connect(function() task.wait(0.5); refill(plr) end)
end
Players.PlayerAdded:Connect(hook)
for _, p in ipairs(Players:GetPlayers()) do hook(p) end
Players.PlayerRemoving:Connect(function(p) state[p] = nil end)
_G.GunRefill = refill

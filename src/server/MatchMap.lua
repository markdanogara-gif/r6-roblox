-- Where a map's bomb sites and spawns are.
-- Any map can define its own with tagged parts (they win over the built-in test map layout):
--   "BombSite"    an invisible box filling the bomb's room. Attributes: Site (number, two bombs share one),
--                 Label ("A" / "B"). The bomb stands on the floor under the box's centre; planting works
--                 anywhere in the box, and anywhere in the room it names (attribute Room) on a map that knows its rooms' outlines
--                 (UmbraObservatory.Rooms). SiteName: what the site is called when it's voted for.
--   "BombSpot"    (optional) same Site and Label: where in the room the bomb stands (beside a wall), its control box towards the part's front.
--   "AttackSpawn" a part where one attacker starts, facing the part's front. Attribute Spawn: the place it belongs to; attackers
--                 choose between those.
--   "DefendSpawn" the same for defenders; attribute Site ties it to a site (none = used for every site).
local CS = game:GetService("CollectionService")
local M = {}

local function v(x, y, z) return Vector3.new(x, y, z) end
local function look(x, y, z, tx, tz) return CFrame.lookAt(v(x, y, z), v(tx, y, tz)) end

-- Testing map 1: the two-storey test house (x -16..16, z -40..-20), attackers from the spawn pad side
local function testMap() -- the bombs stand with their backs to an outside wall, like on every map
	local attack = {}
	for i, x in ipairs({0, -5, 5, -10, -15}) do attack[i] = look(x, 1, 58, x, 0) end
	return {
		attack = attack, spawns = {{name = "FRONT YARD", at = attack}},
		botAttack = {look(-9, 0, -8, -9, -30), look(-1, 0, -5, -1, -30), look(7, 0, -9, 7, -30)},
		sites = {
			{name = "FIRST FLOOR", bombs = {
				{label = "A", at = look(-12, 0, -38.2, -12, 0), zone = CFrame.new(-8, 4.5, -30), size = v(16, 9, 20)},
				{label = "B", at = look(14.2, 0, -24, 0, -24), zone = CFrame.new(8, 4.5, -30), size = v(16, 9, 20)},
			}, defend = {look(-5, 0, -26, -5, 0), look(5, 0, -34, 5, 0), look(-5, 0, -34, -20, -34), look(11, 0, -33, 11, 0), look(5, 0, -26, 5, 0)}},
			{name = "SECOND FLOOR", bombs = {
				{label = "A", at = look(-12, 10, -38.2, -12, 0), zone = CFrame.new(-8, 14.5, -35), size = v(16, 9, 10)},
				-- (its room goes round the corner to the front windows and up to A's doorway)
				{label = "B", at = look(11, 10, -38.2, 11, 0), zone = CFrame.new(8, 14.5, -30), size = v(16, 9, 20), more = {{zone = CFrame.new(-8, 14.5, -25), size = v(16, 9, 10)}}},
			}, defend = {look(4, 10, -24, 20, -27), look(-5, 10, -35, 10, -35), look(12, 10, -31, 16, -27), look(-5, 10, -24, 10, -24), look(1, 10, -36, 10, -30)}},
		},
	}
end

local function tagged()
	local function out(tag) -- in the world, not in a map that's put away
		local t = {}
		for _, p in ipairs(CS:GetTagged(tag)) do if p:IsDescendantOf(workspace) then table.insert(t, p) end end
		return t
	end
	local zones, attackParts = out("BombSite"), out("AttackSpawn")
	if #zones == 0 or #attackParts == 0 then return nil end
	local function floorCF(p) return p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0) end
	local map, byId, places = {attack = {}, sites = {}, spawns = {}}, {}, {}
	for _, p in ipairs(attackParts) do
		table.insert(map.attack, floorCF(p))
		local n = string.upper(p:GetAttribute("Spawn") or "START")
		if not places[n] then places[n] = {name = n, at = {}}; table.insert(map.spawns, places[n]) end
		table.insert(places[n].at, floorCF(p))
	end
	table.sort(map.spawns, function(a, b) return a.name < b.name end)
	local spots = {}
	for _, p in ipairs(out("BombSpot")) do spots[(p:GetAttribute("Site") or 1) .. (p:GetAttribute("Label") or "A")] = floorCF(p) end
	for _, z in ipairs(zones) do
		local id = z:GetAttribute("Site") or 1
		local s = byId[id]
		if not s then s = {id = id, name = z:GetAttribute("SiteName") or "SITE " .. id, bombs = {}, defend = {}}; byId[id] = s; table.insert(map.sites, s) end
		local spot = spots[id .. (z:GetAttribute("Label") or "A")] or floorCF(z)
		table.insert(s.bombs, {label = z:GetAttribute("Label") or "A", at = spot, zone = z.CFrame, size = z.Size, room = z:GetAttribute("Room")})
	end
	table.sort(map.sites, function(a, b) return a.id < b.id end)
	for _, s in ipairs(map.sites) do
		table.sort(s.bombs, function(a, b) return a.label < b.label end)
		for _, p in ipairs(out("DefendSpawn")) do
			local id = p:GetAttribute("Site")
			if id == nil or id == s.id then table.insert(s.defend, floorCF(p)) end
		end
		if #s.defend == 0 then for _, b in ipairs(s.bombs) do table.insert(s.defend, CFrame.new(b.pos + v(4, 0, 0))) end end
	end
	return map
end

-- Where the attackers' first drones start: on the ground outside, DRONE_GAP studs short of the building, straight ahead of the
-- place their owners start (they stay back there). Five side by side; nil when the map doesn't know its rooms or there's no room.
local DRONE_GAP, DRONE_APART, DRONE_FAR = 20, 3.5, 160 -- (6 m: an estimate of Siege's distance, in studs)
local function drones(place)
	local scene = workspace:FindFirstChild("UmbraObservatory")
	local rooms = scene and scene:FindFirstChild("Rooms")
	if not rooms then return nil end
	local at = require(rooms).at
	local mid, look = Vector3.zero, Vector3.zero
	for _, cf in ipairs(place) do mid += cf.Position / #place; look += cf.LookVector * v(1, 0, 1) end
	if look.Magnitude < 0.01 then return nil end
	look = look.Unit
	local way
	for d = 0, DRONE_FAR do if at(mid + look * d + v(0, 1, 0)) ~= "OUTSIDE" then way = d; break end end
	if not way or way <= DRONE_GAP then return nil end
	local rp = RaycastParams.new(); rp.RespectCanCollide = true
	local over = OverlapParams.new(); over.RespectCanCollide = true
	local right, out = v(-look.Z, 0, look.X), {}
	for i, side in ipairs({0, -1, 1, -2, 2}) do
		for back = 0, 12, 2 do -- a planter or a post there: a little further back
			local p = mid + look * (way - DRONE_GAP - back) + right * side * DRONE_APART
			local hit = workspace:Raycast(p + v(0, 5, 0), v(0, -10, 0), rp)
			if hit and math.abs(hit.Position.Y - mid.Y) < 1.5 and #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + v(0, 0.75, 0)), v(1.6, 1.2, 1.6), over) == 0 then
				out[i] = CFrame.lookAt(hit.Position, hit.Position + look); break
			end
		end
	end
	return out
end

function M.load()
	local map = tagged() or testMap()
	for _, s in ipairs(map.spawns) do s.drones = drones(s.at) or {} end
	for _, s in ipairs(map.sites) do for _, b in ipairs(s.bombs) do b.pos = b.at.Position end end
	return map
end

-- is a point inside a bomb's room, right up to its doorways?
local function within(box, pos)
	local l = box.zone:PointToObjectSpace(pos)
	local s = box.size / 2
	return math.abs(l.X) <= s.X and math.abs(l.Y) <= s.Y and math.abs(l.Z) <= s.Z
end
function M.inZone(bomb, pos)
	if within(bomb, pos) then return true end
	for _, box in ipairs(bomb.more or {}) do if within(box, pos) then return true end end
	local scene = bomb.room and workspace:FindFirstChild("UmbraObservatory")
	local rooms = scene and scene:FindFirstChild("Rooms")
	return rooms ~= nil and require(rooms).at(pos) == bomb.room
end

return M

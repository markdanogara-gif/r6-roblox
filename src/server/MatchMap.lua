-- Where a map's bomb sites and spawns are.
-- Any map can define its own with tagged parts (they win over the built-in test map layout):
--   "BombSite"    an invisible box filling the bomb's room. Attributes: Site (number, two bombs share one),
--                 Label ("A" / "B"). The bomb stands on the floor under the box's centre; planting works
--                 anywhere in the box that's in reach of the bomb.
--   "AttackSpawn" a part where one attacker starts, facing the part's front.
--   "DefendSpawn" the same for defenders; attribute Site ties it to a site (none = used for every site).
local CS = game:GetService("CollectionService")
local M = {}

local function v(x, y, z) return Vector3.new(x, y, z) end
local function look(x, y, z, tx, tz) return CFrame.lookAt(v(x, y, z), v(tx, y, tz)) end

-- Testing map 1: the two-storey test house (x -16..16, z -40..-20), attackers from the spawn pad side
local function testMap()
	local attack = {}
	for i, x in ipairs({0, -5, 5, -10, -15}) do attack[i] = look(x, 1, 58, x, 0) end
	return {
		attack = attack,
		botAttack = {look(-9, 0, -8, -9, -30), look(-1, 0, -5, -1, -30), look(7, 0, -9, 7, -30)},
		sites = {
			{name = "1F Test House", bombs = {
				{label = "A", pos = v(-12, 0, -36), zone = CFrame.new(-8, 4.5, -30), size = v(16, 9, 20)},
				{label = "B", pos = v(12, 0, -24), zone = CFrame.new(8, 4.5, -30), size = v(16, 9, 20)},
			}, defend = {look(-5, 0, -26, -5, 0), look(5, 0, -34, 5, 0), look(-5, 0, -34, -20, -34), look(11, 0, -33, 11, 0), look(5, 0, -26, 5, 0)}},
			{name = "2F Test House", bombs = {
				{label = "A", pos = v(-12, 10, -36), zone = CFrame.new(-8, 14.5, -35), size = v(16, 9, 10)},
				{label = "B", pos = v(11, 10, -37), zone = CFrame.new(8, 14.5, -30), size = v(16, 9, 20)},
			}, defend = {look(4, 10, -24, 20, -27), look(-5, 10, -35, 10, -35), look(12, 10, -31, 16, -27), look(-5, 10, -24, 10, -24), look(1, 10, -36, 10, -30)}},
		},
	}
end

local function tagged()
	local zones = CS:GetTagged("BombSite")
	local attackParts = CS:GetTagged("AttackSpawn")
	if #zones == 0 or #attackParts == 0 then return nil end
	local function floorCF(p) return p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0) end
	local map, byId = {attack = {}, sites = {}}, {}
	for _, p in ipairs(attackParts) do table.insert(map.attack, floorCF(p)) end
	for _, z in ipairs(zones) do
		local id = z:GetAttribute("Site") or 1
		local s = byId[id]
		if not s then s = {id = id, name = "", bombs = {}, defend = {}}; byId[id] = s; table.insert(map.sites, s) end
		table.insert(s.bombs, {label = z:GetAttribute("Label") or "A", pos = floorCF(z).Position, zone = z.CFrame, size = z.Size})
	end
	table.sort(map.sites, function(a, b) return a.id < b.id end)
	for _, s in ipairs(map.sites) do
		table.sort(s.bombs, function(a, b) return a.label < b.label end)
		for _, p in ipairs(CS:GetTagged("DefendSpawn")) do
			local id = p:GetAttribute("Site")
			if id == nil or id == s.id then table.insert(s.defend, floorCF(p)) end
		end
		if #s.defend == 0 then for _, b in ipairs(s.bombs) do table.insert(s.defend, CFrame.new(b.pos + v(4, 0, 0))) end end
	end
	return map
end

function M.load() return tagged() or testMap() end

-- is a point inside a bomb's room?
function M.inZone(bomb, pos)
	local l = bomb.zone:PointToObjectSpace(pos)
	local s = bomb.size / 2
	return math.abs(l.X) <= s.X and math.abs(l.Y) <= s.Y and math.abs(l.Z) <= s.Z
end

return M

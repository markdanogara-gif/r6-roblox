-- Moving players between servers. A lobby or a ranked match gets a reserved server: only players sent there by a script get in.
-- What a server is for is written down under its own id before anyone is sent there (Servers), so it knows when it starts.
-- None of this exists in Studio or before the game is published: M.can() says so, and the callers have another way.
local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local M = {}

local DAY = 24 * 60 * 60
local map -- made on first use: asking for it in an unpublished place is an error
local function servers() map = map or MemoryStoreService:GetHashMap("Servers"); return map end

function M.can() return not RunService:IsStudio() and game.PlaceId ~= 0 end

function M.try(fn, tries) -- memory stores and teleports fail now and then: a few goes, further apart each time
	local ok, a, b
	for i = 1, tries or 4 do
		ok, a, b = pcall(fn)
		if ok then return true, a, b end
		if i < (tries or 4) then task.wait(2 ^ (i - 1)) end
	end
	return false, a
end

-- a new empty server: the first player sent there starts it. info: anything small and plain, for M.info over there
-- -> its id (or nil, what went wrong)
function M.reserve(info)
	local id = HttpService:GenerateGUID(false) -- made here, never by a client: whoever knows it could be sent there
	local wrote, err = M.try(function() servers():SetAsync(id, info, DAY) end)
	if not wrote then return nil, err end
	return id
end
function M.reserved() return M.can() and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 end
function M.info() -- what this server was reserved for
	local ok, info = M.try(function() return servers():GetAsync(game.PrivateServerId) end, 6)
	return ok and type(info) == "table" and info or nil
end

-- what this server is for: the info it was reserved with (kind = "Custom", "Ranked" or "House"), else {kind = "Hub"}, a public one.
-- Asks once and may take a moment
local kind, asking
function M.here()
	if kind then return kind end
	if asking then repeat task.wait(0.1) until kind; return kind end
	asking = true
	local info = M.reserved() and M.info()
	if M.reserved() and not info then warn("Travel: no note about what this server is for; it works as a public one") end
	kind = info or {kind = "Hub"}
	return kind
end

-- ===== telling a player something =====
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("MechRemotes")
local noteRemote = Instance.new("RemoteEvent"); noteRemote.Name = "Note"; noteRemote.Parent = remotes
function M.note(plr, text) if plr.Parent then noteRemote:FireClient(plr, text) end end -- a line on the menu (MainMenu)

-- ===== sending =====
local TRIES = 4
local going = {} -- player -> {to, tries, lost}
local function send(players, to)
	local options = Instance.new("TeleportOptions")
	if to.reserved then options.ReservedServerId = to.reserved elseif to.instance then options.ServerInstanceId = to.instance end
	if to.data then options:SetTeleportData(to.data) end
	return pcall(function() TeleportService:TeleportAsync(game.PlaceId, players, options) end)
end
local function failed(plr, why)
	local g = going[plr]
	if not g or not plr.Parent then return end
	g.tries += 1
	if g.tries >= TRIES then
		going[plr] = nil
		plr:SetAttribute("Travelling", nil)
		warn("Travel: couldn't move a player: " .. why)
		M.note(plr, "Couldn't connect. Try again in a moment.")
		if g.lost then g.lost(plr) end
		return
	end
	task.delay(2 * g.tries, function()
		if going[plr] ~= g or not plr.Parent then return end
		local ok, err = send({plr}, g.to)
		if not ok then failed(plr, tostring(err)) end
	end)
end
TeleportService.TeleportInitFailed:Connect(function(plr, result, message)
	if result == Enum.TeleportResult.IsTeleporting then return end -- already on the way
	failed(plr, result.Name .. " " .. tostring(message))
end)
Players.PlayerRemoving:Connect(function(plr) going[plr] = nil end)

-- Sends them together, so they land in one server. to = {reserved = a reserved server's id} or {instance = a public server's JobId} or
-- {} (any public server), and data for the other side. lost(plr): gave up on somebody
function M.send(players, to, text, lost)
	local list = {}
	for _, plr in ipairs(players) do
		if plr.Parent and not going[plr] then
			going[plr] = {to = to, tries = 0, lost = lost}
			plr:SetAttribute("Travelling", true)
			M.note(plr, text or "Connecting")
			table.insert(list, plr)
		end
	end
	if #list == 0 then return end
	if _G.SaveLoadouts then -- the next server reads the saved loadouts as they arrive, so give them a moment to be written
		local saved, started = false, os.clock()
		task.spawn(function() pcall(_G.SaveLoadouts, list); saved = true end)
		while not saved and os.clock() - started < 3 do task.wait(.05) end
	end
	local ok, err = send(list, to)
	if not ok then for _, plr in ipairs(list) do failed(plr, tostring(err)) end end
end

return M

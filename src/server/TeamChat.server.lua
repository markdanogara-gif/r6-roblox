local Players = game:GetService("Players")
local chat = game:GetService("TextChatService")
local state = game.ReplicatedStorage:WaitForChild("HUD"):WaitForChild("MatchState")
local channel = Instance.new("TextChannel")
channel.Name = "Squad"
local function side(p)
	if not p then return nil end
	local team = p:GetAttribute("HUDTeam")
	if team == "Blue" or team == "Orange" then return team end
	if state:GetAttribute("Mode") ~= "Match" and not state:GetAttribute("Room") then
		return p:GetAttribute("TestSide")
	end
end
channel.ShouldDeliverCallback = function(message, recipient)
	if not message.TextSource then return false end
	local team = side(Players:GetPlayerByUserId(message.TextSource.UserId))
	return team ~= nil and team == side(Players:GetPlayerByUserId(recipient.UserId))
end
channel.Parent = chat:WaitForChild("TextChannels")
local devices = {}
local function refresh()
	for speaker,input in pairs(devices) do
		local team = side(speaker)
		local ids = {}
		for listener in pairs(devices) do
			if team and listener ~= speaker and side(listener) == team then
				table.insert(ids,listener.UserId)
			end
		end
		input:SetUserIdAccessList(ids)
	end
end
local function join(p)
	if devices[p] then return end
	task.spawn(function()
		local ok,err = pcall(channel.AddUserAsync,channel,p.UserId)
		if not ok then warn("Team text unavailable",err) end
	end)
	local input = Instance.new("AudioDeviceInput")
	input.Name = "TeamMicrophone"
	input.AccessType = Enum.AccessModifierType.Allow
	input:SetUserIdAccessList({})
	input.Player = p
	input.Parent = p
	devices[p] = input
	for _, key in {"HUDTeam","TestSide"} do p:GetAttributeChangedSignal(key):Connect(refresh) end
	refresh()
end
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(p)
	devices[p] = nil
	refresh()
end)
for _, key in {"Mode","Room"} do state:GetAttributeChangedSignal(key):Connect(refresh) end
for _, p in Players:GetPlayers() do join(p) end

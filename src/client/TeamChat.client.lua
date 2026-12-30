local Players = game:GetService("Players")
local me = Players.LocalPlayer
local chat = game:GetService("TextChatService")
local bar = chat:WaitForChild("ChatInputBarConfiguration")
local channels = chat:WaitForChild("TextChannels")
local squad = channels:WaitForChild("Squad")
local general = channels:WaitForChild("RBXGeneral")
bar.KeyboardKeyCode = Enum.KeyCode.T
-- Explicit opt-in to public chat while assigned to a squad.
local public = Instance.new("TextChatCommand")
public.Name = "SendToEveryone"
public.PrimaryAlias = "/all"
public.Triggered:Connect(function(source, text)
	if not source or source.UserId ~= me.UserId then return end
	local body = text:match("^%S+%s+(.+)")
	if body and body:match("%S") then general:SendAsync(body) end
end)
public.Parent = chat
local function target()
	if bar.IsFocused then return end
	bar.TargetTextChannel = (me:GetAttribute("HUDTeam") or me:GetAttribute("TestSide")) and squad or general
end
target()
bar:GetPropertyChangedSignal("IsFocused"):Connect(target)
me:GetAttributeChangedSignal("HUDTeam"):Connect(target)
me:GetAttributeChangedSignal("TestSide"):Connect(target)
game:GetService("UserInputService").InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.T and not bar.IsFocused then target() end
end)
squad.OnIncomingMessage = function(message)
	local props = Instance.new("TextChatMessageProperties")
	props.PrefixText = "<font color='#66D9F2'>[TEAM]</font> "..message.PrefixText
	return props
end

-- Server allowlists control access. Never play our own microphone or change mute state.
local output = Instance.new("AudioDeviceOutput")
output.Player = me
output.Parent = script
local function listen(input)
	if input.Name ~= "TeamMicrophone" or not input:IsA("AudioDeviceInput") or input.Parent == me then return end
	if input:FindFirstChild("TeamReceive") then return end
	local wire = Instance.new("Wire")
	wire.Name = "TeamReceive"
	wire.SourceInstance, wire.TargetInstance = input, output
	wire.Parent = input
end
Players.DescendantAdded:Connect(listen)
for _, p in Players:GetPlayers() do
	local input = p:FindFirstChild("TeamMicrophone")
	if input then listen(input) end
end

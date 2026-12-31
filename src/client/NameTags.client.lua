-- Names over heads: your own team's players, on your own screen only. An enemy never has one (HUDServer turns Roblox's own names off
-- for everybody), and neither does anybody for a spectator without a team.
-- In a match the team is HUDTeam, in the testing ground it's the side you picked (as in TeamChat).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local Look = require(RS:WaitForChild("Interface"))
local COLOR = Color3.fromRGB(150, 205, 255)
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local NEAR, FAR = 45, 160 -- studs: solid up to here, faintest from there on

local function teamOf(p)
	if MS:GetAttribute("Mode") == "Match" then return p:GetAttribute("HUDTeam") end
	return p:GetAttribute("TestSide")
end
local tags = {} -- player -> {gui, text, char}
local function clear(p)
	if tags[p] then tags[p].gui:Destroy(); tags[p] = nil end
end
local function wanted(p) -- the head to put it over, or nil
	local mine = teamOf(plr)
	if p == plr or mine == nil or teamOf(p) ~= mine then return nil end
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or not char:IsDescendantOf(workspace) then return nil end
	if char:GetAttribute("Downed") or char:GetAttribute("Reserve") or p:GetAttribute("InMenu") then return nil end -- (down: DownedClient's mark is there instead)
	return char:FindFirstChild("Head")
end
local function hidden(p) -- not over a replay, a menu, or the teammate whose eyes you're looking through
	return _G.KillcamOn or _G.MainMenuOpen or _G.TestMenuOpen or _G.Watching ~= nil and _G.Watching == p.Character
end
local function update()
	for _, p in ipairs(Players:GetPlayers()) do
		local head = wanted(p)
		local t = tags[p]
		if not head then clear(p); continue end
		if not t then
			local bb = Instance.new("BillboardGui"); bb.Name = "TeamName"; bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.ResetOnSpawn = false
			bb.Size = UDim2.fromOffset(180, 20); bb.StudsOffsetWorldSpace = Vector3.new(0, 1.35, 0)
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, 1); l.FontFace = FONT; l.TextSize = 15
			l.TextColor3 = COLOR; l.TextTruncate = Enum.TextTruncate.AtEnd; l.Parent = bb
			t = {gui = bb, text = l}; tags[p] = t
			bb.Parent = plr:WaitForChild("PlayerGui")
		end
		t.gui.Adornee = head
		t.gui.Enabled = not hidden(p)
		t.text.Text = p.DisplayName; t.text.TextColor3 = Look.Colour("TeamColour", COLOR)
		local far = math.clamp(((head.Position - cam.CFrame.Position).Magnitude - NEAR) / (FAR - NEAR), 0, 1)
		t.text.TextTransparency = 0.1 + 0.45 * far
		t.text.TextStrokeTransparency = 0.45 + 0.4 * far
	end
end
Players.PlayerRemoving:Connect(clear)
-- a change of side counts at once, not at the next look round
local function follow(p) for _, a in ipairs({"HUDTeam", "TestSide"}) do p:GetAttributeChangedSignal(a):Connect(update) end end
Players.PlayerAdded:Connect(follow)
for _, p in ipairs(Players:GetPlayers()) do follow(p) end
MS:GetAttributeChangedSignal("Mode"):Connect(update)
while true do
	update()
	task.wait(0.1)
end

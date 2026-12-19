-- Game rule: no jumping. (Vaulting will be its own mechanic.)
local Players = game:GetService("Players")
local function onChar(char)
	local h = char:WaitForChild("Humanoid")
	h.UseJumpPower = true
	h.JumpPower = 0
	h.JumpHeight = 0
end
Players.PlayerAdded:Connect(function(p) p.CharacterAdded:Connect(onChar); if p.Character then onChar(p.Character) end end)
for _, p in ipairs(Players:GetPlayers()) do p.CharacterAdded:Connect(onChar); if p.Character then onChar(p.Character) end end

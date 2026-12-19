local tool = script.Parent
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("MechRemotes")
local plr = Players.LocalPlayer
local equipped = false
local function show()
	if not equipped then plr:SetAttribute("AmmoText", ""); return end
	plr:SetAttribute("AmmoText", plr:GetAttribute("ChargePlanted") and "CHARGE SET: click to blow" or "BREACH CHARGE: click a wall/hatch")
end
plr:GetAttributeChangedSignal("ChargePlanted"):Connect(show)
tool.Equipped:Connect(function() equipped = true; show() end)
tool.Unequipped:Connect(function() equipped = false; show() end)
tool.Activated:Connect(function()
	if UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter then return end
	local cam = workspace.CurrentCamera
	if plr:GetAttribute("ChargePlanted") then remotes.Detonate:FireServer()
	else remotes.Plant:FireServer(cam.CFrame.Position, cam.CFrame.LookVector) end
end)

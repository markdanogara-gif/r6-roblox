-- Playtest helper for the bare-bones map. Shift = sprint, T = next spot, M = free cursor.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
player.CameraMode = Enum.CameraMode.LockFirstPerson
player.CameraMinZoomDistance = 0.5
player.CameraMaxZoomDistance = 0.5
local WALK, SPRINT = 12, 18
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
local index, sprinting, freeCursor = 1, false, false

local gui = Instance.new("ScreenGui")
gui.Name = "PlaytestHelp"
gui.ResetOnSpawn = false
local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0, 1)
label.Position = UDim2.new(0, 16, 1, -16)
label.Size = UDim2.fromOffset(420, 44)
label.BackgroundTransparency = 0.45
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.TextColor3 = Color3.fromRGB(235, 228, 215)
label.TextXAlignment = Enum.TextXAlignment.Left
label.Font = Enum.Font.Gotham
label.TextSize = 14
label.Parent = gui
local cursor = Instance.new("TextButton")
cursor.Modal = true
cursor.Visible = false
cursor.BackgroundTransparency = 1
cursor.Text = ""
cursor.Size = UDim2.fromOffset(1, 1)
cursor.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local fps = 0
local function showHelp()
	label.Text = "  Shift: sprint    T: next spot    M: free cursor\n  Spot: " .. POINTS[index][1] .. "    " .. fps .. " FPS"
end
showHelp()

local function setSpeed()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = sprinting and SPRINT or WALK
		hum.UseJumpPower = false
		hum.JumpHeight = 0
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
end
player.CharacterAdded:Connect(function(char)
	char:WaitForChild("Humanoid")
	index, sprinting = 1, false
	setSpeed()
	showHelp()
end)
setSpeed()

UIS.InputBegan:Connect(function(input, typed)
	if typed then return end
	if input.KeyCode == Enum.KeyCode.LeftShift then
		sprinting = true
		setSpeed()
	elseif input.KeyCode == Enum.KeyCode.T then
		index = index % #POINTS + 1
		local char = player.Character
		local spot = POINTS[index]
		if char then
			char:PivotTo(CFrame.new(spot[2]))
			if spot[3] then
				-- some spots face the thing worth seeing
				local camera = workspace.CurrentCamera
				camera.CFrame = CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + (spot[3] - spot[2]))
			end
		end
		showHelp()
	elseif input.KeyCode == Enum.KeyCode.M then
		freeCursor = not freeCursor
		cursor.Visible = freeCursor
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		sprinting = false
		setSpeed()
	end
end)

-- Blender-made props: built from data inside the map, nothing to import
task.spawn(function()
	local props = workspace:WaitForChild("UmbraObservatory"):WaitForChild("MeshProps", 10)
	if props then
		local problem = require(props)()
		if problem then label.Text = "  Model problem: " .. problem end
	end
end)

-- frames per second, so slow rooms are easy to spot
task.spawn(function()
	local frames = 0
	game:GetService("RunService").RenderStepped:Connect(function() frames += 1 end)
	while true do
		frames = 0
		task.wait(1)
		fps = frames
		if not string.find(label.Text, "problem") then showHelp() end
	end
end)

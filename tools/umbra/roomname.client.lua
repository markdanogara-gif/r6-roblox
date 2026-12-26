-- Shows the floor and room you are in, under the minimap (playtest aid).
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "RoomName"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
local label = Instance.new("TextLabel")
label.BackgroundColor3 = Color3.fromRGB(26, 26, 30)
label.BackgroundTransparency = 0.42
label.BorderSizePixel = 0
label.TextColor3 = Color3.fromRGB(240, 240, 240)
label.Font = Enum.Font.GothamMedium
label.TextScaled = true
label.Parent = gui
local limit = Instance.new("UITextSizeConstraint")
limit.MaxTextSize = 20
limit.Parent = label
gui.Parent = player:WaitForChild("PlayerGui")

local function inside(poly, x, z)
	local hit, n = false, #poly
	local jx, jz = poly[n - 1], poly[n]
	for i = 1, n, 2 do
		local ix, iz = poly[i], poly[i + 1]
		if (iz > z) ~= (jz > z) and x < (jx - ix) * (z - iz) / (jz - iz) + ix then hit = not hit end
		jx, jz = ix, iz
	end
	return hit
end

while true do
	local cam = workspace.CurrentCamera
	local k = cam and cam.ViewportSize.Y / 1080 or 1
	label.Position = UDim2.fromOffset(40 * k, 376 * k)
	label.Size = UDim2.fromOffset(290 * k, 32 * k)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		local p, text = root.Position, "Outside"
		for _, r in ipairs(ROOMS) do
			local h = p.Y - r[3]
			if h > 0 and h < 9 and inside(r[4], p.X, p.Z) then
				text = r[2] .. ": " .. r[1]
				break
			end
		end
		label.Text = text
	end
	task.wait(0.2)
end

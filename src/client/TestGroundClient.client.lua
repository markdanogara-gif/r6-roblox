-- Testing ground HUD: the objective box above the minimap, an orange marker with the distance over every target
-- left in the house, and the key hints, as in references/bullet-holes-dec24-ref.png. The drill itself is on the
-- server (TestGround), which keeps MatchState.HouseFloor / HouseLeft / HouseTotal up to date.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Binds = require(RS:WaitForChild("Binds"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local ORANGE, WHITE = Color3.fromRGB(244, 128, 42), Color3.fromRGB(245, 245, 240)
local FAM = "rbxasset://fonts/families/BuilderSans.json"
local FB, FM = Font.new(FAM, Enum.FontWeight.Bold), Font.new(FAM, Enum.FontWeight.Medium)
local FN = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.SemiBold)
local METRE = 0.3 -- metres in a stud, for the distances

local gui = Instance.new("ScreenGui"); gui.Name = "TestGroundHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 2
gui.Enabled = false
local root = Instance.new("Frame"); root.BackgroundTransparency = 1; root.Parent = gui
local scale = Instance.new("UIScale"); scale.Parent = root
local function resize()
	local v = cam.ViewportSize
	scale.Scale = math.max(v.Y, 1) / 1080; root.Size = UDim2.fromOffset(v.X / scale.Scale, v.Y / scale.Scale)
end
resize(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
local function text(parent, size, font, color, pos, sz, align)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.TextSize = size; t.FontFace = font; t.TextColor3 = color
	t.Position = pos; t.Size = sz; t.TextXAlignment = align or Enum.TextXAlignment.Left; t.Text = ""; t.Parent = parent
	return t
end
local function frame(parent, color, tr, pos, size)
	local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = color; f.BackgroundTransparency = tr; f.Position = pos; f.Size = size
	f.Parent = parent; return f
end

-- objective: light box with a tick square
local goal = frame(root, Color3.fromRGB(226, 227, 225), 0.08, UDim2.fromOffset(40, 72), UDim2.fromOffset(396, 48))
local tick = frame(goal, WHITE, 1, UDim2.fromOffset(14, 14), UDim2.fromOffset(20, 20))
local ts = Instance.new("UIStroke"); ts.Color = Color3.fromRGB(30, 32, 36); ts.Thickness = 2; ts.Parent = tick
local tickFill = frame(tick, ORANGE, 0, UDim2.fromOffset(4, 4), UDim2.fromOffset(12, 12))
local goalText = text(goal, 19, FM, Color3.fromRGB(26, 28, 32), UDim2.fromOffset(48, 0), UDim2.new(1, -56, 1, 0)); goalText.RichText = true

-- hints on the right
local hints = {}
for i, d in ipairs({{"TargetPing", "to toggle target markers."}, {"TestMenu", "to change side or loadout."}}) do
	hints[i] = {text(root, 18, FM, WHITE, UDim2.new(1, -462, 0.4, (i - 1) * 28), UDim2.fromOffset(400, 24), Enum.TextXAlignment.Right), d[1], d[2]}
	hints[i][1].RichText = true; hints[i][1].TextStrokeTransparency = 0.7
end

-- banner when the house is empty
local banner = text(root, 64, FN, WHITE, UDim2.new(0.5, -400, 0.24, 0), UDim2.fromOffset(800, 70), Enum.TextXAlignment.Center)
banner.TextStrokeTransparency = 0.6
local under = text(root, 22, FM, ORANGE, UDim2.new(0.5, -400, 0.24, 72), UDim2.fromOffset(800, 28), Enum.TextXAlignment.Center)
under.TextStrokeTransparency = 0.7

local function active() return MS:GetAttribute("Mode") ~= "Match" and not plr:GetAttribute("InMenu") and MS:GetAttribute("HouseFloor") ~= nil end
local function refresh()
	local floorName, left, total = MS:GetAttribute("HouseFloor"), MS:GetAttribute("HouseLeft") or 0, MS:GetAttribute("HouseTotal") or 0
	gui.Enabled = active()
	local clear = floorName == "CLEAR"
	tickFill.Visible = clear
	goalText.Text = clear and "House cleared" or string.format("Eliminate <b>%d / %d</b> targets in <b>%s</b>", total - left, total, floorName or "")
	banner.Text = clear and "HOUSE CLEARED" or ""; under.Text = clear and "New targets in a few seconds" or ""
	for _, h in ipairs(hints) do h[1].Text = "Press <font color=\"#F4802A\"><b>[" .. Binds.label(h[2]) .. "]</b></font> " .. h[3] end
end
MS.AttributeChanged:Connect(function(a) if a ~= "TimeLeft" then refresh() end end)
plr.AttributeChanged:Connect(refresh)

-- ===== target markers =====
local markers, shown = {}, true
local function add(model)
	local head = model:WaitForChild("Head", 5)
	if not head or markers[model] then return end
	local bb = Instance.new("BillboardGui"); bb.Name = "TargetMarker"; bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.ResetOnSpawn = false
	bb.Size = UDim2.fromOffset(60, 44); bb.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0); bb.SizeOffset = Vector2.new(0, 0.5); bb.MaxDistance = 1000; bb.Adornee = head
	local t = text(bb, 13, FB, WHITE, UDim2.fromOffset(0, 0), UDim2.fromOffset(60, 16), Enum.TextXAlignment.Center); t.TextStrokeTransparency = 0.5
	local pin = frame(bb, ORANGE, 0, UDim2.fromOffset(22, 18), UDim2.fromOffset(16, 16)); pin.Rotation = 45
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 3); c.Parent = pin
	local dot = frame(pin, WHITE, 0, UDim2.fromOffset(5, 5), UDim2.fromOffset(6, 6))
	local c2 = Instance.new("UICorner"); c2.CornerRadius = UDim.new(1, 0); c2.Parent = dot
	bb.Parent = plr.PlayerGui
	markers[model] = {bb, t, head}
end
local function drop(model) if markers[model] then markers[model][1]:Destroy(); markers[model] = nil end end
CS:GetInstanceAddedSignal("RangeTarget"):Connect(add)
CS:GetInstanceRemovedSignal("RangeTarget"):Connect(drop)
for _,m in ipairs(CS:GetTagged("RangeTarget")) do task.spawn(add,m) end
CS:GetInstanceAddedSignal("HouseTarget"):Connect(add)
CS:GetInstanceRemovedSignal("HouseTarget"):Connect(drop)
for _, m in ipairs(CS:GetTagged("HouseTarget")) do task.spawn(add, m) end
UIS.InputBegan:Connect(function(i, gp) if MS:GetAttribute("Mode") ~= "Match" and not UIS:GetFocusedTextBox() and (not gp or i.KeyCode == Enum.KeyCode.Tab) and Binds.is(i, "TargetPing") and not _G.MechMenuOpen then shown = not shown end end)
RunService.RenderStepped:Connect(function()
	local on = shown and (active() or (plr:GetAttribute("InRange") and not plr:GetAttribute("InMenu") and MS:GetAttribute("Mode")~="Match")) or false
	for _, m in pairs(markers) do
		m[1].Enabled = on
		if on then m[2].Text = math.floor((m[3].Position - cam.CFrame.Position).Magnitude * METRE + 0.5) .. "m" end
	end
end)
gui.Parent = plr:WaitForChild("PlayerGui")
refresh()

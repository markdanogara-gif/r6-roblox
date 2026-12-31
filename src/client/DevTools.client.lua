-- The game owner's cheats, for nobody else (DevTools on the server gives the DevCheats attribute, in ranked, Custom Games and Studio).
--   F2  wallhack: every living enemy outlined through walls
--   F3  soft aim: while you aim or fire, the view is pulled gently onto the enemy nearest the crosshair, if you could really see them
-- Both start switched off every time you join. The numbers are guesses, there to be tuned.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local plr, cam = Players.LocalPlayer, workspace.CurrentCamera
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local Binds = require(RS:WaitForChild("Binds"))
local CONE = math.rad(7)   -- how far from the crosshair somebody may be
local RANGE = 300          -- studs
local PULL, MOST = 7, math.rad(70) -- share of the way per second, and the quickest it ever turns
local RED = Color3.fromRGB(255, 60, 50)

local walls, soft = false, false
local held = {}            -- Aim, Fire: held down now
local marks = {}           -- character -> Highlight
local gui, label

local function allowed() return plr:GetAttribute("DevCheats") == true end
local function busy() return _G.KillcamOn or _G.MainMenuOpen or _G.TestMenuOpen or _G.MechMenuOpen or _G.CamsOpen or _G.Watching ~= nil end
local function teamOf(x) -- a player or a bot
	if MS:GetAttribute("Mode") == "Match" then return x:GetAttribute("HUDTeam") end
	return x:GetAttribute("TestSide")
end
local function alive(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and char:IsDescendantOf(workspace) and not char:GetAttribute("Reserve")
end
local function enemies()
	local list, mine = {}, teamOf(plr)
	if mine == nil then return list end
	for _, p in ipairs(Players:GetPlayers()) do
		local t = teamOf(p)
		if p ~= plr and t ~= nil and t ~= mine and not p:GetAttribute("InMenu") and alive(p.Character) then table.insert(list, p.Character) end
	end
	for _, b in ipairs(CS:GetTagged("MatchBot")) do
		if teamOf(b) ~= mine and alive(b) then table.insert(list, b) end
	end
	return list
end

-- ===== wallhack =====
local function unmark(char) marks[char]:Destroy(); marks[char] = nil end
local function mark()
	local want = {}
	if walls and allowed() and not busy() then
		for _, char in ipairs(enemies()) do
			local body = _G.OperatorBody and _G.OperatorBody(char)
			want[char] = body and body.model or char
		end
	end
	for char in pairs(marks) do if not want[char] then unmark(char) end end
	for char, model in pairs(want) do
		local h = marks[char]
		if not h then
			h = Instance.new("Highlight"); h.Name = "DevMark"; h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.FillColor = RED; h.OutlineColor = RED; h.FillTransparency = 0.6; h.OutlineTransparency = 0
			h.Parent = gui; marks[char] = h
		end
		if h.Adornee ~= model then h.Adornee = model end
	end
end

-- ===== soft aim =====
local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
local function headOf(char) -- where the head is drawn
	local body = _G.OperatorBody and _G.OperatorBody(char)
	local j = body and body.joints
	if j and typeof(j.head) == "Vector3" then return j.head end
	local head = char:FindFirstChild("Head")
	return head and head.Position
end
local function target()
	local from, look = cam.CFrame.Position, cam.CFrame.LookVector
	local best, bestAt = CONE, nil
	params.FilterDescendantsInstances = {plr.Character, cam}
	if _G.OperatorChars then params:AddToFilter(_G.OperatorChars()) end
	local list = enemies()
	params:AddToFilter(list)
	for _, char in ipairs(list) do
		local at = headOf(char)
		local to = at and at - from
		if to and to.Magnitude > 1 and to.Magnitude < RANGE then
			local off = math.acos(math.clamp(to.Unit:Dot(look), -1, 1))
			if off < best and not workspace:Raycast(from, to, params) then best, bestAt = off, at end
		end
	end
	return bestAt
end
-- after the view has turned by your own hand and by the recoil (GunCamera), before the gun is drawn
RunService:BindToRenderStep("DevAim", Enum.RenderPriority.Camera.Value + 3, function(dt)
	if not soft or not (held.Aim or held.Fire) or not allowed() or busy() then return end
	if UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter or cam.CameraType == Enum.CameraType.Scriptable then return end
	local char = plr.Character
	if not alive(char) or char:GetAttribute("Downed") or not char:FindFirstChildOfClass("Tool") then return end
	local at = target()
	if not at then return end
	local eye = cam.CFrame.Position
	local pitch, yaw, roll = cam.CFrame:ToEulerAnglesYXZ()
	local p2, y2 = CFrame.lookAt(eye, at):ToEulerAnglesYXZ()
	local dp, dy = p2 - pitch, (y2 - yaw + math.pi) % (2 * math.pi) - math.pi
	local far = math.sqrt(dp * dp + dy * dy)
	if far < 1e-5 then return end
	local k = math.min(1 - math.exp(-PULL * dt), MOST * dt / far)
	cam.CFrame = CFrame.new(eye) * CFrame.fromEulerAnglesYXZ(pitch + dp * k, yaw + dy * k, roll)
end)

-- ===== switching them =====
local function show()
	local list = {}
	if walls then table.insert(list, "F2 WALLHACK ON") end
	if soft then table.insert(list, "F3 SOFT AIM ON") end
	label.Text = table.concat(list, "    ")
	label.Visible = allowed() and #list > 0
	mark()
end
gui = Instance.new("ScreenGui"); gui.Name = "DevTools"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 40
label = Instance.new("TextLabel"); label.BackgroundTransparency = 1; label.Size = UDim2.fromOffset(500, 20); label.Position = UDim2.new(0, 16, 0.5, 0)
label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold); label.TextSize = 16; label.TextColor3 = RED
label.TextStrokeTransparency = 0.5; label.TextXAlignment = Enum.TextXAlignment.Left; label.Visible = false; label.Parent = gui
gui.Parent = plr:WaitForChild("PlayerGui")

UIS.InputBegan:Connect(function(i)
	for _, n in ipairs({"Aim", "Fire"}) do if Binds.is(i, n) then held[n] = true end end
	if not allowed() or UIS:GetFocusedTextBox() then return end
	if i.KeyCode == Enum.KeyCode.F2 then walls = not walls; show()
	elseif i.KeyCode == Enum.KeyCode.F3 then soft = not soft; show() end
end)
UIS.InputEnded:Connect(function(i)
	for _, n in ipairs({"Aim", "Fire"}) do if Binds.is(i, n) then held[n] = nil end end
end)
plr:GetAttributeChangedSignal("DevCheats"):Connect(function()
	if not allowed() then walls, soft = false, false end
	show()
end)
while true do
	mark()
	task.wait(0.1)
end

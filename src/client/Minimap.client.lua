-- Minimap (top left). Moved out of GameHUD; being rebuilt.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
--[[ old code for reference:
-- ============================================================
-- MINIMAP (top left): drawn from the map's own parts around you, on your floor, turning with you
-- (you are the red arrow, always pointing up). Walls = solid white lines with end caps, soft walls dashed,
-- windows thin, doorways are gaps (door slots are not solid), furniture / cover outlined.
-- ============================================================
local MM_SIZE, MM_SCALE, MM_RANGE = 230, 5.5, 46     -- px, px per stud, studs gathered around you
local mmFrame = box(root, UDim2.fromOffset(40, 40), UDim2.fromOffset(MM_SIZE, MM_SIZE), WHITE, 1, "Minimap")
local mmCanvas = Instance.new("CanvasGroup")
mmCanvas.Size = UDim2.fromScale(1, 1); mmCanvas.BackgroundColor3 = Color3.fromRGB(26, 26, 30); mmCanvas.BackgroundTransparency = 0.42
mmCanvas.BorderSizePixel = 0; mmCanvas.Parent = mmFrame
stroke(mmFrame, Color3.fromRGB(235, 238, 240), 1.5, 0.15)
local mmPivot = box(mmCanvas, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(0, 0), WHITE, 1, "Pivot")
local mmWorld = box(mmPivot, UDim2.fromOffset(0, 0), UDim2.fromOffset(0, 0), WHITE, 1, "World")
do -- player arrow (red arrowhead, notched back)
	local a = canvas(mmFrame, UDim2.fromScale(0.5, 0.5), 20, 22)
	a.ZIndex = 5
	for i = 0, 10 do
		local w = 2 + i * 1.6
		local r = rect(a, 10 - w / 2, 1 + i * 1.6, w, 2, Color3.fromRGB(230, 30, 30)); r.ZIndex = 6
	end
	local notch = rect(a, 6, 15, 8, 4, Color3.fromRGB(230, 30, 30)); notch.Visible = false
end
local MM_WHITE = Color3.fromRGB(240, 240, 240)
local function mmLine(x, z, len, th, angDeg, tr)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0
	f.BackgroundColor3 = MM_WHITE; f.BackgroundTransparency = tr or 0
	f.Position = UDim2.fromOffset(x * MM_SCALE, z * MM_SCALE)
	f.Size = UDim2.fromOffset(math.max(1, len * MM_SCALE), th)
	f.Rotation = angDeg; f.Parent = mmWorld
	return f
end
local mmSoft = {}
for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("BasePart") and d:GetAttribute("SoftPanel") then table.insert(mmSoft, d) end end
workspace.DescendantAdded:Connect(function(d) if d:IsA("BasePart") and d:GetAttribute("SoftPanel") then table.insert(mmSoft, d) end end)
local function mmSkip(p)
	if p:GetAttribute("Plank") or p:GetAttribute("Glass") == nil and p.Transparency >= 0.95 and not p:GetAttribute("SoftPanel") then return true end
	if p.Name == "Chip" or p.Name == "Flap" or p.Name == "BulletMark" or p.Name == "Blocker" then return true end
	local m = p:FindFirstAncestorOfClass("Model")
	if m and m:FindFirstChildOfClass("Humanoid") then return true end
	return false
end
local function mmBuild(here, floorY)
	mmWorld:ClearAllChildren()
	local sliceLo, sliceHi = floorY + 1.5, floorY + 5.5   -- a horizontal cut through the floor you stand on
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {plr.Character, cam}
	local centre = Vector3.new(here.X, (sliceLo + sliceHi) / 2, here.Z)
	local parts = workspace:GetPartBoundsInBox(CFrame.new(centre), Vector3.new(MM_RANGE * 2, sliceHi - sliceLo, MM_RANGE * 2), params)
	-- soft walls stop answering queries once they've been shot open (their layers take over), so add them from the list
	for _, p in ipairs(mmSoft) do
		if p.Parent and math.abs(p.Position.X - here.X) < MM_RANGE + 6 and math.abs(p.Position.Z - here.Z) < MM_RANGE + 6 then
			table.insert(parts, p)
		end
	end
	local done = {}
	for _, p in ipairs(parts) do
		if not done[p] and p.Anchored and not mmSkip(p) and (p.CanCollide or p:GetAttribute("SoftPanel") or p:GetAttribute("Glass")) then
			done[p] = true
			local cf, sz = p.CFrame, p.Size
			-- only upright-ish parts; take the two horizontal extents
			local rx, rz = cf.RightVector, cf.LookVector
			if math.abs(cf.UpVector.Y) > 0.9 then
				local top = p.Position.Y + sz.Y / 2
				local bottom = p.Position.Y - sz.Y / 2
				if top > sliceLo and bottom < sliceHi and sz.Y > 0.8 then
					local x, z = p.Position.X, p.Position.Z
					local ex, ez = sz.X, sz.Z
					local long, thin, dir = ex, ez, rx
					if ez > ex then long, thin, dir = ez, ex, rz end
					local ang = math.deg(math.atan2(dir.Z, dir.X))
					local tall = top - math.max(bottom, floorY) >= 4
					if p:GetAttribute("Glass") then
						mmLine(x, z, long, 1.5, ang, 0.15)
					elseif p:GetAttribute("SoftPanel") and thin <= 1.6 then
						-- dashed: soft (destructible) wall
						local n = math.max(1, math.floor(long / 1.5))
						local step = long / n
						for i = 0, n - 1 do
							local off = -long / 2 + step * (i + 0.5)
							mmLine(x + dir.X * off, z + dir.Z * off, step * 0.6, 3, ang)
						end
					elseif thin <= 1.6 and long >= 1.5 and tall then
						mmLine(x, z, long, 4, ang)
						-- end caps (slightly wider squares) like the reference
						for _, sgn in ipairs({-1, 1}) do
							local cx, cz = x + dir.X * sgn * (long / 2 - 0.15), z + dir.Z * sgn * (long / 2 - 0.15)
							mmLine(cx, cz, 0.5, 8, ang)
						end
					elseif long >= 1 and long <= 14 and top < floorY + 9 and not tall then
						-- furniture / cover: outlined box
						local f = mmLine(x, z, ex, ez * MM_SCALE, math.deg(math.atan2(rx.Z, rx.X)), 1)
						local st = Instance.new("UIStroke"); st.Color = MM_WHITE; st.Thickness = 2; st.Transparency = 0.1; st.Parent = f
					end
				end
			end
		end
	end
end
do
	local lastBuild, lastPos, lastFloor = 0, nil, nil
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	RunService.RenderStepped:Connect(function()
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local here = hrp.Position
		local now = os.clock()
		if not lastPos or now - lastBuild > 2 or (here - lastPos).Magnitude > 12 then
			rp.FilterDescendantsInstances = {char, cam}
			local res = workspace:Raycast(here, Vector3.new(0, -12, 0), rp)
			local floorY = res and res.Position.Y or (here.Y - 3)
			if not lastFloor or math.abs(floorY - lastFloor) > 3 or now - lastBuild > 2 or (here - lastPos).Magnitude > 12 then
				mmBuild(here, floorY)
				lastBuild, lastPos, lastFloor = now, here, floorY
			end
		end
		local lv = cam.CFrame.LookVector
		local hd = math.deg(math.atan2(lv.X, -lv.Z))
		mmPivot.Rotation = -hd
		mmWorld.Position = UDim2.fromOffset(-here.X * MM_SCALE, -here.Z * MM_SCALE)
	end)
end

]]

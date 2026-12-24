-- Rappelling, attackers only.
--   Hold Vault (Space) facing the outside of a tall wall, or at the edge of its roof, to hook on.
--   W / S up and down, A / D along the wall, hold Sprint to go faster, Crouch (C) turns you upside down and back.
--   Vault (Space) at a window or door swings you in, through the glass and any barricade. At the top it takes you onto
--   the roof, near the ground it drops you. The view stays level; the body leans out from the wall with its feet on it.
-- _G.Rappelling = true while on the rope. FPControls passes the Vault key on through _G.RappelKey(down), which returns
-- true when it was used here. The rope everyone sees is made by RappelServer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local Binds = require(RS:WaitForChild("Binds"))
local Sfx = require(RS:WaitForChild("Sfx"))
local remotes = RS:WaitForChild("MechRemotes")
local rappel = remotes:WaitForChild("Rappel")
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local UP = Vector3.yAxis

local OUT = 2.3          -- how far the body hangs from the wall
local MIN_WALL = 8       -- only walls at least this tall
local SPEED, FAST, SIDE = 6.5, 11, 5.5
local HOLD = 0.35        -- how long to hold the key to hook on

local gui = Instance.new("ScreenGui"); gui.Name = "RappelHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 4; gui.Parent = plr:WaitForChild("PlayerGui")
local hint = Instance.new("TextLabel"); hint.BackgroundTransparency = 1; hint.AnchorPoint = Vector2.new(0.5, 0); hint.Position = UDim2.new(0.5, 0, 0.5, 130); hint.Size = UDim2.fromOffset(600, 20)
hint.Font = Enum.Font.GothamBold; hint.TextSize = 14; hint.TextColor3 = Color3.new(1, 1, 1); hint.TextStrokeTransparency = 0.6; hint.Text = ""; hint.Parent = gui
local bar = Instance.new("Frame"); bar.AnchorPoint = Vector2.new(0.5, 0); bar.Position = UDim2.new(0.5, 0, 0.5, 154); bar.Size = UDim2.fromOffset(120, 4); bar.BackgroundColor3 = Color3.new(0, 0, 0); bar.BackgroundTransparency = 0.45; bar.BorderSizePixel = 0; bar.Visible = false; bar.Parent = gui
local fill = Instance.new("Frame"); fill.Size = UDim2.fromScale(0, 1); fill.BackgroundColor3 = Color3.new(1, 1, 1); fill.BorderSizePixel = 0; fill.Parent = bar

local function body()
	local c = plr.Character
	local h, r = c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 then return c, h, r end
end
local gadgets = workspace:WaitForChild("Gadgets")
local function solid(more)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
	local list = {plr.Character, cam, gadgets}
	for _, x in ipairs(more or {}) do table.insert(list, x) end
	rp.FilterDescendantsInstances = list
	return rp
end
local function breakable(pos, r) -- windows and barricade slats near here
	local t = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, r)) do
		if p:GetAttribute("Glass") or p.CollisionGroup == "BarricadeSlat" then table.insert(t, p) end
	end
	return t
end

-- ===== where you can hook on =====
local function wallFrom(point, n, rp) -- the wall's outside face at a point -> what the rope needs
	n = V(n.X, 0, n.Z); if n.Magnitude < 0.9 then return end
	n = n.Unit
	local out = point + n * 1.2
	if workspace:Raycast(out, V(0, 80, 0), rp) then return end -- something overhead: not an outside wall
	local top = workspace:Raycast(point - n * 0.7 + V(0, 80, 0), V(0, -90, 0), rp)
	local ground = workspace:Raycast(out, V(0, -80, 0), rp)
	if not top or not ground or top.Position.Y - ground.Position.Y < MIN_WALL then return end
	return {point = point, n = n, t = (-n):Cross(UP).Unit, top = top.Position.Y, ground = ground.Position.Y}
end
local function find()
	local char, hum, root = body()
	if not char or plr:GetAttribute("TestSide") ~= "Attack" or MS:GetAttribute("Mode") == "Match" or plr:GetAttribute("InMenu") then return end
	if _G.MechMenuOpen or _G.GadgetBusy or plr:GetAttribute("Vaulting") or root.Anchored then return end
	local look = V(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	if look.Magnitude < 0.05 then return end
	look = look.Unit
	local rp = solid()
	local floor = workspace:Raycast(root.Position, V(0, -8, 0), rp)
	if not floor then return end
	for _, h in ipairs({0, 1.5, -1.5}) do
		local hit = workspace:Raycast(root.Position + V(0, h, 0), look * 4, rp)
		if hit and hit.Normal:Dot(-look) > 0.5 and not hit.Instance:GetAttribute("Glass") then
			local w = wallFrom(hit.Position, hit.Normal, rp)
			if w and w.top - floor.Position.Y >= MIN_WALL then w.from = "ground"; w.off = root.Position.Y - floor.Position.Y; return w end
			return
		end
	end
	for d = 0.8, 4, 0.4 do -- a roof edge ahead
		local q = root.Position + look * d
		if not workspace:Raycast(q, V(0, -(root.Position.Y - floor.Position.Y) - MIN_WALL, 0), rp) then
			local hit = workspace:Raycast(V(q.X, floor.Position.Y - 2, q.Z) + look * 1.2, -look * 7, rp)
			local w = hit and hit.Normal:Dot(look) > 0.5 and wallFrom(hit.Position, hit.Normal, rp)
			if w then w.from = "roof"; w.off = root.Position.Y - floor.Position.Y; return w end
			return
		end
	end
end

-- ===== on the rope =====
local on -- {w, s, y, inv, wantInv, busy, hold (LinearVelocity)}
local function pose(o) -- where the body is and how it's turned
	local w = o.w
	local p = V(w.point.X, o.y, w.point.Z) + w.t * o.s + w.n * OUT
	return CFrame.lookAt(p, p - w.n) * ANG(rad(22) + rad(136) * o.inv, 0, 0)
end
local groups
local function noClip(char, yes)
	if yes then
		groups = {}
		for _, p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") then groups[p] = p.CollisionGroup; p.CollisionGroup = "Vaulting" end end
	elseif groups then
		for p, g in pairs(groups) do if p.Parent then p.CollisionGroup = g end end
		groups = nil
	end
end
local function path(root, pts) -- pts: {cframe, seconds}, eased between
	local from = root.CFrame
	for _, p in ipairs(pts) do
		local t0 = os.clock()
		repeat
			RunService.RenderStepped:Wait()
			local a = math.min(1, (os.clock() - t0) / p[2])
			if not root.Parent then return end
			root.CFrame = from:Lerp(p[1], a * a * (3 - 2 * a)); root.AssemblyLinearVelocity = Vector3.zero
		until a >= 1
		from = p[1]
	end
end
local function release(push)
	local o = on
	if not o then return end
	on = nil; _G.Rappelling = nil
	plr:SetAttribute("Rappelling", nil)
	rappel:FireServer("Stop")
	if o.hold then o.hold:Destroy() end
	local char, hum, root = body()
	if char then
		noClip(char, false)
		local look = V(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if look.Magnitude < 0.05 then look = -o.w.n end
		root.CFrame = CFrame.lookAt(root.Position, root.Position + look)
		root.AssemblyLinearVelocity = push or Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	else groups = nil end
end
local function hookOn(w)
	local char, hum, root = body()
	if on or not char then return end
	if _G.StandUp and not _G.StandUp() then return end
	local s = (root.Position - w.point):Dot(w.t)
	on = {w = w, s = s, y = w.from == "roof" and w.top - 1.2 or root.Position.Y + 2.2, inv = 0, wantInv = 0, busy = true}
	_G.Rappelling = true
	plr:SetAttribute("Rappelling", true)
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	noClip(char, true)
	local a = Instance.new("Attachment"); a.Name = "RappelHold"; a.Parent = root
	local lv = Instance.new("LinearVelocity"); lv.Attachment0 = a; lv.VectorVelocity = Vector3.zero; lv.MaxForce = math.huge; lv.RelativeTo = Enum.ActuatorRelativeTo.World; lv.Parent = a
	on.hold = a
	rappel:FireServer("Start", w.point, w.n, w.top)
	Sfx.Play("RappelHook", root)
	local to = pose(on)
	if w.from == "roof" then
		local edge = V(w.point.X, w.top + w.off, w.point.Z) + w.t * s
		path(root, {{CFrame.lookAt(edge + w.n * 0.4, edge - w.n), 0.35}, {to, 0.45}})
	else path(root, {{to, 0.4}}) end
	if on then on.busy = false end
end
local function onRoof()
	local char, hum, root = body()
	local o = on
	if not o or o.busy then return end
	local w = o.w
	o.busy = true
	local edge = V(w.point.X, w.top + w.off + 0.25, w.point.Z) + w.t * o.s
	local rp = solid()
	if workspace:Raycast(edge - w.n * 1.6, V(0, 2.6, 0), rp) then o.busy = false; return end
	Sfx.Play("RappelClimb", root)
	path(root, {{CFrame.lookAt(edge + w.n * 1.4, edge - w.n * 5), 0.3}, {CFrame.lookAt(edge - w.n * 1.8, edge - w.n * 5), 0.3}})
	release()
end
local function opening() -- a window or doorway you'd fit through from here
	local o = on
	local w, root = o.w, select(3, body())
	if not root then return end
	local mid = V(w.point.X, o.y, w.point.Z) + w.t * o.s
	local soft = breakable(mid, 7)
	local rp = solid(soft)
	for _, dy in ipairs({0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2, -2, 2.5, -2.5, 3, -3}) do
		for _, ds in ipairs({0, 0.7, -0.7, 1.4, -1.4}) do
			local at = mid + V(0, dy, 0) + w.t * ds
			if not workspace:Blockcast(CFrame.lookAt(at + w.n * OUT, at), V(1.5, 2.4, 0.8), -w.n * (OUT + 2.4), rp) then
				local inside = at - w.n * 2.2
				local floor = workspace:Raycast(inside, V(0, -9, 0), rp)
				local roofed = workspace:Raycast(inside, V(0, 30, 0), rp)
				if floor and roofed then
					local smash = {}
					for _, p in ipairs(soft) do
						local l = CFrame.lookAt(at, at - w.n):PointToObjectSpace(p.Position)
						if math.abs(l.X) < p.Size.X / 2 + 1.2 and math.abs(l.Y) < p.Size.Y / 2 + 1.8 and math.abs(l.Z) < 2 then table.insert(smash, p) end
					end
					return at, floor.Position, smash
				end
			end
		end
	end
end
local function swingIn()
	local o = on
	if o.busy then return true end
	local at, floor, smash = opening()
	if not at then return false end
	local char, hum, root = body()
	o.busy = true
	local w = o.w
	local face = function(p) return CFrame.lookAt(p, p - w.n) end
	Sfx.Play("RappelSwing", root)
	path(root, {{face(at + w.n * (OUT + 1.6)) * ANG(rad(18), 0, 0), 0.22}})
	for _, p in ipairs(smash) do rappel:FireServer("Break", p, -w.n) end
	local land = floor + V(0, w.off + 0.05, 0)
	path(root, {{face(at + w.n * 0.4) * ANG(rad(30), 0, 0), 0.16}, {face(at - w.n * 1.2) * ANG(rad(10), 0, 0), 0.14}, {face(land), 0.16}})
	release(-w.n * 3)
	return true
end

-- the Vault key, passed on by FPControls
local holding, ready
_G.RappelKey = function(down)
	if not down then holding = nil; return on ~= nil end
	if not on then
		if ready then holding = os.clock() end
		return false
	end
	if on.busy then return true end
	local o = on
	task.spawn(function()
		if o.y > o.w.top - 3.2 and o.inv < 0.5 then onRoof()
		elseif swingIn() then
		elseif o.y - o.w.ground < o.w.off + 3.5 then release() end
	end)
	return true
end
UIS.InputBegan:Connect(function(i, gp)
	if gp or not on or on.busy or _G.MechMenuOpen then return end
	if Binds.is(i, "Crouch") then
		on.wantInv = 1 - on.wantInv
		Sfx.Play("RappelTurn", select(3, body()))
	end
end)
plr.CharacterAdded:Connect(function() on = nil; _G.Rappelling = nil; groups = nil; holding = nil; plr:SetAttribute("Rappelling", nil) end)

local lastLook, creak = 0, 0
RunService:BindToRenderStep("Rappel", Enum.RenderPriority.Camera.Value - 2, function(dt)
	dt = math.min(dt, 0.1)
	if not on then
		if os.clock() - lastLook > 0.12 then lastLook = os.clock(); ready = find() end
		if holding and ready then
			local k = (os.clock() - holding) / HOLD
			fill.Size = UDim2.fromScale(math.min(1, k), 1)
			if k >= 1 then holding = nil; local w = ready; task.spawn(hookOn, w) end
		elseif holding then holding = nil end
		bar.Visible = holding ~= nil
		hint.Text = ready and ("HOLD " .. Binds.label("Vault") .. " TO RAPPEL") or ""
		return
	end
	bar.Visible = false
	local o = on
	local char, hum, root = body()
	if not char then release(); return end
	if o.busy then hint.Text = ""; return end
	local w = o.w
	o.inv += math.clamp(o.wantInv - o.inv, -dt * 2.4, dt * 2.4)
	local x, y = 0, 0
	if not _G.MechMenuOpen then
		x = (UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
		y = (UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
	end
	local fast = Binds.down("Sprint")
	local rp = solid()
	if x ~= 0 then
		local s = o.s + x * SIDE * dt
		-- still in front of the wall there? (an opening doesn't count as the end of it)
		local p = V(w.point.X, o.y, w.point.Z) + w.t * (s + x * 0.8) + w.n * 1.4
		local wall = false
		for _, off in ipairs({0, 2.6, -2.6, 4.5, -4.5}) do
			local q = p + V(0, off, 0)
			if q.Y < w.top - 0.1 and q.Y > w.ground + 0.1 and workspace:Raycast(q, -w.n * 2.6, rp) then wall = true; break end
		end
		local here = pose(o).Position
		if wall and not workspace:Spherecast(here, 0.8, w.t * x * (SIDE * dt + 0.3), rp) then o.s = s end
	end
	if y ~= 0 then
		local ny = o.y + y * (fast and FAST or SPEED) * dt
		local here = pose(o).Position
		if y > 0 then o.y = math.min(ny, w.top - 0.9)
		else
			local floor = workspace:Spherecast(here, 0.7, V(0, -(w.off + 0.6), 0), rp)
			if floor and o.wantInv == 0 then release(); return end -- feet on the ground
			local under = workspace:Spherecast(here, 0.7, V(0, -4.2, 0), rp)
			if not (under and o.inv > 0) then o.y = ny end
		end
	end
	if (x ~= 0 or y ~= 0) and os.clock() > creak then creak = os.clock() + (fast and 0.32 or 0.5); Sfx.Play("RappelStep", root) end
	root.CFrame = pose(o); root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
	if os.clock() - lastLook > 0.15 then
		lastLook = os.clock()
		local k = Binds.label("Vault")
		o.tip = o.y > w.top - 3.2 and o.inv < 0.5 and (k .. "  CLIMB ONTO THE ROOF") or opening() and (k .. "  GO IN") or o.y - w.ground < w.off + 3.5 and (k .. "  LET GO")
			or ("W / S  CLIMB     A / D  SIDEWAYS     " .. Binds.label("Crouch") .. (o.wantInv == 0 and "  UPSIDE DOWN" or "  TURN UPRIGHT"))
		hint.Text = o.tip
	end
end)

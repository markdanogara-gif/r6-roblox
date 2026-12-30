-- Rappelling, attackers only.
--   Hold Vault (Space) facing the outside of a tall wall, or at the edge of its roof, to hook on.
--   W / S up and down, A / D along the wall, hold Sprint to go faster: sideways that's a run along the wall, gun down, and
--   at a corner of the building it hops you round onto the next wall. Crouch (C) turns you upside down and back.
--   Vault (Space) at a window or door swings you in, through the glass and any barricade. At the top it takes you onto
--   the roof (from upside down too: a heel over the edge and round), near the ground it drops you. The body leans out from the wall with its feet on it. Upside
--   down the view is upside down too, for as long as you hang that way: every control follows the picture, so W goes head first down the wall.
-- _G.Rappelling = true while on the rope. FPControls passes the Vault key on through _G.RappelKey(down), which returns
-- true when it was used here. The rope everyone sees is made by RappelServer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local Binds = require(RS:WaitForChild("Binds"))
local Sfx = require(RS:WaitForChild("Sfx"))
local Operator = require(RS:WaitForChild("Guns"):WaitForChild("Operator"))
local remotes = RS:WaitForChild("MechRemotes")
local rappel = remotes:WaitForChild("Rappel")
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local UP = Vector3.yAxis

local OUT = 2.3          -- how far the body hangs from the wall
local MIN_WALL = 8       -- only walls at least this tall
local SPEED, FAST, SIDE, SIDE_FAST = 6.5, 11, 5.5, 13 -- SIDE_FAST: running along the wall
local TURN = 1.6         -- how quickly you flip over (1 = a second)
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
	local top
	for _, d in ipairs({0.7, 1.4}) do -- the roof can start a little behind the wall's face (or behind a barricade's)
		local hit = workspace:Raycast(point - n * d + V(0, 80, 0), V(0, -90, 0), rp)
		if hit then top = math.max(top or -math.huge, hit.Position.Y) end
	end
	local ground = workspace:Raycast(out, V(0, -80, 0), rp)
	if not top or not ground or top - ground.Position.Y < MIN_WALL then return end
	if not workspace:Raycast(V(point.X, top + 1, point.Z) - n * 1.8, V(0, -4, 0), rp) then return end -- no roof behind it: a free-standing wall
	return {point = point, n = n, t = (-n):Cross(UP).Unit, top = top, ground = ground.Position.Y}
end
local function wallAt(w, s, y, rp) -- is there still building in front of you there? (an opening doesn't count as the end of it)
	local p = w.point + w.t * s + w.n * 1.4
	for _, h in ipairs({y, y + 2.6, y - 2.6, y + 4.5, y - 4.5, w.top - 0.5}) do
		if h < w.top - 0.1 and h > w.ground + 0.1 and workspace:Raycast(V(p.X, h, p.Z), -w.n * 2.6, rp) then return true end
	end
	return false
end
local function find()
	local char, hum, root = body()
	if not char or plr:GetAttribute("TestSide") ~= "Attack" or plr:GetAttribute("InMenu") then return end
	if _G.MechMenuOpen or _G.GadgetBusy or plr:GetAttribute("Vaulting") or plr:GetAttribute("MatchBusy") or root.Anchored then return end
	local look = V(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	if look.Magnitude < 0.05 then return end
	look = look.Unit
	local rp = solid()
	local floor = workspace:Raycast(root.Position, V(0, -8, 0), rp)
	if not floor then return end
	for _, h in ipairs({0, 1.5, -1.5, 5}) do -- 5: over a doorway you're standing in front of
		local hit = workspace:Raycast(root.Position + V(0, h, 0), look * 4, rp)
		if hit and hit.Normal:Dot(-look) > 0.5 and not hit.Instance:GetAttribute("Glass") and hit.Instance.CollisionGroup ~= "BarricadeSlat" then
			local w = wallFrom(hit.Position, hit.Normal, rp)
			if w and w.top - floor.Position.Y >= MIN_WALL then w.from = "ground"; w.off = root.Position.Y - floor.Position.Y; return w end
		end
	end
	for d = 0.8, 4, 0.4 do -- a roof edge ahead
		local q = root.Position + look * d
		if not workspace:Raycast(q, V(0, -(root.Position.Y - floor.Position.Y) - MIN_WALL, 0), rp) then
			for _, h in ipairs({2, 3.5, 0.5}) do -- the wall just under it may be blown open
				local hit = workspace:Raycast(V(q.X, floor.Position.Y - h, q.Z) + look * 1.2, -look * 7, rp)
				local w = hit and hit.Normal:Dot(look) > 0.5 and wallFrom(hit.Position, hit.Normal, rp)
				if w then w.from = "roof"; w.off = root.Position.Y - floor.Position.Y; return w end
			end
			return
		end
	end
end

-- ===== on the rope =====
local on -- {w, s, y, inv, wantInv, busy, hold (LinearVelocity)}
local function pose(o) -- where the body is and how it's turned
	local w = o.w
	local p = V(w.point.X, o.y, w.point.Z) + w.t * o.s + w.n * OUT
	return CFrame.lookAt(p, p - w.n) * ANG(0, 0, math.pi * o.inv) * ANG(rad(22), 0, 0) -- upside down you still face the wall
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
-- through the points without stopping at any of them: {cframe, seconds after the one before, call when it sets off for there?};
-- stops if you come off the rope (died, respawned)
local function path(root, pts)
	local o = on
	local at, t = {root.CFrame}, {0}
	for i, p in ipairs(pts) do at[i + 1] = p[1]; t[i + 1] = t[i] + p[2] end
	local n = #at
	local m = {[1] = Vector3.zero, [n] = Vector3.zero} -- the speed at each point
	for i = 2, n - 1 do m[i] = (at[i + 1].Position - at[i - 1].Position) / (t[i + 1] - t[i - 1]) end
	local t0, i = os.clock(), 1
	if pts[1][3] then pts[1][3]() end
	repeat
		RunService.RenderStepped:Wait()
		local now = math.min(t[n], os.clock() - t0)
		if on ~= o or not root.Parent then return end
		while i < n - 1 and now > t[i + 1] do i += 1; if pts[i][3] then pts[i][3]() end end
		local h = t[i + 1] - t[i]
		local u = math.clamp((now - t[i]) / h, 0, 1)
		local u2, u3 = u * u, u * u * u
		local p = at[i].Position * (2 * u3 - 3 * u2 + 1) + m[i] * h * (u3 - 2 * u2 + u) + at[i + 1].Position * (3 * u2 - 2 * u3) + m[i + 1] * h * (u3 - u2)
		root.CFrame = at[i].Rotation:Lerp(at[i + 1].Rotation, u2 * (3 - 2 * u)) + p; root.AssemblyLinearVelocity = Vector3.zero
	until now >= t[n]
end
-- what your view does on the rope: down (studs) and over (radians), each a spring that a landing or a kick knocks
local jolt = {down = 0, dv = 0, roll = 0, rv = 0}
local function knock(down, roll) jolt.dv += down; jolt.rv += roll end
local function rope(how) local c = plr.Character; if c then c:SetAttribute("Rope", how) end end -- (RappelServer sets the same a network trip later)
local function release(push)
	local o = on
	if not o then return end
	on = nil; _G.Rappelling = nil; _G.RopeRun = nil; _G.RopeSwing = nil; _G.RopeHand = nil
	plr:SetAttribute("Rappelling", nil); rope(nil)
	rappel:FireServer("Stop")
	if o.hold then o.hold:Destroy() end
	noClip(nil, false)
	local char, hum, root = body()
	if char then
		local look = V(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if look.Magnitude < 0.05 then look = -o.w.n end
		root.CFrame = CFrame.lookAt(root.Position, root.Position + look)
		root.AssemblyLinearVelocity = push or Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end
local function hookOn(w)
	local char, hum, root = body()
	if on or not char then return end
	if _G.StandUp and not _G.StandUp() then return end
	local s = (root.Position - w.point):Dot(w.t)
	if not wallAt(w, s, root.Position.Y + 2.2, solid()) then s = 0 end -- you stood past the end of the wall
	if not wallAt(w, s - 0.8, root.Position.Y + 2.2, solid()) then s += 0.8 elseif not wallAt(w, s + 0.8, root.Position.Y + 2.2, solid()) then s -= 0.8 end
	w.off = math.max(w.off, (hum:GetAttribute("BaseHipHeight") or hum.HipHeight) + root.Size.Y / 2) -- standing height, also from a crouch
	on = {vx = 0, vy = 0, steps = 0, w = w, s = s, y = w.from == "roof" and w.top - 1.2 or root.Position.Y + 2.2, inv = 0, wantInv = 0, busy = true}
	_G.Rappelling = true
	plr:SetAttribute("Rappelling", true)
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	noClip(char, true)
	local a = Instance.new("Attachment"); a.Name = "RappelHold"; a.Parent = root
	local lv = Instance.new("LinearVelocity"); lv.Attachment0 = a; lv.VectorVelocity = Vector3.zero; lv.MaxForce = math.huge; lv.RelativeTo = Enum.ActuatorRelativeTo.World; lv.Parent = a
	on.hold = a
	local me = on
	rappel:FireServer("Start", w.point, w.n, w.top)
	char:SetAttribute("RopeN", w.n); char:SetAttribute("RopeD", w.point:Dot(w.n)); rope("Wall")
	Sfx.Play("RappelHook", root); Sfx.Play("RappelGrab", root)
	local to = pose(on)
	if w.from == "roof" then
		local edge = V(w.point.X, w.top + w.off, w.point.Z) + w.t * s
		path(root, {{CFrame.lookAt(edge + w.n * 0.4, edge - w.n), 0.35}, {to, 0.45}})
	else path(root, {{to, 0.4}}) end
	if on == me then me.busy = false; Sfx.Play("RappelStep", root); knock(1.2, 0) end
end
-- running along the wall and out of wall: round the corner onto the next one, outside or inside -> that wall, or nil
local function corner(o, x, rp)
	local w, way = o.w, o.w.t * x
	local mid = V(w.point.X, o.y, w.point.Z) + w.t * o.s
	local hit = workspace:Raycast(mid + w.n * OUT, way * 3.4, rp) -- a wall in the way: an inside corner
	if not hit or hit.Normal:Dot(way) > -0.9 then
		hit = nil
		for d = 1, 3.8, 0.4 do -- past the edge, looking back at the side of the building
			local q = mid + way * d - w.n * 1.5
			if #workspace:GetPartBoundsInBox(CF(q), V(0.2, 0.2, 0.2), o.room) == 0 then
				local h = workspace:Raycast(q, way * -(d + 1), rp)
				if h and h.Normal:Dot(way) > 0.9 then hit = h end
				break
			end
		end
	end
	if not hit then return end
	local to = wallFrom(hit.Position, hit.Normal, rp)
	if not to or o.y > to.top - 0.9 or o.y < to.ground + w.off then return end
	local there = V(to.point.X, o.y, to.point.Z) + to.n * OUT
	if #workspace:GetPartBoundsInBox(CFrame.lookAt(there, there - to.n), V(1.4, 3.6, 1.4), o.room) > 0 then return end
	return to
end
local function hop(to, x)
	local o = on
	local root = select(3, body())
	o.busy = true; _G.RopeRun = true
	local was, old = pose(o), o.w
	to.off = old.off; o.w, o.s = to, 0
	local new = pose(o)
	local inside = to.n:Dot(old.t * x) < 0
	local mid = CF((was.Position + new.Position) / 2 + (old.n + to.n).Unit * (inside and 0.5 or 1.9)) * was.Rotation:Lerp(new.Rotation, 0.5)
	-- your view turns with the body, by as much as the wall does
	local turn, done = math.atan2(old.n:Cross(to.n).Y, old.n:Dot(to.n)), 0
	local t0, long = os.clock(), inside and 0.34 or 0.56
	o.view = function()
		local k = math.clamp((os.clock() - t0) / long, 0, 1); k = k * k * (3 - 2 * k)
		cam.CFrame = CF(cam.CFrame.Position) * ANG(0, turn * (k - done), 0) * cam.CFrame.Rotation; done = k
		if k >= 1 then o.view = nil end
	end
	Sfx.Play("RappelKick", root); knock(0.6, x * -0.25)
	path(root, {{mid, long / 2}, {new, long / 2, function() -- in the air: the rope goes over to the new wall
		rappel:FireServer("Start", to.point, to.n, to.top)
		local c = plr.Character; c:SetAttribute("RopeN", to.n); c:SetAttribute("RopeD", to.point:Dot(to.n))
	end}})
	if on ~= o then return end
	Sfx.Play("RappelStep", root); Sfx.Play("RappelCreak", root); knock(1.4, x * 0.3)
	o.vx = x * SIDE_FAST * 0.7; o.busy = false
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
	if o.inv >= 0.5 then
		-- From upside down (no published detail of Siege's: timings are estimates). He pulls himself up until his boots are over the edge,
		-- hooks the left heel on it, rolls over the edge on that and his left hand, the right leg coming round over the top, and lands
		-- crouched on the roof, still facing the building. Your view rolls upright with him. Operator.HEEL = how long it all takes.
		local T, lip = Operator.HEEL, V(w.point.X, w.top, w.point.Z) + w.t * o.s
		local function at(n, y, roll, pitch)
			local p = lip + w.n * n + V(0, y, 0)
			return CFrame.lookAt(p, p - w.n) * ANG(0, 0, math.pi * roll) * ANG(rad(pitch), 0, 0)
		end
		_G.RopeSwing = true; o.heel = true
		rope("Heel"); rappel:FireServer("Heel")
		Sfx.Play("RappelClimb", root); knock(-0.8, 0)
		local t0 = os.clock()
		o.view = function()
			local k = (os.clock() - t0) / T
			_G.RopeHand = k > 0.2 and k < 0.8 and Operator.EdgeHand(lip, w.n) or nil
		end
		path(root, {
			{at(1.75, -0.55, 0.97, 12), T * 0.24},
			{at(1.05, 0.95, 0.55, 0), T * 0.26, function() Sfx.Play("RappelStep", root); Sfx.Play("RappelCreak", root); knock(1, 0.4) end}, -- the heel's on it
			{at(-0.25, w.off - 0.7, 0.08, -14), T * 0.28, function() Sfx.Play("RappelTurn", root) end},
			{at(-1.8, w.off + 0.05, 0, 0), T * 0.22, function() Sfx.Play("RappelLand", root); knock(6, -0.4) end},
		})
		_G.RopeHand = nil
		if on == o then o.wantInv, o.inv = 0, 0; release() end
		return
	end
	Sfx.Play("RappelClimb", root)
	path(root, {{CFrame.lookAt(edge + w.n * 1.4, edge - w.n * 5), 0.3}, {CFrame.lookAt(edge - w.n * 1.8, edge - w.n * 5), 0.3}})
	if on == o then release() end
end
local function opening() -- a window or doorway you'd fit through from here
	local o = on
	local w, root = o.w, select(3, body())
	if not root then return end
	local mid = V(w.point.X, o.y, w.point.Z) + w.t * o.s
	local soft = breakable(mid, 7)
	local rp = solid(soft)
	local room = OverlapParams.new(); room.FilterType = Enum.RaycastFilterType.Exclude; room.RespectCanCollide = true
	room.FilterDescendantsInstances = {plr.Character, cam, unpack(soft)}
	for _, dy in ipairs({0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2, -2, 2.5, -2.5, 3, -3}) do
		for _, ds in ipairs({0, 0.7, -0.7, 1.4, -1.4}) do
			local at = mid + V(0, dy, 0) + w.t * ds
			if not workspace:Blockcast(CFrame.lookAt(at + w.n * OUT, at), V(1.5, 2.4, 0.8), -w.n * (OUT + 2.4), rp) then
				local floor
				for _, d in ipairs({2.2, 3.6}) do -- further in when something stands right behind it (a deployable shield)
					local inside = at - w.n * d
					local f = workspace:Raycast(inside, V(0, -9, 0), rp)
					if f and workspace:Raycast(inside, V(0, 30, 0), rp) and not workspace:Raycast(at, -w.n * (d + 0.5), rp)
						and #workspace:GetPartBoundsInBox(CFrame.lookAt(f.Position + V(0, 2.7, 0), f.Position + V(0, 2.7, 0) - w.n), V(1.8, 4.4, 0.9), room) == 0 then floor = f; break end
				end
				if floor then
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
	o.busy = true; o.wantInv = 0
	local w = o.w
	local face = function(p) return CFrame.lookAt(p, p - w.n) end
	-- The knees bend, he kicks himself off the wall, swings out and back in feet first, the soles take the window with them, and he
	-- lands on bent knees. About a second from the wall to the floor (no published time: an estimate).
	_G.RopeSwing = true
	local land = floor + V(0, w.off + 0.05, 0)
	Sfx.Play("RappelCreak", root)
	local broken
	local function smashIt()
		if broken then return end
		broken = true
		for _, p in ipairs(smash) do rappel:FireServer("Break", p, -w.n) end
		if #smash > 0 then knock(-1.5, 0.9) end
	end
	path(root, {
		{face(at + w.n * (OUT - 0.75)) * ANG(rad(16), 0, 0), 0.15},
		{face(at + w.n * (OUT + 2.3) + V(0, 0.55, 0)) * ANG(rad(8), 0, 0), 0.30, function()
			Sfx.Play("RappelKick", root); Sfx.Play("RappelSlide", root); knock(-1.2, 0)
			rappel:FireServer("Kick"); rope("Kick")
		end},
		{face(at + w.n * 2.1 + V(0, 0.1, 0)) * ANG(rad(30), 0, 0), 0.24, function() Sfx.Play("RappelSwing", root) end},
		{face(at - w.n * 0.5) * ANG(rad(26), 0, 0), 0.13, smashIt}, -- the soles are at the glass
		{face(land), 0.2},
	})
	smashIt()
	if on ~= o then return true end
	Sfx.Play("RappelLand", root); knock(9, -0.5)
	release(-w.n * 4)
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
	if on.busy or _G.MechMenuOpen then return true end -- (a menu, or watching cameras from the rope)
	local o = on
	task.spawn(function()
		if o.y > o.w.top - 3.2 then onRoof()
		elseif swingIn() then
		elseif o.y - o.w.ground < o.w.off + 3.5 then release() end
	end)
	return true
end
UIS.InputBegan:Connect(function(i, gp)
	if Binds.blocked(i, gp) or not on or on.busy or _G.MechMenuOpen then return end
	if Binds.is(i, "Crouch") then
		on.wantInv = 1 - on.wantInv
		Sfx.Play("RappelTurn", select(3, body()))
	end
end)
plr.CharacterAdded:Connect(function() on = nil; _G.Rappelling = nil; _G.RopeRun = nil; _G.RopeSwing = nil; _G.RopeHand = nil; groups = nil; holding = nil; plr:SetAttribute("Rappelling", nil) end)
MS:GetAttributeChangedSignal("Mode"):Connect(function() release() end)
plr:GetAttributeChangedSignal("TestSide"):Connect(function() if plr:GetAttribute("TestSide") ~= "Attack" then release() end end) -- attackers only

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
	if o.busy then hint.Text = ""; if o.view then o.view() end return end
	local w = o.w
	o.inv += math.clamp(o.wantInv - o.inv, -dt * TURN, dt * TURN)
	local x, y = 0, 0
	if not _G.MechMenuOpen and not UIS:GetFocusedTextBox() then
		x = (UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
		y = (UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
		local stick = Binds.stick()
		if stick.Magnitude > 0 then x, y = stick.X, stick.Y end
		if cam.CFrame.RightVector:Dot(w.t) < -0.3 then x = -x end -- looking away from the wall: D is still your right
		if o.inv > 0.5 then y = -y end -- hanging upside down, W is up the picture, which is down the wall
	end
	-- (a hand on the trigger or the sights brings you down to a walk)
	local fast = Binds.down("Sprint") and not Binds.down("Aim") and not Binds.down("Fire")
	local rp = solid()
	local low = V(0, -1.7, 0) -- the end of you that hangs down: legs, or head
	local run = fast and x ~= 0 and o.inv < 0.5
	o.vx += (x * (run and SIDE_FAST or fast and FAST * 0.7 or SIDE) - o.vx) * (1 - math.exp(-(run and 7 or 11) * dt)) -- into and out of it with some weight
	o.vy += (y * (fast and not run and FAST or SPEED) - o.vy) * (1 - math.exp(-11 * dt))
	if x == 0 and math.abs(o.vx) < 0.15 then o.vx = 0 end
	if y == 0 and math.abs(o.vy) < 0.15 then o.vy = 0 end
	_G.RopeRun = run and math.abs(o.vx) > 6.5 or nil
	local was = V(o.s, o.y, 0)
	if o.vx ~= 0 then
		local step = o.vx * dt
		local x = math.sign(o.vx)
		local here, way = pose(o).Position, w.t * (step + x * 0.3)
		if wallAt(w, o.s + step + x * 0.8, o.y, rp) and not workspace:Spherecast(here, 0.8, way, rp) and not workspace:Spherecast(here + low, 0.8, way, rp) then o.s += step
		else
			o.vx = 0
			if run then
				o.room = o.room or OverlapParams.new(); o.room.FilterType = Enum.RaycastFilterType.Exclude; o.room.RespectCanCollide = true
				o.room.FilterDescendantsInstances = {char, cam, gadgets}
				local to = corner(o, x, rp)
				if to then task.spawn(hop, to, x); return end
			end
		end
		local g = workspace:Raycast(pose(o).Position, V(0, -80, 0), rp)
		if g then w.ground = g.Position.Y end
	end
	if o.vy ~= 0 then
		local y = math.sign(o.vy)
		local ny = o.y + o.vy * dt
		local here = pose(o).Position
		if y > 0 then
			if not workspace:Spherecast(here, 0.7, UP * 2.2, rp) then o.y = math.min(ny, w.top - 0.9) end
		else
			local floor = workspace:Spherecast(here, 0.7, V(0, 0.2 - w.off, 0), rp)
			if floor and o.wantInv == 0 then release(); return end -- feet on the ground
			local under = workspace:Spherecast(here, 0.7, V(0, -4.2, 0), rp)
			if not (under and o.inv > 0) then o.y = ny end
		end
	end
	-- a boot on the wall every step, the same length as the legs you see (Operator.RopeStride); the rope runs through the descender on
	-- the way down, hands pull on it on the way up, and it creaks when the run stops
	local gone = (V(o.s, o.y, 0) - was)
	local before = math.floor(o.steps)
	o.steps += gone.Magnitude / Operator.RopeStride(0, math.clamp((math.abs(o.vx) - 6.5) / 4, 0, 1))
	if math.floor(o.steps) > before and os.clock() - creak > 0.13 then creak = os.clock(); Sfx.Play("RappelStep", root, _G.RopeRun and 1.3 or 1); if _G.RopeRun then knock(0.7, 0) end end
	if gone.Magnitude > 0.005 and gone.Y ~= 0 and os.clock() > (o.pull or 0) then o.pull = os.clock() + (fast and 0.8 or 1.1); Sfx.Play(gone.Y < 0 and "RappelSlide" or "RappelClimb", root, 0.7) end
	if o.ran and not _G.RopeRun then Sfx.Play("RappelCreak", root) end
	o.ran = _G.RopeRun
	root.CFrame = pose(o); root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
	if os.clock() - lastLook > 0.15 then
		lastLook = os.clock()
		local k = Binds.label("Vault")
		o.tip = o.y > w.top - 3.2 and (k .. "  CLIMB ONTO THE ROOF") or opening() and (k .. "  GO IN") or o.y - w.ground < w.off + 3.5 and (k .. "  LET GO")
			or ((o.wantInv == 0 and "W / S  UP / DOWN" or "W / S  DOWN / UP") .. "     A / D  SIDEWAYS (" .. Binds.label("Sprint") .. " RUN)     " .. Binds.label("Crouch") .. (o.wantInv == 0 and "  UPSIDE DOWN" or "  TURN UPRIGHT"))
		hint.Text = o.tip
	end
end)
-- the view's springs, the gun out of the way in the swing (GunClient), and the view tipping into a run along the wall
local pulled, tip = 0, 0
local PULL = CF(0.12, -0.24, 0.2) * ANG(rad(24), rad(26), rad(-12))
RunService:BindToRenderStep("RappelView", Enum.RenderPriority.Camera.Value - 3, function(dt)
	dt = math.min(dt, 0.1)
	local n = math.ceil(dt / (1 / 120)); local h = dt / n
	for _ = 1, n do
		jolt.dv += (-170 * jolt.down - 20 * jolt.dv) * h; jolt.down += jolt.dv * h
		jolt.rv += (-190 * jolt.roll - 18 * jolt.rv) * h; jolt.roll += jolt.rv * h
	end
	if not on and math.abs(jolt.down) + math.abs(jolt.dv) < 0.01 then jolt.down, jolt.dv = 0, 0 end
	_G.RopeDip = math.clamp(jolt.down, -0.4, 0.9)
	pulled += ((_G.RopeSwing and 1 or 0) - pulled) * (1 - math.exp(-(_G.RopeSwing and 11 or 8) * dt))
	_G.RopePose = pulled > 0.002 and CFrame.identity:Lerp(PULL, pulled) or nil
	local side = on and not on.busy and cam.CFrame.RightVector:Dot(on.w.t) * on.vx / SIDE_FAST or 0
	tip += ((_G.RopeRun and side or 0) * rad(-2.5) - tip) * (1 - math.exp(-8 * dt))
end)
-- leaning on the rope: the body faces the wall, not where you look, so turn FPControls' sideways camera slide to your view
RunService:BindToRenderStep("RappelLean", Enum.RenderPriority.Camera.Value + 2, function()
	local _, hum, root = body()
	if not on or not hum or _G.CamsOpen then return end
	local off = hum.CameraOffset
	hum.CameraOffset = root.CFrame:VectorToObjectSpace(cam.CFrame.RightVector * off.X * (on.wantInv == 1 and -1 or 1)) + V(0, off.Y, 0)
end)
-- upside down: the view turns over with you (your legs on the wall are drawn by OperatorClient)
local flip, lastYaw, lastPitch = 0, nil, nil -- how far over the view is: 0 upright, 1 upside down
RunService:BindToRenderStep("RappelFlip", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local o = on
	if _G.CamsOpen then lastYaw = nil; return end -- (your whole body shows while you watch cameras)
	local want = o and o.wantInv or 0
	local speed = (o and not o.busy and TURN or TURN * 2) * math.min(dt, 0.1) -- quicker when you swing in or let go
	flip += math.clamp(want - flip, -speed, speed)
	local roll
	local root = o and o.heel and select(3, body())
	if root then -- rolling over the roof's edge: exactly as far over as the body is
		local right = root.CFrame.RightVector
		roll = math.abs(math.atan2(right.Y, right:Dot(o.w.t)))
		o.roll = o.roll or math.pi * flip * flip * (3 - 2 * flip)
		o.roll += math.clamp(roll - o.roll, -9 * dt, 9 * dt)
		roll = o.roll; flip = roll / math.pi
	end
	local pitch, yaw = cam.CFrame:ToEulerAnglesYXZ()
	if flip > 0.5 and lastYaw then -- the picture is turned over, so the mouse (and recoil) has to turn with it
		local dy, dp = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi, pitch - lastPitch
		if math.abs(dy) < 1.5 and math.abs(dp) < 1.5 then
			yaw, pitch = lastYaw - dy, math.clamp(lastPitch - dp, -1.39, 1.39)
		end
	end
	if flip > 0 then
		cam.CFrame = CF(cam.CFrame.Position) * CFrame.fromEulerAnglesYXZ(pitch, yaw, roll or math.pi * flip * flip * (3 - 2 * flip))
		lastYaw, lastPitch = yaw, pitch
	else
		lastYaw = nil
		local r = tip + math.clamp(jolt.roll, -0.09, 0.09)
		if math.abs(r) > 1e-4 then cam.CFrame = cam.CFrame * ANG(0, 0, r) end -- (Roblox's camera drops it again every frame)
	end
end)

-- Gadgets you put down by hand: hard breach charge, claymore, deployable shield, barbed wire, bulletproof camera.
--   The gadget's key (Loadouts.Keys: 3, or middle mouse for a second one) takes it out; again puts it away.
--   It goes where the crosshair is (or on the floor in front of you). No copy is shown there: the line under the crosshair
--   says "hold to set up" only where it fits, and why not (in red) where it doesn't.
--   Hold Place (left click or controller X) to set it up. You stand still while you do; let go early to stop. What's in your hands ends up
--   exactly where it's placed, and stays there until the server's own one has arrived.
-- Also here: throwing a drone (DroneThrow, 6), being slowed by barbed wire, drone wheels turning, and hiding pick up
-- prompts on things that aren't yours. Thrown gadgets are in GrenadeClient. The server side is GadgetServer.
-- Everybody else sees it from the attributes HeldGadget and PlaceAt on your character (GadgetBodies draws it).
-- _G.GadgetBusy = true while setting something up (FPControls keeps you still), _G.MechSlow = barbed wire's speed share.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local PPS = game:GetService("ProximityPromptService")
local Guns = RS:WaitForChild("Guns")
local Gd = require(Guns:WaitForChild("Gadgets"))
local Arms = require(Guns:WaitForChild("Arms"))
local Near = require(game:GetService("ReplicatedStorage"):WaitForChild("Guns"):WaitForChild("Near"))
local Melee = require(Guns:WaitForChild("Melee"))
local L = require(RS:WaitForChild("Loadouts"))
local Binds = require(RS:WaitForChild("Binds"))
local Sfx = require(RS:WaitForChild("Sfx"))
local remotes = RS:WaitForChild("MechRemotes")
local use, droneRemote = remotes:WaitForChild("Gadget"), remotes:WaitForChild("Drone")
local gadgets = workspace:WaitForChild("Gadgets")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local INFO, ease = Gd.INFO, Gd.ease
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

-- how each one is carried: view = where its middle is held in front of you, mid = where that middle is in the model's
-- own frame, grip = where the hands go, from the middle
local CARRY = {
	HardBreach = {view = CF(0, -2.0, -1.7) * ANG(rad(-50), 0, 0), mid = V(0, 0, 0.05), grip = 1.75},
	Claymore = {view = CF(0.15, -0.75, -1.7) * ANG(rad(-14), rad(10), 0), mid = V(0, 0.5, 0), grip = 0.5},
	Shield = {view = CF(0, -1.35, -2.3) * ANG(rad(-6), 0, 0), mid = V(0, Gd.SHIELD_TOP, 0), grip = 1},
	Wire = {view = CF(0.1, -1.05, -1.8) * ANG(rad(16), 0, 0), mid = V(0, 0, 0), grip = 0.62, model = "WireSpool"},
	BPCam = {view = CF(0.1, -0.85, -1.95) * ANG(rad(-22), rad(-6), 0), mid = V(0, 0, 0.15), grip = 0.85},
}

-- ===== the line under the crosshair =====
local gui = Instance.new("ScreenGui"); gui.Name = "GadgetHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 4
gui.Parent = plr:WaitForChild("PlayerGui")
local function label(y, size, font)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0); t.Position = UDim2.new(0.5, 0, 0.5, y)
	t.Size = UDim2.fromOffset(500, size + 6); t.TextSize = size; t.Font = font; t.TextColor3 = Color3.new(1, 1, 1); t.TextStrokeTransparency = 0.6; t.Text = ""; t.Parent = gui
	return t
end
local title, note = label(70, 15, Enum.Font.GothamBold), label(90, 13, Enum.Font.GothamMedium)
local bar = Instance.new("Frame"); bar.AnchorPoint = Vector2.new(0.5, 0); bar.Position = UDim2.new(0.5, 0, 0.5, 116); bar.Size = UDim2.fromOffset(220, 8)
bar.BackgroundColor3 = Color3.new(0, 0, 0); bar.BackgroundTransparency = 0.45; bar.BorderSizePixel = 0; bar.Visible = false; bar.Parent = gui
local fill = Instance.new("Frame"); fill.Size = UDim2.fromScale(0, 1); fill.BackgroundColor3 = Color3.new(1, 1, 1); fill.BorderSizePixel = 0; fill.Parent = bar
do -- a thin white edge, so it reads on any wall
	local edge = Instance.new("UIStroke"); edge.Color = Color3.new(1, 1, 1); edge.Transparency = 0.55; edge.Thickness = 1; edge.Parent = bar
end
-- how far along setting something up is (0 to 1), or nil when you aren't. Also for the breach charge (ChargeClient)
local function progress(k) bar.Visible = k ~= nil; if k then fill.Size = UDim2.fromScale(k, 1) end end
_G.PlaceProgress = progress
local noteUntil = 0
local function say(str, secs) note.Text = str; note.TextColor3 = Color3.new(1, 1, 1); noteUntil = os.clock() + (secs or 2) end
_G.GadgetNote = say

local function myHum() local c = plr.Character; local h = c and c:FindFirstChildOfClass("Humanoid"); return h and h.Health > 0 and h or nil end
local function busy() return _G.MechMenuOpen or _G.GunFlipping or plr:GetAttribute("InMenu") or plr:GetAttribute("Vaulting") or _G.Rappelling or plr:GetAttribute("MatchBusy") end
local function blocked() return busy() or plr:GetAttribute("MatchFrozen") end -- (drones are for the prep phase, so they only ask busy)

-- ===== taking one out =====
local out -- {kind, model, list, rig, hold = {t0, frame, origin, look, sound}}
local settling = {} -- just placed, waiting for the server's own to take over: {model, kind, list, pose, frame, t0, before = those that were there already}
local throwing -- a drone being thrown: {t0, model, drone, list, rig, gone}
local lastGun -- the gun that comes back afterwards
local function regun()
	local hum = myHum()
	if hum and lastGun and lastGun.Parent == plr.Backpack and not out and not throwing and not _G.CamsOpen and not plr:GetAttribute("ThrowAim")
		and not plr.Character:FindFirstChildOfClass("Tool") then hum:EquipTool(lastGun) end
end
local function endThrow() if throwing then throwing.model:Destroy(); throwing = nil end end
local BAD = Color3.fromRGB(240, 70, 60)
local function putAway(reequip)
	if not out then return end
	local o = out; out = nil
	_G.GadgetBusy = nil; _G.GadgetOut = nil
	if o.hold and o.hold.sound then Sfx.Stop(o.hold.sound) end
	o.model:Destroy()
	use:FireServer("Hold")
	title.Text = ""; note.Text = ""; progress(nil)
	if reequip then task.delay(0.12, regun) end
end
-- another item is being taken out: put this one away and hand over the gun to bring back later
_G.GadgetStow = function() putAway(false); endThrow(); return lastGun end
local function takeOut(kind)
	local hum = myHum()
	if not hum or blocked() or plr:GetAttribute("ThrowAim") or throwing and not throwing.gone then return end -- (hands full)
	if (plr:GetAttribute(L.CountAttr(kind)) or 0) == 0 then say("NONE LEFT"); return end
	putAway(false); endThrow()
	hum:UnequipTools()
	local model = Instance.new("Model"); model.Name = "GadgetHands"
	local body, list = Gd.Build(CARRY[kind].model or kind, true); body.Parent = model
	for _, e in ipairs(list) do e[1].CastShadow = false end
	model.Parent = cam
	out = {kind = kind, model = model, list = list, rig = Arms.New(model), item = body, t0 = os.clock()}
	_G.GadgetOut = kind
	use:FireServer("Hold", kind)
	PPS.Enabled = false -- so F only sets this up
	Sfx.Play(kind .. "Equip", plr.Character:FindFirstChild("Head"))
	title.Text = L.GadgetInfo[kind][1]
end
local function find()
	return Gd.Find(out.kind, cam.CFrame.Position, cam.CFrame.LookVector, {plr.Character, cam})
end
-- Setting up a shield, timed from Siege footage (1.4 s): it's held open the whole time, comes up in front of your face
-- by its two grips, is driven down onto the floor as you bend over it, and is leaned on until it's set.
local LIFT = CF(0, 1.0, -2.0) * ANG(rad(-8), 0, 0) * CF(0, -Gd.SHIELD_TOP, 0)
local function shieldFrame(view, carried, to, t) -- t = seconds into it
	local f = carried:Lerp(view * LIFT, ease(t / 0.42))
	local down = math.clamp((t - 0.48) / 0.2, 0, 1) ^ 2
	f = f:Lerp(to, down)
	if down >= 1 then -- it bounces once, then a last shove
		local s = t - 0.68
		f = to * CF(0, 0.07 * math.exp(-s * 14) * math.abs(math.sin(s * 22)), -0.03 * math.sin(math.clamp((s - 0.35) / 0.25, 0, 1) * math.pi))
	end
	return f
end
-- Hard breach charge, 2 s: up off your arm by its two side pipes, top edge to the wall first, laid flat on it; both palms
-- press it on; then the right hand sets the igniter. It never folds and doesn't move again once it's on.
local TOUCH, FLAT, PALMS, SWITCH = 0.62, 0.85, 1.0, 1.62 -- seconds: top edge meets the wall, flat, palms on, igniter pressed
-- its sound starts so that the first press in it is heard as it goes flat (0.55 s into Mark's recording, 0.3 s into the borrowed one)
local SOUND_AT = FLAT - (Sfx.IDS and Sfx.IDS.HardBreachPlace and 0.55 or 0.3)
local function breachFrame(carried, to, t)
	local near = to * CF(0, 0, 0.36) * ANG(rad(-9), 0, 0)
	return carried:Lerp(near, ease(t / TOUCH)):Lerp(to, ease((t - TOUCH) / (FLAT - TOUCH)))
end
local function breachHand(frame, s, t) -- palms on the cloth, then the right one on the igniter
	local push = 0.05 * math.sin(math.clamp((t - PALMS) / 0.3, 0, 1) * math.pi)
	local at = CF(s * 1.42, 0.35, 0.16 - push)
	if s > 0 then
		at = at:Lerp(CF(-0.12, Gd.HB_HALF - 0.62, 0.34), ease((t - 1.3) / 0.25))
		at += V(0, 0, 0.13 * math.sin(math.clamp((t - 1.3) / 0.25, 0, 1) * math.pi) - 0.1 * ease((t - 1.55) / (SWITCH - 1.55)))
	end
	return frame * at
end
-- You go to where it's put: down on a knee and forward for things on the floor, a step in for things on a wall, so your
-- hands really are on it. Only the view moves; it always stays on the line to the spot, so never through a wall.
local GO = { -- kneel (studs, standing up), how close the eye gets to the spot, the most it goes forward
	Shield = {kneel = 1}, Claymore = {kneel = 1.9, near = 2.5, most = 1.7}, Wire = {kneel = 1.7, near = 2.7, most = 1.8},
	HardBreach = {near = 3.1, most = 2}, BPCam = {near = 2.3, most = 2.2},
}
local way = V(0, 0, 0)
local dip, kneel, step = 0, 0, 0 -- how far the view has tipped down (radians), sunk (studs) and gone forward (studs)
RunService:BindToRenderStep("GadgetDip", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local h = out and out.hold
	local wantDip, wantKneel, wantStep = 0, 0, 0
	if h then
		local t = os.clock() - h.t0
		local k = ease(t / (INFO[out.kind].Time * 0.42))
		if out.kind == "Shield" then k = 0.2 * ease(t / 0.4) + 0.8 * ease((t - 0.42) / 0.28) end
		wantDip, wantKneel, wantStep, way = h.dip * k, h.kneel * k, h.step * k, h.way
	elseif _G.PlaceStep then wantStep, way = _G.PlaceStep, cam.CFrame.LookVector end -- (ChargeClient)
	local a = h and 1 or math.min(1, dt * 11)
	local new = dip + (wantDip - dip) * a
	if math.abs(new) < 1e-4 then new = 0 end
	kneel += (wantKneel - kneel) * a; step += (wantStep - step) * a
	if step < 0.005 then step = 0 end
	_G.GadgetKneel = kneel > 0.01 and kneel or nil
	_G.PlaceStepped = step
	if (new ~= dip or step > 0) and not _G.CamsOpen and not _G.Rappelling and myHum() then -- (the camera script carries on from wherever we leave it)
		cam.CFrame = (cam.CFrame + way * step) * ANG(new - dip, 0, 0)
	end
	dip = new
end)
local function begin()
	if not out or out.hold or out.done or blocked() then return end
	local frame = find()
	if not frame then return end
	if (plr:GetAttribute(L.CountAttr(out.kind)) or 0) == 0 then say("NONE LEFT"); return end
	out.hold = {t0 = os.clock(), frame = frame, origin = cam.CFrame.Position, look = cam.CFrame.LookVector}
	local go, h, stance = GO[out.kind], out.hold, plr:GetAttribute("Stance")
	h.kneel = (go.kneel or 0) * ((stance == "Crouch" or stance == "Prone") and 0.2 or 1)
	if stance == "Prone" or out.kind == "Shield" and stance == "Crouch" then h.kneel = 0 end
	local to = frame.Position - h.origin
	local flat = go.kneel and V(to.X, 0, to.Z) or to
	h.way = flat.Magnitude > 0.01 and flat.Unit or V(0, 0, 0)
	h.step = go.near and math.clamp(flat.Magnitude - go.near, 0, go.most) or 0
	if go.kneel and h.step > 0 then -- (a crate in between)
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true; rp.FilterDescendantsInstances = {plr.Character, cam}
		local hit = workspace:Raycast(h.origin - V(0, h.kneel, 0), h.way * (h.step + 0.6), rp)
		if hit then h.step = math.max(0, hit.Distance - 0.6) end
	end
	local pitch = rad(-38) -- a shield: ends up looking down behind it
	if out.kind ~= "Shield" then
		local eye = h.origin - V(0, h.kneel, 0) + h.way * h.step
		pitch = go.kneel and math.asin(math.clamp((frame.Position + V(0, 0.5, 0) - eye).Unit.Y, -1, 1)) or 0
	end
	h.dip = go.kneel and math.clamp(pitch - math.asin(math.clamp(h.look.Y, -1, 1)), rad(-60), 0) or 0
	use:FireServer("Start", out.kind, h.origin, h.look)
	_G.GadgetBusy = true
end
local function stop()
	if out and out.hold then
		if out.hold.sound then Sfx.Stop(out.hold.sound) end
		out.hold = nil; _G.GadgetBusy = nil
		use:FireServer("Stop")
	end
end
UIS.InputBegan:Connect(function(i, gp)
	if Binds.blocked(i, gp) then return end
	for _, g in ipairs(L.Kit(plr)) do
		if CARRY[g] and Binds.is(i, L.BindFor(plr, g)) then
			if out and out.kind == g then putAway(true) elseif not (out and out.hold) then takeOut(g) end
			return
		end
	end
	if out and Binds.is(i, "Place") then begin() end
end)
UIS.InputEnded:Connect(function(i)
	if Binds.is(i, "Place") then stop() end
end)
local function hook(char)
	local function held(c)
		if not c:IsA("Tool") or c.Parent ~= char then return end
		if c:GetAttribute("GunId") then lastGun = c end
		putAway(false); endThrow()
	end
	char.ChildAdded:Connect(held)
	for _, c in ipairs(char:GetChildren()) do held(c) end
end
plr.CharacterAdded:Connect(function(c)
	putAway(false); endThrow(); hook(c)
	local old = cam:FindFirstChild("ChargeViewmodel") -- a breach charge that was in your hands when you died
	if old then old:Destroy(); plr:SetAttribute("AmmoText", "") end
end)
if plr.Character then hook(plr.Character) end

local function hand(rig, side, cf, pose)
	if side < 0 and Melee.Knife() then Arms.Hide(rig, side); return end
	local p = cf.Position - cam.CFrame.Position -- arms only reach so far
	local reach = out and (out.hold or out.done) and 3.7 or 3.1 -- (leaning into it)
	if p.Magnitude > reach then cf = CF(cam.CFrame.Position + p.Unit * reach) * cf.Rotation end
	Arms.Pose(rig, side, pose or "Open", cf, Arms.Shoulder(cam.CFrame, side))
end
-- The one place everything in your hands goes through (placeables, the drone, what was just put down), hands included: the last
-- thing done to it each frame, once it's all posed at full size: kept from cutting into walls.
local function drawn(model) Near.Shrink(model) end
local function settle() -- the server's own has arrived: ours can go
	for i = #settling, 1, -1 do
		local s = settling[i]
		local over = os.clock() - s.t0 > 1.2 -- (it said no)
		for _, m in ipairs(gadgets:GetChildren()) do
			if m.Name == s.kind and not s.before[m] and m:GetAttribute("Owner") == plr.UserId and m.PrimaryPart then over = true end
		end
		if over then s.model:Destroy(); table.remove(settling, i) else Gd.Pose(s.pose, s.list, s.frame, 1); drawn(s.model) end
	end
end
RunService:BindToRenderStep("GadgetHands", Enum.RenderPriority.Camera.Value + 5, function()
	if settling[1] then settle() end
	if note.Text ~= "" and os.clock() > noteUntil and not out then note.Text = "" end
	if not out then return end
	if not myHum() or blocked() then putAway(myHum() ~= nil); return end
	if out.done then -- it's down: the hands come off it, then back to your gun
		local s = os.clock() - out.done
		if s > 0.3 then putAway(true); return end
		for _, side in ipairs({-1, 1}) do
			hand(out.rig, side, cam.CFrame * (out.let[side] + V(side * 0.35 * ease(s / 0.12), 0.1 * ease(s / 0.12) - 2.2 * ease((s - 0.08) / 0.2), 0.3 * ease(s / 0.2))), out.pose or "Open")
		end
		drawn(out.model)
		return
	end
	local c, info = CARRY[out.kind], INFO[out.kind]
	local view = cam.CFrame * ANG(0, 0, _G.MechLeanRoll or 0)
	local up = 1 - ease((os.clock() - out.t0) / 0.3)
	local bob = math.sin(os.clock() * 1.7) * 0.012
	local carried = view * CF(0, -1.3 * up + bob, 0.3 * up) * c.view * CF(-c.mid)
	local h = out.hold
	local frame, k, t = carried, 0, 0
	local kind = out.kind
	local spot, why = nil, nil
	if h then
		t = os.clock() - h.t0
		k = math.min(1, t / info.Time)
		if h.look:Dot((cam.CFrame * ANG(-dip, 0, 0)).LookVector) < 0.8 or (h.origin - cam.CFrame.Position - V(0, kneel, 0) + way * step).Magnitude > 2
			or not Binds.down("Place") then stop(); return end -- (a release can go missing when the window loses focus)
		if not h.sounded and t >= (kind == "HardBreach" and SOUND_AT or 0) then h.sounded = true; h.sound = Sfx.Play(kind .. "Place", h.frame.Position) end
		local to = h.frame * (kind == "Wire" and CF(0, 0.32, 0) or CFrame.identity)
		if kind == "Shield" then frame = shieldFrame(view, carried, to, t)
		elseif kind == "HardBreach" then
			frame = breachFrame(carried, to, t)
			for _, e in ipairs(out.list) do if e[1].Name == "Light" then e[1].Color = t < SWITCH and Color3.fromRGB(60, 14, 10) or Color3.fromRGB(255, 60, 40) end end
		else
			local go = ease(k / 0.5)
			frame = carried:Lerp(to, go) + V(0, math.sin(go * math.pi) * 0.25, 0)
		end
	else
		spot, why = find()
	end
	Gd.Pose(c.model or kind, out.list, frame, 1)
	local u = h and ease((k - 0.5) / 0.3) or 0 -- it's down: the hands bear on it (wire: pull the straps off the drum)
	local mid = frame * CF(c.mid)
	local poses = {}
	for _, s in ipairs({-1, 1}) do
		local at, pose = nil, "Open"
		if kind == "Shield" then at, pose = frame * Gd.ShieldGrip(s) * CF(0, 0.1, -0.08), "Hold"
		elseif kind == "HardBreach" then
			if h and t >= FLAT + 0.08 then at, pose = breachHand(frame, s, t), "Press"
			else at, pose = frame * CF(s * c.grip, -0.2, 0.1), "Hold" end
		else
			local push = V(0, -0.05 * math.sin(u * math.pi), 0)
			if kind == "Wire" then push = V(s * 0.3 * u, 0.25 * u, 0) end
			at = mid * CF(V(s * c.grip, -0.1, 0.1) + push) * ANG(rad(70), 0, rad(s * -35)) * CF(0, 0, 0.2)
		end
		poses[s] = at; out.pose = pose
		hand(out.rig, s, at, pose)
	end
	drawn(out.model)
	if h and k >= 1 then
		local before = {}
		for _, m in ipairs(gadgets:GetChildren()) do before[m] = true end
		use:FireServer("Place", kind, h.origin, h.look)
		local m = Instance.new("Model"); m.Name = "GadgetSettling"
		out.item.Parent = m; m.Parent = cam
		table.insert(settling, {model = m, kind = kind, list = out.list, pose = c.model or kind, frame = frame, t0 = os.clock(), before = before})
		out.done, out.let, out.hold = os.clock(), {}, nil; _G.GadgetBusy = nil
		for _, s in ipairs({-1, 1}) do out.let[s] = cam.CFrame:ToObjectSpace(poses[s]) end
		title.Text = ""; note.Text = ""; progress(nil)
		return
	end
	progress(h and k or nil)
	if os.clock() > noteUntil then
		note.Text = h and "PLACING" or spot and ("HOLD " .. Binds.label("Place") .. " TO SET UP") or why or ""
		note.TextColor3 = (spot or h) and Color3.fromRGB(225, 225, 225) or BAD
	end
end)

-- ===== throwing a drone =====
local function throwDrone()
	local hum = myHum()
	if throwing or not hum or busy() or _G.GadgetBusy or plr:GetAttribute("ThrowAim") or plr:GetAttribute("TestSide") ~= "Attack" then return end
	if RS.HUD.MatchState:GetAttribute("Mode") == "Match" and plr:GetAttribute("HUD_Drones") == 0 then say("NO DRONES LEFT"); return end
	putAway(false)
	hum:UnequipTools()
	local model = Instance.new("Model"); model.Name = "DroneHands"
	local d, list = Gd.Build("Drone", true); d.Parent = model
	model.Parent = cam
	throwing = {t0 = os.clock(), model = model, drone = d, list = list, rig = Arms.New(model)}
	Sfx.Play("DroneReady", plr.Character:FindFirstChild("Head"))
end
UIS.InputBegan:Connect(function(i, gp) if not Binds.blocked(i, gp) and Binds.is(i, "DroneThrow") then throwDrone() end end)
RunService:BindToRenderStep("DroneThrow", Enum.RenderPriority.Camera.Value + 5, function()
	local t = throwing
	if not t then return end
	local e = os.clock() - t.t0
	local hum = myHum()
	if not hum or e > 0.85 or busy() and not t.gone then endThrow(); regun(); return end
	local at
	if e < 0.55 then -- up, back, then forward
		at = V(0.5, -1.9, -1.1):Lerp(V(0.45, -0.55, -1.5), ease(e / 0.25)):Lerp(V(0.75, -0.35, -0.9), ease((e - 0.25) / 0.17)):Lerp(V(0.25, -0.35, -2), ease((e - 0.42) / 0.13))
	else at = V(0.25, -0.35, -2):Lerp(V(0.3, -1.8, -1.4), ease((e - 0.55) / 0.3)) end
	if e >= 0.52 and not t.gone then
		t.gone = true; t.drone:Destroy()
		Sfx.Play("DroneThrow", plr.Character:FindFirstChild("Head"))
		droneRemote:FireServer("Throw", cam.CFrame.Position, cam.CFrame.LookVector)
		say(Binds.label("Drone") .. " TO DRIVE YOUR DRONE", 3)
	end
	local cf = cam.CFrame * CF(at)
	if not t.gone then Gd.Pose("Drone", t.list, cf * CF(0, 0.12, -0.35), 1) end
	Arms.Pose(t.rig, 1, t.gone and "Open" or "Hold", cf * ANG(rad(-10), rad(6), rad(-10)), Arms.Shoulder(cam.CFrame, 1))
	drawn(t.model)
end)

-- ===== barbed wire slows the other side, and rattles =====
local rattle = 0
RunService.Heartbeat:Connect(function()
	local char = plr.Character
	-- no prompts with a gadget or breach charge in hand (nor while watching cameras), and not until F has been let go after
	local prompts = not _G.SettingsOpen and not plr:GetAttribute("Downed") and not out and not _G.CamsOpen and not (char and char:FindFirstChild("Breach Charge") and not plr:GetAttribute("ChargePlanted")) and (PPS.Enabled or not Binds.down("Interact"))
	if PPS.Enabled ~= prompts then PPS.Enabled = prompts end
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local slow
	if root then
		for _, m in ipairs(CS:GetTagged("BarbedWire")) do
			if m:IsDescendantOf(workspace) and m:GetAttribute("Side") ~= plr:GetAttribute("TestSide") then
				local p = m:GetPivot():PointToObjectSpace(root.Position)
				if p.Y > -1 and p.Y < 5.5 and V(p.X, 0, p.Z).Magnitude < INFO.Wire.Radius + 0.4 then slow = INFO.Wire.Slow end
			end
		end
	end
	_G.MechSlow = slow
	if slow and os.clock() > rattle and (root.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude > 1.5 then
		rattle = os.clock() + 0.42 + math.random() * 0.2
		Sfx.Play("WireRustle", root)
	end
end)

-- ===== other bits every player sees =====
local function own(d) -- pick up prompts: only for whoever put it there
	if d:IsA("ProximityPrompt") and d.Name == "GadgetPickup" then d.Enabled = d:GetAttribute("Owner") == plr.UserId end
end
for _, d in ipairs(gadgets:GetDescendants()) do own(d) end
gadgets.DescendantAdded:Connect(own)
-- Other people's drones. The server sends where one is some 15 times a second, unevenly, so it used to hop about; here it's drawn a
-- moment late, gliding from one place to the next by the time it was there (the attribute At). Your own is moved by CameraClient
local LATE = 0.08 -- seconds behind the slowest message: a little more than the gap between two
local glide = {} -- drone -> {list = {{time, cframe}}, lag, wrote = what we put it at last}
RunService:BindToRenderStep("DroneGlide", Enum.RenderPriority.Camera.Value - 1, function()
	local now = workspace:GetServerTimeNow()
	for _, m in ipairs(gadgets:GetChildren()) do
		local body = m.Name == "Drone" and m.PrimaryPart
		if not body then continue end
		local s, cf = glide[m], body.CFrame
		if m:GetAttribute("Owner") == plr.UserId and CS:HasTag(m, "ObsCam") then -- yours to drive (until it has landed it's like any other)
			if s then
				if cf == s.wrote then body.CFrame = s.list[#s.list][2] end
				glide[m] = nil
			end
			continue
		end
		if not s then s = {list = {{m:GetAttribute("At") or now, cf}}, lag = 0.1, wrote = cf}; glide[m] = s; continue end
		local list = s.list
		if cf ~= s.wrote then -- the server has moved it
			local last = list[#list]
			local at = math.max(m:GetAttribute("At") or now, last[1] + 0.001)
			local late = math.clamp(now - at, -0.5, 0.6)
			s.lag = late > s.lag and late or s.lag + (late - s.lag) * 0.03
			local far = (cf.Position - last[2].Position).Magnitude > 8
			if far or at - last[1] > 0.2 then table.insert(list, {far and at - 0.0005 or at - 0.07, last[2]}) end -- it stood still until now; or it's a cut
			table.insert(list, {at, cf})
		end
		local t = now - s.lag - LATE
		while list[2] and list[2][1] <= t do table.remove(list, 1) end
		local a, b = list[1], list[2]
		local to = b and t > a[1] and a[2]:Lerp(b[2], (t - a[1]) / (b[1] - a[1])) or a[2]
		if cf ~= to then body.CFrame = to end
		s.wrote = body.CFrame
	end
	for m in pairs(glide) do if not m.Parent then glide[m] = nil end end
end)
local rolling = {} -- drone -> last place and wheel angle
RunService.RenderStepped:Connect(function(dt)
	for _, m in ipairs(gadgets:GetChildren()) do
		if m.Name == "Drone" and m.PrimaryPart then
			local r = rolling[m]
			local cf = m.PrimaryPart.CFrame
			if not r then
				r = {cf = cf, a = 0, speed = 0, axles = {}}; rolling[m] = r
				for _, w in ipairs(m:GetDescendants()) do if w:IsA("Weld") and w.Name == "Axle" then table.insert(r.axles, {w, w.C0}) end end
			end
			local moved = (cf.Position - r.cf.Position):Dot(cf.LookVector) / math.max(dt, 1e-3)
			r.speed += (math.clamp(moved, -20, 20) - r.speed) * math.min(1, dt * 8)
			r.cf = cf; r.a = (r.a - r.speed * dt / INFO.Drone.Size) % (2 * math.pi)
			for _, x in ipairs(r.axles) do x[1].C0 = CF(x[2].Position) * ANG(r.a, 0, 0) * x[2].Rotation end
			m:SetAttribute("Rolling", math.abs(r.speed) > 1.5)
		end
	end
	for m in pairs(rolling) do if not m.Parent then rolling[m] = nil end end
end)
task.spawn(function() -- the motor hum while one drives
	local hums = {}
	while true do
		task.wait(0.1)
		for _, m in ipairs(gadgets:GetChildren()) do
			if m.Name == "Drone" and m.PrimaryPart then
				local s = hums[m]
				local id = Sfx.idsOf("DroneMotor")[1]
				local on = m:GetAttribute("Rolling") == true
				if not s and on and id then
					s = Instance.new("Sound"); s.Name = "Motor"; s:SetAttribute("SfxOwn", true); s.SoundId = Sfx.url(id); s.Looped = true; s.Volume = 0
					s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 5; s.RollOffMaxDistance = 60; s.Parent = m.PrimaryPart; hums[m] = s
				end
				if s then -- stopped, not just turned down, while it stands still
					s.Volume += ((on and Sfx.CUES.DroneMotor.vol or 0) - s.Volume) * 0.4
					s.PlaybackSpeed = 0.75 + 0.25 * math.clamp(math.abs(rolling[m] and rolling[m].speed or 0) / 14, 0, 1)
					if on and not s.IsPlaying then s:Play() elseif not on and s.IsPlaying and s.Volume < 0.01 then s:Stop() end
				end
			end
		end
		for m in pairs(hums) do if not m.Parent then hums[m] = nil end end
	end
end)

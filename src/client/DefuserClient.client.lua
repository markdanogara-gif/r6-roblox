-- The defuser on everyone's screen: planting and disabling it from your own eyes and on others, the armed one on the floor, and
-- the pack when it's dropped. MatchServer decides everything and says so with
-- attributes on the character: DefuserWork = "Plant" / "Disable", DefuserAt = the case's place, DefuserTime = how long it takes.
-- Its models are tagged DefuserCase, with Base (their place) and State ("Dropped", "Armed", "Dead").
-- _G.DefuserHands[character] = {[-1], [1]} (CFrames), for whoever draws his arms.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Guns = RS:WaitForChild("Guns")
local Models = require(Guns:WaitForChild("Models"))
local Kit = require(Guns:WaitForChild("DefuserKit"))
local Arms = require(Guns:WaitForChild("Arms"))
local Sfx = require(RS:WaitForChild("Sfx"))
local MS = RS:WaitForChild("HUD"):WaitForChild("MatchState")
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local FAR = 200
local folder = Instance.new("Folder"); folder.Name = "DefuserLooks"; folder.Parent = workspace
local hands = {}
_G.DefuserHands = hands
local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end

-- ===== the ones on the floor =====
local looks = {} -- model -> its kit
local function armedAt(at) -- the planted one, if it's there
	for _, m in ipairs(CS:GetTagged("DefuserCase")) do
		local base = m:GetAttribute("Base")
		if m:IsDescendantOf(workspace) and base and m:GetAttribute("State") ~= "Dropped" and (base.Position - at.Position).Magnitude < 0.5 then return m end
	end
end
local function device(m)
	local base, state = m:GetAttribute("Base"), m:GetAttribute("State")
	local k = looks[m]
	if not k then
		k = base and Kit.New(state == "Dropped" and "Pack" or "Case", folder)
		if not k then return end
		looks[m] = k
		local function hide(p) if p:IsA("BasePart") then p.LocalTransparencyModifier = 1; p.CastShadow = false end end
		for _, p in ipairs(m:GetChildren()) do hide(p) end
		m.ChildAdded:Connect(hide)
	end
	if state == "Dropped" then Kit.Place(k, base * CF(0, 0.62, 0) * ANG(rad(80), 0, 0)) return end -- lying on its straps
	Kit.Place(k, base, 1, 1)
	if (base.Position - cam.CFrame.Position).Magnitude > 70 then return end
	if state == "Dead" then Kit.Screen(k, "Off")
	else Kit.Screen(k, "Armed", math.clamp((MS:GetAttribute("TimeLeft") or 0) / (m:GetAttribute("Time") or 45), 0, 1)) end
end

-- ===== somebody working at it =====
local jobs = {} -- character -> {kind, at, T, t0, kit, weapon, sounds, last}
local shutting = {} -- cases being packed away again: {kit, t0, frame, lid, up}
local function hush(j) if j.typing then j.typing:Stop(); j.typing = nil end end
local function finish(char)
	local j = jobs[char]
	if not j then return end
	jobs[char] = nil; hands[char] = nil; hush(j)
	if j.weapon then j.weapon:Destroy() end
	if j.kit then
		if armedAt(j.at) or not j.state then Kit.Remove(j.kit) -- the planted one has taken its place
		else
			if j.state.lid > 0.2 then Sfx.Play("DefuserShut", j.at.Position) end
			table.insert(shutting, {kit = j.kit, t0 = os.clock(), frame = j.state.frame, lid = j.state.lid, up = j.state.aerial})
		end
	end
	return j
end
local function work(char, carried) -- one frame of it; back: the job, or nil when there's none
	local kind, at = char:GetAttribute("DefuserWork"), char:GetAttribute("DefuserAt")
	local j = jobs[char]
	if j and (j.kind ~= kind or j.at ~= at) then finish(char); j = nil end
	if not kind or not at then return end
	if not j then j = {kind = kind, at = at, T = char:GetAttribute("DefuserTime") or 7, t0 = os.clock(), sound = 1}; jobs[char] = j end
	local t = os.clock() - j.t0
	if kind == "Plant" then
		j.kit = j.kit or Kit.New("Case", folder)
		j.state = Kit.Plant(at, carried, t, j.T)
		if j.kit then Kit.Place(j.kit, j.state.frame, j.state.lid, j.state.aerial); Kit.Screen(j.kit, j.state.screen, j.state.amount) end
	else
		if not j.weapon then
			local owner=Players:GetPlayerFromCharacter(char)
			local id=owner and owner:GetAttribute("TestPrimary")
			if not id or not Models.Specs[id] then id="M4" end
			j.weapon,j.parts=Models.Build(id,true,false,Models.Attach.Kit(owner,id))
			j.weapon.Parent=folder
			j.butt=0
			for _,entry in ipairs(j.parts) do
				j.butt=math.max(j.butt,entry[2].Z+entry[1].Size.Z*.5)
			end
		end
		-- Lift, accelerate vertically into the case, then recoil. Finish on impact.
		local cycle=math.clamp(t/j.T,0,1)*math.max(1,math.floor(j.T/.92))
		local f=math.min(cycle%1/.9,1)
		if t>=j.T then f=1 end
		local lift=f<.65 and ease(f/.65) or 1-((f-.65)/.35)^2
		local frame=at*CF(.06,.44+lift*1.15,.06+lift*.16)*ANG(rad(82-24*lift),0,0)*CF(0,-.18,-j.butt)
		for _,entry in ipairs(j.parts) do entry[1].CFrame=frame*entry[2] end
		j.state={hands={[-1]={"Hold",frame*CF(-.12,.15,-.48)},[1]={"Grip",frame*CF(.08,-.08,.12)}}}
	end
	local list = kind == "Plant" and Kit.PLANT_SOUNDS or {}
	while list[j.sound] and t >= list[j.sound][2] do
		local s = Sfx.Play(list[j.sound][1], at.Position + V(0, 0.4, 0))
		if list[j.sound][1] == "DefuserWork" then j.typing = s end
		j.sound += 1
	end
	return j
end

-- ===== your own view: down on a knee, bent over it, looking at the keys =====
local EYE = {Plant = CF(0, 1.95, 1.12), Disable = CF(-0.05, 2.15, 1.55)}
local LOOK = {Plant = V(0, 0.62, -0.10), Disable = V(-0.05, 0.62, 0.15)}
local view -- {k, from = your look before it, to = the view at the case}
local rig, model
local let -- hands going back down: {t0, [side] = {pose, CFrame in view}}
local prompt -- the one being held, and where its attachment belongs
local PPS = game:GetService("ProximityPromptService")
PPS.PromptButtonHoldBegan:Connect(function(pr)
	if (pr.Name == "DefuserPlant" or pr.Name == "DefuserDisable" or pr.Name == "RevivePrompt") and pr.Parent:IsA("Attachment") then prompt = {pr = pr, att = pr.Parent, at = pr.Parent.Position} end
end)
PPS.PromptButtonHoldEnded:Connect(function(pr) if prompt and prompt.pr == pr then prompt.att.Position = prompt.at; prompt = nil end end)
local function myHum() local c = plr.Character; local h = c and c:FindFirstChildOfClass("Humanoid"); return h and h.Health > 0 and h or nil end
RunService:BindToRenderStep("DefuserView", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local char = plr.Character
	local kind, at = char and char:GetAttribute("DefuserWork"), char and char:GetAttribute("DefuserAt")
	local busy = kind and at and myHum() and not _G.CamsOpen
	if busy and not (view and view.at == at and view.kind == kind) then
		view = {k = 0, from = cam.CFrame.Rotation, at = at, kind = kind, to = CFrame.lookAt((at * EYE[kind]).Position, at * LOOK[kind])}
		if _G.MechStance and _G.MechStance() == "Prone" and _G.StandUp then _G.StandUp() end
	end
	if view and (not myHum() or _G.CamsOpen) then view = nil end
	if view then
		view.k = math.clamp(view.k + (busy and dt / 0.55 or -dt / 0.4), 0, 1)
		cam.CFrame = (CF(cam.CFrame.Position) * view.from):Lerp(view.to, ease(view.k)) -- (the camera script carries on from the look we leave)
		if view.k <= 0 then view = nil end
	end
	-- a prompt that leaves the screen ends the hold, and the view goes down to the case: keep it in front of you (only here).
	-- Last, from where the view ended up: measured before it moved, the prompt was left up above the screen
	if prompt then prompt.att.WorldPosition = cam.CFrame * V(0, -0.5, -1.5) end
end)
RunService:BindToRenderStep("DefuserHands", Enum.RenderPriority.Camera.Value + 6, function()
	local char = plr.Character
	local j = char and (jobs[char] or char:GetAttribute("DefuserWork")) and work(char, cam.CFrame * CF(0, -0.95, -1.75) * ANG(rad(12), 0, 0))
	if j and not myHum() then j = nil end
	if not j and not let then
		if model then model:Destroy(); model, rig = nil, nil end
		return
	end
	if not model then model = Instance.new("Model"); model.Name = "DefuserArms"; model.Parent = cam; rig = Arms.New(model) end
	if j then
		let = {t0 = os.clock()}
		for _, s in ipairs({-1, 1}) do
			local h = j.state.hands[s]
			let[s] = {h[1], cam.CFrame:ToObjectSpace(h[2])}
			Arms.Pose(rig, s, h[1], h[2], Arms.Shoulder(cam.CFrame, s))
		end
	else -- off it and down out of sight
		local t = os.clock() - let.t0
		if t > 0.3 or not myHum() then let = nil; return end
		for _, s in ipairs({-1, 1}) do Arms.Pose(rig, s, let[s][1], cam.CFrame * CF(0, -2.4 * ease(t / 0.3), 0.4 * ease(t / 0.3)) * let[s][2], Arms.Shoulder(cam.CFrame, s)) end
	end
end)

-- ===== everybody else, bots too =====
local function other(char)
	local root, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or (root.Position - cam.CFrame.Position).Magnitude > FAR then finish(char); return end
	local _, yaw = root.CFrame:ToOrientation()
	local legs = hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0
	local floor = root.Position.Y - root.Size.Y / 2 - hum.HipHeight - legs
	local j = work(char, CF(root.Position.X, floor + 2.1, root.Position.Z) * ANG(0, yaw, 0) * CF(0, 0, -1.15))
	if not j then return end
	local mine = hands[char] or {}; hands[char] = mine
	for _, s in ipairs({-1, 1}) do -- (his hands are fists around a grip: from the wrist to where that fist sits)
		mine[s] = j.state.hands[s][2] * CF(0, 0.06, j.state.hands[s][1] == "Open" and -0.35 or 0)
	end
end
RunService:BindToRenderStep("DefuserLooks", Enum.RenderPriority.Last.Value, function()
	local seen = {}
	local function each(char) if char and char ~= plr.Character and (jobs[char] or char:GetAttribute("DefuserWork")) then seen[char] = true; other(char) end end
	for _, p in ipairs(Players:GetPlayers()) do each(p.Character) end
	for _, m in ipairs(CS:GetTagged("MatchBot")) do each(m) end
	for char in pairs(jobs) do if char ~= plr.Character and not seen[char] or not char.Parent then finish(char) end end
	for m, k in pairs(looks) do if not m:IsDescendantOf(workspace) then Kit.Remove(k); looks[m] = nil end end
	for _, m in ipairs(CS:GetTagged("DefuserCase")) do if m:IsDescendantOf(workspace) then device(m) end end
	for i = #shutting, 1, -1 do
		local s = shutting[i]; local x = (os.clock() - s.t0) / 0.35
		if x >= 1 then Kit.Remove(s.kit); table.remove(shutting, i)
		else Kit.Screen(s.kit, "Off"); Kit.Place(s.kit, s.frame * CF(0, 0, 0.4 * ease(x * 1.4 - 0.4)), s.lid * (1 - ease(x * 1.6)), s.up * (1 - ease(x * 2))) end
	end
end)

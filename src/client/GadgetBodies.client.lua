-- What everybody else sees of a gadget being set up: the thing itself in front of another player's chest, going to its spot at
-- the pace of his own hands, until the placed one takes over. From two attributes GadgetServer keeps on the character:
-- HeldGadget = which one is in his hands, PlaceAt = where it's going while he sets it up. Only looks.
-- _G.HeldItems[character] = {[-1] = left hand, [1] = right hand} (CFrames), for whoever draws his arms.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Gd = require(RS:WaitForChild("Guns"):WaitForChild("Gadgets"))
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local plr = Players.LocalPlayer
local FAR = 200
local folder = Instance.new("Folder"); folder.Name = "GadgetBodies"; folder.Parent = workspace
-- middle = the model's middle in its own frame, out = how far in front of the chest, tilt; grip = the hands, from that middle
local HOLD = {
	HardBreach = {middle = V(0, 0, 0), out = 1.35, tilt = -35, grip = 1.75},
	Claymore = {middle = V(0, 0.5, 0), out = 1.15, tilt = -8, grip = 0.45},
	Shield = {middle = V(0, 1.9, 0), out = 1.3, tilt = -4, grip = 1.07},
	Wire = {middle = V(0, 0, 0), out = 1.2, tilt = 12, grip = 0.55, model = "WireSpool", rest = V(0, 0.32, 0)},
	BPCam = {middle = V(0, 0, 0.15), out = 1.15, tilt = -12, grip = 0.8},
}
local held = {} -- character -> {kind, model, list, at = where it's going, t0}
local hands = {}
_G.HeldItems = hands
local function drop(char)
	if held[char] then held[char].model:Destroy(); held[char] = nil end
	hands[char] = nil
end
RunService:BindToRenderStep("GadgetBodies", Enum.RenderPriority.Last.Value, function()
	for char in pairs(held) do if not char.Parent then drop(char) end end
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p ~= plr and p.Character
		if not char then continue end
		local kind = char:GetAttribute("HeldGadget")
		local root, head, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Head"), char:FindFirstChildOfClass("Humanoid")
		local how = kind and HOLD[kind]
		if not how or not root or not head or not hum or hum.Health <= 0 or (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > FAR then drop(char); continue end
		local h = held[char]
		if not h or h.kind ~= kind then
			drop(char)
			local model, list = Gd.Build(how.model or kind, true)
			model.Name = "Held"; model.Parent = folder
			h = {kind = kind, model = model, list = list}; held[char] = h
		end
		local to = char:GetAttribute("PlaceAt")
		if to ~= h.at then h.at = to; h.t0 = os.clock() end
		local floor = root.Position.Y - root.Size.Y / 2 - hum.HipHeight
		local _, yaw = root.CFrame:ToOrientation()
		local frame = CF(root.Position.X, floor + math.max(0.35, (head.Position.Y - floor) * 0.66), root.Position.Z) * ANG(0, yaw, 0)
			* CF(0, 0, -how.out) * ANG(rad(how.tilt), 0, 0) * CF(-how.middle)
		if to then
			local k = Gd.ease((os.clock() - h.t0) / (Gd.INFO[kind].Time * 0.45))
			frame = frame:Lerp(to * CF(how.rest or V(0, 0, 0)), k)
		end
		if h.shown ~= frame then h.shown = frame; Gd.Pose(how.model or kind, h.list, frame, 1) end
		local mine = hands[char] or {}; hands[char] = mine
		for _, s in ipairs({-1, 1}) do mine[s] = frame * CF(how.middle + V(s * how.grip, 0, 0.1)) end
	end
end)

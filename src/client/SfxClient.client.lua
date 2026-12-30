-- Loads the Sfx module as soon as the player joins, so every sound cue is preloaded before it's first
-- needed and cues sent by the server (grenade bounces, explosions, wall hits) are played from the start.
-- Also keeps watch over what is left playing (below).
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Sfx = require(RS:WaitForChild("Sfx"))

-- ===== behind the menus the game is only just heard =====
local MENU_VOLUME = 0.12
RunService.Heartbeat:Connect(function(dt)
	local want = (_G.MainMenuOpen or _G.TestMenuOpen) and MENU_VOLUME or 1
	local v = Sfx.World.Volume
	if math.abs(v - want) > 0.002 then Sfx.World.Volume = v + (want - v) * math.min(1, dt * 6) elseif v ~= want then Sfx.World.Volume = want end
end)

-- ===== Roblox's own character sounds =====
-- Roblox's footstep, wind, climbing and swimming loops are only ever stopped by the humanoid changing to a state its script
-- knows. It doesn't know Physics (our vault, rappel) or a body held still by the server, so the last loop ran on for good.
local LOOPS = {"Running", "FreeFalling", "Climbing", "Swimming"}
local QUIET = {Physics = true, PlatformStanding = true, Dead = true, Ragdoll = true, FallingDown = true, Seated = true}
-- Spatialise the existing movement loops at the remote character.
-- Limit obstruction checks to moving players in earshot, ten times a second.
local function remoteSteps()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local ear = cam.CFrame.Position
	for _, other in ipairs(Players:GetPlayers()) do
		local char = other.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local sound = root and root:FindFirstChild("Running")
		if other == Players.LocalPlayer or not sound or not sound:IsA("Sound") then continue end
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1,0,1)).Magnitude
		local strength = math.clamp(speed / 16, 0, 1)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 7
		sound.RollOffMaxDistance = 18 + 36 * strength
		local delta = root.Position - ear
		if speed < .5 or delta.Magnitude > sound.RollOffMaxDistance then
			sound.Volume = 0
			continue
		end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = {cam, char, Players.LocalPlayer.Character}
		rp.RespectCanCollide = true
		local blocked = workspace:Raycast(ear, delta, rp) ~= nil
		local eq = sound:FindFirstChild("StepOcclusion")
		if not eq then
			eq = Instance.new("EqualizerSoundEffect")
			eq.Name = "StepOcclusion"
			eq.HighGain, eq.MidGain = -17, -7
			eq.Parent = sound
		end
		eq.Enabled = blocked
		sound.Volume = (.13 + .64 * strength) * (blocked and .48 or 1)
	end
end
task.spawn(function() while task.wait(.1) do remoteSteps() end end)
local hushed = {} -- the ones we stopped, with the volume to give back
RunService:BindToRenderStep("SoundWatch", Enum.RenderPriority.Last.Value, function()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = root and char:FindFirstChildOfClass("Humanoid")
		if hum and root then
			local still = hum.Health <= 0 or root.Anchored or QUIET[hum:GetState().Name] or p == Players.LocalPlayer and _G.Rappelling
			for _, n in ipairs(LOOPS) do
				local s = root:FindFirstChild(n)
				if s and s:IsA("Sound") then
					if still then
						if s.IsPlaying then if not hushed[s] then hushed[s] = s.Volume end; s:Stop() end
					elseif hushed[s] then s.Volume = hushed[s]; hushed[s] = nil end
				end
			end
		end
	end
	for s in pairs(hushed) do if not s.Parent then hushed[s] = nil end end
end)

-- ===== what is playing? =====
-- For hunting a sound nobody can place: set the attribute SoundReport on workspace (any value) in a playtest and the Output
-- lists everything playing. A looped sound that isn't ours is named once by itself, a few seconds after joining.
local function list(all)
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		local ok, line = pcall(function()
			if d:IsA("Sound") and d.IsPlaying and (all or d.Looped and not d:GetAttribute("SfxOwn")) then
				return string.format("%s  %s  volume %.2f  speed %.2f%s  %.1f of %.1f s", d:GetFullName(), d.SoundId, d.Volume, d.PlaybackSpeed, d.Looped and "  LOOPED" or "", d.TimePosition, d.TimeLength)
			elseif d:IsA("AudioPlayer") and d.IsPlaying and (all or d.Looping) then
				return string.format("%s  %s  volume %.2f  speed %.2f%s", d:GetFullName(), d.Asset, d.Volume, d.PlaybackSpeed, d.Looping and "  LOOPED" or "")
			end
		end)
		if ok and line then n += 1; print("[sound] " .. line) end
	end
	if all then print("[sound] " .. n .. " playing") end
end
workspace:GetAttributeChangedSignal("SoundReport"):Connect(function() list(true) end)
if RunService:IsStudio() then task.delay(8, list) end

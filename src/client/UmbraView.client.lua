-- Frame the observatory until the menu covers the world or play begins.
-- Leave CameraType and CameraSubject to the normal player and spectator cameras.
local run = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local focus = CFrame.new(0, 28, 20)
local view = CFrame.lookAt(Vector3.new(-38, 15, 112), focus.Position)
local deadline = os.clock() + 45
run:BindToRenderStep("UmbraView", Enum.RenderPriority.Camera.Value + 1, function()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local cam = workspace.CurrentCamera
	if player.Character or (gui and gui:FindFirstChild("MainMenu")) or os.clock() >= deadline
		or (cam and cam.CameraType == Enum.CameraType.Scriptable) then
		run:UnbindFromRenderStep("UmbraView")
	elseif cam then
		cam.CFrame = view
		cam.Focus = focus
	end
end)

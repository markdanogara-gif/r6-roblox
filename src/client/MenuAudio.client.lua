-- The volume settings, the main menu's music and the menus' own sounds.
--   Settings (Settings > Audio, saved with the rest, in percent: Binds.Volumes)
--     MasterVolume  everything the game plays (Sfx.Master; voice chat isn't part of it)
--     MenuMusic, MenuSfx  the two groups here, which sit beside the game's own sounds, so the game going quiet behind a menu leaves them alone
--   Music  audio/menu/menu-theme (tools/make_menu_audio.py): one loop without a seam, only while the main menu is up. It carries on where it
--     left off when you come back
--   Sounds  menu-hover, menu-click and menu-back. The mouse's are played from here for every button of the menus below; the menus
--     themselves play the controller's and the keyboard's: _G.MenuSfx("Hover" / "Click" / "Back")
-- A file is there once it has an id (Sfx.FILE_IDS); until then it's simply silent.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UIS = game:GetService("UserInputService")
local Sfx = require(RS:WaitForChild("Sfx"))
local Binds = require(RS:WaitForChild("Binds"))
local plr = Players.LocalPlayer

-- ===== volumes =====
local function group(name)
	local g = Instance.new("SoundGroup"); g.Name = name; g.Volume = 1; g.Parent = Sfx.Master
	return g
end
local groups = {MasterVolume = Sfx.Master, MenuMusic = group("MenuMusic"), MenuSfx = group("MenuSfx")}
for key, g in pairs(groups) do
	local function apply()
		local v = plr:GetAttribute(key)
		if type(v) ~= "number" then v = Binds.Volumes[key][3] end
		g.Volume = math.clamp(v / 100, 0, 1) ^ 1.6 -- half way on the slider sounds like about half
	end
	apply(); plr:GetAttributeChangedSignal(key):Connect(apply)
end
local function sound(name, id, into)
	local s = Instance.new("Sound"); s.Name = name; s:SetAttribute("SfxOwn", true); s.SoundId = Sfx.url(id); s.SoundGroup = into; s.Parent = SoundService
	return s
end

-- ===== the menus' sounds =====
local FILES = {Hover = {"menu-hover", 0.45}, Click = {"menu-click", 0.8}, Back = {"menu-back", 0.7}} -- file, volume
local voices, lastAt = {}, {Hover = -1, Click = -1, Back = -1}
local function menuSfx(name)
	local f, now = FILES[name], os.clock()
	if not f or now - lastAt[name] < 0.05 or name == "Hover" and now - math.max(lastAt.Click, lastAt.Back) < 0.12 then return end -- (a page that has just opened under the pointer keeps quiet)
	if name == "Click" and now - lastAt.Back < 0.12 then return end -- a button that closes something says it once
	if name == "Back" and voices.Click then for _, s in ipairs(voices.Click) do s:Stop() end end
	local id = Sfx.fileId(f[1])
	if not id then return end
	lastAt[name] = now
	local v = voices[name]
	if not v then
		v = {i = 0}; voices[name] = v
		for i = 1, 3 do v[i] = sound(f[1], id, groups.MenuSfx); v[i].Volume = f[2] end
	end
	v.i = v.i % 3 + 1
	v[v.i].TimePosition = 0; v[v.i]:Play()
end
_G.MenuSfx = menuSfx
local pointed = Vector2.new(-1, -1) -- where the pointer was at the last hover: a button redrawn under a still pointer isn't a new one
local function wire(d)
	if not d:IsA("GuiButton") then return end
	d.MouseEnter:Connect(function()
		if Binds.usingPad() or not d.Active then return end
		local at = UIS:GetMouseLocation()
		if (at - pointed).Magnitude < 2 then return end
		pointed = at; menuSfx("Hover")
	end)
	d.Activated:Connect(function() menuSfx("Click") end)
end
for _, name in ipairs({"MainMenu", "SettingsMenu", "TestMenu"}) do
	task.spawn(function()
		local gui = plr:WaitForChild("PlayerGui"):WaitForChild(name, 60)
		if not gui then return end
		gui.DescendantAdded:Connect(wire)
		for _, d in ipairs(gui:GetDescendants()) do wire(d) end
	end)
end

-- ===== the music =====
local VOLUME, IN, OUT = 0.6, 2.5, 1.2 -- how loud at 100%, seconds to fade in and out
local music
local level = 0 -- 0 to 1: how far it's faded in
local since = os.clock()
RunService.Heartbeat:Connect(function(dt)
	local up = _G.MainMenuOpen == true and (plr:GetAttribute("SettingsLoaded") == true or os.clock() - since > 8)
	if up and not music then
		local id = Sfx.fileId("menu-theme")
		if not id then return end
		music = sound("menu-theme", id, groups.MenuMusic)
		music.Looped = true; music.Volume = 0; music:Play()
	end
	if not music then return end
	if up and music.IsPaused then music:Resume() end
	local to = up and 1 or 0
	if level == to then return end
	if up and not music.IsLoaded then return end -- fades in from its first note, not half way through the fade
	level = up and math.min(1, level + dt / IN) or math.max(0, level - dt / OUT)
	music.Volume = VOLUME * level * level * (3 - 2 * level)
	if level == 0 then music:Pause() end
end)

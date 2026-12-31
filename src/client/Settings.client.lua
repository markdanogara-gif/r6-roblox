-- P, or the cogwheel at the top right of the menus, opens settings. General controls FOV and graphics, Audio the volumes. MechanicsServer validates saved settings.
-- Mouse and controller look settings are independent. Binds defines ranges and defaults.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local remotes = RS:WaitForChild("MechRemotes")
local save = remotes:WaitForChild("SaveSettings")
local Binds = require(RS:WaitForChild("Binds"))
local Look = require(RS:WaitForChild("Interface")) -- the options on the INTERFACE page

-- name, label, min, max, default, step
local SLIDERS = {
	{"FOV", "Field of view", 60, 90, 70, 1},
	{"Graphics", "Graphics", 1, 3, 3, 1},
}
local AUDIO = { -- ranges and defaults are Binds.Volumes', MenuAudio applies them
	{"MasterVolume", "Master Volume"},
	{"MenuMusic", "Menu Music"},
	{"MenuSfx", "Menu SFX"},
}
local condensed = Font.new("rbxasset://fonts/families/Oswald.json",Enum.FontWeight.SemiBold)
local DARK, PANEL, ACCENT, TEXT, DIM = Color3.fromRGB(26,34,48), Color3.fromRGB(40,49,67), Color3.fromRGB(241,82,65), Color3.fromRGB(250,250,252), Color3.fromRGB(155,168,186)
local gui = Instance.new("ScreenGui"); gui.Name = "SettingsMenu"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui:GetPropertyChangedSignal("Enabled"):Connect(function() _G.SettingsOpen = gui.Enabled end)
gui.DisplayOrder = 50; gui.Enabled = false; gui.Parent = plr:WaitForChild("PlayerGui")
local function make(class, props, parent)
	local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o
end
local shade = make("Frame", {Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=.04,BorderSizePixel=0},gui)
make("UIGradient",{Rotation=55,Color=ColorSequence.new({
	ColorSequenceKeypoint.new(0,Color3.fromRGB(64,76,96)),
	ColorSequenceKeypoint.new(.64,Color3.fromRGB(39,51,71)),
	ColorSequenceKeypoint.new(1,Color3.fromRGB(96,107,125))})},shade)
local H = 780
local panel = make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
	Size=UDim2.fromOffset(1320,H),BackgroundTransparency=1},shade)
local scale = make("UIScale", {}, panel)
local function fit()
	scale.Scale = math.min(shade.AbsoluteSize.X / 1450,shade.AbsoluteSize.Y / (H+54))
end
shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
local function label(txt, x, y, w, ts, color, align, parent)
	return make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 22), Text = txt,
		TextColor3 = color or TEXT, Font = Enum.Font.GothamMedium, TextSize = ts or 15, TextXAlignment = align or Enum.TextXAlignment.Left}, parent or panel)
end
-- Local focus avoids Roblox's thumbstick cursor and selection outline.
local focused, hovered
local paint, actions, adjustments = {}, {}, {}
local function highlight(b, draw)
	b.Selectable = false
	b.AutoButtonColor = false
	paint[b] = draw
	b.MouseEnter:Connect(function()
		if not Binds.usingPad() then hovered = b; draw(true) end
	end)
	b.MouseLeave:Connect(function()
		if hovered == b then hovered = nil end
		if focused ~= b then draw(false) end
	end)
end
local function focus(b)
	if focused then paint[focused](false) end
	focused = b
	if not b then return end
	if _G.MenuSfx then _G.MenuSfx("Hover") end
	paint[b](true)
	local frame = b.Parent
	if frame:IsA("ScrollingFrame") then
		local top = b.Position.Y.Offset
		local bottom = top + b.Size.Y.Offset
		local height = frame.AbsoluteWindowSize.Y / scale.Scale
		frame.CanvasPosition = Vector2.new(0, math.max(0, math.min(top, math.max(frame.CanvasPosition.Y, bottom - height))))
	end
end
local function activate(b, fn)
	actions[b] = fn
	b.Activated:Connect(fn)
end
local function button(txt, x, y, w, h, parent)
	local b = make("TextButton", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = txt, TextColor3 = TEXT,
		Font = Enum.Font.GothamMedium, TextSize = 13, BackgroundColor3 = DARK, BorderSizePixel = 0}, parent or panel)
	local tint = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = ACCENT,
		BorderSizePixel = 0, BackgroundTransparency = 0.76, Visible = false}, b)
	highlight(b, function(on) tint.Visible = on end)
	return b
end
local close = button("<",20,12,42,52)
close.TextSize = 28
label("CONTROL OPTIONS",78,25,460,36).FontFace = condensed
local pages,tabs,rows,lines = {},{},{},{}
local order,current = {"Mouse","Controls","Controller","Remap","Look","Game","Audio"},"Mouse"
local function row(parent,b) table.insert(rows[parent],b) end
local function page(name,title,x,w,wide)
	local f=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(0,146),Size=UDim2.fromOffset(wide and 1320 or 560,602)},panel)
	pages[name],rows[f]=f,{}
	local b=button(title,x,78,w,44)
	b.BackgroundTransparency=1
	b.FontFace=condensed
	b.TextSize=19
	tabs[name]=b
	lines[name]=make("Frame",{Position=UDim2.fromOffset(x,122),Size=UDim2.fromOffset(w,5),BorderSizePixel=0},panel)
	if not wide then
		local titleLabel=label(title,640,24,560,24,TEXT,nil,f)
		titleLabel.FontFace=condensed
		local desc = name=="Audio" and "Master Volume covers the whole game except voice chat. Menu Music and Menu SFX only change the menus." or name=="Game" and "Adjust how much of the scene you can see. Higher values give a wider view." or name=="Remap" and "Select an action and press a controller button. RT is reserved for firing." or "Select an action and press a key or mouse button."
		local detail=label(desc,640,65,500,17,TEXT,nil,f)
		detail.Size=UDim2.fromOffset(500,90)
		detail.TextWrapped=true
		detail.TextYAlignment=Enum.TextYAlignment.Top
	end
	return f
end
local mousePage=page("Mouse","MOUSE & KEYBOARD",20,196,true)
local ctrlPage=page("Controls","KEY REMAPPING",216,172)
local stickPage=page("Controller","CONTROLLER",388,144,true)
local padPage=page("Remap","CONTROLLER REMAPPING",532,230)
local lookPage=page("Look","INTERFACE",762,132,true)
local gamePage=page("Game","GENERAL",894,118)
local audioPage=page("Audio","AUDIO",1012,98)
local capturing -- keyboard action and button
local function showPage(name)
	current = name
	if name ~= "Controls" and capturing then capturing[2].Text = Binds.label(capturing[1], true); capturing = nil end
	for n,f in pairs(pages) do
		f.Visible=n==name
		lines[n].BackgroundColor3=n==name and ACCENT or DIM
		lines[n].BackgroundTransparency=n==name and 0 or .65
		tabs[n].TextColor3=n==name and TEXT or Color3.fromRGB(211,219,232)
	end
	if gui.Enabled and Binds.usingPad() then focus(rows[pages[name]][1]) end
end
for n, b in pairs(tabs) do b.Activated:Connect(function() showPage(n) end) end
showPage("Mouse")

local function fmt(v, step) return step >= 1 and tostring(math.floor(v + 0.5)) or string.format(step >= 0.1 and "%.1f" or "%.2f", v) end
local pendingSend = {}
local function send(k, v)
	if k:match("^Pad_") or k:match("^Bind_") then
		save:FireServer({[k] = v})
	else
		pendingSend[k] = v
	end
end
task.spawn(function() -- batch slider changes into one save every 0.5 s
	while true do
		task.wait(0.5)
		if next(pendingSend) then local t = pendingSend; pendingSend = {}; save:FireServer(t) end
	end
end)

local sliders = {}
local dragging
local function addSlider(d, parent, y)
	local name, text, mn, mx, def, step, percent = d[1], d[2], d[3], d[4], d[5], d[6], Binds.Volumes[d[1]] ~= nil
	local title = label(text, 20, y, 300, 15, nil, nil, parent)
	local val = label("", 440, y, 100, 15, ACCENT, Enum.TextXAlignment.Right, parent)
	local bar = make("Frame", {Position = UDim2.fromOffset(20, y + 30), Size = UDim2.fromOffset(520, 6), BackgroundColor3 = DARK, BorderSizePixel = 0}, parent)
	local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0}, bar)
	local knob = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = TEXT, BorderSizePixel = 0}, bar)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
	local hit = make("TextButton", {BackgroundTransparency = 1, Text = "", Position = UDim2.fromOffset(0, -10), Size = UDim2.new(1, 0, 0, 26)}, bar)
	local s = {name = name, mn = mn, mx = mx, def = def, step = step, bar = bar}
	row(parent, hit)
	highlight(hit, function(on)
		title.TextColor3 = on and ACCENT or TEXT
		knob.BackgroundColor3 = on and ACCENT or TEXT
		knob.Size = on and UDim2.fromOffset(20, 20) or UDim2.fromOffset(16, 16)
	end)
	function s.show(v)
		local k = (v - mn) / (mx - mn)
		fill.Size = UDim2.fromScale(k, 1); knob.Position = UDim2.fromScale(k, 0.5); val.Text = name == "Graphics" and ({"Low", "Medium", "High"})[v] or fmt(v, step) .. (percent and "%" or "")
	end
	function s.set(v)
		v = math.clamp(math.floor(v / step + 0.5) * step, mn, mx)
		s.show(v)
		plr:SetAttribute(name, v) -- applies at once here; the server keeps and saves the same value
		send(name, v)
	end
	adjustments[hit] = function(direction)
		local value = plr:GetAttribute(name) or def
		if (direction > 0 and value < mx) or (direction < 0 and value > mn) then s.set(value + direction * (percent and 5 or step)) end
	end
	s.show(plr:GetAttribute(name) or def)
	plr:GetAttributeChangedSignal(name):Connect(function() local v = plr:GetAttribute(name); if v and dragging ~= s then s.show(v) end end)
	hit.MouseButton1Down:Connect(function(x) dragging = s; s.set(mn + math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1) * (mx - mn)) end)
	table.insert(sliders, s)
end
for i, d in ipairs(SLIDERS) do addSlider(d, gamePage, 16 + (i - 1) * 54) end
for i, d in ipairs(AUDIO) do
	local v = Binds.Volumes[d[1]]
	addSlider({d[1], d[2], v[1], v[2], v[3], 1}, audioPage, 16 + (i - 1) * 64)
end
-- INTERFACE: sights, laser, crosshair, colours and what's on the screen, with a picture of how it looks beside the list
do
	local heading = label("", 880, 304, 418, 22, TEXT, nil, lookPage); heading.FontFace = condensed
	local help = label("", 880, 340, 405, 17, TEXT, nil, lookPage)
	help.Size = UDim2.fromOffset(405, 110); help.TextWrapped = true; help.TextYAlignment = Enum.TextYAlignment.Top
	local view = make("Frame", {Position = UDim2.fromOffset(880, 16), Size = UDim2.fromOffset(405, 270), BackgroundColor3 = Color3.fromRGB(112, 120, 122), BorderSizePixel = 0, ClipsDescendants = true}, lookPage)
	make("UIGradient", {Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 116, 108))}, view)
	local function spot(x, y, name) -- a place in the picture, with what it is under it
		local t = label(name, x - 60, 236, 120, 13, TEXT, Enum.TextXAlignment.Center, view); t.TextStrokeTransparency = .6
		return make("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(0, 0)}, view)
	end
	local lens = make("Frame", {AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromOffset(118, 124), Size = UDim2.fromOffset(196, 196), BackgroundColor3 = Color3.fromRGB(176, 200, 208), BackgroundTransparency = .7}, view)
	make("UICorner", {CornerRadius = UDim.new(0, 18)}, lens); make("UIStroke", {Thickness = 6, Color = Color3.fromRGB(20, 22, 25)}, lens)
	local aim, cross, laser = spot(118, 124, "SIGHT"), spot(272, 124, "CROSSHAIR"), spot(360, 124, "LASER")
	local Attach
	local function piece(parent, x, y, w, h, color, clear, round)
		local f = make("Frame", {AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, BackgroundTransparency = clear, BorderSizePixel = 0}, parent)
		if round then make("UICorner", {CornerRadius = UDim.new(1, 0)}, f) end
	end
	local function picture()
		if not lookPage.Visible or not gui.Enabled then return end
		Attach = Attach or require(RS:WaitForChild("Guns"):WaitForChild("Models")).Attach
		Attach.DrawMark(aim, "Holo", {colour = Look.Colour("SightColour"), shape = Look.Pick("SightShape")[2], size = Look.Get("SightSize") / 100 * .9, clear = 1 - Look.Get("SightOpacity") / 100})
		cross:ClearAllChildren(); laser:ClearAllChildren()
		local col, clear = Look.Colour("CrossColour"), 1 - Look.Get("CrossOpacity") / 100
		local len, thick, kind = 8 * Look.Get("CrossLength") / 100, 2 * Look.Get("CrossThick") / 100, Look.Get("CrossShow")
		if kind == 1 then
			local out = 12 + len / 2
			for _, k in ipairs({-1, 1}) do piece(cross, k * out, 0, len, thick, col, clear); piece(cross, 0, k * out, thick, len, col, clear) end
		end
		if kind < 3 then piece(cross, 0, 0, thick, thick, col, clear) end
		local beam, d = Look.Colour("LaserColour", Color3.fromRGB(255, 36, 28)), 8 * Look.Get("LaserSize") / 100
		piece(laser, 0, 0, d * 2.4, d * 2.4, beam, .75, true); piece(laser, 0, 0, d, d, beam, 0, true)
	end
	local list = make("ScrollingFrame", {Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(824, 520), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, Selectable = false, CanvasSize = UDim2.fromOffset(0, #Look.Order * 36)}, lookPage)
	local sets = {}
	for i, row0 in ipairs(Look.Order) do
		local o, y = Look.By[row0[1]], (i - 1) * 36
		local attr = Look.Attr(o.Key)
		local b = button("", 0, y, 396, 32, list)
		b.Text = "    " .. o.Title; b.TextSize = 16; b.TextXAlignment = Enum.TextXAlignment.Left; b.BackgroundTransparency = .36
		local minus, plus, bar = button("<", 404, y, 34, 32, list), button(">", 774, y, 34, 32, list), button("", 438, y, 336, 32, list)
		local fill = make("Frame", {BackgroundColor3 = DIM, BackgroundTransparency = .45, BorderSizePixel = 0, Visible = o.Names == nil}, bar)
		local chip = make("Frame", {Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(30, 16), BorderSizePixel = 0, Visible = false}, bar)
		make("UIStroke", {Color = TEXT, Transparency = .5}, chip)
		local value = label("", 0, 5, 336, 16, TEXT, Enum.TextXAlignment.Center, bar)
		local function draw()
			local v = Look.Get(o.Key)
			local name = o.Names and o.Names[v]
			value.Text = name and name[1] or v .. "%"
			fill.Size = UDim2.fromScale((v - o.Lo) / (o.Hi - o.Lo), 1)
			chip.Visible = name ~= nil and typeof(name[2]) == "Color3"
			if chip.Visible then chip.BackgroundColor3 = name[2] end
			picture()
		end
		local function set(v)
			v = math.clamp(math.round(v / o.Step) * o.Step, o.Lo, o.Hi)
			if v == Look.Get(o.Key) then return end
			plr:SetAttribute(attr, v); send(attr, v)
		end
		sets[o.Key] = set
		local function step(dir)
			local v = Look.Get(o.Key) + dir * o.Step
			if o.Names then v = (v - 1) % #o.Names + 1 end -- goes round
			set(v)
		end
		local function info() heading.Text = string.upper(o.Title); help.Text = o.Text end
		paint[b] = function(on)
			b.BackgroundColor3 = on and Color3.fromRGB(143, 157, 177) or DARK
			if on then info() end
		end
		b.MouseEnter:Connect(function() paint[b](true) end)
		b.MouseLeave:Connect(function() if focused ~= b then paint[b](false) end end)
		for _, p in ipairs({bar, minus, plus}) do p.MouseEnter:Connect(info) end
		row(lookPage, b)
		adjustments[b] = step
		minus.Activated:Connect(function() step(-1) end); plus.Activated:Connect(function() step(1) end)
		if o.Names then
			activate(b, function() step(1) end); bar.Activated:Connect(function() step(1) end)
		else
			local s = {mn = o.Lo, mx = o.Hi, bar = bar, set = set}
			bar.MouseButton1Down:Connect(function(x) dragging = s; set(o.Lo + (x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X * (o.Hi - o.Lo)) end)
		end
		plr:GetAttributeChangedSignal(attr):Connect(draw)
		draw()
		if i == 1 then info() end
	end
	lookPage:GetPropertyChangedSignal("Visible"):Connect(picture); gui:GetPropertyChangedSignal("Enabled"):Connect(picture)
	local restore = button("RESET TAB", 20, 548, 160, 36, lookPage)
	row(lookPage, restore)
	activate(restore, function() for key, set in pairs(sets) do set(Look.By[key].Default) end end)
	label("Changes apply immediately", 198, 554, 390, 14, TEXT, nil, lookPage)
end
-- Sensitivity pages share a layout but never share values.
local function sensitivity(parent,device)
	local pad = device=="Pad"
	local entries, expanded = {},false
	local heading = label("",880,23,418,22,TEXT,nil,parent)
	heading.FontFace = condensed
	local help = label("",880,64,405,17,TEXT,nil,parent)
	help.Size = UDim2.fromOffset(405,164)
	help.TextWrapped = true
	help.TextYAlignment = Enum.TextYAlignment.Top
	local function section(str,y)
		local t = label(str,20,y,790,19,TEXT,nil,parent)
		t.FontFace = condensed
		return t
	end
	section(pad and "CONTROLLER SENSITIVITY" or "MOUSE SENSITIVITY",16)
	label("Set your Roblox camera sensitivity to 1.",880,244,405,17,TEXT,nil,parent)
	local behavior = section(pad and "CONTROLLER BEHAVIOUR" or "MOUSE BEHAVIOUR",0)
	local layout
	local function add(suffix,title,desc,options,group)
		local key = device..suffix
		local bounds = Binds.LookOptions[key]
		local mn,mx,def = bounds[1],bounds[2],bounds[3]
		local b = button("",20,0,396,32,parent)
		b.Text = "    "..title
		b.TextSize = 16
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.BackgroundTransparency = .36
		local minus = button("<",424,0,34,32,parent)
		local plus = button(">",794,0,34,32,parent)
		local bar = button("",458,0,336,32,parent)
		local fill = make("Frame",{BackgroundColor3=DIM,BorderSizePixel=0},bar)
		local value = label("",0,0,44,16,TEXT,Enum.TextXAlignment.Center,bar)
		value.BackgroundTransparency = 0
		value.BackgroundColor3 = PANEL
		value.Size = UDim2.fromOffset(44,32)
		value.AnchorPoint = Vector2.new(.5,0)
		local s = {mn=mn,mx=mx,bar=bar,key=key,group=group,b=b}
		function s.show()
			local v = Binds.look(key)
			local k = math.clamp((v-mn)/(mx-mn),0,1)
			fill.Size = UDim2.fromScale(k,1)
			fill.Visible = not options
			value.Position = options and UDim2.fromScale(.5,0) or UDim2.new(k,22-44*k,0,0)
			value.Size = UDim2.fromOffset(options and 336 or 44,32)
			value.Text = options and options[v+1] or tostring(v)
		end
		function s.set(v)
			v = math.clamp(math.round(v),mn,mx)
			if plr:GetAttribute(key)==v then return end
			plr:SetAttribute(key,v)
			send(key,v)
			s.show()
			if suffix=="Custom" then layout() end
		end
		function s.position(y,visible)
			for _,item in ipairs({b,minus,plus,bar}) do
				item.Visible = visible
				item.Position = UDim2.fromOffset(item.Position.X.Offset,y)
			end
		end
		local function info()
			heading.Text = string.upper(title)
			help.Text = desc
		end
		local function draw(on)
			fill.BackgroundColor3 = on and ACCENT or DIM
			b.BackgroundColor3 = on and Color3.fromRGB(143,157,177) or DARK
			if on then info() end
		end
		paint[b] = draw
		b.MouseEnter:Connect(function() draw(true) end)
		b.MouseLeave:Connect(function() if focused~=b then draw(false) end end)
		b.MouseEnter:Connect(info)
		for _,part in ipairs({bar,minus,plus}) do part.MouseEnter:Connect(info) end
		row(parent,b)
		adjustments[b] = function(dir) s.set(Binds.look(key)+dir) end
		minus.Activated:Connect(function() adjustments[b](-1) end)
		plus.Activated:Connect(function() adjustments[b](1) end)
		if options then
			local function toggle() s.set(1-Binds.look(key)) end
			activate(b,toggle)
			bar.Activated:Connect(toggle)
		else
			bar.MouseButton1Down:Connect(function(x)
				dragging=s
				s.set(mn+(x-bar.AbsolutePosition.X)/bar.AbsoluteSize.X*(mx-mn))
			end)
		end
		plr:GetAttributeChangedSignal(key):Connect(function()
			s.show()
			if suffix=="Custom" then layout() end
		end)
		local old = ({MouseX="SensX",MouseY="SensY",MouseADS="AdsSens"})[key]
		if old then plr:GetAttributeChangedSignal(old):Connect(s.show) end
		s.show()
		if #entries==0 then info() end
		table.insert(entries,s)
	end
	local kind = pad and "Look" or "Mouse"
	add("X","Horizontal "..kind.." Sensitivity","Adjusts how far you turn left and right.")
	add("Y","Vertical "..kind.." Sensitivity","Adjusts how far you look up and down.")
	add("Drone","Drone Sensitivity","Adjusts horizontal and vertical look speed on drone feeds.")
	if pad then add("Observation","Camera Sensitivity","Controls the right stick while using security cameras.") end
	local base = #entries
	local pitch=pad and 36 or 39
	local advanced = button("",20,52+base*pitch,808,34,parent)
	advanced.FontFace = condensed
	advanced.TextSize = 17
	advanced.TextXAlignment = Enum.TextXAlignment.Left
	row(parent,advanced)
	activate(advanced,function() expanded=not expanded; layout() end)
	add("Custom","Aim Sensitivity","Choose one ADS setting or tune each magnification separately.",{"Global","Custom"},"aim")
	add("ADS","Global Aim Sensitivity","Adjusts aiming speed for all sights. 100 turns twice as fast as 50.",nil,"global")
	for _,zoom in ipairs({{"1","1.0"},{"15","1.5"},{"25","2.5"}}) do
		add("ADS"..zoom[1],zoom[2].."x Magnification","Adjusts aim speed with "..zoom[2].."x sights only.",nil,"custom")
	end
	add("Invert",kind.." Look Inversion","Reverses the vertical look direction.",{"Off","On"},"behavior")
	if pad then
		add("Curve","Look Rotation Speed","Gradual gives finer control near the centre and builds up to full turn speed. Linear follows stick travel immediately.",{"Linear","Gradual"},"behavior")
		add("DeadZone","Right Stick Dead Zone (%)","Ignores small movements around the centre of the right stick. Increase this if the view drifts.",nil,"behavior")
	else
		add("Scroll","Mouse Scroll","Switch weapons with the mouse wheel.",{"Off","On"},"behavior")
	end
	layout = function()
		advanced.Text = "    "..(expanded and "−" or "+").."    ADVANCED "..(pad and "CONTROLLER" or "MOUSE").." SENSITIVITY"
		local custom = Binds.look(device.."Custom")==1
		local y,sectionShown = 48,false
		for i,s in ipairs(entries) do
			if i==base+1 then y+=49 end
			local group = s.group
			if group=="behavior" and not sectionShown then
				behavior.Position=UDim2.fromOffset(20,y+10)
				y+=42
				sectionShown=true
			end
			local visible = not group or group=="behavior" or expanded and (group=="aim" or group==(custom and "custom" or "global"))
			s.position(y,visible)
			if visible then y+=pitch end
		end
	end
	layout()
	local restore = button("RESET TAB",20,548,160,36,parent)
	row(parent,restore)
	activate(restore,function()
		for _,s in ipairs(entries) do s.set(Binds.LookOptions[s.key][3]) end
	end)
	label("Changes apply immediately",198,554,390,14,TEXT,nil,parent)
end
sensitivity(mousePage,"Mouse")
sensitivity(stickPage,"Pad")
UIS.InputChanged:Connect(function(i)
	if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
		local s = dragging
		s.set(s.mn + math.clamp((i.Position.X - s.bar.AbsolutePosition.X) / s.bar.AbsoluteSize.X, 0, 1) * (s.mx - s.mn))
	end
end)
UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil end end)

-- ===== key binds (Controls page) =====
local yBinds = 12
label("Key binds (click, then press a key or mouse button; Esc cancels)", 20, yBinds, 520, 14, DIM, nil, ctrlPage)
-- Roblox can't read mouse side buttons (4/5) directly. Mapping them to a spare key (e.g. F13 / F14) in the
-- mouse's own software makes them bindable here like any key.
local mouseHint = label("Mouse side buttons: set them to a spare key (e.g. F13 / F14) in your mouse software, then bind that key.", 0, 0, 360, 12, DIM, nil, ctrlPage)
mouseHint.Position = UDim2.new(0, 180, 1, -46); mouseHint.Size = UDim2.fromOffset(360, 34); mouseHint.TextWrapped = true
local list = make("ScrollingFrame", {Position = UDim2.fromOffset(20, yBinds + 26), Size = UDim2.new(1, -40, 1, -(yBinds + 26) - 56),
	BackgroundColor3 = DARK, BackgroundTransparency = 0.4, BorderSizePixel = 0, ScrollBarThickness = 6,
	Selectable = false, CanvasSize = UDim2.fromOffset(0, #Binds.List * 32 + 6)}, ctrlPage)
local bindBtns = {}
local function bindText(action) return Binds.label(action, true) end
local function refreshBinds()
	for action, b in pairs(bindBtns) do
		if not (capturing and capturing[1] == action) then
			b.Text = bindText(action)
			b.TextColor3 = (Binds.get(action) ~= Binds.Default[action]) and ACCENT or TEXT
		end
	end
end
for i, e in ipairs(Binds.List) do
	local action, text = e[1], e[2]
	local y = 4 + (i - 1) * 32
	label(text, 10, y + 3, 330, 14, nil, nil, list)
	local b = button("", 370, y, 130, 26, list)
	b.BackgroundColor3 = PANEL
	bindBtns[action] = b
	row(ctrlPage, b)
	activate(b, function()
		if capturing then return end
		capturing = {action, b}; b.Text = "press a key..."; b.TextColor3 = ACCENT
	end)
	plr:GetAttributeChangedSignal("Bind_" .. action):Connect(refreshBinds)
end
refreshBinds()
local function setBind(action, name)
	plr:SetAttribute("Bind_" .. action, name) -- applies at once; server validates and saves
	send("Bind_" .. action, name or false)
end
local resetBinds = button("Reset key binds", 20, 0, 150, 30, ctrlPage)
resetBinds.Position = UDim2.new(0, 20, 1, -44)
row(ctrlPage, resetBinds)
activate(resetBinds, function() for _, e in ipairs(Binds.List) do setBind(e[1], nil) end; refreshBinds() end)

-- Each row owns one physical button. Reassigning a used button swaps the rows.
local GS = game:GetService("GuiService")
local CAS = game:GetService("ContextActionService")
local padHint = label("Choose an action, then press a button. Occupied buttons swap.", 20, 12, 525, 14, DIM, nil, padPage)
local padList = make("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0,
	Position = UDim2.fromOffset(20, 44), Size = UDim2.new(1, -40, 1, -144),
	Selectable = false, CanvasSize = UDim2.fromOffset(0, #Binds.PadList * 34), ScrollBarThickness = 4}, padPage)
local padButtons, padCodes = {}, {}
for name in pairs(Binds.PadButtons) do table.insert(padCodes, Enum.KeyCode[name]) end
local padReset = button("Reset controller", 20, 0, 144, 30, padPage)
padReset.Position = UDim2.new(0, 20, 1, -44)
local cancelPad = button("Cancel", 180, 0, 100, 30, padPage)
cancelPad.Position = UDim2.new(0, 180, 1, -44)
local padCapture
local function drawPad()
	for id, b in pairs(padButtons) do
		b.Text = padCapture == id and "Press button" or Binds.padLabel(id)
		b.TextColor3 = (padCapture == id or Binds.pad(id) ~= Binds.PadDefault[id]) and ACCENT or TEXT
	end
	cancelPad.Visible = padCapture ~= nil
	padHint.Text = padCapture and "Press a controller button. Cancel with Esc or wait 8 seconds."
		or "Choose an action, then press a button. Occupied buttons swap."
end
local function writePad(id, key)
	local value = key ~= Binds.PadDefault[id] and key or nil
	plr:SetAttribute("Pad_" .. id, value)
	send("Pad_" .. id, value or false)
end
local function stopPad()
	if not padCapture then return end
	local old = padCapture
	padCapture = nil
	CAS:UnbindAction("CaptureControllerBind")
	if gui.Enabled and padPage.Visible and Binds.usingPad() then focus(padButtons[old]) end
	drawPad()
	task.defer(function() if not padCapture then Binds.capturing = false end end)
end
local function listenPad(id)
	if padCapture or capturing or not gui.Enabled then return end
	padCapture = id
	drawPad()
	local chosen
	CAS:BindActionAtPriority("CaptureControllerBind", function(_, state, input)
		if state == Enum.UserInputState.Begin and not chosen then
			if input.KeyCode == Enum.KeyCode.ButtonR2 then return Enum.ContextActionResult.Sink end
			chosen = input.KeyCode
			local new = chosen.Name
			for other in pairs(padButtons) do
				if other ~= id and Binds.pad(other) == new then writePad(other, Binds.pad(id)); break end
			end
			writePad(id, new)
		elseif chosen == input.KeyCode and (state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel) then
			task.defer(stopPad)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 100, table.unpack(padCodes))
	local token = {}
	Binds.capturing = token
	task.delay(8, function() if Binds.capturing == token then stopPad() end end)
end
for n, binding in ipairs(Binds.PadList) do
	local id, y = binding[1], (n - 1) * 34
	label(binding[2], 4, y + 3, 374, 14, TEXT, nil, padList)
	local b = button("", 380, y, 124, 28, padList)
	padButtons[id] = b
	row(padPage, b)
	if id == "Fire" then
		b.Active = false
	else
		activate(b, function() listenPad(id) end)
	end
	plr:GetAttributeChangedSignal("Pad_" .. id):Connect(drawPad)
end
row(padPage, padReset)
activate(padReset, function()
	stopPad()
	for id in pairs(padButtons) do writePad(id, nil) end
	drawPad()
end)
cancelPad.Activated:Connect(stopPad)
padPage:GetPropertyChangedSignal("Visible"):Connect(function() if not padPage.Visible then stopPad() end end)
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(drawPad)
label("Left stick moves. Right stick looks. Click a stick while aiming to lean.", 20, 0, 520, 13, DIM, nil, padPage).Position = UDim2.new(0, 20, 1, -90)
drawPad()

-- in a custom game or a ranked match: the way out, and for a host the way to stop it
do
	local MS, lobby = RS:WaitForChild("HUD"):WaitForChild("MatchState"), RS:WaitForChild("LobbyState")
	local leave, stop = button("", 180, 0, 210, 30, gamePage), button("End the match", 400, 0, 140, 30, gamePage)
	leave.Position, stop.Position = UDim2.new(0, 180, 1, -84), UDim2.new(0, 400, 1, -84)
	local sure = 0
	local function draw()
		local match, ranked = MS:GetAttribute("Mode") == "Match", MS:GetAttribute("Room") == "Ranked"
		sure = 0
		leave.Visible = MS:GetAttribute("Room") ~= nil; stop.Visible = match and not ranked and lobby:GetAttribute("Host") == plr.UserId
		leave.Text = ranked and match and "Leave (counts as a loss)" or ranked and "Leave the match" or "Leave the lobby"
	end
	draw()
	for _, a in ipairs({"Mode", "Room"}) do MS:GetAttributeChangedSignal(a):Connect(draw) end
	lobby:GetAttributeChangedSignal("Host"):Connect(draw); gui:GetPropertyChangedSignal("Enabled"):Connect(draw)
	row(gamePage, leave)
	row(gamePage, stop)
	activate(leave, function()
		if sure == 0 then sure = 1; leave.Text = "Sure? Click again"; return end
		remotes:WaitForChild(MS:GetAttribute("Room") == "Ranked" and "Ranked" or "Lobby"):FireServer("Leave")
		draw(); gui.Enabled = false; _G.MechMenuOpen = _G.TestMenuOpen == true
	end)
	activate(stop, function() remotes:WaitForChild("Lobby"):FireServer("Stop"); gui.Enabled = false; _G.MechMenuOpen = _G.TestMenuOpen == true end)
end

local reset = button("Reset FOV", 20, 0, 150, 30, gamePage)
reset.Position = UDim2.new(0, 20, 1, -44)
row(gamePage, reset)
activate(reset, function() sliders[1].set(sliders[1].def) end)
local resetAudio = button("Reset volumes", 20, 0, 150, 30, audioPage)
resetAudio.Position = UDim2.new(0, 20, 1, -44)
row(audioPage, resetAudio)
activate(resetAudio, function() for _, s in ipairs(sliders) do if Binds.Volumes[s.name] then s.set(s.def) end end end)
local hint = label("",868,H-68,412,16,TEXT,Enum.TextXAlignment.Right)

local directions = {
	[Enum.KeyCode.DPadLeft] = -Vector2.xAxis, [Enum.KeyCode.DPadRight] = Vector2.xAxis,
	[Enum.KeyCode.DPadUp] = -Vector2.yAxis, [Enum.KeyCode.DPadDown] = Vector2.yAxis,
}
local held, direction, repeatAt
local function stopMoving()
	held, direction = nil, nil
end
local function move(axis)
	local items = rows[pages[current]]
	local index = table.find(items, focused)
	if not index or not focused.Visible then focus(items[1]); return end
	if axis.X ~= 0 then
		if adjustments[focused] then adjustments[focused](axis.X) end
		return
	end
	for n = index + axis.Y, axis.Y > 0 and #items or 1, axis.Y do
		if items[n].Visible then focus(items[n]); return end
	end
end
local function startMoving(axis)
	direction, repeatAt = axis, os.clock() + 0.4
	move(axis)
end
local function updateInput()
	stopMoving()
	local pad = Binds.usingPad()
	mouseHint.Visible = not pad
	hint.Visible = pad or not ctrlPage.Visible
	hint.Text = pad and "LB / RB  Tabs     ← →  Adjust     B  Back" or Binds.label("Settings", true) .. " to close"
	if pad and hovered then paint[hovered](false); hovered = nil end
	if pad then dragging = nil end
	focus(gui.Enabled and pad and rows[pages[current]][1] or nil)
end
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(updateInput)
ctrlPage:GetPropertyChangedSignal("Visible"):Connect(function()
	hint.Visible = Binds.usingPad() or not ctrlPage.Visible
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == held then stopMoving() end
end)
UIS.WindowFocusReleased:Connect(stopMoving)
UIS.GamepadDisconnected:Connect(stopMoving)
game:GetService("RunService").Heartbeat:Connect(function()
	if not gui.Enabled then return end
	if GS.MenuIsOpen or padCapture or capturing or not Binds.usingPad() then stopMoving(); return end
	if not held then
		local stick = Binds.stick(false)
		if stick.Magnitude < 0.4 then stopMoving(); return end
		if stick.Magnitude >= 0.65 then
			-- A diagonal wobble while adjusting should not move to another slider.
			local x, y = math.abs(stick.X), math.abs(stick.Y)
			local horizontal = x > y
			if direction and math.abs(x - y) < 0.22 then horizontal = direction.X ~= 0 end
			local axis = horizontal and Vector2.new(math.sign(stick.X), 0) or Vector2.new(0, -math.sign(stick.Y))
			if axis ~= direction then startMoving(axis) end
		end
	end
	if direction and os.clock() >= repeatAt then
		repeatAt = os.clock() + (direction.X ~= 0 and 0.08 or 0.15)
		move(direction)
	end
end)

local previousSelection
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then return end
	stopMoving()
	dragging = nil
	if next(pendingSend) then save:FireServer(pendingSend); pendingSend={} end
	focus(nil)
	if previousSelection and previousSelection.Parent and not GS.SelectedObject then GS.SelectedObject = previousSelection end
	previousSelection = nil
end)
local function setOpen(open)
	if open and not gui.Enabled then
		previousSelection = GS.SelectedObject
		GS.SelectedObject = nil
	end
	if gui.Enabled and not open and _G.MenuSfx then _G.MenuSfx("Back") end
	gui.Enabled = open
	_G.MechMenuOpen = open or _G.TestMenuOpen == true
	if open then
		showPage(Binds.usingPad() and "Controller" or "Mouse")
		updateInput()
	else
		stopPad()
		capturing = nil
		refreshBinds()
	end
end
close.Activated:Connect(function() setOpen(false) end)
_G.OpenSettings = function() setOpen(true) end -- the gear on the selection menu
UIS.InputBegan:Connect(function(i, gp)
	if padCapture or Binds.capturing then
		if i.KeyCode == Enum.KeyCode.Escape then stopPad() end
		return
	end
	if Binds.gamepad(i) then
		if gui.Enabled then
			if GS.MenuIsOpen then return end
			local key = i.KeyCode
			if capturing then
				if key == Enum.KeyCode.ButtonB then capturing = nil; refreshBinds() end
				return
			end
			if not focused then focus(rows[pages[current]][1]) end
			if key == Enum.KeyCode.ButtonB then
				task.defer(setOpen, false)
			elseif key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
				stopMoving()
				local step = key == Enum.KeyCode.ButtonL1 and -1 or 1
				showPage(order[(table.find(order, current) - 1 + step) % #order + 1])
			elseif directions[key] then
				held = key
				startMoving(directions[key])
			elseif key == Enum.KeyCode.ButtonA then
				local target = focused
				if target.Visible and actions[target] then
					task.defer(function()
						if gui.Enabled and focused == target and not padCapture then
							if _G.MenuSfx then _G.MenuSfx("Click") end
							actions[target]()
						end
					end)
				end
			end
		elseif not gui.Enabled and not _G.CamsOpen and i.KeyCode == Binds.padCode("Settings") and not GS.MenuIsOpen then
			local menu = _G.MechMenuOpen
			task.delay(Binds.HoldTime, function()
				if not gui.Enabled and not GS.MenuIsOpen and not _G.CamsOpen and menu == _G.MechMenuOpen
					and i.UserInputState ~= Enum.UserInputState.End and i.UserInputState ~= Enum.UserInputState.Cancel
					and Binds.padDown("Settings") then setOpen(true) end
			end)
		end
		return
	end
	if capturing then
		local name
		if i.UserInputType == Enum.UserInputType.Keyboard then
			if i.KeyCode == Enum.KeyCode.Escape then capturing = nil; refreshBinds(); return end
			name = i.KeyCode.Name
		elseif i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.MouseButton2
			or i.UserInputType == Enum.UserInputType.MouseButton3 then
			name = i.UserInputType.Name
		end
		if name and Binds.valid(name) then
			local action = capturing[1]
			task.defer(function() capturing = nil end) -- swallow this press (so a click doesn't reopen capture)
			setBind(action, name ~= Binds.Default[action] and name or nil)
			refreshBinds()
		end
		return
	end
	if Binds.is(i, "Settings") and not gp and not _G.CamsOpen then setOpen(not gui.Enabled) end
end)

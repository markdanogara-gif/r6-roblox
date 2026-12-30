-- The Career page on the main menu: rank or placements, this season's figures, all-time kills and deaths, the most played operators
-- on each side and the last ten ranked matches. Custom Games has its own friends leaderboard.
local RS = game:GetService("ReplicatedStorage")
local Ranks = require(RS:WaitForChild("Ranks"))
local Loadouts = require(RS:WaitForChild("Loadouts"))
local M = {}

local GREEN, RED = Color3.fromRGB(112, 200, 130), Color3.fromRGB(226, 96, 84)
local function ratio(a, b) return string.format("%.2f", a / math.max(b, 1)) end
local function ago(t)
	local s = math.max(0, os.time() - (t or 0))
	if s < 3600 then return math.max(1, s // 60) .. " min ago" elseif s < 86400 then return s // 3600 .. " h ago" end
	return s // 86400 == 1 and "yesterday" or s // 86400 .. " days ago"
end

function M.New(ui, parent)
	local text, box, outline = ui.text, ui.box, ui.outline
	local root = box(parent, "Frame", UDim2.new(), UDim2.fromScale(1, 1), nil, 1); root.Visible = false
	local page = box(root, "Frame", UDim2.new(), UDim2.fromScale(1, 1), nil, 1)
	local TOP = ui.BAR + 65
	local function right(t) t.AnchorPoint = Vector2.new(1, 0); return t end
	local function mid(t) t.AnchorPoint = Vector2.new(0.5, 0); return t end
	local function panel(x, y, w, h, title)
		local f = box(page, "Frame", UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), ui.NIGHT, 0.14); outline(f, ui.EDGE, 1)
		if title then text(f, title, 23, ui.FB, ui.SOFT, UDim2.fromOffset(24, 18)) end
		return f
	end
	local function stat(f, x, y, w, name, value)
		mid(text(f, value, 46, ui.FB, ui.WHITE, UDim2.fromOffset(x + w / 2, y))); mid(text(f, name, 20, ui.FR, ui.SOFT, UDim2.fromOffset(x + w / 2, y + 54)))
	end
	local function emblem(f, x, y, size, color, str) -- a plain shield in the rank's colour
		local b = box(f, "Frame", UDim2.fromOffset(x, y), UDim2.fromOffset(size, size), color); b.Rotation = 45
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.16, 0); c.Parent = b
		outline(b, ui.WHITE, 3).Transparency = 0.5
		local t = text(f, str, size * 0.44, ui.FB, ui.WHITE, UDim2.fromOffset(x + size / 2, y + size / 2 - size * 0.25)); mid(t); t.ZIndex = 2
	end
	local function draw(d)
		page:ClearAllChildren()
		local left = ui.SIDE
		if d == nil then
			text(page, "Career", 54, ui.FB, ui.WHITE, UDim2.fromOffset(left, TOP)); text(page, "Loading", 30, ui.FR, ui.SOFT, UDim2.fromOffset(left, TOP + 80)); return
		elseif d == false then
			text(page, "Career", 54, ui.FB, ui.WHITE, UDim2.fromOffset(left, TOP))
			text(page, "Your record can't be read right now. Nothing is lost; try again in a minute.", 28, ui.FR, ui.SOFT, UDim2.fromOffset(left, TOP + 80)); return
		end
		-- rank
		local a = panel(left, TOP, 470, 330, "SEASON " .. d.season.n)
		if d.rp then
			local tier, division, points = Ranks.at(d.rp)
			emblem(a, 50, 104, 96, Ranks.TIERS[tier][2], division or "\u{2605}")
			text(a, Ranks.name(d.rp), 42, ui.FB, ui.WHITE, UDim2.fromOffset(190, 100))
			text(a, division and points .. " / " .. Ranks.PER_DIVISION .. " RP" or points .. " RP above Champion", 24, ui.FR, ui.SOFT, UDim2.fromOffset(190, 154))
			box(a, "Frame", UDim2.fromOffset(24, 262), UDim2.fromOffset(422, 10), ui.EDGE)
			box(a, "Frame", UDim2.fromOffset(24, 262), UDim2.fromOffset(422 * (division and points / Ranks.PER_DIVISION or 1), 10), ui.LAMP)
			text(a, division and Ranks.PER_DIVISION - points .. " RP to " .. Ranks.name(d.rp + Ranks.PER_DIVISION) or "Top rank", 20, ui.FR, ui.SOFT, UDim2.fromOffset(24, 284))
		else
			text(a, "Placements", 42, ui.FB, ui.WHITE, UDim2.fromOffset(24, 84))
			text(a, d.placed .. " of " .. Ranks.PLACEMENTS .. " played", 26, ui.FR, ui.SOFT, UDim2.fromOffset(24, 140))
			for i = 1, Ranks.PLACEMENTS do box(a, "Frame", UDim2.fromOffset(24 + (i - 1) * 86, 200), UDim2.fromOffset(76, 16), i <= d.placed and ui.LAMP or ui.EDGE) end
			text(a, "You get your rank after the fifth.", 21, ui.FR, ui.SOFT, UDim2.fromOffset(24, 244))
		end
		-- figures
		local s = d.season
		local b = panel(left + 490, TOP, 610, 330, "THIS SEASON")
		stat(b, 20, 66, 190, "K/D", ratio(s.k, s.d)); stat(b, 210, 66, 190, "Matches", tostring(s.w + s.l)); stat(b, 400, 66, 190, "Win rate", s.w + s.l > 0 and math.floor(100 * s.w / (s.w + s.l) + 0.5) .. "%" or "-")
		stat(b, 20, 190, 142, "Wins", tostring(s.w)); stat(b, 162, 190, 142, "Losses", tostring(s.l)); stat(b, 304, 190, 142, "Kills", tostring(s.k)); stat(b, 446, 190, 142, "Deaths", tostring(s.d))
		local c = panel(left + 1120, TOP, 436, 330, "ALL TIME")
		stat(c, 18, 66, 200, "Kills", tostring(d.all.k)); stat(c, 218, 66, 200, "Deaths", tostring(d.all.d)); stat(c, 18, 190, 400, "K/D", ratio(d.all.k, d.all.d))
		-- operators
		for i, side in ipairs({"Attack", "Defense"}) do
			local f = panel(left + (i - 1) * 285, TOP + 350, 275, 560, side == "Attack" and "MOST PLAYED ATTACK" or "MOST PLAYED DEFENCE")
			f:FindFirstChildOfClass("TextLabel").TextSize = 19
			if #d.ops[side] == 0 then text(f, "Nothing yet", 22, ui.FR, ui.SOFT, UDim2.fromOffset(24, 70)) end
			for n, o in ipairs(d.ops[side]) do
				local name = o[1]
				for _, op in ipairs(Loadouts.Operators[side]) do if op.Id == o[1] then name = op.Name end end
				local y = 66 + (n - 1) * 94
				text(f, tostring(n), 40, ui.FB, n == 1 and ui.LAMP or ui.SOFT, UDim2.fromOffset(24, y + 6)); text(f, name, 26, ui.FS, ui.WHITE, UDim2.fromOffset(68, y))
				text(f, o[2] .. (o[2] == 1 and " round" or " rounds"), 20, ui.FR, ui.SOFT, UDim2.fromOffset(68, y + 34))
			end
		end
		-- the last ten
		local l = panel(left + 580, TOP + 350, 976, 560, "LAST 10 RANKED MATCHES")
		if #d.last == 0 then text(l, "Play a ranked match and it shows up here.", 23, ui.FR, ui.SOFT, UDim2.fromOffset(24, 70)) end
		for i, m in ipairs(d.last) do
			local y = 60 + (i - 1) * 49
			box(l, "Frame", UDim2.fromOffset(24, y), UDim2.fromOffset(928, 44), Color3.fromRGB(33, 37, 50), 0.35); box(l, "Frame", UDim2.fromOffset(24, y), UDim2.fromOffset(5, 44), m.won and GREEN or RED)
			text(l, m.won and "WIN" or m.left and "LEFT" or "LOSS", 22, ui.FB, m.won and GREEN or RED, UDim2.fromOffset(48, y + 9))
			text(l, m.us .. " - " .. m.them, 24, ui.FB, ui.WHITE, UDim2.fromOffset(140, y + 8)); text(l, m.map or "", 20, ui.FR, ui.SOFT, UDim2.fromOffset(250, y + 11))
			text(l, m.k .. " / " .. m.d .. "  K/D", 21, ui.FS, ui.WHITE, UDim2.fromOffset(530, y + 10))
			if (m.change or 0) ~= 0 then text(l, (m.change > 0 and "+" or "") .. m.change .. " RP", 21, ui.FS, m.change > 0 and GREEN or RED, UDim2.fromOffset(680, y + 10)) end
			right(text(l, ago(m.at), 20, ui.FR, ui.SOFT, UDim2.fromOffset(934, y + 11)))
		end
	end
	local asked, section, rows, first = 0, "Ranked", nil, 1
	local function button(x,y,w,title,action)
		local b = box(root,"TextButton",UDim2.fromOffset(ui.SIDE+x,y),UDim2.fromOffset(w,38),ui.NIGHT)
		b.Text, b.TextSize, b.FontFace, b.TextColor3 = title, 20, ui.FB, ui.WHITE
		local edge = outline(b,ui.EDGE,2)
		ui.hover(b,function() edge.Color=ui.LAMP end,function() edge.Color=ui.EDGE end)
		ui.activate(b,action)
		return b
	end
	local prev, nextPage
	local function board()
		page:ClearAllChildren()
		local f = panel(ui.SIDE, TOP, 1556, 894)
		text(f,"Custom Games",44,ui.FB,ui.WHITE,UDim2.fromOffset(32,22))
		text(f,"You and your Roblox friends   •   All time   •   Sorted by wins, then win rate and K/D",23,ui.FR,ui.SOFT,UDim2.fromOffset(34,83))
		local total = rows and #rows or 0
		prev.Visible, nextPage.Visible = first>1, first+9<total
		if total==0 then
			local msg = "Loading friends…"
			if rows==false then msg="Couldn't load the leaderboard. Try again in a minute."
			elseif rows then msg="No results yet. Finish a Custom Game to appear here." end
			text(f,msg,28,ui.FR,ui.SOFT,UDim2.fromOffset(34,168))
			return
		end
		local columns = {690,850,1020,1190,1350,1510}
		local function line(y,values,font,color)
			for i,v in ipairs(values) do right(text(f,tostring(v),23,font,color,UDim2.fromOffset(columns[i],y))) end
		end
		text(f,"#",22,ui.FB,ui.SOFT,UDim2.fromOffset(36,148))
		text(f,"PLAYER",22,ui.FB,ui.SOFT,UDim2.fromOffset(135,148))
		line(148,{"WINS","PLAYED","WIN RATE","KILLS","DEATHS","K/D"},ui.FB,ui.SOFT)
		local last = math.min(total,first+9)
		for i=first,last do
			local r,y = rows[i], 190+(i-first)*62
			local me = r.id == game.Players.LocalPlayer.UserId
			local color = me and ui.LAMP or ui.WHITE
			box(f,"Frame",UDim2.fromOffset(20,y),UDim2.fromOffset(1516,56),me and ui.LAMP or ui.EDGE,me and .85 or .72)
			text(f,tostring(i),25,ui.FB,i==1 and ui.LAMP or color,UDim2.fromOffset(36,y+12))
			text(f,"@"..r.name..(me and "   (You)" or ""),23,ui.FS,color,UDim2.fromOffset(135,y+14))
			line(y+14,{r.wins,r.games,string.format("%.1f%%",100*r.wins/r.games),r.k,r.d,ratio(r.k,r.d)},ui.FS,color)
		end
		text(f,first.." – "..last.." of "..total,22,ui.FR,ui.SOFT,UDim2.fromOffset(34,836))
	end
	prev = button(1220,TOP+830,150,"PREVIOUS",function() first-=10; board() end)
	nextPage = button(1380,TOP+830,150,"NEXT",function() first+=10; board() end)
	local tabs = {}
	local function selectSection(name)
		asked += 1
		local mine = asked
		section, rows, first = name, nil, 1
		prev.Visible, nextPage.Visible = false, false
		for id,b in pairs(tabs) do
			b.BackgroundColor3 = id==name and ui.LAMP or ui.NIGHT
			b.TextColor3 = id==name and ui.INK or ui.WHITE
		end
		if name=="Custom" then board() else draw(nil) end
		task.spawn(function()
			local ok,d = pcall(function() return RS:WaitForChild("MechRemotes"):WaitForChild("Career"):InvokeServer(name) end)
			if asked~=mine then return end
			if name=="Custom" then rows=ok and d or false; board() else draw(ok and d or false) end
		end)
	end
	tabs.Ranked = button(0,ui.BAR+13,170,"RANKED",function() selectSection("Ranked") end)
	tabs.Custom = button(182,ui.BAR+13,320,"CUSTOM LEADERBOARD",function() selectSection("Custom") end)
	return {
		draw = draw,
		show = function(on)
			root.Visible = on
			asked += 1
			if on then selectSection(section) end
		end,
	}
end

return M

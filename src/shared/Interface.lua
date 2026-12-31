-- What a player can change about their sights and screen (Settings > INTERFACE). Each option is a player attribute "UI_<Key>", saved with
-- the other settings (MechanicsServer checks it against U.Range). Everybody can read everybody's, which is how a laser shows in its
-- owner's colour. The colours a sight can have are the ones Siege offers; size and shape go further than Siege does.
local U = {}
local rgb = Color3.fromRGB
U.Colours = { -- the first is "as it was made"
	{"Default"}, {"Red", rgb(255, 44, 36)}, {"Orange", rgb(255, 122, 24)}, {"Light orange", rgb(255, 178, 84)}, {"Yellow", rgb(255, 232, 60)},
	{"Green", rgb(40, 214, 70)}, {"Light green", rgb(150, 255, 120)}, {"Turquoise", rgb(44, 238, 208)}, {"Light blue", rgb(120, 206, 255)},
	{"Blue", rgb(58, 110, 255)}, {"Purple", rgb(176, 96, 255)}, {"Pink", rgb(255, 96, 200)}, {"White", rgb(255, 255, 255)}, {"Black", rgb(8, 8, 10)},
}
U.Shapes = {{"The sight's own"}, {"Dot", "Dot"}, {"Ring and dot", "Circle"}, {"Chevron", "Chevron"}, {"Cross", "Plus"}} -- name, entry in Attachments' Marks
U.Order = { -- key, title, what it does, default, and either the names to choose from or {lowest, highest, step}
	{"SightColour", "Reticle colour", "The colour of the mark inside your sights.", 1, U.Colours},
	{"SightShape", "Reticle shape", "Swaps the mark in 1x sights for another. Scopes keep their own.", 1, U.Shapes},
	{"SightSize", "Reticle size", "How big the mark is. 100 is the sight's own size.", 100, {50, 200, 10}},
	{"SightOpacity", "Reticle opacity", "How solid the mark is.", 100, {20, 100, 10}},
	{"LaserColour", "Laser colour", "The colour of your laser. Other players see it in this colour too.", 1, U.Colours},
	{"LaserSize", "Laser dot size", "How big laser dots look on your screen.", 100, {50, 200, 10}},
	{"CrossShow", "Crosshair", "The crosshair you see when you aren't aiming down sights.", 1, {{"On"}, {"Dot only"}, {"Off"}}},
	{"CrossColour", "Crosshair colour", "The colour of the crosshair.", 1, nil},
	{"CrossLength", "Crosshair length", "How long its lines are.", 100, {50, 300, 10}},
	{"CrossThick", "Crosshair thickness", "How thick its lines and dot are.", 100, {50, 300, 10}},
	{"CrossOpacity", "Crosshair opacity", "How solid it is.", 100, {20, 100, 10}},
	{"TeamColour", "Your team's colour", "Your team on the score bar, in the kill feed and over their heads.", 1, U.Colours},
	{"EnemyColour", "Enemy team's colour", "The other team on the score bar and in the kill feed.", 1, U.Colours},
	{"PingColour", "Ping colour", "Your team's pings. Danger pings stay red.", 1, U.Colours},
	{"ObjectiveColour", "Objective colour", "The markers on the bombs and the defuser.", 1, U.Colours},
	{"FlashLook", "Bright flashes", "Dark turns the white screen of a flashbang black. It lasts just as long.", 1, {{"White"}, {"Dark"}}},
	{"Ringing", "Ringing in the ears", "The high ringing after a flashbang. Sounds are muffled either way.", 1, {{"On"}, {"Off"}}},
	{"ScreenShake", "Screen shake", "How hard nearby explosions shake the view. Off unless you turn it up.", 0, {0, 100, 10}},
	{"ShowMap", "Minimap", "The small map in the corner.", 1, {{"On"}, {"Off"}}},
	{"ShowFeed", "Kill feed", "The list of kills.", 1, {{"On"}, {"Off"}}},
	{"ShowScore", "Score popups", "The points that come up as you earn them.", 1, {{"On"}, {"Off"}}},
}
U.By = {}
do
	local cross = {}
	for _, c in ipairs(require(script.Parent:WaitForChild("Binds")).Crosshairs) do table.insert(cross, c) end
	for _, o in ipairs(U.Order) do
		if o[1] == "CrossColour" then o[5] = cross end
		local list = type(o[5][1]) == "table"
		U.By[o[1]] = {Key = o[1], Title = o[2], Text = o[3], Default = o[4], Names = list and o[5] or nil, Lo = list and 1 or o[5][1], Hi = list and #o[5] or o[5][2], Step = list and 1 or o[5][3]}
	end
end
function U.Attr(key) return key == "CrossColour" and "Crosshair" or "UI_" .. key end -- (the crosshair's colour was here first)
function U.Range(attr) -- for the server: {lowest, highest, step} or nil
	if type(attr) ~= "string" then return nil end
	local o = attr == "Crosshair" and U.By.CrossColour or U.By[attr:match("^UI_(%a+)$") or ""]
	return o and {o.Lo, o.Hi, o.Step}
end
function U.Get(key, who)
	local o = U.By[key]
	local v = (who or game:GetService("Players").LocalPlayer):GetAttribute(U.Attr(key))
	return type(v) == "number" and math.clamp(v, o.Lo, o.Hi) or o.Default
end
function U.Pick(key, who) return U.By[key].Names[U.Get(key, who)] end -- the chosen {name, value}
function U.Colour(key, own, who) return U.Pick(key, who)[2] or own end -- own: what it is when it's left alone
function U.On(key) return U.Get(key) == 1 end
function U.Changed(keys, f) -- calls f whenever one of these is changed
	for _, k in ipairs(keys) do game:GetService("Players").LocalPlayer:GetAttributeChangedSignal(U.Attr(k)):Connect(f) end
end
-- the quick message wheel (MatchExtras): what it can say, clockwise from the top
U.Messages = {"NEED BACKUP", "ENEMY SPOTTED", "GO, GO, GO", "HOLD HERE", "THANK YOU", "SORRY", "NICE ONE", "COVER ME"}

return U

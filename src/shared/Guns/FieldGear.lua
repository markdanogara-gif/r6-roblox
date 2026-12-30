-- Accessories follow the same joint frames as the operator, including ragdolls.
local V,CF,RGB = Vector3.new,CFrame.new,Color3.fromRGB
local slate, rubber, steel = RGB(38,46,54),RGB(22,25,29),RGB(115,130,138)
local colors = {
	Flare=RGB(249,189,61), Kiln=RGB(212,90,48), Kestrel=RGB(93,157,165), Crag=RGB(120,138,83),
	Static=RGB(114,187,212), Fume=RGB(190,202,76), Dynamo=RGB(233,156,35), Relay=RGB(212,74,83),
}
local function build(parent,id)
	local gear = {}
	local accent=colors[id]
	if not accent then return gear end
	local function piece(joint,offset,size,color,shape,turn)
		local p=Instance.new("Part")
		p.Name=id.."Kit"
		p.Size=size
		p.Color=color
		p.Material=Enum.Material.SmoothPlastic
		p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery=true,false,false,false
		if shape then p.Shape=shape end
		p.Parent=parent
		table.insert(gear,{p,joint,CF(offset)*(turn or CF())})
		return p
	end
	local function head(x,y,z,w,h,d,col,shape)
		return piece("Head",V(x,y,z),V(w,h,d),col,shape)
	end
	local function chest(x,y,z,w,h,d,col)
		return piece("Chest",V(x,y,z),V(w,h,d),col)
	end
	local function lens(x,y,z,r,color)
		return piece("Head",V(x,y,z),V(.1,r,r),color,Enum.PartType.Cylinder,CFrame.Angles(0,math.pi/2,0))
	end
	local respirator = id=="Static" or id=="Fume" or id=="Crag"
	local helmet = id=="Relay" and RGB(111,126,137) or id=="Crag" and RGB(62,73,58) or slate
	head(0,.81,0,1.18,.52,1.2,helmet,Enum.PartType.Ball)
	head(0,.83,-.48,.54,.075,.13,accent)
	for _,s in {-1,1} do
		head(.52*s,.52,0,.17,.4,.35,rubber)
		chest(.55*s,.83,-.38,.125,.58,.16,helmet)
		chest(.55*s,.99,-.475,.13,.08,.04,accent)
	end
	if respirator or id=="Kiln" then
		for _,s in {-1,1} do
			lens(.22*s,.57,-.51,.41,rubber)
			lens(.22*s,.57,-.575,.31,id=="Kiln" and RGB(123,79,44) or RGB(52,73,84)).Reflectance=.23
		end
	else
		local visor=head(0,.56,-.525,.94,.26,.105,RGB(36,57,67))
		visor.Reflectance=.2
		if id=="Kestrel" then head(0,.76,-.57,1.04,.09,.53,slate) end
		if id=="Flare" or id=="Relay" then head(0,.61,-.64,1.13,.64,.06,steel).Transparency=.66 end
	end
	if respirator then
		head(0,.275,-.46,.73,.54,.47,rubber,Enum.PartType.Ball)
		lens(0,.26,-.69,.26,steel)
		for _,s in {-1,1} do
			if id~="Fume" or s==1 then
				lens(s*.37,.22,-.56,.36,slate)
				lens(s*.37,.22,-.62,.29,accent)
				lens(s*.37,.22,-.68,.22,rubber)
			end
		end
	end
	if id=="Relay" then
		chest(.28,.74,-.52,.45,.38,.16,RGB(199,207,206))
		chest(.28,.74,-.61,.29,.085,.025,accent)
		chest(.28,.74,-.61,.085,.27,.025,accent)
	elseif id=="Dynamo" or id=="Static" then
		chest(-.31,.71,-.53,.39,.54,.15,rubber)
		for i=1,3 do chest(-.31,.57+i*.09,-.62,.27,.035,.04,accent) end
		chest(-.44,1.12,-.48,.035,.48,.04,steel)
	elseif id=="Crag" then
		chest(.51,.63,.51,.13,2.06,.14,rubber)
		chest(.51,1.46,.53,.8,.32,.34,slate)
	else
		for i=-1,1 do
			chest(i*.29,.63,-.52,.235,.58,.22,rubber)
			chest(i*.29,.78,-.64,.23,.09,.04,accent)
		end
	end
	return gear
end
return build

-- Render-only landscape. Original parts remain available for collision and low-memory fallback.
local assets = game:GetService("AssetService")
local V, rgb = Vector3.new, Color3.fromRGB
local tau = math.pi*2
local function radial(a)
	return V(math.cos(a),0,math.sin(a))
end

local function surface(name, material, draw)
	local m = assert(assets:CreateEditableMesh(), "mesh budget exhausted")
	local lo, hi = V(1e6,1e6,1e6), V(-1e6,-1e6,-1e6)
	local colors = {}
	local function point(p,c)
		lo, hi = lo:Min(p), hi:Max(p)
		colors[c] = colors[c] or m:AddColor(c,1)
		return {m:AddVertex(p),colors[c]}
	end
	local function tri(a,b,c)
		local face = m:AddTriangle(a[1],b[1],c[1])
		m:SetFaceColors(face,{a[2],b[2],c[2]})
	end
	draw(point,tri)
	local center = (lo+hi)*.5
	for _,id in m:GetVertices() do m:SetPosition(id,m:GetPosition(id)-center) end
	local content = Content.fromObject(m)
	local ok,status,packed = pcall(function() return assets:CreateDataModelContentAsync(content) end)
	local frozen = ok and status == Enum.CreateContentResult.Success
	local part = assets:CreateMeshPartAsync(frozen and packed or content,{
		CollisionFidelity=Enum.CollisionFidelity.Box, RenderFidelity=Enum.RenderFidelity.Precise})
	if frozen then m:Destroy() end
	part.Name,part.Material,part.Color = name,material,Color3.new(1,1,1)
	part.Anchored,part.CanCollide,part.CanTouch,part.CanQuery,part.CastShadow = true,false,false,false,false
	part.CFrame = CFrame.new(center)
	return part
end

-- Shared vertices across the wrap avoid a seam facing east.
local function bands(n,rows,sample,tri)
	local prev
	for j=0,rows do
		local row = {}
		for i=1,n do row[i]=sample(tau*i/n,j) end
		if prev then
			for i=1,n do
				local k=i%n+1
				tri(prev[i],prev[k],row[i])
				tri(row[i],prev[k],row[k])
			end
		end
		prev=row
	end
end

local function dome(sun)
	return surface("Twilight",Enum.Material.Neon,function(point,tri)
		bands(96,48,function(a,j)
			local e=math.rad(-12+102*j/48)
			local d=radial(a)*math.cos(e)+V(0,math.sin(e),0)
			local haze=math.exp(-math.max(e,0)*3.8)
			local angle=math.acos(math.clamp(d:Dot(sun),-1,1))
			local glow=math.exp(-(angle*3.1)^2)*97+math.max(d:Dot(sun),0)^4*haze*69
			return point(d*990,rgb(14+54*haze+glow,21+62*haze+glow*.16,31+78*haze+glow*.14))
		end,tri)
	end)
end

-- Match the four boundary planes. The eastern shore sits ten studs lower.
local function bank(dir,offset)
	local edge=math.min(222/math.abs(dir.X),198/math.abs(dir.Z))
	local pos=V(23.5,0,20.5)+dir*(edge+offset)
	local shore=math.clamp((pos.X-105)/15,0,1)
	local rise=math.clamp(offset/24,0,1)
	local height=-.65-10*shore+rise*(13+11*math.noise(dir.X*7,dir.Z*7,2.6)+5*math.noise(dir.X*29,dir.Z*29,1.7))
	return pos+V(0,height,0)
end

local function mountains()
	return surface("Highlands",Enum.Material.Neon,function(point,tri)
		for layer=1,3 do
			local distance=({395,535,825})[layer]
			local shade=({rgb(22,34,42),rgb(37,49,67),rgb(52,63,84)})[layer]
			bands(384,6,function(a,j)
				local v=radial(a)
				local function noise(f) return math.noise(v.X*f,v.Z*f,layer*1.73) end
				local crest=distance*(.13+.043*layer+.21*noise(4)+.105*noise(13)+.05*noise(36)+.023*noise(90))
				local t=j/6
				local r=distance-97*(1-t)+32*noise(8)+13*math.sin(j*2)*noise(23)
				local h=-28+(math.max(34,crest)+28)*t
				local c=shade:Lerp(rgb(65,78,97),.32*(1-t)+.15*(noise(28)+.5))
				return point(v*r+V(0,h,0),c)
			end,tri)
		end
	end)
end

-- A leaning leader, irregular whorls and overlapping drooping sprays.
local function fir(seed,close)
	local rng=Random.new(seed)
	local rand=function() return rng:NextNumber() end
	return surface(close and "SilverFir" or "ForestFir",Enum.Material.Grass,function(point,tri)
		local lean=radial(rand()*tau)*.043
		local function stem(t) return V(0,t,0)+lean*t*t end
		bands(7,1,function(a,j)
			return point(stem(j)+radial(a)*(.019-.018*j),rgb(68,49,40))
		end,function(a,b,c) tri(c,b,a) end)
		local count=close and 90 or 30
		local base=.12+.25*rand()
		local spread=.16+.14*rand()
		for i=1,count do
			local t=i/count
			local h=base+(1-base)*t
			local dir=radial(i*2.4+rand()*.58)
			local side=dir:Cross(Vector3.yAxis)
			local len=(.025+spread*(1-t)^.76)*(.57+.49*rand())
			local root=stem(h)
			local color=rgb(27,54,51):Lerp(rgb(95,124,89),.43*t+.35*rand())
			local function spray(base,axis,width)
				local cross=axis:Cross(Vector3.yAxis).Unit*width
				local middle=base+axis*.53
				local p=point(base,color:Lerp(Color3.new(),.35))
				local q=point(base+axis,color)
				local top=point(middle+V(0,width*.63,0),color)
				for _,sign in {-1,1} do
					local edge=point(middle+cross*sign-V(0,width*.4,0),color)
					tri(p,top,edge) tri(edge,top,q)
					tri(edge,top,p) tri(q,top,edge)
				end
			end
			local axis=dir*len+V(0,len*(t*.74-.48+rand()*.3),0)
			spray(root,axis,len*.32)
			if close then
				for n=1,6 do
					local offset=n*.109
					local twig=(dir*.29+side*(n%2==0 and .29 or -.29)-Vector3.yAxis*rand()*.32)
					spray(root+axis*offset,twig*len*(1-offset*.65),len*.081)
				end
			end
		end
	end)
end

return function(scene)
	local sky=scene:FindFirstChild("Sky")
	local ring=sky and sky:FindFirstChild("EclipseRing")
	if not ring then return end
	local folder=Instance.new("Folder")
	folder.Name="Vista"
	folder.Parent=scene
	local function build(fn)
		local ok,err=pcall(fn)
		if not ok then warn("Umbra landscape",err) end
	end
	build(function()
		dome(ring.Position.Unit).Parent=folder
		for _,p in sky:GetChildren() do
			if p.Name=="SkyShell" or p.Name=="EclipseHaze" then p.LocalTransparencyModifier=1 end
		end
	end)
	build(function()
		mountains().Parent=folder
		for _,p in scene.Scenery:GetChildren() do
			if p.Name=="SeaStack" then p.LocalTransparencyModifier=1 end
		end
	end)
	local rng=Random.new(927)
	local function plant(template,pos,height,tier)
		local tree=template:Clone()
		local scale=V(rng:NextNumber(.78,1.17),1,1)*height
		tree.Size=template.Size*scale
		tree.CFrame=CFrame.new(pos)*CFrame.Angles(0,rng:NextNumber(0,tau),0)*CFrame.new(template.Position*scale)
		if tier then
			tree:SetAttribute("DetailTier",tier)
			local player=game.Players.LocalPlayer
			tree.LocalTransparencyModifier=player and (player:GetAttribute("Graphics") or 3)<tier and 1 or 0
		end
		tree.Parent=folder
	end
	build(function()
		local variants={fir(118,true)}
		for _,seed in {941,572} do
			local ok,tree=pcall(fir,seed,true)
			if ok then table.insert(variants,tree) end
		end
		-- MeshProps streams these models in after the original collision trunks.
		local function hideBare(p)
			if p:IsA("MeshPart") and p.Name:match("^DeadTree[AB]_") then
				p.LocalTransparencyModifier=1
			end
		end
		scene.DescendantAdded:Connect(hideBare)
		for _,p in scene:GetDescendants() do
			hideBare(p)
			local template=variants[rng:NextInteger(1,#variants)]
			if p.Name=="PineTrunk" then
				local up=p.CFrame.RightVector
				if up.Y<0 then up=-up end
				plant(template,p.Position-up*p.Size.X*.5,p.Size.X*rng:NextNumber(.95,1.43))
				p.LocalTransparencyModifier=1
			elseif p.Name=="Trunk" and p.Parent.Name:match("^DeadTree") then
				plant(template,p.Position-V(0,4,0),rng:NextNumber(21,30))
				p.LocalTransparencyModifier=1
			elseif p.Name=="PineBranch" or (p.Name=="Leaves" and p.Parent.Name=="Grove") then
				p.LocalTransparencyModifier=1
			end
		end
		for _,tree in variants do tree:Destroy() end
	end)
	build(function()
		surface("WoodedBanks",Enum.Material.Rock,function(point,tri)
			bands(384,9,function(a,j)
				local pos=bank(radial(a),({-5,1,7,15,24,42,65,82,100,125})[j+1])
				if j==9 then pos-=V(0,42,0) end
				return point(pos,rgb(45,49,54):Lerp(rgb(59,78,67),math.clamp(pos.Y/15,0,1)))
			end,tri)
		end).Parent=folder
		local variants={fir(215,false)}
		for _,seed in {175,372,49} do
			local ok,tree=pcall(fir,seed,false)
			if ok then table.insert(variants,tree) end
		end
		-- Unequal stands with a few mature trees, saplings and open glades.
		for i=1,96 do
			local center=(i+rng:NextNumber(-.48,.48))*tau/96
			local depth=rng:NextNumber(19,78)
			local mature=rng:NextNumber(32,74)
			local width=rng:NextNumber(.024,.089)
			for j=1,rng:NextInteger(3,11) do
				local dir=radial(center+width*rng:NextNumber(-1,1))
				local offset=math.clamp(depth+rng:NextNumber(-22,22),12,96)
				local pos=bank(dir,offset)-V(0,3,0)
				local height=mature*(j==1 and 1 or rng:NextNumber(.26,.94))
				plant(variants[rng:NextInteger(1,#variants)],pos,height,j<=2 and 1 or j<=4 and 2 or 3)
			end
		end
		for _,tree in variants do tree:Destroy() end
	end)
end

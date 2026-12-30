local CS = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local rng = Random.new()
local groups, owners = {}, {}
local function bit(parent, size, cf, color)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true,false,false,false
	p.Locked, p.CastShadow = true,false
	p.Parent = parent
	return p
end

local function fall(frame, meshes, hit)
	local model = Instance.new("Model")
	local cf = frame.CFrame
	local anchor = bit(model,frame.Size,cf,Color3.new())
	anchor.Transparency = 1
	model.PrimaryPart = anchor
	for _, mesh in ipairs(meshes) do
		local copy = mesh:Clone()
		copy.LocalTransparencyModifier = 0
		for _, child in copy:GetChildren() do
			if child:IsA("Decal") then child.LocalTransparencyModifier = 0 end
		end
		copy.Parent = model
	end
	-- Fractures on the glass radiate from the actual strike.
	local point = cf:PointToObjectSpace(hit)
	for i=1,8 do
		local a = i*math.pi/4 + rng:NextNumber(-.24,.24)
		local x,y = point.X,point.Y
		for j=1,4 do
			a += rng:NextNumber(-.45,.45)
			local dx,dy = math.cos(a)*.24, math.sin(a)*.24
			if math.abs(x+dx)>frame.Size.X/2 or math.abs(y+dy)>frame.Size.Y/2 then break end
			bit(model,Vector3.new(.25,.015,.012),cf*CFrame.new(x+dx/2,y+dy/2,.071)*CFrame.Angles(0,0,a),Color3.fromRGB(206,214,215))
			x,y = x+dx,y+dy
		end
	end
	model.Parent = frame
	Debris:AddItem(model,4)
	task.delay(.22,function()
		if not model.Parent then return end
		-- Let the whole frame tumble as one rigid body without blocking shots or movement.
		for _, p in model:GetChildren() do
			if p ~= anchor then
				local weld = Instance.new("WeldConstraint")
				weld.Part0,weld.Part1,weld.Parent = anchor,p,anchor
				p.Massless,p.Anchored = true,false
			end
		end
		anchor.CollisionGroup = "Projectile"
		anchor.CanCollide, anchor.Anchored = true,false
		anchor.AssemblyLinearVelocity = cf.ZVector*2.8
		anchor.AssemblyAngularVelocity = cf.XVector*3 + cf.ZVector*rng:NextNumber(-2,2)
	end)
end

local V=Vector3.new
local function low() return game.Players.LocalPlayer:GetAttribute("Graphics")==1 end
local function pages(part,hit)
	if (workspace.CurrentCamera.CFrame.Position-hit).Magnitude>130 then return end
	local rp=RaycastParams.new()
	rp.RespectCanCollide=true
	rp.FilterDescendantsInstances={part}
	local outward=(workspace.CurrentCamera.CFrame.Position-hit).Unit
	for i=1,low() and 4 or 9 do
		local pos=hit+outward*.15
		local paper=bit(part,V(.34,.012,.46),CFrame.new(pos),Color3.fromRGB(237,226,196))
		local v=outward*3+rng:NextUnitVector()*4+V(0,6,0)
		local phase=rng:NextNumber(0,6.28)
		Debris:AddItem(paper,2.6)
		task.spawn(function()
			local t=0
			while paper.Parent and t<2.5 do
				local dt=math.min(task.wait(),.06)
				t+=dt
				v+=(V(math.sin(phase+t*7)*5,-14,math.cos(phase+t*5)*5)-v*2.4)*dt
				local hitPart=workspace:Raycast(pos,v*dt,rp)
				if hitPart and hitPart.Normal.Y>.7 then
					paper.CFrame=CFrame.new(hitPart.Position+V(0,.015,0))*CFrame.Angles(0,phase,0)
					break
				elseif hitPart then
					v-=hitPart.Normal*v:Dot(hitPart.Normal)*1.3
				else pos+=v*dt end
				paper.CFrame=CFrame.new(pos)*CFrame.Angles(t*6,phase+t*2,.75*math.sin(t*9+phase))
			end
		end)
	end
end

local function shatter(part,hit)
	local cf=part.CFrame
	local q=cf:PointToObjectSpace(hit)
	local start=math.atan2(q.Z,q.X)
	local function shell(a,h)
		local r=.56+.19*(h+.625)
		return cf:PointToWorldSpace(V(math.cos(a)*r,h,math.sin(a)*r))
	end
	for i=1,7 do
		local a,h=start,math.clamp(q.Y,-.52,.52)
		local angle=i*math.pi*2/7
		for j=1,5 do
			local from=shell(a,h)
			a+=math.cos(angle)*.22+rng:NextNumber(-.09,.09)
			h=math.clamp(h+.16*math.sin(angle),-.61,.61)
			local to=shell(a,h)
			if (to-from).Magnitude<.01 then break end
			local line=bit(part,V(.025,.025,(to-from).Magnitude),CFrame.lookAt((to+from)/2,to),Color3.fromRGB(27,16,13))
			Debris:AddItem(line,.13)
		end
	end
	task.wait(.12)
	if not part.Parent then return end
	for i=1,low() and 17 or 38 do
		local a=rng:NextNumber(0,6.28)
		local soil=i%3==0
		local r=soil and .09 or rng:NextNumber(.18,.44)
		local p=Instance.new(soil and "Part" or "WedgePart")
		p.Size=V(r,.075,r*1.28)
		p.Color=soil and Color3.fromRGB(67,44,31) or Color3.fromRGB(179,97,64)
		p.Material=soil and Enum.Material.Ground or Enum.Material.Concrete
		p.CFrame=CFrame.new(shell(a,rng:NextNumber(-.51,.6)))*CFrame.Angles(1.4,-a,.4)
		p.CanTouch,p.CastShadow=false,false
		p.CollisionGroup="Projectile"
		p.Parent=part
		p.AssemblyLinearVelocity=V(math.cos(a)*8,rng:NextNumber(6,15),math.sin(a)*8)
		p.AssemblyAngularVelocity=rng:NextUnitVector()*19
		Debris:AddItem(p,3)
	end
end

local function fallback(part,broken)
	local id=part:GetAttribute("Fallback")
	local scene=workspace:FindFirstChild("UmbraObservatory")
	local hero=scene and scene:FindFirstChild("Hero")
	local group=id and hero and hero:FindFirstChild(id)
	if not group then return end
	for _,p in group:GetDescendants() do
		if p:IsA("BasePart") then p.LocalTransparencyModifier=broken and 1 or 0
		elseif p:IsA("Light") then p.Enabled=not broken end
	end
end

local function breakProp(part, animate)
	local meshes = groups[part]
	local hit = part:GetAttribute("Impact")
	if not meshes or not hit then return end
	if animate and part.Name=="Plant" and (workspace.CurrentCamera.CFrame.Position-hit).Magnitude<130 then
		shatter(part,hit)
		if not part.Parent then return end
	end
	fallback(part,true)
	for _, mesh in meshes do
		mesh.LocalTransparencyModifier = 1
		for _, child in mesh:GetChildren() do
			if child:IsA("Decal") then child.LocalTransparencyModifier = 1 end
		end
	end
	if not animate or #meshes == 0 or (workspace.CurrentCamera.CFrame.Position-hit).Magnitude > 130 then return end
	if part.Name == "FrameBlank" then fall(part,meshes,hit); return end
	if part.Name=="OpenBook" or part.Name=="BookStack" or part.Name=="PaperStack" then pages(part,hit) return end
	local pot = part.Name == "Plant"
	if pot then
		for _,mesh in meshes do
			if mesh.Name=="Plant_leaf" or mesh.Name=="Plant_walnut" then
				local copy=mesh:Clone()
				copy.LocalTransparencyModifier=0
				copy.Parent=part
				Debris:AddItem(copy,2.8)
				local pivot=part.Position
				local initial=copy.CFrame-pivot
				task.spawn(function()
					local t=0
					while copy.Parent and t<1 do
						t=math.min(1,t+task.wait()*2)
						copy.CFrame=CFrame.new(pivot-V(0,t*.45,0))*CFrame.Angles(0,0,t*t*1.48)*initial
					end
				end)
			end
		end
		return
	end
	local count = game.Players.LocalPlayer:GetAttribute("Graphics")==1 and 6 or 15
	for i=1,count do
		local mesh = meshes[(i-1)%#meshes+1]
		local r = rng:NextNumber(.08,.23)*math.min(part.Size.Magnitude,2)/2
		local pos = hit
		local p = bit(part,Vector3.new(r*1.5,r*.45,r),CFrame.new(pos),mesh.Color)
		p.Material = mesh.Material
		p.Anchored = false
		p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-6,6),rng:NextNumber(3,9),rng:NextNumber(-6,6))
		p.AssemblyAngularVelocity = rng:NextUnitVector()*16
		Debris:AddItem(p,.65)
	end
end

-- BlenderProps can arrive after the round starts. Only match parts from the same prop family.
local function attach(mesh)
	if not mesh:IsA("BasePart") or owners[mesh] then return end
	local name = mesh.Name:match("^([^_]+)_")
	if name == "Card" then name = "FrameBlank" end
	if not name then return end
	local closest, dist = nil, math.huge
	for part in groups do
		if part.Name == name then
			local d = (part.Position-mesh.Position).Magnitude
			if d < dist then closest,dist = part,d end
		end
	end
	if not closest or dist > 5 then return end
	owners[mesh] = closest
	table.insert(groups[closest],mesh)
	mesh.LocalTransparencyModifier = closest:GetAttribute("Impact") and 1 or 0
	for _, child in mesh:GetChildren() do
		if child:IsA("Decal") then child.LocalTransparencyModifier = mesh.LocalTransparencyModifier end
	end
end
local queued = false
local function index()
	if queued then return end
	queued = true
	task.defer(function()
		queued = false
		local scene = workspace:FindFirstChild("UmbraObservatory")
		local folder = scene and scene:FindFirstChild("BlenderProps")
		if folder then for _,mesh in folder:GetChildren() do attach(mesh) end end
	end)
end
local function watch(part)
	groups[part] = {}
	if part:GetAttribute("Impact") then fallback(part,true) end
	if part:GetAttribute("Bookshelf") then
		part:GetAttributeChangedSignal("Pages"):Connect(function()
			pages(part,part:GetAttribute("Pages").Position)
		end)
	end
	part:GetAttributeChangedSignal("Impact"):Connect(function() breakProp(part,true) end)
	index()
end
CS:GetInstanceAddedSignal("BreakableProp"):Connect(watch)
CS:GetInstanceRemovedSignal("BreakableProp"):Connect(function(part)
	fallback(part,false)
	for _,mesh in groups[part] or {} do
		owners[mesh] = nil
		if mesh.Parent then
			mesh.LocalTransparencyModifier = 0
			for _, child in mesh:GetChildren() do
				if child:IsA("Decal") then child.LocalTransparencyModifier = 0 end
			end
		end
	end
	groups[part] = nil
	index()
end)
for _,part in CS:GetTagged("BreakableProp") do watch(part) end
workspace.DescendantAdded:Connect(function(p)
	if p.Parent and p.Parent.Name == "BlenderProps" then attach(p) end
end)

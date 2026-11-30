-- MOGG CITY | Traffic 7.9 - police search | ServerScriptService/Services/TrafficController
-- Replaces the old TrafficController. Requires VehicleClient in StarterPlayerScripts.
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local random = Random.new()
local MAX_NPC, MAX_CARS = 24, 40
local NPC_LIFETIME = 180
local PARKED_LIFETIME = 75
local DESPAWN_DISTANCE = 120
local map = Workspace:WaitForChild("Map")
local core = map:WaitForChild("GeneratedCity")
local coreRoad = core:WaitForChild("MainRoad")
local expansion = map:WaitForChild("ExpandedCity")
local roads = expansion:WaitForChild("Roads")
-- BuildingPlots is created after the complete road network.
if not expansion:WaitForChild("BuildingPlots", 180) then warn("[Traffic] Road generation not ready") return end
local old = Workspace:FindFirstChild("MoggTraffic")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "MoggTraffic"
folder.Parent = Workspace
local remote = RS:FindFirstChild("MoggVehicleInput") or Instance.new("RemoteEvent")
remote.Name = "MoggVehicleInput"
remote.Parent = RS
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function right(d) return Vector3.new(-d.Z, 0, d.X) end
local function unit(v) return v.Magnitude > 0.0001 and v.Unit or Vector3.new(1,0,0) end
local function cross(a,b) return a.X*b.Z-a.Z*b.X end
local function clamp(v,a,b) return math.clamp(v,a,b) end
local function approach(a,b,s) return a + clamp(b-a,-s,s) end
local function angleDelta(a,b) return (b-a+math.pi)%(2*math.pi)-math.pi end
local function yawFor(d) return math.atan2(-d.X,-d.Z) end
local function direction(yaw) return Vector3.new(-math.sin(yaw),0,-math.cos(yaw)) end

-- Read the actual asphalt segments. The core road has its long axis along X;
-- extension road pieces have their long axis along local Z, even on curves.
local segments = {}
local function addSegment(a,b,w,top)
	a,b=flat(a),flat(b)
	if (b-a).Magnitude<0.2 then return end
	table.insert(segments,{a=a,b=b,w=w,top=top,cuts={0,1}})
end
addSegment(coreRoad.Position-coreRoad.CFrame.RightVector*coreRoad.Size.X/2,
	coreRoad.Position+coreRoad.CFrame.RightVector*coreRoad.Size.X/2,coreRoad.Size.Z,coreRoad.Position.Y+coreRoad.Size.Y/2)
for _, route in ipairs(roads:GetChildren()) do
	for _, p in ipairs(route:GetChildren()) do
		if p:IsA("Part") and p.Shape==Enum.PartType.Block and p.Material==Enum.Material.Asphalt and p.Name==route.Name then
			local half=(p.Size.Z-0.05)/2
			addSegment(p.Position-p.CFrame.LookVector*half,p.Position+p.CFrame.LookVector*half,p.Size.X,p.Position.Y+p.Size.Y/2)
		end
	end
end
-- Split each segment at intersections, including T junctions and collinear joins.
local function cut(s,t)
	if t>=-0.002 and t<=1.002 then table.insert(s.cuts,clamp(t,0,1)) end
end
local function projectEndpoint(s,p)
	local v=s.b-s.a
	local t=(p-s.a):Dot(v)/v:Dot(v)
	if t>=-0.002 and t<=1.002 and (s.a+v*t-p).Magnitude<0.12 then cut(s,t) end
end
for i=1,#segments do
	local a=segments[i]
	for j=i+1,#segments do
		local b=segments[j]
		local r,s=a.b-a.a,b.b-b.a
		local det=cross(r,s)
		if math.abs(det)>0.00001 then
			local q=b.a-a.a
			local t,u=cross(q,s)/det,cross(q,r)/det
			if t>=-0.002 and t<=1.002 and u>=-0.002 and u<=1.002 then cut(a,t) cut(b,u) end
		else
			projectEndpoint(a,b.a) projectEndpoint(a,b.b)
			projectEndpoint(b,a.a) projectEndpoint(b,a.b)
		end
	end
end
local nodes, edges = {}, {}
local function node(p)
	for _,n in ipairs(nodes) do if (n.p-p).Magnitude<0.18 then return n end end
	local n={p=p,links={},id=#nodes+1}
	table.insert(nodes,n) return n
end
local function edge(a,b,s)
	if a==b then return end
	for _,e in ipairs(a.links) do if e.to==b then return end end
	local d=unit(b.p-a.p)
	local e={from=a,to=b,d=d,w=s.w,top=s.top,len=(b.p-a.p).Magnitude}
	table.insert(a.links,e) table.insert(edges,e)
end
for _,s in ipairs(segments) do
	table.sort(s.cuts)
	local last=s.cuts[1]
	for i=2,#s.cuts do
		local t=s.cuts[i]
		if (t-last)*(s.b-s.a).Magnitude>0.18 then
			local a,b=node(s.a:Lerp(s.b,last)),node(s.a:Lerp(s.b,t))
			edge(a,b,s) edge(b,a,s) last=t
		end
	end
end
if #edges<2 then warn("[Traffic] No road graph") return end
local function policeIntel(p,key)
	local folder=SS:FindFirstChild("MoggPoliceIntelligence")
	local record=folder and folder:FindFirstChild(tostring(p.UserId))
	return record and record:GetAttribute(key)
end
local function laneOffset(e) return e.w>=40 and 12 or e.w>=34 and 10 or e.w/4 end
local function lanePoint(e,t) return e.from.p:Lerp(e.to.p,t)+right(e.d)*laneOffset(e) end
local function chooseNext(e,c)
	-- Police only: shortest road-graph distance to the pursued player's current vicinity.
	if c and c.policeTarget and c.policeTarget.Parent==Players then
		local char=c.policeTarget.Character
		local r=char and char:FindFirstChild("HumanoidRootPart")
		if r then
			local intel=policeIntel(c.policeTarget,"Position")
			local target=c.chasePos or (typeof(intel)=="Vector3" and flat(intel) or c.p)
			local goal,bestDistance=nil,math.huge
			for _,n in ipairs(nodes) do local d=(n.p-target).Magnitude if d<bestDistance then goal=n bestDistance=d end end
			if goal then
				local dist,visited={[goal]=0},{}
				for _=1,#nodes do
					local n,cost=nil,math.huge
					for k,v in pairs(dist) do if not visited[k] and v<cost then n=k cost=v end end
					if not n then break end
					visited[n]=true
					for _,link in ipairs(n.links) do local d=cost+link.len if d<(dist[link.to] or math.huge) then dist[link.to]=d end end
				end
				local best,score=nil,math.huge
				for _,link in ipairs(e.to.links) do
					local value=(dist[link.to] or 1e6)+link.len+(link.to==e.from and 18 or 0)
					-- At the nearest node, prefer the road segment pointing toward the target.
					if e.to==goal then value=(link.to.p-target).Magnitude+ (link.to==e.from and 14 or 0) end
					if value<score then score=value best=link end
				end
				if best then return best end
			end
		end
	end
	local options={}
	for _,n in ipairs(e.to.links) do if n.to~=e.from then table.insert(options,n) end end
	if #options==0 then return e.to.links[1] end
	-- prefer straight through, but choose turns often enough to populate side roads.
	if random:NextNumber()<0.45 then
		local best=options[1]
		for _,n in ipairs(options) do if n.d:Dot(e.d)>best.d:Dot(e.d) then best=n end end
		return best
	end
	return options[random:NextInteger(1,#options)]
end
-- A route consists of lane straights and smooth connectors. At ordinary curve
-- segments the cutback stays small; at intersections it creates turning space.
local function inset(e,n)
	if #n.links~=2 then return math.min(e.len*0.42,e.w*0.46) end
	return math.min(e.len*0.28,2)
end
local function startP(e) return lanePoint(e,inset(e,e.from)/e.len) end
local function endP(e) return lanePoint(e,1-inset(e,e.to)/e.len) end
local function bezier(a,b,c,d,t)
	local u=1-t
	return a*u^3+b*(3*u*u*t)+c*(3*u*t*t)+d*t^3
end
local function connector(e,n,actualStart,actualEnd)
	local a,d=actualStart or endP(e),actualEnd or startP(n)
	local distance=(d-a).Magnitude
	local k=math.min(distance*0.36,e.w*0.5,n.w*0.5)
	local b,c=a+e.d*k,d-n.d*k
	-- dead-end U turn: keep it within the existing round road cap.
	if n.to==e.from then
		local cap=math.min(e.w*0.34, e.len*0.35)
		b=a+e.d*cap c=d+e.d*cap
	end
	local pts={a}
	local length=0
	for i=1,12 do local p=bezier(a,b,c,d,i/12) length+=(p-pts[#pts]).Magnitude table.insert(pts,p) end
	return {pts=pts,len=math.max(length,0.01),next=n,index=1,turn=math.acos(clamp(e.d:Dot(n.d),-1,1))}
end

local types={
	{name="Sedan",l=8,w=4,h=1.5,cl=4,ch=1.2,max=44,acc=12,turn=1.35},
	{name="SportsCar",l=9,w=4.2,h=1.2,cl=4,ch=0.9,max=56,acc=15,turn=1.45},
	{name="SUV",l=8,w=4.5,h=2,cl=4.5,ch=1.7,max=40,acc=10,turn=1.25},
	{name="Van",l=10,w=4.5,h=2.2,cl=5.5,ch=1.8,max=35,acc=9,turn=1.15},
}
local colors={Color3.fromRGB(150,47,37),Color3.fromRGB(42,75,105),Color3.fromRGB(210,210,204),Color3.fromRGB(35,35,38),Color3.fromRGB(183,139,44),Color3.fromRGB(42,94,83),Color3.fromRGB(110,110,115)}
local cars, drivers, lastInput = {}, {}, {}
local function part(m,name,size,pos,color,material)
	local p=Instance.new("Part") p.Name=name p.Size=size p.CFrame=CFrame.new(pos)
	p.Color=color p.Material=material or Enum.Material.SmoothPlastic
	p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false
	p.TopSurface=Enum.SurfaceType.Smooth p.BottomSurface=Enum.SurfaceType.Smooth p.Parent=m
	return p
end
local function pose(c)
	c.model:PivotTo(CFrame.new(c.p.X,c.y,c.p.Z)*CFrame.Angles(0,c.yaw,0))
end
local function createCar(t,position,yaw,y,mode,color)
	local m=Instance.new("Model") m.Name=t.name m:SetAttribute("MoggVehicle",true)
	color=color or colors[random:NextInteger(1,#colors)]
	local dark=Color3.fromRGB(30,33,38)
	local glass=Color3.fromRGB(38,52,64)
	local w,l,h=t.w,t.l,t.h
	local body=part(m,"Body",Vector3.new(w,h,l),Vector3.zero,color,Enum.Material.SmoothPlastic)
	body.Reflectance=0
	m.PrimaryPart=body
	body.CanQuery=true body.CanCollide=true
	-- The driver avatar is hidden while seated.
	local cy=h/2+t.ch/2
	part(m,"Roof",Vector3.new(w*0.78,0.14,t.cl),Vector3.new(0,h/2+t.ch,0),color)
	for _,z in ipairs({-t.cl/2,t.cl/2}) do
		local window=part(m,"Window",Vector3.new(w*0.77,t.ch*0.84,0.13),Vector3.new(0,cy,z),glass,Enum.Material.Glass)
		window.Transparency=0.42
		for _,x in ipairs({-w*0.38,w*0.38}) do part(m,"Pillar",Vector3.new(0.13,t.ch,0.15),Vector3.new(x,cy,z),color) end
	end
	for _,z in ipairs({-l/2,l/2}) do part(m,"Bumper",Vector3.new(w+0.12,0.3,0.34),Vector3.new(0,-h/2+0.15,z),dark) end
	for _,x in ipairs({-w/2-0.08,w/2+0.08}) do
		for _,z in ipairs({-l*0.3,l*0.3}) do
			local wheel=part(m,"Wheel",Vector3.new(0.5,1.3,1.3),Vector3.new(x,-h/2+0.03,z),dark,Enum.Material.Rubber)
			wheel.Shape=Enum.PartType.Cylinder -- cylinder axis is local X
			local hub=part(m,"Hub",Vector3.new(0.52,0.65,0.65),wheel.Position,Color3.fromRGB(145,150,155),Enum.Material.Metal) hub.Shape=Enum.PartType.Cylinder
		end
	end
	local lamps={}
	for _,x in ipairs({-w*0.32,w*0.32}) do
		local head=part(m,"Headlight",Vector3.new(0.65,0.35,0.14),Vector3.new(x,0,-l/2-0.1),Color3.fromRGB(255,244,200),Enum.Material.Neon)
		local light=Instance.new("SpotLight") light.Face=Enum.NormalId.Front light.Angle=65 light.Range=36 light.Brightness=1.6 light.Shadows=false light.Enabled=false light.Parent=head table.insert(lamps,light)
		part(m,"TailLight",Vector3.new(0.65,0.35,0.14),Vector3.new(x,0,l/2+0.1),Color3.fromRGB(200,20,20),Enum.Material.Neon)
	end
	local seat=Instance.new("Seat") seat.Name="DriverSeat" seat.Size=Vector3.new(1.7,0.35,1.7)
	seat.CFrame=CFrame.new(-w*0.19,h/2+0.22,0) seat.Anchored=true seat.CanCollide=false seat.CanTouch=false seat.Transparency=1 seat.Parent=m
	local prompt=Instance.new("ProximityPrompt") prompt.Name="DrivePrompt" prompt.ActionText="Fahren" prompt.ObjectText=t.name
	prompt.KeyboardKeyCode=Enum.KeyCode.E prompt.MaxActivationDistance=9 prompt.RequiresLineOfSight=false prompt.HoldDuration=0.2 prompt.Parent=body
	local c={model=m,body=body,seat=seat,prompt=prompt,lamps=lamps,t=t,p=flat(position),yaw=yaw,y=y,mode=mode,speed=0,throttle=0,steer=0,steerSmooth=0,brake=false,last=os.clock(),idle=os.clock(),born=os.clock()}
	m:SetAttribute("VehicleMode",mode) m:SetAttribute("Speed",0)
 local maxHealth=({Sedan=170,SportsCar=145,SUV=220,Van=250})[t.name] or 170
 maxHealth=math.floor(maxHealth*(t.armor and 1.55 or 1))
 m:SetAttribute("MoggVehicleMaxHealth",maxHealth) m:SetAttribute("MoggVehicleHealth",maxHealth)
	local night=Lighting.ClockTime>=18 or Lighting.ClockTime<6
	for _,lamp in ipairs(lamps) do lamp.Enabled=night end
	pose(c) m.Parent=folder table.insert(cars,c)
	return c
end
local function setMode(c,mode)
	c.mode=mode
	if c.model.Parent then c.model:SetAttribute("VehicleMode",mode) c.prompt.Enabled=mode~="Player" end
end
-- Store original visibility, including accessories and face decals.
local function restoreAvatar(c)
	if c.visibilityConnection then c.visibilityConnection:Disconnect() c.visibilityConnection=nil end
	if c.visibility then
		for obj,value in pairs(c.visibility) do
			if obj.Parent then
				if obj:IsA("BasePart") or obj:IsA("Decal") or obj:IsA("Texture") then obj.Transparency=value
				else obj.Enabled=value end
			end
		end
	end
	c.visibility=nil
	if c.hiddenHumanoid and c.hiddenHumanoid.Parent then
		c.hiddenHumanoid.DisplayDistanceType=c.oldDisplayType
	end
	c.hiddenHumanoid=nil c.oldDisplayType=nil
end
local function hideAvatar(c,char,hum)
	restoreAvatar(c)
	c.visibility={}
	local function hide(obj)
		if c.visibility[obj]~=nil then return end
		if obj:IsA("BasePart") or obj:IsA("Decal") or obj:IsA("Texture") then
			c.visibility[obj]=obj.Transparency obj.Transparency=1
		elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") or obj:IsA("Highlight") or obj:IsA("Light") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
			c.visibility[obj]=obj.Enabled obj.Enabled=false
		end
	end
	c.hiddenHumanoid=hum c.oldDisplayType=hum.DisplayDistanceType
	hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
	c.visibilityConnection=char.DescendantAdded:Connect(hide)
	for _,obj in ipairs(char:GetDescendants()) do hide(obj) end
end
local function leave(c)
	local p=c.driver
	restoreAvatar(c)
	if c.deathConnection then c.deathConnection:Disconnect() c.deathConnection=nil end
	if p then drivers[p]=nil end
	c.boxedSince=nil c.model:SetAttribute("PoliceBoxed",false)
	c.driver=nil c.permanent=false c.speed=0 c.throttle=0 c.steer=0 c.steerSmooth=0 c.brake=false c.idle=os.clock()
	setMode(c,"Parked")
	if p and p.Character then
		local hum=p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart==c.seat then hum.Sit=false end
	end
end
local function wire(c)
	c.prompt.Triggered:Connect(function(p)
		if c.destroying or (c.model:GetAttribute("MoggVehicleHealth") or 0)<=0 or c.driver or drivers[p] or c.seat.Occupant then return end
		local char=p.Character local hum=char and char:FindFirstChildOfClass("Humanoid") local root=char and char:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health<=0 or hum.SeatPart or (root.Position-c.body.Position).Magnitude>12 then return end
		c.driver=p drivers[p]=c c.last=os.clock() c.throttle=0 c.steer=0 c.steerSmooth=0 c.brake=false c.speed=0
		setMode(c,"Player")
		hideAvatar(c,char,hum)
		c.deathConnection=hum.Died:Connect(function() if c.driver==p then leave(c) end end)
		c.seat:Sit(hum)
		task.delay(0.6,function() if c.driver==p and c.seat.Occupant~=hum then leave(c) end end)
	end)
	c.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if c.driver and not c.seat.Occupant then leave(c) end
	end)
end
-- Find a collision-free exit. Never trap a driver when a car is destroyed.
local function safeExit(c,p,forced)
 local char=p.Character local hum=char and char:FindFirstChildOfClass("Humanoid")
 if not hum then leave(c) return true end
 local d=direction(c.yaw) local side=right(d)
 local params=OverlapParams.new() params.FilterType=Enum.RaycastFilterType.Exclude params.FilterDescendantsInstances={c.model,char} params.RespectCanCollide=true
 local cast=RaycastParams.new() cast.FilterType=Enum.RaycastFilterType.Exclude cast.FilterDescendantsInstances={c.model,char,folder} cast.RespectCanCollide=true
 local root=char:FindFirstChild("HumanoidRootPart")
 local height=math.max(3,hum.HipHeight+(root and root.Size.Y*.5 or 1))
 local chosen
 for _,extra in ipairs({0,2.5,5}) do
  for _,v in ipairs({side,-side,-d,d}) do
   local clearance=(math.abs(v:Dot(d))>.5 and c.t.l or c.t.w)/2+2.5+extra
   local base=Vector3.new(c.p.X,c.y+3,c.p.Z)+v*clearance
   local hit=Workspace:Raycast(base,Vector3.new(0,-12,0),cast)
   if hit and hit.Normal.Y>.65 then
    local pos=Vector3.new(base.X,hit.Position.Y+height+.2,base.Z)
    if #Workspace:GetPartBoundsInBox(CFrame.new(pos),Vector3.new(2.4,math.max(4,height*1.8),2.4),params)==0 then chosen=pos break end
   end
  end
  if chosen then break end
 end
 if not chosen then
  local roof=Vector3.new(c.p.X,c.y+c.t.h/2+c.t.ch+height+.5,c.p.Z)
  if forced or #Workspace:GetPartBoundsInBox(CFrame.new(roof),Vector3.new(2.5,4,2.5),params)==0 then chosen=roof end
 end
 if not chosen then return false end
 leave(c)
 -- Remove the old seat weld before moving the avatar; never leave it invisible.
 local weld=c.seat:FindFirstChild("SeatWeld") if weld then weld:Destroy() end
 if char.Parent and hum.Health>0 then
  char:PivotTo(CFrame.new(chosen))
  if root then root.AssemblyLinearVelocity=Vector3.zero root.AssemblyAngularVelocity=Vector3.zero end
 end
 return true
end
remote.OnServerEvent:Connect(function(p,action,a,b,d)
	local c=drivers[p]
	if not c or not p.Character or not c.seat.Occupant or c.seat.Occupant.Parent~=p.Character then return end
	if action=="exit" then if not c.model:GetAttribute('MoggMissionFreeze') then safeExit(c,p) end return end
	if action=="lights" then local on=not c.lamps[1].Enabled for _,l in ipairs(c.lamps) do l.Enabled=on end return end
	if action~="input" or type(a)~="number" or type(b)~="number" or type(d)~="boolean" or a~=a or b~=b then return end
	local now=os.clock() if now-(lastInput[p] or 0)<0.035 then return end lastInput[p]=now
	c.throttle=clamp(a,-1,1) c.steer=clamp(b,-1,1) c.brake=d c.last=now
end)
local function watchPlayer(p)
	p.CharacterRemoving:Connect(function(char)
		local c=drivers[p]
		if c then leave(c) end
	end)
end
for _,p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(function(p) if drivers[p] then leave(drivers[p]) end lastInput[p]=nil end)

-- Preserve the existing parked-car locations, replacing only their decorative models.
for _,obj in ipairs(core:GetChildren()) do
	if obj.Name=="ParkedVehicle" then
		local body=obj:FindFirstChild("CarBody")
		if body and body:IsA("BasePart") then
			local t=types[1] local pos=body.Position local color=body.Color
			obj:Destroy()
			local c=createCar(t,pos,-math.pi/2,0.22+t.h/2+0.65,"Parked",color) c.permanent=true wire(c)
		end
	end
end
local function clearSpawn(pos)
	for _,c in ipairs(cars) do if (c.p-pos).Magnitude<18 then return false end end
	for _,p in ipairs(Players:GetPlayers()) do local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart") if root and (flat(root.Position)-pos).Magnitude<12 then return false end end
	return true
end
local function spawnNPC()
	if #cars>=MAX_CARS then return end
	for _=1,25 do
		local e=edges[random:NextInteger(1,#edges)]
		if e.len<24 then continue end
		local a,b=startP(e),endP(e)
		local length=(b-a).Magnitude
		local startMargin=#e.from.links>=3 and 12 or 4
		local endMargin=#e.to.links>=3 and 28 or 4
		if length<startMargin+endMargin+2 then continue end
		local p=a+e.d*random:NextNumber(startMargin,length-endMargin)
		if not clearSpawn(p) then continue end
		local t=types[random:NextInteger(1,#types)]
		local c=createCar(t,p,yawFor(e.d),e.top+t.h/2+0.62,"NPC")
		c.edge=e c.target=endP(e) c.cruise=random:NextNumber(22,39) c.speed=c.cruise c.lastProgress=os.clock() wire(c) return
	end
end
-- Breakaway props: only explicitly recognized street furniture is movable.
local Debris = game:GetService("Debris")
local propDebris = Instance.new("Folder")
propDebris.Name = "FlyingStreetFurniture"
propDebris.Parent = folder
local breakableGroups = {Benches=true, LitterBins=true, Hydrants=true, Bollards=true, BikeRacks=true}
local function breakableRoot(hit)
	local root = expansion:FindFirstChild("StreetFurniture")
	local obj = hit
	while obj and obj ~= Workspace do
		if root and obj:IsA("Model") and obj.Parent and breakableGroups[obj.Parent.Name] and obj.Parent.Parent == root then
			return obj
		end
		if obj.Name == "TrashCan" and (obj:IsA("Folder") or obj:IsA("Model")) and obj.Parent == core then return obj end
		obj = obj.Parent
	end
	return nil
end
-- Audio-only impacts: separate from MoggHardImpact used by taxi missions.
local function collisionAudio(c, speed, kind)
	if not c.model.Parent or speed<5 then return end
	local now=os.clock()
	if now<(c.audioImpactReady or 0) then return end
	c.audioImpactReady=now+.65
	c.audioImpactSerial=(c.audioImpactSerial or 0)+1
	c.model:SetAttribute('MoggCollisionAudio',Vector3.new(c.audioImpactSerial,math.clamp(speed,5,80),kind))
end
local function knockFurniture(obj, c, delta)
	local parent = obj.Parent
	if not parent then return false end
	local backup = obj:Clone()
	if not backup then return false end
	local parts = {}
	for _,p in ipairs(obj:GetDescendants()) do if p:IsA("BasePart") then table.insert(parts,p) end end
	if #parts == 0 then backup:Destroy() return false end
	local main = obj:IsA("Model") and obj.PrimaryPart or parts[1]
	if not main then main = parts[1] end
	local originalPosition = main.Position
	-- Keep multipart props intact while they tumble; no change to the original generator.
	obj.Parent = propDebris
	for _,p in ipairs(parts) do
		if p ~= main then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = main weld.Part1 = p weld.Parent = main
			p.Massless = true
		end
	end
	for _,p in ipairs(parts) do p.Anchored = false end
	main.Massless = false
	pcall(function() main:SetNetworkOwner(nil) end)
	local d = delta.Unit
	local impact = math.clamp(math.abs(c.speed), 8, 56)
	collisionAudio(c,math.abs(c.speed),2)
	main.AssemblyLinearVelocity = d * (12 + impact * 0.8) + Vector3.new(0, 9 + impact * 0.22, 0)
	main.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-5,5),random:NextNumber(-3,3),random:NextNumber(-5,5))
	Debris:AddItem(obj, 12)
	-- Restore the intact prop once the impact site is clear of cars and players.
	task.delay(60, function()
		while parent:IsDescendantOf(Workspace) and propDebris.Parent do
			local clear = true
			for _,car in ipairs(cars) do
				if (car.p-flat(originalPosition)).Magnitude < 12 then clear=false break end
			end
			if clear then
				for _,player in ipairs(Players:GetPlayers()) do
					local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if hrp and (hrp.Position-originalPosition).Magnitude < 8 then clear=false break end
				end
			end
			if clear then backup.Parent=parent return end
			task.wait(5)
		end
		backup:Destroy()
	end)
	return true
end
-- Sweep repeatedly after removing a breakable obstacle, so a wall behind it
-- still stops the car. Flying debris is excluded from all vehicle sweeps.
local function blocked(c,delta,newYaw)
	if delta.Magnitude<0.001 then return false end
	-- Cache per-vehicle casts; rebuild the filter only when the driver changes.
	local char=c.driver and c.driver.Character
	if not c.castParams or c.castCharacter~=char then
		local params=RaycastParams.new()
		params.FilterType=Enum.RaycastFilterType.Exclude params.RespectCanCollide=true
		local ignore={c.model,propDebris}
		if char then table.insert(ignore,char) end
		params.FilterDescendantsInstances=ignore
		c.castParams=params c.castCharacter=char
	end
	local params=c.castParams
	local cf=CFrame.new(c.p.X,c.y+0.25,c.p.Z)*CFrame.Angles(0,newYaw,0)
	local size=Vector3.new(c.t.w*0.95,math.max(0.5,c.t.h),c.t.l*0.92)
	for _=1,16 do
		local hit=Workspace:Blockcast(cf,size,delta,params)
		if not hit then return false end
		local obj=breakableRoot(hit.Instance)
		if not obj or not knockFurniture(obj,c,delta) then
			local hitModel=hit.Instance:FindFirstAncestorOfClass('Model')
			while hitModel and not hitModel:GetAttribute('MoggVehicle') do hitModel=hitModel:FindFirstAncestorOfClass('Model') end
			collisionAudio(c,math.abs(c.speed),hitModel and 1 or 0)
			return true
		end
	end
	return true
end
-- These ground folders are static after the city generator completes.
local groundParams=RaycastParams.new()
groundParams.FilterType=Enum.RaycastFilterType.Include
local groundFilter={coreRoad,roads}
local expansionGround=expansion:FindFirstChild("Ground")
local coreGround=core:FindFirstChild("CityGround")
if expansionGround then table.insert(groundFilter,expansionGround) end
if coreGround then table.insert(groundFilter,coreGround) end
groundParams.FilterDescendantsInstances=groundFilter
local promenade=roads:FindFirstChild("WaterfrontPromenade")
local function ground(c,p)
	local params=groundParams
	local hit=Workspace:Raycast(Vector3.new(p.X,8,p.Z),Vector3.new(0,-15,0),params)
	if not hit then return nil end
	-- Do not drive onto the pedestrian promenade or outside the map.
	if promenade and hit.Instance:IsDescendantOf(promenade) then return nil end
	if hit.Instance:IsDescendantOf(roads) and hit.Instance.Material~=Enum.Material.Asphalt and hit.Instance.Material~=Enum.Material.SmoothPlastic then return nil end
	return hit.Position.Y+c.t.h/2+0.62
end
-- Oriented footprint check also catches initial overlaps which Blockcast misses.
local function vehicleOverlap(c,p,yaw,o)
 local a,b=direction(yaw),direction(o.yaw)
 local ar,br=right(a),right(b)
 local d=o.p-p
 for _,axis in ipairs({a,ar,b,br}) do
  local radius=math.abs(a:Dot(axis))*c.t.l/2+math.abs(ar:Dot(axis))*c.t.w/2
   +math.abs(b:Dot(axis))*o.t.l/2+math.abs(br:Dot(axis))*o.t.w/2
  if math.abs(d:Dot(axis))>=radius+.12 then return false end
 end
 return true
end
local function policeObstruction(c,p,yaw)
 for _,o in ipairs(cars) do
  if o~=c and o.policeTarget==c.driver and (o.p-p).Magnitude<18 and vehicleOverlap(c,p,yaw,o) then return true end
 end
 return false
end
-- A genuine two-sided containment stops the engine, but only while the cars
-- remain in position. No automatic arrest or permanent vehicle disable.
local function contained(c)
 local d=direction(c.yaw); local side=right(d)
 local front,rear=false,false
 for _,o in ipairs(cars) do
  if o.policeTarget==c.driver and math.abs(o.speed)<8 then
   local diff=o.p-c.p; local along=diff:Dot(d)
   local od=direction(o.yaw)
   local radius=math.abs(od:Dot(d))*o.t.l/2+math.abs(right(od):Dot(d))*o.t.w/2+c.t.l/2
   local width=math.abs(od:Dot(side))*o.t.l/2+math.abs(right(od):Dot(side))*o.t.w/2+c.t.w/2
   if math.abs(diff:Dot(side))<width+.4 and math.abs(along)<radius+5 and math.abs(along)>2 then
    if along>0 then front=true else rear=true end
   end
  end
 end
 return front and rear
end
-- Prevent the whole vehicle footprint from overhanging the outer land edge.
local function safeFootprint(c,p,yaw)
	local d=direction(yaw); local side=right(d)
	local rx=math.abs(d.X)*c.t.l/2+math.abs(side.X)*c.t.w/2+.5
	local rz=math.abs(d.Z)*c.t.l/2+math.abs(side.Z)*c.t.w/2+.5
	return math.abs(p.X)+rx<=379 and p.Z-rz>=-309 and p.Z+rz<=309
end
local function playerStep(c,dt)
	-- Anchored cars normally cannot fall; restore the last valid pose if displaced.
	if not safeFootprint(c,c.p,c.yaw) or c.y < -5 then
		local last=c.lastSafeAudioMapPose
		if last then c.p=last.p; c.y=last.y; c.yaw=last.yaw
		else c.p=Vector3.new(0,0,0); c.y=ground(c,c.p) or 3; c.yaw=0 end
		c.speed=0; c.throttle=0; c.steer=0; c.steerSmooth=0
		pose(c); c.model:SetAttribute('Speed',0); c.model:SetAttribute('MoggDriveSpeed',0)
		return
	end
	c.lastSafeAudioMapPose={p=c.p,y=c.y,yaw=c.yaw}
	if c.model:GetAttribute('MoggMissionFreeze') then
		c.speed=0; c.throttle=0; c.steer=0; c.brake=true; c.steerSmooth=0
		local target=c.model:GetAttribute('MoggMissionStopPosition')
		if typeof(target)=='Vector3' then
			local point=Vector3.new(target.X,c.p.Y,target.Z); local delta=point-c.p
			if delta.Magnitude>.2 and delta.Magnitude<=16 then local y=ground(c,point); if y and safeFootprint(c,point,c.yaw) and not blocked(c,delta,c.yaw) and not policeObstruction(c,point,c.yaw) then c.p=point; c.y=y; pose(c) end end
		end
		c.model:SetAttribute('Speed',0); return
	end
	if os.clock()-c.last>0.5 then c.throttle=0 c.steer=0 c.brake=true end
	local boxed=math.abs(c.speed)<5 and contained(c)
 if boxed then c.boxedSince=c.boxedSince or os.clock() else c.boxedSince=nil end
 local held=c.boxedSince~=nil and os.clock()-c.boxedSince>=1.5
 if c.model:GetAttribute("PoliceBoxed")~=held then c.model:SetAttribute("PoliceBoxed",held) end
 if held then c.speed=0 return end
 local target=c.throttle>=0 and c.throttle*c.t.max or c.throttle*12
	local rate=c.t.acc
	if c.throttle==0 then rate=12 end
	if c.speed*target<0 then rate=32 end
	if c.brake then target=0 rate=40 end
	c.speed=approach(c.speed,target,rate*dt)
	-- Quick, predictable response with less steering lag and no high-speed twitch.
	c.steerSmooth=approach(c.steerSmooth,c.steer,(c.steer==0 and 8 or 5)*dt)
	local v=math.abs(c.speed)
	local turnFactor=clamp(v/7,0,1)/(1+(v/32)^1.2)
	local yaw=c.yaw-c.steerSmooth*c.t.turn*turnFactor*dt*(c.speed>=0 and 1 or -1)
	local delta=direction(yaw)*c.speed*dt
	local p=c.p+delta local y=safeFootprint(c,p,yaw) and ground(c,p) or nil
	local policeHit=y and policeObstruction(c,p,yaw)
	if not y or policeHit or blocked(c,delta,yaw) then
		if policeHit then collisionAudio(c,math.abs(c.speed),1) end
		if math.abs(c.speed)>=18 and os.clock()>=(c.impactReady or 0) then
			c.impactReady=os.clock()+1.5
			c.model:SetAttribute('MoggHardImpact',(c.model:GetAttribute('MoggHardImpact') or 0)+1)
		end
		c.speed=0; return
	end
	c.p=p c.y=approach(c.y,y,8*dt) c.yaw=yaw pose(c)
end
-- Advance through short curve samples without dropping the remaining frame distance.
-- Junction admission: traffic lights + exclusive crossing reservations.
-- All NPC state remains server authoritative; player controls are untouched.
local reservations = {}
local function signalFor(n)
	local system=expansion:FindFirstChild("TrafficSystem")
	local signals=system and system:FindFirstChild("TrafficSignals")
	if not signals then return nil end
	for _,m in ipairs(signals:GetChildren()) do
		local x,z=m:GetAttribute("CenterX"),m:GetAttribute("CenterZ")
		if typeof(x)=="number" and typeof(z)=="number" and (n.p-Vector3.new(x,0,z)).Magnitude<1 then return m end
	end
	return nil
end
local function signalAllows(e)
	local signal=signalFor(e.to)
	if not signal then return true end
	local phase=signal:GetAttribute("CurrentPhase")
	if not phase then return false end
	return phase==(math.abs(e.d.Z)>math.abs(e.d.X) and "NS_GREEN" or "EW_GREEN")
end
local function stopDistance(c,e)
	local half=0
	for _,link in ipairs(e.to.links) do
		if math.abs(link.d:Dot(e.d))<0.7 then half=math.max(half,link.w/2) end
	end
	local cutback=inset(e,e.to)
	return math.min(math.max(cutback,half+c.t.l/2+3),math.max(cutback,e.len-inset(e,e.from)-1))
end
local function releaseReservation(c)
	if c.reservedNode and reservations[c.reservedNode]==c then reservations[c.reservedNode]=nil end
	c.reservedNode=nil c.exitEdge=nil c.exitStart=nil
end
local function reservationOwner(n)
	local owner=reservations[n]
	if owner and (not owner.model.Parent or owner.mode~="NPC" or owner.reservedNode~=n) then
		reservations[n]=nil owner=nil
	end
	return owner
end
local function exitFree(c,e)
	local start=startP(e)
	local exitLimit=math.min(24,(endP(e)-start).Magnitude+3)
	local lateralAxis=right(e.d)
	for _,other in ipairs(cars) do
		if other~=c then
			local diff=other.p-start
			local ahead=diff:Dot(e.d)
			local lateral=math.abs(diff:Dot(lateralAxis))
			if ahead>=-other.t.l/2 and ahead<exitLimit and lateral<(c.t.w+other.t.w)/2+0.7 then return false end
		end
	end
	return true
end
local function junctionClear(c,n)
	-- Players and parked cars can obstruct an intersection; never enter blindly.
	local radius=0
	for _,e in ipairs(n.links) do radius=math.max(radius,e.w/2) end
	for _,other in ipairs(cars) do
		if other~=c and other.mode~="NPC" then
			local d=other.p-n.p
			if math.abs(d.X)<radius+other.t.l/2 and math.abs(d.Z)<radius+other.t.l/2 then return false end
		end
	end
	return true
end
local function gate(c)
	-- Emergency vehicles never wait for signals, reservations or right of way.
	if c.policeTarget then return nil end
	if c.curve then return nil end
	local e=c.edge local n=e.to
	if #n.links<3 then return nil end
	if c.reservedNode==n then return nil end
	local stop=lanePoint(e,1-stopDistance(c,e)/e.len)
	local gap=(stop-c.p):Dot(e.d)
	-- Pick the turn once, so a stopped car does not change its intended exit.
	if gap<35 and not c.nextEdge then c.nextEdge=chooseNext(e,c) end
	if gap<=1.2 then
		if not c.waitSince then c.waitSince=os.clock() end
		local owner=reservationOwner(n)
		local allowed=not owner and signalAllows(e) and c.nextEdge and exitFree(c,c.nextEdge) and junctionClear(c,n)
		-- First waiting eligible vehicle wins at unsignalized junctions too.
		if allowed then
			for _,other in ipairs(cars) do
				if other~=c and other.mode=="NPC" and not other.curve and other.edge and other.edge.to==n and other.waitSince and other.nextEdge and other.waitSince<c.waitSince and signalAllows(other.edge) and exitFree(other,other.nextEdge) then allowed=false break end
			end
		end
		if allowed then
			releaseReservation(c)
			reservations[n]=c c.reservedNode=n c.exitEdge=c.nextEdge c.exitStart=startP(c.nextEdge)
			c.waitSince=nil
			return nil
		end
	end
	return math.max(0,gap)
end

-- Police lane decisions use the real road width, not fixed two-lane assumptions.
-- All distances are measured along the current road axis. Predict opposing traffic
-- before crossing the centerline; actual movement is still protected by Blockcast.
local function policeLaneOptions(e,c)
 local limit=math.max(0,e.w/2-c.t.w/2-0.8)
 local normal=clamp(laneOffset(e),-limit,limit)
 local result={normal,0,-normal,limit,-limit}
 return result,limit,normal
end
local function policeLaneGap(c,e,lane,at)
 local axis=right(e.d)
 local gap=72
 local start=at or c.p
 local startAlong=(start-e.from.p):Dot(e.d)
 for _,o in ipairs(cars) do
  if o~=c then
   local od=direction(o.yaw)
   local halfAlong=math.abs(od:Dot(e.d))*o.t.l/2+math.abs(right(od):Dot(e.d))*o.t.w/2
   local halfSide=math.abs(od:Dot(axis))*o.t.l/2+math.abs(right(od):Dot(axis))*o.t.w/2
   local diff=o.p-e.from.p
   local ahead=diff:Dot(e.d)-startAlong
   local side=diff:Dot(axis)-lane
   if math.abs(side)<halfSide+c.t.w/2+0.65 and ahead>-(halfAlong+c.t.l/2+1) and ahead<100 then
    local clear=ahead-halfAlong-c.t.l/2-1.6
    local opposing=math.max(0,-od:Dot(e.d)*o.speed)
    -- Earlier braking for a car approaching from the opposite direction.
    if opposing>2 then clear=clear-opposing*0.7 end
    gap=math.min(gap,math.max(0,clear))
   end
  end
 end
 return gap
end
local function policeChooseLane(c,e,at)
 local options,limit,normal=policeLaneOptions(e,c)
 local axis=right(e.d)
 local current=clamp(((at or c.p)-e.from.p):Dot(axis),-limit,limit)
 table.insert(options,current)
 local best,bestScore=current,-math.huge
 for _,lane in ipairs(options) do
  local gap=policeLaneGap(c,e,lane,at)
  -- Keep the normal lane when clear; otherwise use the lane with room to pass.
  -- Penalize wide lateral moves and crossing oncoming traffic, but not enough
  -- to make a stopped civilian queue an impassable obstacle.
  local score=math.min(gap,55)-math.abs(lane-current)*0.22-math.abs(lane-normal)*0.34
  if score>bestScore then best,bestScore=lane,score end
 end
 return best,limit
end
local function advanceTarget(c)
	if c.curve then
		c.curve.index+=1
		if c.curve.index>#c.curve.pts then
			c.edge=c.curve.next c.curve=nil c.target=endP(c.edge)
		else
			c.target=c.curve.pts[c.curve.index]
		end
	else
		local n=c.nextEdge or chooseNext(c.edge,c)
		c.nextEdge=nil c.waitSince=nil
		if not n then return false end
		if c.policeTarget then
			local lane=policeChooseLane(c,n,startP(n))
			local exit=startP(n)+right(n.d)*(lane-laneOffset(n))
			c.curve=connector(c.edge,n,c.p,exit)
			c.policeLane=lane c.policeLaneUntil=0
		else
			c.curve=connector(c.edge,n)
		end
		c.curve.index=2 c.target=c.curve.pts[2]
	end
	return true
end
local function policeStraightStep(c,dt)
 local e=c.edge
 local axis=right(e.d)
 local current=(c.p-e.from.p):Dot(axis)
 local remain=math.max(0,(endP(e)-c.p):Dot(e.d))
 if remain<0.035 then advanceTarget(c) return end
 local now=os.clock()
 if not c.policeLane or now>=(c.policeLaneUntil or 0) then
  c.policeLane=policeChooseLane(c,e)
  c.policeLaneUntil=now+0.24
 end
 local _,limit=policeLaneOptions(e,c)
 local lane=clamp(c.policeLane,-limit,limit)
 local shift=clamp(lane-current,-13*dt,13*dt)
 local sideGap=policeLaneGap(c,e,lane)
 local currentGap=policeLaneGap(c,e,current)
 local movingSide=math.abs(lane-current)>0.55
 -- Do not accelerate through a blocker while still partly in its lane.
 local gap=movingSide and math.min(sideGap,currentGap+2) or sideGap
 local speed=math.min(c.cruise,math.sqrt(2*56*gap))
 if movingSide then speed=math.min(speed,36) end
 if #e.to.links>=3 and remain<24 then speed=math.min(speed,28+remain*.8) end
 -- Once the pursued player is directly ahead, follow instead of passing them.
 if c.chasePos and not c.intercepting then
  local diff=c.chasePos-c.p
  local ahead=diff:Dot(e.d)
  if ahead>0 and ahead<22 and math.abs(diff:Dot(axis))<e.w/2 then
   speed=math.min(speed,math.max(0,(ahead-9)*3))
  end
 end
 c.speed=approach(c.speed,speed,(speed<c.speed and 82 or 34)*dt)
 local forward=math.min(remain,c.speed*dt,math.max(0,gap))
 local delta=e.d*forward+axis*shift
 local function attempt(move)
  if move.Magnitude<0.001 then return false end
  local nextPos=c.p+move
  if math.abs((nextPos-e.from.p):Dot(axis))>limit+0.08 then return false end
  -- Keep facing mostly along the road, even when sliding sideways to free a jam.
  local aim=unit(e.d+axis*clamp(move:Dot(axis)/math.max(forward,0.8),-0.7,0.7))
  local yaw=c.yaw+angleDelta(c.yaw,yawFor(aim))*(1-math.exp(-11*dt))
  if blocked(c,move,yaw) then return false end
  c.p=nextPos c.yaw=yaw c.lastProgress=now pose(c)
  return true
 end
 if not attempt(delta) then
  -- At bumper-to-bumper queues, first make room laterally, then accelerate.
  if not attempt(axis*shift) then c.speed=0 c.policeLaneUntil=0 end
 end
 if (endP(e)-c.p):Dot(e.d)<0.035 then advanceTarget(c) end
end
-- Assign the oldest cruiser the front interception, second the rear, further
-- units cover adjacent lanes. The route graph remains the long-range planner.
local function interceptPlan(c,target,now)
 local role=1
 for _,o in ipairs(cars) do
  if o==c then break end
  if o.policeTarget==c.policeTarget then role=role+1 end
 end
 local heading=direction(target.yaw)
 local forward=target.speed < -4 and -heading or heading
 local chosen,score=nil,math.huge
 for _,e in ipairs(edges) do
  if e.d:Dot(forward)>.55 then
   local along=clamp((target.p-e.from.p):Dot(e.d),0,e.len)
   local lateral=(target.p-e.from.p-e.d*along).Magnitude
   local cost=lateral+8*(1-e.d:Dot(forward))
   if cost<score then chosen,score=e,cost end
  end
 end
 if not chosen or score>chosen.w/2+7 then return nil end
 local axis=right(chosen.d)
 local lane=(target.p-chosen.from.p):Dot(axis)
 local limit=math.max(0,chosen.w/2-c.t.l/2-1)
 local rear=role==2
 local lead=rear and -(target.t.l/2+c.t.l/2+2) or (target.t.l/2+c.t.w/2+4+math.abs(target.speed)*.75)
 if role>=3 then lead=lead+5+(role-3)*6; lane=lane+(role==3 and -8 or 8) end
 local along=clamp((target.p-chosen.from.p):Dot(chosen.d)+lead,2,chosen.len-2)
 local goal=chosen.from.p+chosen.d*along+axis*clamp(lane,-limit,limit)
 return goal,chosen,role,rear and yawFor(chosen.d) or yawFor(axis)
end
local function tacticalStep(c,target,dt,now)
 if now>=(c.planAt or 0) then
  c.planAt=now+.25
  c.blockGoal,c.blockEdge,c.blockRole,c.blockYaw=interceptPlan(c,target,now)
 end
 local goal,e=c.blockGoal,c.blockEdge
 if not goal or not e then return false end
 c.chasePos=goal
 local along=(c.p-e.from.p):Dot(e.d)
 local lateral=math.abs((c.p-e.from.p):Dot(right(e.d)))
 if lateral>e.w/2+1 or along< -3 or along>e.len+3 or (goal-c.p).Magnitude>42 then return false end
 -- Local approach bypasses the lane-following route only on the same road.
 local diff=goal-c.p; local distance=diff.Magnitude
 local targetDiff=target.p-c.p
 -- Hold an established barrier until the player turns away or gets past it.
 if c.blockHolding then
  local ahead=(c.p-target.p):Dot(direction(target.yaw))
  if targetDiff.Magnitude<36 and ((c.blockRole==2 and ahead< -3) or (c.blockRole~=2 and ahead>3)) then
   c.speed=0; c.lastProgress=now; return true
  end
  c.blockHolding=false
 end
 local desired=distance>2 and yawFor(unit(diff)) or c.blockYaw
 local yaw=c.yaw+clamp(angleDelta(c.yaw,desired),-3.5*dt,3.5*dt)
 local speed=math.min(c.cruise,math.sqrt(2*40*distance))
 c.speed=approach(c.speed,speed,40*dt)
 local move=distance>.08 and unit(diff)*math.min(distance,c.speed*dt) or Vector3.zero
 local nextPos=c.p+move
 local y=ground(c,nextPos)
 if not y then return false end
 for _,o in ipairs(cars) do
  if o~=c and (o.p-nextPos).Magnitude<18 and vehicleOverlap(c,nextPos,yaw,o) then
			collisionAudio(c,math.abs(c.speed),1)
   c.speed=0; return false
  end
 end
 if blocked(c,move,yaw) then c.speed=0; return false end
 c.p=nextPos; c.y=y; c.yaw=yaw; c.lastProgress=now; pose(c)
 -- Re-anchor graph state so leaving the tactical mode cannot resume a stale curve.
 c.edge=e; c.curve=nil; c.nextEdge=nil; c.target=endP(e); c.policeLaneUntil=0
 if distance<.8 and math.abs(angleDelta(yaw,c.blockYaw))<.2 then
  c.blockHolding=true; c.speed=0
 end
 return true
end
local function npcStep(c,dt)
 if c.policeTarget and not c.curve then policeStraightStep(c,dt) return end
	if c.reservedNode and not c.curve and c.edge==c.exitEdge and (c.p-c.exitStart):Dot(c.edge.d)>=math.min(c.t.l/2+2, math.max(0,(endP(c.edge)-c.exitStart).Magnitude-1)) then
		releaseReservation(c)
	end
	-- Never calculate a heading from a zero-length displacement.
	for _=1,32 do
		if (c.target-c.p).Magnitude>0.0001 then break end
		if not c.curve and c.edge.to.links and #c.edge.to.links>=3 and gate(c)~=nil then c.speed=0 return end
		if not advanceTarget(c) then return end
		if c.policeTarget and not c.curve then return end
	end
	local offset=c.target-c.p
	if offset.Magnitude<=0.0001 then return end
	local dir=offset.Unit
	local speed=c.cruise
	local stopGap=gate(c)
	if stopGap then speed=math.min(speed,math.sqrt(2*24*stopGap)) end
	if c.curve then
		local severity=clamp((c.curve.turn-math.rad(15))/math.rad(165),0,1)
		speed=math.min(speed,c.cruise*(1-0.42*severity))
	end
	-- Follow the lane, but retain collision protection at intersections.
	local lateralAxis=right(dir)
	for _,other in ipairs(cars) do
		if other~=c then
			local diff=other.p-c.p local ahead=diff:Dot(dir) local lateral=math.abs(diff:Dot(lateralAxis))
			if ahead>0 and ahead<(c.policeTarget and 16 or 27) and lateral<4.2 then
				local gap=ahead-(c.t.l+other.t.l)/2-2.5
				speed=math.min(speed,math.sqrt(2*18*math.max(0,gap)),math.max(0,gap*2))
			end
		end
	end
	c.speed=approach(c.speed,speed,(speed<c.speed and 65 or 20)*dt)
	local remaining=c.speed*dt
	if stopGap then remaining=math.min(remaining,stopGap) end
	if stopGap and stopGap<0.05 then c.speed=0 end
	local moved=false
	for _=1,64 do
		if remaining<=0.0001 then break end
		local diff=c.target-c.p
		local distance=diff.Magnitude
		if distance<=0.0001 then
			if not c.curve and #c.edge.to.links>=3 and gate(c)~=nil then c.speed=0 break end
			if not advanceTarget(c) then break end
			if c.policeTarget and not c.curve then break end
			continue
		end
		local tangent=diff/distance
		local amount=math.min(distance,remaining)
		local delta=tangent*amount
		local desired=yawFor(tangent)
		-- Shortest angular path, bounded by actual travelled distance/time.
		local elapsed=amount/math.max(c.speed,0.001)
		local yaw=c.yaw+angleDelta(c.yaw,desired)*(1-math.exp(-14*elapsed))
		if blocked(c,delta,yaw) then c.speed=0 break end
		c.p+=delta c.yaw=yaw remaining-=amount moved=true
		if amount>=distance-0.0001 then
			c.p=c.target
			if not c.curve and #c.edge.to.links>=3 and gate(c)~=nil then c.speed=0 break end
			if not advanceTarget(c) then break end
			if c.policeTarget and not c.curve then break end
		end
	end
	if moved then c.lastProgress=os.clock() pose(c) end
end
local function remove(i,c)
	releaseReservation(c)
	c.model:Destroy() table.remove(cars,i)
end
-- Server-only garage and police integration. No new RemoteEvents and no client authority.
local function destroyVehicle(i,c)
 if c.destroying then return end
 c.destroying=true
 local at=c.body.Position
 c.model:SetAttribute("MoggVehicleHealth",0)
 c.prompt.Enabled=false
 local p=c.driver
 if p then safeExit(c,p,true) end
 -- A purely visual blast: no blast force, joint damage or driver damage.
 remove(i,c)
 local blast=Instance.new("Explosion")
 blast.Position=at blast.BlastRadius=8 blast.BlastPressure=0 blast.DestroyJointRadiusPercent=0
 blast.ExplosionType=Enum.ExplosionType.NoCraters blast.Parent=Workspace
 Debris:AddItem(blast,2)
end
local function replaceBridge(class,name)
	local old=SS:FindFirstChild(name) if old then old:Destroy() end
	local obj=Instance.new(class) obj.Name=name obj.Parent=SS return obj
end
local garage=replaceBridge("BindableFunction","MoggGarageSpawn")
local function freeParking(pos,y,t,yaw)
	if not clearSpawn(pos) then return false end
	local params=OverlapParams.new() params.FilterType=Enum.RaycastFilterType.Exclude params.RespectCanCollide=true
	local hits=Workspace:GetPartBoundsInBox(CFrame.new(pos.X,y+0.65,pos.Z)*CFrame.Angles(0,yaw,0),Vector3.new(t.w+1,t.h+t.ch+0.4,t.l+1),params)
	return #hits==0
end
garage.OnInvoke=function(p,id,tuning)
	if typeof(p)~="Instance" or not p:IsA("Player") or p.Parent~=Players then return nil end
	local char=p.Character local r=char and char:FindFirstChild("HumanoidRootPart")
	if not r or drivers[p] then return nil end
	local t for _,candidate in ipairs(types) do if candidate.name==id then t=candidate break end end
	if not t then return nil end
	t=table.clone(t); tuning=type(tuning)=='table' and tuning or {}
	t.armor=tuning.Armor==true
	if tuning.Engine then t.max=t.max*1.22; t.acc=t.acc*1.25 end
	if tuning.Handling then t.turn=t.turn*1.22 end
	local previous,previousIndex
	for i,c in ipairs(cars) do if c.model:GetAttribute("MoggGarageOwner")==p.UserId then
		if c.driver or c.seat.Occupant then return nil end
		previous=c previousIndex=i break
	end end
	if #cars>=MAX_CARS and not previous then return nil end
	local choices={}
	for _,e in ipairs(edges) do
		if e.w>=30 and e.len>=40 then
			local a,b=startP(e),endP(e) local length=(b-a).Magnitude
			for d=10,length-10,10 do
				local middle=e.from.p+e.d*(inset(e,e.from)+d)
				local pos=middle+right(e.d)*(e.w/2-t.w/2-0.8)
				local distance=(pos-flat(r.Position)).Magnitude
				if distance>=17 and distance<=105 then choices[#choices+1]={p=pos,e=e,d=distance} end
			end
		end
	end
	table.sort(choices,function(a,b) return a.d<b.d end)
	for _,v in ipairs(choices) do
		local y=v.e.top+t.h/2+0.62 local yaw=yawFor(v.e.d)
		if freeParking(v.p,y,t,yaw) then
			if previous then remove(previousIndex,previous) end
			local c=createCar(t,v.p,yaw,y,"Parked") c.model:SetAttribute("MoggGarageOwner",p.UserId)
			if tuning.Pulse or tuning.Laser then
				local weapon=tuning.Pulse and "Pulse" or "Laser"
				c.model:SetAttribute("MoggTurret",weapon)
				local mount=part(c.model,"AuraTurret",Vector3.new(1.4,.65,1.7),Vector3.zero,Color3.fromRGB(45,50,59),Enum.Material.Metal)
				mount.CFrame=c.body.CFrame*CFrame.new(0,t.h/2+t.ch+.36,0)
				local emitter=part(c.model,"AuraEmitter",Vector3.new(.4,.4,1.1),Vector3.zero,weapon=="Pulse" and Color3.fromRGB(255,153,70) or Color3.fromRGB(70,220,255),Enum.Material.Neon)
				emitter.CFrame=mount.CFrame*CFrame.new(0,.15,-.9)
			end
			if tuning.Armor then for _,side in ipairs({-1,1}) do
				local plate=part(c.model,"ArmorPlate",Vector3.new(.14,t.h*.7,t.l*.8),Vector3.zero,Color3.fromRGB(63,68,77),Enum.Material.Metal)
				plate.CFrame=c.body.CFrame*CFrame.new(side*(t.w/2+.07),0,0)
			end end
			wire(c)
			return c.body.Position
		end
	end
	return nil
end
local policeBridge=replaceBridge("BindableEvent","MoggPoliceTraffic")
policeBridge.Event:Connect(function(action,p,levelOrModel)
	if typeof(p)~="Instance" or not p:IsA("Player") then return end
	if action=="Clear" or action=="Defeat" then
		for i=#cars,1,-1 do local c=cars[i] if c.policeTarget==p and (action=="Clear" or c.model==levelOrModel) then if action=="Defeat" then destroyVehicle(i,c) else remove(i,c) end end end
		return
	end
	if action=="Trim" then
		local level=math.clamp(math.floor(tonumber(levelOrModel) or 1),1,5)
		local driver=drivers[p]; local driving=driver and driver.seat.Occupant and driver.seat.Occupant.Parent==p.Character
		local cap=driving and ({2,3,3,4,4})[level] or ({0,1,1,2,2})[level]
		local owned=0
		for _,c in ipairs(cars) do if c.policeTarget==p then owned+=1 end end
		for i=#cars,1,-1 do local c=cars[i]; if c.policeTarget==p then
			local variant=c.model:GetAttribute("MoggPoliceVariant")
			if owned>cap or (variant=="ARMORED" and level<4) or (variant=="INTERCEPTOR" and level<2) then remove(i,c); owned-=1 end
		end end
		return
	end
	if action~="Spawn" or p.Parent~=Players then return end
	local level=math.clamp(math.floor(tonumber(levelOrModel) or 1),1,5)
	local driver=drivers[p]
	local driving=driver~=nil and driver.seat.Occupant~=nil and driver.seat.Occupant.Parent==p.Character
	local targetCount=driving and ({2,3,3,4,4})[level] or ({0,1,1,2,2})[level]
	local total,own=0,0
	for _,c in ipairs(cars) do if c.policeTarget then total+=1 if c.policeTarget==p then own+=1 end end end
	if total>=8 or own>=targetCount then return end
	local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart") if not r then return end
	local station=policeIntel(p,"Station")
	local intel=policeIntel(p,"Position")
	if typeof(intel)~="Vector3" then return end
	local target=typeof(station)=="Vector3" and flat(station) or Vector3.zero
	-- District cruisers answer far-away calls and replace missing search cars
	-- around the last report, not around the actual hidden player.
	if (target-flat(intel)).Magnitude>110 or own>0 or policeIntel(p,"Phase")=="search" then target=flat(intel) end
	-- Reserve a slot at the existing total budget, only by recycling a distant
	-- unoccupied civilian NPC (never a parked, police, or owned garage car).
	local recycleIndex
	if #cars>=MAX_CARS then
		local best=DESPAWN_DISTANCE
		for i,c in ipairs(cars) do
			if c.mode=="NPC" and not c.policeTarget and not c.driver and not c.seat.Occupant then
				local nearest=math.huge
				for _,other in ipairs(Players:GetPlayers()) do
					local root=other.Character and other.Character:FindFirstChild("HumanoidRootPart")
					if root then nearest=math.min(nearest,(flat(root.Position)-c.p).Magnitude) end
				end
				if nearest>best then best=nearest recycleIndex=i end
			end
		end
		if not recycleIndex then return end
	end
 local candidates={}
 for _=1,64 do
  local e=edges[random:NextInteger(1,#edges)]
  local a,b=startP(e),endP(e); local len=(b-a).Magnitude
  local startMargin=#e.from.links>=3 and 12 or 7
  local endMargin=#e.to.links>=3 and 28 or 7
  if len>=startMargin+endMargin+2 then
   local pos=a+e.d*random:NextNumber(startMargin,len-endMargin)
   local delta=pos-target; local d=delta.Magnitude
   if d>=45 and d<=135 and (pos-flat(r.Position)).Magnitude>=40 and clearSpawn(pos) then
    candidates[#candidates+1]={e=e,pos=pos,score=math.abs(d-75)}
   end
  end
 end
 table.sort(candidates,function(a,b) return a.score<b.score end)
 for _,candidate in ipairs(candidates) do
  local e=candidate.e
		local a,b=startP(e),endP(e) local len=(b-a).Magnitude
		local startMargin=#e.from.links>=3 and 12 or 7
		local endMargin=#e.to.links>=3 and 28 or 7
		if len>=startMargin+endMargin+2 then
			local pos=candidate.pos
			local d=(pos-target).Magnitude
			if d>=45 and d<=135 and (pos-flat(r.Position)).Magnitude>=40 and clearSpawn(pos) then
				local variant=level>=4 and random:NextInteger(1,3) or level>=2 and random:NextInteger(1,2) or 1
				local t=types[variant==1 and 1 or variant==2 and 2 or 3]
				local unitName=variant==1 and "PATROL" or variant==2 and "INTERCEPTOR" or "ARMORED"
				local policeHP=(variant==1 and 130 or variant==2 and 105 or 220)+level*18
				local speedFactor=variant==2 and 1.13 or variant==3 and .82 or 1
				if recycleIndex then remove(recycleIndex,cars[recycleIndex]) end
				local c=createCar(t,pos,yawFor(e.d),e.top+t.h/2+0.62,"NPC",variant==3 and Color3.fromRGB(42,44,49) or variant==2 and Color3.fromRGB(26,65,112) or Color3.fromRGB(28,45,73))
				c.policeTarget=p c.edge=e c.target=endP(e) c.cruise=driving and (58+level*2.4) or (42+level*2) c.speed=c.cruise*0.65 c.lastProgress=os.clock()
				c.model.Name="MoggPoliceCruiser" c.model:SetAttribute("MoggPoliceVariant",unitName) c.model:SetAttribute("MoggPoliceSpeedFactor",speedFactor) c.model:SetAttribute("MoggPoliceTarget",p.UserId) c.model:SetAttribute("MoggPoliceLevel",level) c.model:SetAttribute("MoggPoliceHealth",policeHP) c.model:SetAttribute("MoggVehicleMaxHealth",policeHP) c.model:SetAttribute("MoggVehicleHealth",policeHP)
				c.prompt.Enabled=false
				local label=Instance.new("BillboardGui") label.Name="MoggPoliceVehicleHUD" label.Size=UDim2.fromOffset(160,34) label.StudsOffsetWorldSpace=Vector3.new(0,4.4,0) label.MaxDistance=70 label.Parent=c.body
				local text=Instance.new("TextLabel") text.BackgroundTransparency=1 text.Size=UDim2.fromScale(1,1) text.Font=Enum.Font.GothamBold text.TextScaled=true text.TextColor3=Color3.fromRGB(247,142,107) text.TextStrokeTransparency=.25 text.Parent=label
				local function healthLabel() text.Text=unitName.."  "..math.ceil(c.model:GetAttribute("MoggPoliceHealth") or 0) end
				healthLabel() c.model:GetAttributeChangedSignal("MoggPoliceHealth"):Connect(healthLabel)
				local bar=Instance.new("Part") bar.Name="RecruiterLightbar" bar.Size=Vector3.new(2.6,.24,.45) bar.Anchored=true bar.CanCollide=false bar.CanTouch=false bar.CanQuery=false bar.CastShadow=false bar.Material=Enum.Material.Neon bar.Color=Color3.fromRGB(102,164,255)
				bar.CFrame=c.body.CFrame*CFrame.new(0,t.h/2+t.ch+.20,0) bar.Parent=c.model
				return
			end
		end
	end
end)
local function updateNPCLights()
	local night=Lighting.ClockTime>=18 or Lighting.ClockTime<6
	for _,c in ipairs(cars) do if c.mode~="Player" then for _,lamp in ipairs(c.lamps) do lamp.Enabled=night end end end
end
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(updateNPCLights)
local function playerNear(c,radius)
	for _,p in ipairs(Players:GetPlayers()) do
		local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and (flat(root.Position)-c.p).Magnitude<radius then return true end
	end
	return false
end
local accumulator,spawnTimer,attributeTimer=0,0,0
RunService.Heartbeat:Connect(function(dt)
	accumulator=math.min(accumulator+dt,0.15)
	if accumulator<1/30 then return end
	local step=accumulator accumulator=0 spawnTimer+=step attributeTimer+=step
	local npc=0
	local now=os.clock()
	for i=#cars,1,-1 do
		local c=cars[i]
		if not c.model.Parent then if c.driver then leave(c) end table.remove(cars,i) continue end
		if (c.model:GetAttribute("MoggVehicleHealth") or 1)<=0 then destroyVehicle(i,c) continue end
  if c.mode=="Player" or c.driver or c.seat.Occupant then
			if c.driver and c.seat.Occupant then playerStep(c,step) end
		elseif c.mode=="NPC" then
			if c.policeTarget then
				local r=c.policeTarget.Character and c.policeTarget.Character:FindFirstChild("HumanoidRootPart")
				local intel=policeIntel(c.policeTarget,"Position")
				if c.policeTarget.Parent~=Players or not r or typeof(intel)~="Vector3" then remove(i,c) continue end
				local pursued=drivers[c.policeTarget]
				local driving=pursued and pursued.seat.Occupant and pursued.seat.Occupant.Parent==c.policeTarget.Character
				local sight=c.model:GetAttribute("MoggPoliceSight")==true
				local phase=policeIntel(c.policeTarget,"Phase")
				local level=c.model:GetAttribute("MoggPoliceLevel") or 1
				c.chasePos=flat(intel)
				if phase=="search" and not sight then
					local angle=(math.floor(now/16)+(c.born or 0))*2.4
					local radius=65+level*10
					c.chasePos=c.chasePos+Vector3.new(math.cos(angle)*radius,0,math.sin(angle)*radius)
				end
				c.cruise=(phase=="search" and 30 or driving and (58+level*2.4) or (42+level*2))*(c.model:GetAttribute("MoggPoliceSpeedFactor") or 1)
                c.intercepting=not not (driving and sight)
                if not c.intercepting then c.blockHolding=false; c.blockGoal=nil; c.planAt=0 end
                if c.intercepting then
                 c.tacticalMoved=tacticalStep(c,pursued,step,now)
                else c.tacticalMoved=false end
				-- A completely boxed-in cruiser can be replaced by the existing
				-- gameplay reinforcement system; no teleporting through obstacles.
				if now-c.lastProgress>9 and (c.chasePos-c.p).Magnitude>30 then remove(i,c) continue end
			end
			if (now-c.born>NPC_LIFETIME or (not c.waitSince and not c.reservedNode and now-c.lastProgress>25)) and not playerNear(c,DESPAWN_DISTANCE) then
				remove(i,c) continue
			end
			npc+=1 if not c.tacticalMoved then npcStep(c,step) end
		elseif not c.permanent and now-c.idle>PARKED_LIFETIME and not playerNear(c,DESPAWN_DISTANCE) then
			remove(i,c) continue
		end
		if attributeTimer>=0.15 then
			c.model:SetAttribute('MoggDriveSpeed',c.speed)
			local displayedSpeed=math.floor(math.abs(c.speed)+0.5)
			if c.lastDisplayedSpeed~=displayedSpeed then
				c.lastDisplayedSpeed=displayedSpeed c.model:SetAttribute("Speed",displayedSpeed)
			end
			-- Reduce overlapping beams in queues without changing vehicle movement.
			local brightness, range = 1.6, 36
			if c.mode == "NPC" and math.abs(c.speed) < 3 then
				brightness, range = 0.35, 18
			elseif c.mode == "Parked" then
				brightness, range = 0.15, 12
			end
			for _, lamp in ipairs(c.lamps) do
				if lamp.Brightness ~= brightness then lamp.Brightness = brightness end
				if lamp.Range ~= range then lamp.Range = range end
			end
		end
	end
	if attributeTimer>=0.15 then attributeTimer=0 end
	if spawnTimer>=0.65 then spawnTimer=0 if npc<MAX_NPC then spawnNPC() end end
end)
print(string.format("[MOGG Traffic 7.8] %d road segments, %d nodes, %d directed edges",#segments,#nodes,#edges))

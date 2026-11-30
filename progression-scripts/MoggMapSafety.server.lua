-- MOGG CITY 2.6.4 | Server-authoritative map edge safety
local W=game:GetService("Workspace")
local Players=game:GetService("Players")
local map=W:WaitForChild("Map")
local city=map:WaitForChild("GeneratedCity")
local exp=map:WaitForChild("ExpandedCity")
local ground=exp:WaitForChild("Ground")
local old=map:FindFirstChild("MoggMapSafety"); if old then old:Destroy() end
local folder=Instance.new("Folder"); folder.Name="MoggMapSafety"; folder.Parent=map
local function part(parent,name,size,position,visible)
 local q=Instance.new("Part"); q.Name=name; q.Size=size; q.Position=position
 q.Anchored=true; q.CanCollide=true; q.CanTouch=false; q.CanQuery=true
 q.Transparency=visible and 0 or 1; q.CastShadow=false
 q.Material=Enum.Material.Grass; q.Color=Color3.fromRGB(54,83,58); q.Parent=parent; return q
end
-- Extend the short central southern tile to the same edge as its neighbors.
local seam=ground:FindFirstChild("MoggSouthGroundRepair")
if not seam then part(ground,"MoggSouthGroundRepair",Vector3.new(320,2,10),Vector3.new(0,-1,305),true) end
-- Land plus the existing harbor water. Do not block the promenade or pier.
part(folder,"WestEdge",Vector3.new(2,180,732),Vector3.new(-381,70,-55),false)
part(folder,"EastEdge",Vector3.new(2,180,732),Vector3.new(381,70,-55),false)
part(folder,"SouthEdge",Vector3.new(762,180,2),Vector3.new(0,70,311),false)
part(folder,"HarborEdge",Vector3.new(762,180,2),Vector3.new(0,70,-421),false)
-- Rescue before FallenPartsDestroyHeight can kill a falling character.
local last={}
local function within(v,margin)
 return math.abs(v.X)<=380-margin and v.Z>=-420+margin and v.Z<=310-margin
end
local function spawnCF()
 local spawn=city:FindFirstChild("MoggCitySpawn")
 return spawn and spawn:IsA("BasePart") and CFrame.new(spawn.Position+Vector3.new(0,4,0)) or CFrame.new(0,6,31)
end
Players.PlayerRemoving:Connect(function(p) last[p]=nil end)
while folder.Parent do
 for _,p in ipairs(Players:GetPlayers()) do
  local ch=p.Character; local h=ch and ch:FindFirstChildOfClass("Humanoid"); local root=ch and ch:FindFirstChild("HumanoidRootPart")
  if root and h and h.Health>0 then
   local saved=last[p]
   if saved and saved.char~=ch then last[p]=nil; saved=nil end
   local seat=h.SeatPart
   local car=seat and seat.Parent
   local inVehicle=car and car:GetAttribute("MoggVehicle")==true and seat.Occupant==h
   local pos=root.Position
   if pos.Y < -12 or not within(pos,-3) then
    -- TrafficController restores valid driven cars; only detach if character is already outside.
    if inVehicle then
     h.Sit=false
     local weld=seat:FindFirstChild("SeatWeld"); if weld and weld:IsA("Weld") then weld:Destroy() end
    end
    ch:PivotTo(saved and saved.cf or spawnCF())
    root.AssemblyLinearVelocity=Vector3.zero; root.AssemblyAngularVelocity=Vector3.zero
   elseif not inVehicle and not root.Anchored and h.FloorMaterial~=Enum.Material.Air and pos.Y>0 and within(pos,5) then
    local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances={ch}; params.RespectCanCollide=true
    local hit=W:Raycast(pos,Vector3.new(0,-9,0),params)
    if hit and hit.Instance:IsA("BasePart") and hit.Instance.Anchored and hit.Instance:IsDescendantOf(map) and not hit.Instance:IsDescendantOf(folder) then
     last[p]={char=ch,cf=root.CFrame+Vector3.new(0,.5,0)}
    end
   end
  end
 end
 task.wait(.15)
end

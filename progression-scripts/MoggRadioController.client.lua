-- MOGG CITY 2.6.1 | Local music zones and vehicle-only radio
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local SS=game:GetService("SoundService")
local UIS=game:GetService("UserInputService")
local W=game:GetService("Workspace")
local p=Players.LocalPlayer
local stations={
 {"CLASSIC 94.7",{{"9044507385","Jump Up (full mix)"},{"9046546370","Give You All My Love"},{"9038910922","No More Mr. Nice Guy B"}}},
 {"MOGG FM",{{"136932193331774","ROBLOX PHONK"},{"135822443550596","MOG PHONK"},{"127197456574619","Main Character"}}},
 {"AURA FM",{{"9044970699","Earthquake"},{"9043919482","Stunt C"},{"1843775186","I'm on Fire"}}},
 {"NIGHT DRIVE",{{"1837116189","Monster (BED)"},{"1837115972","Little Black Bags"},{"9039753301","Clair De Lune"}}},
 {"FRAME FM",{{"1843460528","Pandemonium"},{"1847767875","Analog Zombies A"},{"9044011001","Drop The Bass A"}}},
 {"CHILL CITY",{{"9043887091","Lo-fi Chill A"},{"9043888025","Papers A"},{"136022184339660","Time"}}},
 {"PURSUIT",{{"9038253818","Post Digital Era"},{"9038253134","Cyborg Metal Flesh"},{"9046453499","The Rising"}}},
 {"GYM / FIGHT CLUB",{{"9046453525","Wolves"},{"9044011001","Drop The Bass A"}}},
 {"FASHION / BARBER",{{"1835983198","Models On Runway"},{"1837241054","Fashion House"},{"1837384616","So Many Memories"}}},
 {"CLINIC / BANK / HOTEL",{{"1845341094","Chill Jazz"},{"9043887091","Lo-fi Chill A"}}},
 {"AUTO / PAWN",{{"9043919482","Stunt C"},{"9046546370","Give You All My Love"}}},
 {"MALL / MARINA",{{"9047436030","Ipanema House Beach"},{"9039753301","Clair De Lune"}}},
 {"OFFICE / TOWER",{{"9043888025","Papers A"},{"1837115972","Little Black Bags"}}}
}
local shopMusic={Gym=8,Fight=8,Barber=9,Clinic=10,Bank=10,Hotel=10,Auto=11,Pawn=11,Mall=12,Marina=12,Insurance=13,Tower=13}
local rng=Random.new()
local cursors={}
local bad={}
for i=1,#stations do cursors[i]={index=0,position=0,bag={}} end
local function choose(i)
 local c=cursors[i]
 if #c.bag==0 then
  for j,entry in ipairs(stations[i][2]) do if not bad[entry[1]] then table.insert(c.bag,j) end end
  for j=#c.bag,2,-1 do local k=rng:NextInteger(1,j); c.bag[j],c.bag[k]=c.bag[k],c.bag[j] end
  if #c.bag>1 and c.bag[#c.bag]==c.index then c.bag[1],c.bag[#c.bag]=c.bag[#c.bag],c.bag[1] end
 end
 while #c.bag>0 do
  local j=table.remove(c.bag)
  if not bad[stations[i][2][j][1]] then c.index=j; c.position=0; return true end
 end
 c.index=0; c.position=0; return false
end
local pg=p:WaitForChild("PlayerGui")
for _,name in ipairs({"MoggRadioPlayback","MoggMusic"}) do local old=SS:FindFirstChild(name); if old then old:Destroy() end end
local oldGui=pg:FindFirstChild("MoggRadioHUD"); if oldGui then oldGui:Destroy() end
local group=Instance.new("SoundGroup"); group.Name="MoggMusic"; group.Volume=.30; group.Parent=SS
local sound=Instance.new("Sound"); sound.Name="MoggRadioPlayback"; sound.SoundGroup=group; sound.Volume=0; sound.Parent=SS
local gui=Instance.new("ScreenGui"); gui.Name="MoggRadioHUD"; gui.ResetOnSpawn=false; gui.DisplayOrder=21; gui.Parent=pg
local panel=Instance.new("Frame"); panel.AnchorPoint=Vector2.new(1,.5); panel.Position=UDim2.new(1,-12,.5,0); panel.Size=UDim2.fromOffset(210,108); panel.BackgroundColor3=Color3.fromRGB(21,27,32); panel.Visible=false; panel.Parent=gui
local corner=Instance.new("UICorner"); corner.CornerRadius=UDim.new(0,8); corner.Parent=panel
local function label(y,h,size)
 local t=Instance.new("TextLabel"); t.Position=UDim2.fromOffset(8,y); t.Size=UDim2.new(1,-16,0,h); t.BackgroundTransparency=1; t.TextColor3=Color3.fromRGB(235,230,220); t.TextSize=size; t.Font=Enum.Font.GothamBold; t.TextTruncate=Enum.TextTruncate.AtEnd; t.Parent=panel; return t
end
local title=label(3,22,15); local track=label(27,20,12)
local function btn(x,y,w,txt,fn)
 local b=Instance.new("TextButton"); b.Position=UDim2.fromOffset(x,y); b.Size=UDim2.fromOffset(w,24); b.BackgroundColor3=Color3.fromRGB(50,59,65); b.TextColor3=Color3.fromRGB(240,232,218); b.TextSize=12; b.Font=Enum.Font.GothamBold; b.Text=txt; b.Parent=panel; b.Activated:Connect(fn); return b
end
local selected=1; local enabled=true; local wanted=0; local current=0; local started=0; local playing=false; local skip=false; local ended=false
local floors={}
local function register(obj)
 if not obj:IsA("BasePart") or obj.Name~="InteriorFloor" then return end
 local model=obj.Parent
 local kind=model and model:IsA("Model") and model.Name:match("^WalkIn_(.+)$")
 if kind and shopMusic[kind] then floors[obj]=shopMusic[kind] end
end
W.DescendantAdded:Connect(register)
W.DescendantRemoving:Connect(function(obj) floors[obj]=nil end)
for _,obj in ipairs(W:GetDescendants()) do register(obj) end
local function humanoid()
 local ch=p.Character
 local h=ch and ch:FindFirstChildOfClass("Humanoid")
 return h and h.Health>0 and h or nil
end
local function inCar()
 local h=humanoid(); local seat=h and h.SeatPart
 local car=seat and seat.Parent
 return h~=nil and h.Sit and seat~=nil and seat.Occupant==h and car~=nil and car:GetAttribute("MoggVehicle")==true and car:GetAttribute("VehicleMode")=="Player"
end
local function inside()
 local h=humanoid(); local ch=h and h.Parent
 local root=ch and ch:FindFirstChild("HumanoidRootPart")
 if not root or h.SeatPart then return 0 end
 for floor,i in pairs(floors) do
  if floor:IsDescendantOf(W) then
   local q=floor.CFrame:PointToObjectSpace(root.Position)
   if math.abs(q.X)<floor.Size.X/2-.15 and math.abs(q.Z)<floor.Size.Z/2-.15 and q.Y>=0 and q.Y<=10.25 then return i end
  end
 end
 return 0
end
local function stop(save)
 if current>0 and save and playing and sound.IsLoaded then cursors[current].position=sound.TimePosition end
 sound.Volume=0; sound:Stop(); sound.SoundId=""; current=0; playing=false; ended=false
end
local function start(i)
 local c=cursors[i]
 if c.index==0 or bad[stations[i][2][c.index][1]] then if not choose(i) then return end end
 local entry=stations[i][2][c.index]
 current=i; started=os.clock(); playing=false; ended=false
 sound.Volume=0; sound.SoundId="rbxassetid://"..entry[1]
end
local function advance(i)
 stop(false); choose(i)
end
local function switch(delta)
 if inCar() then selected=(selected-1+delta)%6+1; enabled=true end
end
local prev=btn(8,51,40,"<",function() switch(-1) end)
local toggle=btn(53,51,102,"MUSIC ON",function() enabled=not enabled; if not enabled then stop(true) end end)
local nextButton=btn(160,51,42,">",function() switch(1) end)
btn(8,79,40,"VOL -",function() group.Volume=math.max(0,group.Volume-.05) end)
local volume=label(80,22,12); volume.Size=UDim2.fromOffset(55,22); volume.Position=UDim2.fromOffset(51,80)
btn(109,79,43,"VOL +",function() group.Volume=math.min(.65,group.Volume+.05) end)
btn(157,79,45,"SKIP",function() skip=true end)
UIS.InputBegan:Connect(function(input,processed) if not processed and input.KeyCode==Enum.KeyCode.N then switch(1) end end)
local connections={}
local function bind(ch)
 stop(false); wanted=0
 for _,connection in ipairs(connections) do connection:Disconnect() end
 table.clear(connections)
 local h=ch:WaitForChild("Humanoid",10)
 if not h or p.Character~=ch then return end
 table.insert(connections,h.Seated:Connect(function(active)
  if not active and current>=1 and current<=7 then stop(true) end
 end))
 table.insert(connections,h.Died:Connect(function() stop(false); panel.Visible=false end))
end
p.CharacterAdded:Connect(bind)
p.CharacterRemoving:Connect(function() stop(false); panel.Visible=false end)
if p.Character then task.spawn(bind,p.Character) end
task.spawn(function()
 local rem=RS:WaitForChild("MoggGameplay",60)
 local update=rem and rem:WaitForChild("Update",60)
 if update and update:IsA("RemoteEvent") then update.OnClientEvent:Connect(function(kind,state)
  if kind=="State" and type(state)=="table" then wanted=tonumber(state.wanted) or 0 end
 end) end
end)
sound.Ended:Connect(function() if playing then ended=true end end)
local lastRetry={}
while gui.Parent do
 local driving=inCar()
 local building=not driving and inside() or 0
 local context=driving and (wanted>=2 and 7 or selected) or building
 local desired=enabled and context or 0
 panel.Visible=driving or building>0
 prev.Visible=driving; nextButton.Visible=driving
 title.Text=driving and (wanted>=2 and "PURSUIT" or stations[selected][1]) or building>0 and stations[building][1] or "MUSIC"
 toggle.Text=enabled and "MUSIC ON" or "MUSIC OFF"
 volume.Text=math.floor(group.Volume*100+.5).."%"
 if current~=desired then
  if current>0 then stop(true) end
  if desired>0 and os.clock()>=(lastRetry[desired] or 0) then start(desired); lastRetry[desired]=os.clock()+.5 end
 end
 if skip or ended then
  skip=false; ended=false
  if current>0 then advance(current) elseif desired>0 then choose(desired) end
 end
 if current>0 then
  local c=cursors[current]; local entry=stations[current][2][c.index]
  if not playing then
   if sound.IsLoaded and sound.TimeLength>0 then
    sound.TimePosition=math.clamp(c.position,0,math.max(0,sound.TimeLength-.25))
    sound:Play(); playing=true
   elseif os.clock()-started>9 then
    bad[entry[1]]=true; warn("[MoggMusic] Unavailable audio:",entry[1]); advance(current)
   end
  else
   local target=current>=8 and .38 or (wanted==1 and .65 or 1)
   sound.Volume=math.min(target,sound.Volume+.075)
  end
 end
 track.Text=not enabled and "Music off" or current>0 and stations[current][2][cursors[current].index][2] or context>0 and "Loading / unavailable" or ""
 task.wait(.075)
end
sound:Destroy(); group:Destroy()

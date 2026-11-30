-- MOGG CITY 2.7 | Minimal radio and silent indoor UI
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local SS=game:GetService("SoundService")
local UIS=game:GetService("UserInputService")
local W=game:GetService("Workspace")
local p=Players.LocalPlayer
local stations={
 {"CLASSIC 94.7",{{"108946028657445","90s Hip Hop - jair mauleon"},{"9043888626","Bad Pizza A"},{"95275140081269","Dust & Applause"}}},
 {"MOGG FM",{{"129098116998483","TOMA FUNK PHONK"},{"85735197482652","DRIFT NIGHT PHONK"},{"77874619166101","FUNK FESTA"},{"131548027063524","Dark Orchestra Phonk"}}},
 {"AURA FM",{{"114566674164773","Grind (GTA-Type Rap Beat)"},{"140380332895380","DOWN"},{"78547397154558","Endgame Symphony"},{"99425700604068","Travis Scott Type Beat"}}},
 {"NIGHT DRIVE",{{"70551940079407","Lofi Synthwave Chill 80s Night Drive"},{"7023670701","CloudNone - Wish"},{"7024109415","Jay FM - Insight"}}},
 {"FRAME FM",{{"124123236103398","Legendary (Hardstyle)"},{"5409360995","Dion Timmer - Shiawase"},{"7028548115","Rogue - Move Me"}}},
 {"CHILL CITY",{{"94124506955128","Peaceful Trip"},{"96846610553345","LoFi Jazz Beats BC"},{"140653878167561","Cant"}}},
 {"PURSUIT",{{"5409360995","Shiawase"},{"131548027063524","Dark Orchestra Phonk"}}},
 {"GYM / FIGHT CLUB",{{"114566674164773","Grind (GTA-Type Rap Beat)"},{"99425700604068","Travis Scott Type Beat"},{"108946028657445","90s Hip Hop - jair mauleon"}}},
 {"FASHION / BARBER",{{"1836048701","Electrofunk Deep House"},{"7024109415","Jay FM - Insight"}}},
 {"CLINIC / BANK / HOTEL",{{"137777291732799","Coffee Saxophone Warm"},{"132313382750547","Lofi Girl Piano Jazz"}}},
 {"AUTO / PAWN",{{"9043888626","Bad Pizza A"},{"114566674164773","Grind"}}},
 {"MALL / MARINA",{{"7023435987","A.M.R - Portrait Of You"},{"7028548115","Rogue - Move Me"}}},
 {"OFFICE / TOWER",{{"94124506955128","Peaceful Trip"},{"96846610553345","LoFi Jazz Beats BC"}}}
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
local group=Instance.new("SoundGroup"); group.Name="MoggMusic"; group.Volume=.55; group.Parent=SS
local sound=Instance.new("Sound"); sound.Name="MoggRadioPlayback"; sound.SoundGroup=group; sound.Volume=0; sound.Parent=SS
local gui=Instance.new("ScreenGui"); gui.Name="MoggRadioHUD"; gui.ResetOnSpawn=false; gui.DisplayOrder=21; gui.Parent=pg
local panel=Instance.new("TextButton"); panel.Name="NextStation"; panel.AnchorPoint=Vector2.new(1,.5); panel.Position=UDim2.new(1,-12,.5,0); panel.Size=UDim2.fromOffset(168,34); panel.BackgroundColor3=Color3.fromRGB(24,24,24); panel.TextColor3=Color3.fromRGB(245,245,245); panel.Font=Enum.Font.GothamBold; panel.TextSize=13; panel.Visible=false; panel.Parent=gui
local corner=Instance.new("UICorner"); corner.CornerRadius=UDim.new(0,8); corner.Parent=panel
local selected=1; local current=0; local started=0; local playing=false; local ended=false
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
local function switch()
 if not inCar() then return end
 selected=(selected+1)%7
 if selected==0 then stop(true) end
end
panel.Activated:Connect(switch)
UIS.InputBegan:Connect(function(input,processed) if not processed and input.KeyCode==Enum.KeyCode.N then switch() end end)
local connections={}
local function bind(ch)
 stop(false)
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
sound.Ended:Connect(function() if playing then ended=true end end)
local lastRetry={}
while gui.Parent do
 local driving=inCar()
 local building=not driving and inside() or 0
 local desired=driving and selected or building
 local gameplay=pg:FindFirstChild('MoggGameplayHUD')
 panel.Visible=driving and not (gameplay and gameplay:GetAttribute('TouchControlsBlocked'))
 if UIS.TouchEnabled then panel.AnchorPoint=Vector2.new(1,0); panel.Position=UDim2.new(1,-12,0,48); panel.Size=UDim2.fromOffset(134,32); panel.BackgroundTransparency=.45; panel.TextSize=11 end
 panel.Text=selected==0 and (UIS.TouchEnabled and "RADIO OFF >" or "RADIO OFF [N] >") or stations[selected][1]..(UIS.TouchEnabled and " >" or " [N] >")
 if current~=desired then
  if current>0 then stop(true) end
  if desired>0 and os.clock()>=(lastRetry[desired] or 0) then start(desired); lastRetry[desired]=os.clock()+.5 end
 end
 if ended then
  ended=false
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
   local target=current>=8 and .168 or 1
   sound.Volume=math.min(target,sound.Volume+.075)
  end
 end
 task.wait(.075)
end
sound:Destroy(); group:Destroy()

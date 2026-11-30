-- MOGG CITY 2.6 | Creator Store radio, local playback only
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local SS=game:GetService("SoundService")
local UIS=game:GetService("UserInputService")
local p=Players.LocalPlayer
local stations={
 {"CLASSIC 94.7",{{9044508438,"All Good (Instrumental)"},{9044508645,"Jump Up (Underscore)"},{9040330871,"Big Rolly on the Hip Hop Wrist"},{1837423527,"Who I Am"},{9044539308,"Fashion Lobby"}}},
 {"MOGG FM",{{14145621445,"Raven's Theme"},{14145621151,"Emotional Damage"},{14145627857,"Catch My Drift"}}},
 {"AURA FM",{{9039675499,"Secure the Bag"},{9042399843,"Bring the Respect"},{1839871287,"Grind"}}},
 {"NIGHT DRIVE",{{1837116095,"Vast Array"},{1837116012,"Gravity in Motion"},{9039670429,"On Hold"}}},
 {"FRAME FM",{{1846971107,"Fast Pace A"},{1839246711,"Jumpstyle"},{1839246840,"Fast Rave"}}},
 {"CHILL CITY",{{9039768384,"Dreamer"},{9047104336,"Sunday In Bed"},{9047105108,"Moving Round The Block"},{9042666728,"Chillin at Home"},{9047105308,"Dusk To Dawn"}}},
 {"PURSUIT",{{9046474891,"Cyberpunk Universe"},{9038253407,"Ready to the Grid"},{9038253780,"Chasing the Digi-Pirates"}}}
}
local radioCount=6
local rng=Random.new()
local cursors={}
for i,s in ipairs(stations) do cursors[i]={index=rng:NextInteger(1,#s[2]),position=0} end
local function advance(i)
 local c=cursors[i]; local n=#stations[i][2]
 c.index=(c.index-1+rng:NextInteger(1,n-1))%n+1; c.position=0
end
local group=Instance.new("SoundGroup"); group.Name="MoggMusic"; group.Volume=.35; group.Parent=SS
local sound=Instance.new("Sound"); sound.Name="MoggRadioPlayback"; sound.SoundGroup=group; sound.Volume=0; sound.Parent=SS
local pg=p:WaitForChild("PlayerGui")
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
local selected=1; local enabled=true; local wanted=0; local current=0; local loadedAt=0; local loaded=false; local skip=false; local failed={}
local function switch(delta) selected=(selected-1+delta)%radioCount+1; enabled=true end
btn(8,51,40,"<",function() switch(-1) end)
local toggle=btn(53,51,102,"RADIO ON",function() enabled=not enabled end)
btn(160,51,42,">",function() switch(1) end)
btn(8,79,40,"VOL -",function() group.Volume=math.max(0,group.Volume-.1) end)
local volume=label(80,22,12); volume.Size=UDim2.fromOffset(55,22); volume.Position=UDim2.fromOffset(51,80)
btn(109,79,43,"VOL +",function() group.Volume=math.min(1,group.Volume+.1) end)
btn(157,79,45,"SKIP",function() skip=true end)
local function inCar()
 local ch=p.Character; local h=ch and ch:FindFirstChildOfClass("Humanoid")
 local seat=h and h.SeatPart
 return seat and seat.Parent and seat.Parent:GetAttribute("MoggVehicle")==true
end
UIS.InputBegan:Connect(function(input,processed)
 if processed or not inCar() then return end
 if input.KeyCode==Enum.KeyCode.N then switch(1) end
end)
task.spawn(function()
 local rem=RS:WaitForChild("MoggGameplay",60)
 local update=rem and rem:WaitForChild("Update",60)
 if update and update:IsA("RemoteEvent") then update.OnClientEvent:Connect(function(kind,state)
  if kind=="State" and type(state)=="table" then wanted=tonumber(state.wanted) or 0 end
 end) end
end)
local function stop(save)
 if current>0 and save and sound.IsLoaded then cursors[current].position=sound.TimePosition end
 sound:Stop(); sound.Volume=0; current=0; loaded=false
end
local function start(i)
 local c=cursors[i]; local entry=stations[i][2][c.index]
 current=i; loadedAt=os.clock(); loaded=false
 sound.SoundId="rbxassetid://"..entry[1]; sound.Volume=0; sound:Play()
end
local function nextTrack(i)
 advance(i); stop(false)
end
sound.Ended:Connect(function() if current>0 then nextTrack(current) end end)
while gui.Parent do
 local driving=inCar()
 local desired=enabled and (wanted>=2 and 7 or driving and selected or 0) or 0
 panel.Visible=not not (driving or wanted>=2)
 title.Text=desired==7 and "PURSUIT" or stations[selected][1]
 toggle.Text=enabled and "RADIO ON" or "RADIO OFF"
 volume.Text=math.floor(group.Volume*100+.5).."%"
 track.Text=not enabled and "Music off" or desired==0 and "Radio paused" or stations[desired][2][cursors[desired].index][2]
 if skip then
  skip=false
  if current>0 then nextTrack(current) elseif desired>0 then advance(desired) end
 end
 if current~=desired then
  sound.Volume=math.max(0,sound.Volume-.12)
  if sound.Volume<=0 then
   if current>0 then stop(true) end
   if desired>0 and os.clock()>=(failed[desired] or 0) then start(desired) end
  end
 elseif current>0 then
  if sound.IsLoaded and not loaded then
   loaded=true
   if sound.TimeLength>0 then sound.TimePosition=math.clamp(cursors[current].position,0,math.max(0,sound.TimeLength-.25)) end
  end
  if loaded then
   sound.Volume=math.min(wanted==1 and .45 or 1,sound.Volume+.09)
  elseif os.clock()-loadedAt>10 then
   warn("[MoggRadio] Audio unavailable",sound.SoundId)
   local i=current; nextTrack(i); failed[i]=os.clock()+1
  end
 end
 task.wait(.1)
end
sound:Destroy(); group:Destroy()

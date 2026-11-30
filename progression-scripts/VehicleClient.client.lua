-- MOGG CITY | StarterPlayer/StarterPlayerScripts/VehicleClient (LocalScript)
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local CAS=game:GetService("ContextActionService")
local RunService=game:GetService("RunService")
local Workspace=game:GetService("Workspace")
local UIS=game:GetService("UserInputService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("MoggVehicleInput")
local active,humanoid=nil,nil
local inputs={forward=false,back=false,left=false,right=false,brake=false}
local touchInputs={}
local touchGuiState=nil
local actions={"MoggForward","MoggBack","MoggLeft","MoggRight","MoggBrake","MoggExit","MoggLights"}
local gui=Instance.new("ScreenGui") gui.Name="MoggVehicleHUD" gui.DisplayOrder=22 gui.ResetOnSpawn=false gui.Enabled=false gui.Parent=player:WaitForChild("PlayerGui")
local panel=Instance.new("Frame") panel.AnchorPoint=Vector2.new(1,1) panel.Position=UDim2.new(1,-22,1,-95) panel.Size=UDim2.fromOffset(205,105) panel.BackgroundColor3=Color3.fromRGB(20,20,20) panel.BackgroundTransparency=0.12 panel.Parent=gui
local corner=Instance.new("UICorner") corner.CornerRadius=UDim.new(0,10) corner.Parent=panel
local function label(y,h,size,color)
	local t=Instance.new("TextLabel") t.BackgroundTransparency=1 t.Position=UDim2.fromOffset(12,y) t.Size=UDim2.new(1,-24,0,h) t.Font=Enum.Font.GothamBold t.TextSize=size t.TextColor3=color t.TextXAlignment=Enum.TextXAlignment.Left t.Parent=panel return t
end
local name=label(7,22,15,Color3.fromRGB(230,230,230))
local speed=label(29,40,28,Color3.fromRGB(245,245,245))
local hint=label(73,24,12,Color3.fromRGB(180,180,180)) hint.Text="F  Exit  /  L  Lights"
local function bind(n,k,title,key,pos)
	CAS:BindActionAtPriority(n,function(_,state)
		if state==Enum.UserInputState.Begin then inputs[k]=true elseif state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel then inputs[k]=false end
		return Enum.ContextActionResult.Sink
	end,false,3000,key)
end
-- Camera and floating building labels (local to this player).
local cameraState=nil
-- Render a local, collision-free visual copy at the same interpolated pose
-- used by the camera. The real server vehicle remains authoritative.
local visual=nil
local function releaseVisual()
	if not visual then return end
	for original,entry in pairs(visual.parts) do
		if original.Parent then original.LocalTransparencyModifier=entry.old end
	end
	visual.model:Destroy()
	visual=nil
end
local function startVisual(car)
	releaseVisual()
	if not car.PrimaryPart then return end
	local model=Instance.new("Model") model.Name="LocalVehicleVisual"
	local root=car.PrimaryPart.CFrame
	local parts={}
	for _,original in ipairs(car:GetDescendants()) do
		if original:IsA("BasePart") and not original:IsA("Seat") and not original:IsA("VehicleSeat") then
			local copy=original:Clone()
			if copy then
				for _,child in ipairs(copy:GetDescendants()) do
					if not child:IsA("Light") and not child:IsA("Decal") and not child:IsA("Texture") then child:Destroy() end
				end
				copy.Anchored=true copy.CanCollide=false copy.CanTouch=false copy.CanQuery=false
				copy.LocalTransparencyModifier=0 copy.Parent=model
				parts[original]={copy=copy,offset=root:ToObjectSpace(original.CFrame),old=original.LocalTransparencyModifier}
				original.LocalTransparencyModifier=1
			end
		end
	end
	model.Parent=Workspace.CurrentCamera or Workspace
	visual={model=model,parts=parts,pose=root,previous=root,target=root,age=0,interval=1/30,lastChange=os.clock()}
end
local function visualPose(car,dt)
	local raw=car.PrimaryPart.CFrame
	if not visual then startVisual(car) end
	if not visual then return raw end
	local v=visual
	if (raw.Position-v.target.Position).Magnitude>0.001 or raw.LookVector:Dot(v.target.LookVector)<0.999999 then
		local now=os.clock()
		v.interval=math.clamp(v.interval*0.75+(now-v.lastChange)*0.25,1/60,0.12)
		v.lastChange=now v.previous=v.pose v.target=raw v.age=0
		if (raw.Position-v.pose.Position).Magnitude>12 then v.previous=raw v.pose=raw end
	end
	v.age+=dt
	v.pose=v.previous:Lerp(v.target,math.clamp(v.age/math.max(v.interval,1/30),0,1))
	if v.model.Parent~=Workspace.CurrentCamera and Workspace.CurrentCamera then v.model.Parent=Workspace.CurrentCamera end
	for original,entry in pairs(v.parts) do
		if original.Parent then
			original.LocalTransparencyModifier=1
			entry.copy.CFrame=v.pose*entry.offset
			entry.copy.Transparency=original.Transparency
			entry.copy.Color=original.Color
			entry.copy.Material=original.Material
			for _,light in ipairs(entry.copy:GetChildren()) do
				if light:IsA("Light") then light.Enabled=false end
			end
		end
	end
	return v.pose
end
local trackedLabels={}
local function updateLabel(b)
	if not b:IsA("BillboardGui") or b.Name~="ReadablePlotLabel" then return end
	if not trackedLabels[b] then trackedLabels[b]=b.Enabled end
	b.AlwaysOnTop=false
	b.MaxDistance=65
	b.Size=UDim2.fromOffset(150,36)
	b.Enabled=not active and trackedLabels[b]
end
local function refreshLabels()
	for b in pairs(trackedLabels) do
		if b.Parent then updateLabel(b) else trackedLabels[b]=nil end
	end
end
local function watchMap(map)
	for _,b in ipairs(map:GetDescendants()) do updateLabel(b) end
	map.DescendantAdded:Connect(function(b)
		if b:IsA("BillboardGui") and b.Name=="ReadablePlotLabel" then
			task.defer(function() if b.Parent then updateLabel(b) end end)
		end
	end)
end
local map=Workspace:FindFirstChild("Map")
if map then watchMap(map) else task.spawn(function() watchMap(Workspace:WaitForChild("Map")) end) end
local function releaseCamera()
	if not cameraState then return end
	local old=cameraState
	cameraState=nil
	local camera=old.camera
	if camera then
		camera.FieldOfView=old.fov
		camera.CameraType=old.kind
		if old.subject and old.subject.Parent then camera.CameraSubject=old.subject
		elseif humanoid and humanoid.Parent then camera.CameraSubject=humanoid end
	end
end
local function startCamera(camera)
	if not camera then return end
	cameraState={camera=camera,kind=camera.CameraType,subject=camera.CameraSubject,fov=camera.FieldOfView,focus=nil,yaw=nil,distance=nil}
	camera.CameraType=Enum.CameraType.Scriptable
end
local function alpha(rate,dt) return 1-math.exp(-rate*dt) end
RunService:BindToRenderStep("MoggDrivingCamera",Enum.RenderPriority.Camera.Value+1,function(dt)
	if not active or not active.Parent or not active.PrimaryPart then return end
	local camera=Workspace.CurrentCamera
	if not camera then return end
	if not cameraState or cameraState.camera~=camera then releaseCamera() startCamera(camera) end
	local state=cameraState
	dt=math.min(dt,0.1)
	local cf=visualPose(active,dt)
	if player:GetAttribute('MoggMissionCamera') then return end
	local targetYaw=math.atan2(-cf.LookVector.X,-cf.LookVector.Z)
	local velocity=math.clamp(tonumber(active:GetAttribute("Speed")) or 0,0,60)
	local factor=velocity/60
	local targetFocus=cf.Position+Vector3.new(0,2.1,0)
	if not state.focus then state.focus=targetFocus state.yaw=targetYaw state.distance=15 end
	state.focus=targetFocus
	local delta=(targetYaw-state.yaw+math.pi)%(2*math.pi)-math.pi
	state.yaw+=delta*alpha(5.5,dt)
	state.distance+=(15+5*factor-state.distance)*alpha(3.5,dt)
	local forward=Vector3.new(-math.sin(state.yaw),0,-math.cos(state.yaw))
	local height=7+2*factor
	local desired=state.focus-forward*state.distance+Vector3.new(0,height,0)
	local params=RaycastParams.new()
	params.FilterType=Enum.RaycastFilterType.Exclude
	local exclude={active}
	if visual then table.insert(exclude,visual.model) end
	if player.Character then table.insert(exclude,player.Character) end
	params.FilterDescendantsInstances=exclude
	params.RespectCanCollide=true
	-- Cast from the actual car to prevent the camera entering buildings.
	local origin=targetFocus
	local offset=desired-origin
	local hit=Workspace:Raycast(origin,offset,params)
	if hit then desired=origin+offset.Unit*math.max(0.5,hit.Distance-0.65) end
	local look=state.focus+forward*(5+4*factor)
	if (look-desired).Magnitude<0.1 then look=desired+forward end
	camera.CameraType=Enum.CameraType.Scriptable
	camera.CFrame=CFrame.lookAt(desired,look)
	camera.Focus=CFrame.new(look)
	camera.FieldOfView+=(70+8*factor-camera.FieldOfView)*alpha(4,dt)
end)
-- Dedicated multi-touch input: different fingers can steer and accelerate.
local touchRoot=Instance.new("Frame"); touchRoot.Name="DrivingControls"; touchRoot.Size=UDim2.fromScale(1,1); touchRoot.BackgroundTransparency=1; touchRoot.Visible=UIS.TouchEnabled; touchRoot.Parent=gui
local function touchButton(title,x,y,w,h,key,command)
	local b=Instance.new("TextButton"); b.Name=title; b.Text=title; b.AnchorPoint=Vector2.new(x==0 and 0 or 1,1); b.Position=UDim2.new(x,y,1,-w); b.Size=UDim2.fromOffset(h,(key=="left" or key=="right") and 68 or (key and 64 or 54)); b.BackgroundColor3=Color3.fromRGB(30,30,30); b.BackgroundTransparency=.37; b.TextColor3=Color3.fromRGB(245,245,245); b.Font=Enum.Font.GothamBold; b.TextSize=15; b.Parent=touchRoot
	local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,7); c.Parent=b
	if key then
		b.InputBegan:Connect(function(input) if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then touchInputs[input]=key end end)
		b.InputEnded:Connect(function(input) touchInputs[input]=nil end)
	else b.Activated:Connect(function() if active then remote:FireServer(command) end end) end
end
touchButton("<",0,12,48,80,"left")
touchButton(">",0,100,48,80,"right")
touchButton("GAS",1,-12,12,80,"forward")
touchButton("REV",1,-100,12,80,"back")
touchButton("EXIT",1,-12,84,80,nil,"exit")
UIS.InputEnded:Connect(function(input) touchInputs[input]=nil end)
UIS.WindowFocusReleased:Connect(function() table.clear(touchInputs); for key in pairs(inputs) do inputs[key]=false end end)
local function pressed(key)
	if inputs[key] then return true end
	for _,v in pairs(touchInputs) do if v==key then return true end end
	return false
end
local function clear()
	active=nil gui.Enabled=false; table.clear(touchInputs)
	if touchGuiState then
		if touchGuiState.gui.Parent then touchGuiState.gui.Enabled=touchGuiState.enabled end
		touchGuiState=nil
	end
	releaseVisual() releaseCamera() refreshLabels()
	for _,a in ipairs(actions) do CAS:UnbindAction(a) end
	for k in pairs(inputs) do inputs[k]=false end
end
local function button(n,title,key,pos,command)
	CAS:BindActionAtPriority(n,function(_,state) if state==Enum.UserInputState.Begin then remote:FireServer(command) end return Enum.ContextActionResult.Sink end,false,3000,key)
end
local function seated(isSeated,seat)
	clear()
	if not isSeated or not seat then return end
	local m=seat:FindFirstAncestorOfClass("Model")
	if not m or not m:GetAttribute("MoggVehicle") then return end
	active=m gui.Enabled=true name.Text=string.upper(m.Name)
	if UIS.TouchEnabled then
		local tg=player.PlayerGui:FindFirstChild("TouchGui")
		if tg and tg:IsA("ScreenGui") then touchGuiState={gui=tg,enabled=tg.Enabled}; tg.Enabled=false end
		panel.AnchorPoint=Vector2.new(.5,1); panel.Position=UDim2.new(.5,0,1,-8); panel.Size=UDim2.fromOffset(114,34); panel.BackgroundTransparency=.6; hint.Visible=false; name.Visible=false
		speed.Position=UDim2.fromOffset(4,2); speed.Size=UDim2.fromOffset(106,30); speed.TextSize=14; speed.TextXAlignment=Enum.TextXAlignment.Center
	end
	refreshLabels() startVisual(m) startCamera(Workspace.CurrentCamera)
	bind("MoggForward","forward","▲",Enum.KeyCode.W,UDim2.new(1,-95,1,-200))
	bind("MoggBack","back","▼",Enum.KeyCode.S,UDim2.new(1,-95,1,-125))
	bind("MoggLeft","left","◀",Enum.KeyCode.A,UDim2.new(0,25,1,-135))
	bind("MoggRight","right","▶",Enum.KeyCode.D,UDim2.new(0,105,1,-135))
	bind("MoggBrake","brake","Bremse",Enum.KeyCode.Space,UDim2.new(1,-175,1,-125))
	button("MoggExit","Aussteigen",Enum.KeyCode.F,UDim2.new(1,-95,1,-275),"exit")
	button("MoggLights","Licht",Enum.KeyCode.L,UDim2.new(1,-175,1,-200),"lights")
end
local connection,deathConnection
local function character(char)
	clear() if connection then connection:Disconnect() end
	if deathConnection then deathConnection:Disconnect() end
	humanoid=char:WaitForChild("Humanoid") connection=humanoid.Seated:Connect(seated)
	deathConnection=humanoid.Died:Connect(clear)
	if humanoid.SeatPart then seated(true,humanoid.SeatPart) end
end
player.CharacterAdded:Connect(character) if player.Character then task.spawn(character,player.Character) end
local elapsed=0
RunService.Heartbeat:Connect(function(dt)
	if not active then return end
	if not active.Parent then clear() return end
	local gameplay=player.PlayerGui:FindFirstChild("MoggGameplayHUD")
	local blocked=UIS.TouchEnabled and gameplay and gameplay:GetAttribute("TouchControlsBlocked")==true
	touchRoot.Visible=UIS.TouchEnabled and not blocked
	panel.Visible=not blocked
	if blocked then table.clear(touchInputs) end
	local value=math.floor(math.abs(tonumber(active:GetAttribute("Speed")) or 0)+.5)
	if UIS.TouchEnabled then
		local max=tonumber(active:GetAttribute("MoggVehicleMaxHealth")) or 0
		local hp=tonumber(active:GetAttribute("MoggVehicleHealth")) or max
		speed.Text=tostring(value).." studs/s"..(max>0 and hp<max and (" | "..math.floor(hp/max*100).."%") or "")
		speed.TextSize=max>0 and hp<max and 11 or 14
	else speed.Text=tostring(value).." studs/s" end
	elapsed+=dt if elapsed<0.1 then return end elapsed=0
	local throttle=(pressed("forward") and 1 or 0)-(pressed("back") and 1 or 0)
	local steer=(pressed("right") and 1 or 0)-(pressed("left") and 1 or 0)
	local brake=pressed("brake") or (pressed("forward") and pressed("back"))
	if UIS.TouchEnabled and pressed("back") and not pressed("forward") and (tonumber(active:GetAttribute("MoggDriveSpeed")) or 0)>1 then throttle=0; brake=true end
	remote:FireServer("input",throttle,steer,brake)
end)

-- StarterPlayer / StarterPlayerScripts / MoggGameplayClient (LocalScript)
-- All game transactions and combat results remain authoritative on the server.
local Players=game:GetService('Players')
local RS=game:GetService('ReplicatedStorage')
local W=game:GetService('Workspace')
local UIS=game:GetService('UserInputService')
local Run=game:GetService('RunService')
local Debris=game:GetService('Debris')
local Tween=game:GetService('TweenService')
local player=Players.LocalPlayer
print('[Mogg 2.5] Client boot')
print('[Mogg 2.5] Client script entered')
local playerGui=player:WaitForChild('PlayerGui')
local old=playerGui:FindFirstChild('MoggGameplayHUD'); if old then old:Destroy() end
local gui=Instance.new('ScreenGui'); gui.Name='MoggGameplayHUD'; gui.ResetOnSpawn=false; gui.DisplayOrder=20; gui.IgnoreGuiInset=true; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=playerGui
local boot=Instance.new('TextLabel'); boot.Name='ConnectionStatus'; boot.Size=UDim2.fromOffset(300,78); boot.Position=UDim2.fromOffset(18,55); boot.BackgroundColor3=Color3.fromRGB(20,20,20); boot.TextColor3=Color3.fromRGB(240,240,240); boot.TextSize=15; boot.TextWrapped=true; boot.Font=Enum.Font.GothamBold; boot.Text='MOGG CITY 2.7\nConnecting to gameplay...'; boot.ZIndex=30; boot.Parent=gui
local function builtinConfig()
	-- ReplicatedStorage / MoggConfig (ModuleScript)
	-- All game values are also evaluated by the server, never trusted from a client.
	local C = {}
	C.Version = '2.5'
	C.StartCash = 500 -- matches current published project setting
	C.PursuitSeconds = 120
	C.ProtectionSeconds = 0
	C.Thresholds = {20, 30, 40, 50, 60}
	C.MaxAura = 65
	C.AuraDecay = 0.32
	C.Rarities = {'Common','Uncommon','Rare','Epic','Legendary','Mythic','Transcendent'}
	C.Colors = {'#A6ADB5','#72C28B','#65A8F0','#B38AEF','#F4BF57','#F06B68','#F084DD'}
	C.TierBonus = {3,6,10,15,22,32,45}
	C.TierPrice = {0,250,900,2400,6500,15000,35000}
	C.TierDamage = {1,1.20,1.43,1.68,1.94,2.22,2.52}
	C.Slots = {'Eyes','Jaw','Cheeks','Brows','Hair','Frame','Muscle','Height','Style'}
	C.SlotData = {
		Eyes={category='PSL',shop='Clinic',names={'Basic Hunter Eyes','Sharp Hunter Eyes','Predator Eyes','Laser Hunter Eyes','Divine Hunter Eyes','Ascended Hunter Eyes','Reality Breaking Eyes'}},
		Jaw={category='PSL',shop='Clinic',names={'Basic Jawline','Angular Jaw','Titanium Chin','Diamond Jaw','Monolith Jaw','Continental Chin','Reality Breaking Jaw'}},
		Cheeks={category='PSL',shop='Clinic',names={'Basic Cheekbones','Sharp Cheekbones','Crystal Cheeks','Diamond Cheekbones','Titanium Cheeks','Celestial Cheeks','Omni Cheekbones'}},
		Brows={category='PSL',shop='Barber',names={'Basic Brows','Alpha Brows','Precision Brows','Shock Brows','Royal Brows','Thunder Brows','Infinity Brows'}},
		Hair={category='PSL',shop='Barber',names={'Basic Hair','Volume Hair','Flow Hair','Whip Hair','Crown Hair','Solar Mane','Infinite Mane'}},
		Frame={category='Appeal',shop='Gym',names={'Basic Frame','Frame Extender','Wide Frame','Industrial Shoulders','Titan Frame','Atlas Frame','Planetary Frame'}},
		Muscle={category='Appeal',shop='Gym',names={'Basic Muscle','Muscle Boost','Power Muscle','Titan Muscle','Olympian Muscle','Colossal Muscle','Universal Muscle'}},
		Height={category='Appeal',shop='Mall',names={'Basic Height','Height Booster','HeightMaxx XL','Tower Boost','Skyline Height','Colossal Height','Stratosphere Height'}},
		Style={category='Status',shop='Mall',names={'Basic Outfit','Premium Outfit','Designer Fit','Luxury Fit','Royal Fit','Icon Collection','Global Ambassador Fit'}},
	}
	C.Items = {}
	for _,slot in ipairs(C.Slots) do
		local d=C.SlotData[slot]
		for tier,name in ipairs(d.names) do
			local id=slot..'_'..tier
			C.Items[id]={id=id,slot=slot,tier=tier,name=name,category=d.category,shop=d.shop,price=C.TierPrice[tier],bonus=C.TierBonus[tier],rarity=C.Rarities[tier]}
		end
	end
	C.CarOrder={'Sedan','SUV','SportsCar','Van'}
	C.Cars={Sedan={price=1300,status=7},SUV={price=3500,status=12},SportsCar={price=8500,status=23},Van={price=2500,status=9}}
	-- Each ability specifies its owning cosmetic slot and minimum equipped tier.
	-- Damage for Eye laser is per pulse; pulse interval is .24 seconds.
	-- One signature power per physical slot. Dodge is a universal utility; Style is passive.
	C.Abilities={
		{id='Laser',name='Laser Vision',slot='Eyes',tier=1,damage=6,energy=3,cooldown=.24,range=95,kind='laser',description='Sustained twin eye beams'},
		{id='Jaw',name='Jaw Slam',slot='Jaw',tier=1,damage=27,energy=10,cooldown=1.45,range=11,kind='cone',knock=35,description='Wide frontal jaw strike'},
		{id='Charge',name='Frame Charge',slot='Frame',tier=1,damage=25,energy=12,cooldown=2.4,range=23,kind='charge',knock=42,description='Rush forward through a narrow lane'},
		{id='Stomp',name='Height Stomp',slot='Height',tier=1,damage=25,energy=17,cooldown=4,range=20,kind='area',slow=1.2,knock=18,description='Ground shockwave slows surrounding foes'},
		{id='Shield',name='Cheekbone Shield',slot='Cheeks',tier=1,energy=15,cooldown=8,kind='shield',duration=3.5,description='Temporary armor; stronger tiers absorb more'},
		{id='Smash',name='Muscle Punch',slot='Muscle',tier=1,damage=44,energy=12,cooldown=2.1,range=10,kind='single',knock=45,description='Heavy focused punch against one target'},
		{id='Brow',name='Brow Lock',slot='Brows',tier=1,damage=8,energy=13,cooldown=4.5,range=40,kind='precision',slow=2.1,description='Precision glare slows one distant target'},
		{id='Whip',name='Hair Grapple',slot='Hair',tier=1,damage=12,energy=16,cooldown=4,range=17,kind='pull',knock=25,description='Hair pulls nearby enemies toward you'},
		{id='Dodge',name='Quickstep',slot='Frame',tier=1,universal=true,energy=12,cooldown=3,kind='dodge',range=10,description='Universal evasive movement'},
	}
	C.AbilityById={}
	for _,a in ipairs(C.Abilities) do C.AbilityById[a.id]=a end
	C.Jobs={
		Delivery={name='PACKAGE DELIVERY',site='Mall',description='Sort and deliver parcels using matching destination codes at two to four changing businesses.',base=300,max=650},
		Taxi={name='TAXI DRIVER',site='Auto',description='Board two passengers, drive smoothly and confirm drop-offs. Comfort earns a tip.',base=400,max=850},
		Model={name='MODEL SHOOT',site='Barber',description='Four landmark shoots in random order. Hit the short gold window three times per venue. Beat the rival score.',base=500,max=2500},
		Fitness={name='FITNESS CIRCUIT',site='Gym',description='Run randomized gates, keep moving through checkpoints and complete a final workout.',base=350,max=850},
		Sponsor={name='SPONSOR CONTRACT',site='Clinic',description='Perform requested poses in three live commercials before each shoot timer expires. Requires 25 Status.',base=700,max=3000},
		Race={name='CITY GRAND PRIX',site='Auto',description='Two laps in a randomly selected direction. Beat the ghost rival in the same car.',base=850,max=2500},
		Tour={name='LANDMARK TOUR',site='Hotel',description='Frame moving photo subjects at four landmarks and take photos at the right moment.',base=550,max=1100},
		Cargo={name='MARINA EXPRESS',site='Marina',description='Load cargo into the correct capacity slots, then deliver shipments across the city.',base=550,max=1200},
		BreakIn={name='CLINIC BREAK-IN',site='Fight',description='Connect two fictional energy circuits before time runs out, collect the artifact and escape the pursuit.',base=1400,max=3000,crime=true,heat=30},
		BankHeist={name='BANK RAID',site='Fight',description='Connect three increasingly complex energy circuits, lose the police and deliver your loot.',base=3500,max=6000,crime=true,heat=50},
		TowerHeist={name='MOGG TOWER RAID',site='Fight',description='Recover a secret prototype from MOGG Tower. Connect four difficult energy circuits while avoiding the moving interference field, then escape the highest wanted level.',base=4500,max=8500,crime=true,heat=60},
	}
	C.JobOrder={'Delivery','Taxi','Model','Fitness','Sponsor','Race','Tour','Cargo','BreakIn','BankHeist','TowerHeist'}

	C.Jobs.Courier={name='VIP EXPRESS',site='Hotel',description='Match VIP gift labels at three changing businesses before time runs out.',base=650,max=1400}
	C.Jobs.Promo={name='STREET PROMOTER',site='Mall',description='React to changing pose requests from a director in three street performances.',base=500,max=1300}
	C.Jobs.Strength={name='STRENGTH SHOWCASE',site='Gym',description='Complete sets of alternating arm lifts with a controlled rhythm at three venues.',base=550,max=1500}
	C.Jobs.Patrol={name='VALET INSPECTION',site='Auto',description='Inspect fictional diagnostic indicators for three cars and select the correct repair category.',base=500,max=1350}
	C.Jobs.AuraRush={name='AURA LAB RAID',site='Fight',description='Connect three fictional energy circuits, collect the artifact and escape the pursuit.',base=2500,max=5500,crime=true,heat=40}
	C.Jobs.Campaign={name='TOWER CAMPAIGN',site='Tower',description='React to live commercial pose requests at three changing venues.',base=850,max=2000}
	for _,id in ipairs({'Courier','Promo','Strength','Patrol','AuraRush','Campaign'}) do table.insert(C.JobOrder,id) end
	C.Upgrades={Armor={name='Reinforced armor',price=2200},Engine={name='Sport engine',price=2800},Handling={name='Grip package',price=1700},Laser={name='Auto-lock laser',price=4500},Pulse={name='Auto-lock pulse cannon',price=7500}}
	local raidSpecs={
		{'Clinic','IMPLANT RECOVERY','Match fictional implant symbols, then collect a specimen.','scan',18,900,1700,'Jaw','Cheeks'},
		{'Barber','STYLE DISPLAY RAID','Shatter glowing display seals before the shutters close.','smash',24,800,1500,'Hair','Brows'},
		{'Mall','MEGA MALL GRAB','Break display seals at two counters and beat the security response.','smash',38,1600,3200,'Style','Eyes'},
		{'Auto','MOD CHIP RAID','Align a fictional tuning chip, then transport the crate.','tune',30,1500,3000,'Frame','Height'},
		{'Marina','DOCKSIDE MANIFEST','Find the correct colored cargo symbols and pack the recovered shipment.','scan',18,1000,1900,'Style','Frame'},
		{'Hotel','VIP COLLECTION','Memorize the suite emblem sequence and recover a gift.','memory',18,1100,2200,'Style','Hair'},
		{'Insurance','AURA ARCHIVE','Reproduce the archive emblem sequence before the terminal resets.','memory',18,900,1800,'Brows','Style'},
		{'Pawn','PAWN DISPLAY DASH','Break the marked aura seals and hand over the recovered cosmetics.','smash',24,850,1700,'Jaw','Style'},
		{'Bank','AURA RESERVE RAID','Synchronize the energy meter and defeat the security squad.','tune',50,3500,6000,'Eyes','Frame'},
		{'Tower','PROTOTYPE EXTRACTION','Connect the aura circuit and survive an elite security encounter.','circuit',60,4500,8500,'Eyes','Jaw'},
		{'Gym','IRON TEMPLE TRIAL','Overload the energy seal with timed strength bursts.','tune',32,1500,2900,'Muscle','Frame'},
		{'Fight','FIGHT CLUB TAKEOVER','Win a timed arena encounter against the security squad.','arena',40,1900,3600,'Muscle','Jaw'},
	}
	for _,v in ipairs(raidSpecs) do
		local id='Raid'..v[1]; C.Jobs[id]={name=v[2],site=v[1],description=v[3],raid=v[4],crime=true,heat=v[5],base=v[6],max=v[7],lootSlots={v[8],v[9]}}
		table.insert(C.JobOrder,id)
	end
	C.Jobs.BreakIn.raid='scan'; C.Jobs.BankHeist.raid='tune'; C.Jobs.AuraRush.raid='arena'; C.Jobs.TowerHeist.raid='circuit'
C.Jobs.BreakIn.site='Clinic'; C.Jobs.BankHeist.site='Bank'; C.Jobs.AuraRush.site='Gym'; C.Jobs.TowerHeist.site='Tower'
	C.Jobs.BreakIn.description='Match implant emblems and recover a specimen.'; C.Jobs.BankHeist.description='Synchronize the aura reserve and defeat the security squad.'; C.Jobs.AuraRush.description='Defeat the aura lab security squad and extract the prototype.'; C.Jobs.TowerHeist.description='Connect the aura circuit, defeat elite security and extract the prototype.'
	C.UpgradeOrder={'Armor','Engine','Handling','Laser','Pulse'}

	-- Fictional arcade circuit. Bits are north=1, east=2, south=4, west=8.
	C.Circuit={}
	function C.Circuit.rotate(mask)
		return bit32.band(bit32.lshift(mask,1),15)+bit32.rshift(mask,3)
	end
	function C.Circuit.scanner(board,serverNow)
		local elapsed=serverNow-board.epoch
		if elapsed<0 then return nil end
		local tick=math.floor(elapsed/board.period)
		if elapsed-tick*board.period>=board.period*.68 then return nil end
		return (board.phase+tick*board.direction)%board.size+1
	end
	function C.Circuit.trace(board)
		local n=board.size; local row,col,entry=board.startRow,1,8; local powered={}
		for _=1,n*n do
			local index=(row-1)*n+col
			local mask=board.masks[index]
			if not mask or powered[index] or bit32.band(mask,entry)==0 then return powered,false end
			powered[index]=true
			local exit=mask-entry
			if exit==1 then row-=1; entry=4
			elseif exit==2 then col+=1; entry=8
			elseif exit==4 then row+=1; entry=1
			elseif exit==8 then col-=1; entry=2
			else return powered,false end
			if col==n+1 then return powered,row==board.exitRow and exit==2 end
			if row<1 or row>n or col<1 or col>n then return powered,false end
		end
		return powered,false
	end
	C.ShopNames={Tower='MOGG TOWER',Hotel='WATERFRONT HOTEL',Marina='MARINA SERVICES',Jobs='CITY JOBS',Clinic='JAWLINE CLINIC',Barber='BARBERSHOP',Gym='IRON TEMPLE GYM',Mall='MOGG MEGA MALL',Auto='AUTO SHOP',Pawn='PAWN SHOP',Insurance='MOGG INSURANCE',Bank='AURA BANK',Fight='FIGHT CLUB'}
	-- Permanent career progression is separate from the transient Mogg combat score.
C.Progress={}
local P=C.Progress
P.MaxLevel=50
P.Keys={'mog','jobs','raids','escapes','guards','pvp','thefts'}
function P.XPFor(level)
	local n=math.clamp(math.floor(level)-1,0,P.MaxLevel-1)
	return 100*n+25*n*n
end
function P.Level(xp)
	xp=math.max(0,tonumber(xp) or 0)
	local level=1
	while level<P.MaxLevel and xp>=P.XPFor(level+1) do level+=1 end
	return level
end
function P.Rank(level)
	return level>=40 and 'CITY LEGEND' or level>=25 and 'MOGG ELITE' or level>=15 and 'ICON' or level>=8 and 'CONTENDER' or level>=4 and 'RISING STAR' or 'ROOKIE'
end
function P.JobLevel(id)
	local def=C.Jobs[id]
	if not def then return 1 end
	if def.crime then
		local heat=def.heat or 0
		return heat>=60 and 10 or heat>=50 and 7 or heat>=30 and 4 or 2
	end
	return ({Race=3,Sponsor=4,Campaign=5})[id] or 1
end
function P.ItemLevel(item)
	return ({1,1,2,4,7,12,18})[item.tier] or 1
end
function P.Daily(day)
	local third=({
		{id='raid',key='raids',title='RAID RUNNER',target=1,xp=100,cash=500},
		{id='escape',key='escapes',title='BREAK CONTACT',target=1,xp=90,cash=400},
		{id='guards',key='guards',title='SECURITY CHECK',target=3,xp=100,cash=450}
	})[day%3+1]
	return {
		{id='mog',key='mog',title='STREET PRESENCE',target=5+day%3,xp=75,cash=300},
		{id='jobs',key='jobs',title='CITY WORKER',target=2,xp=120,cash=500},
		third
	}
end
P.Achievements={
	{id='firstmog',key='mog',title='FIRST IMPRESSION',target=1,xp=25,cash=100},
	{id='mog25',key='mog',title='STREET REGULAR',target=25,xp=150,cash=600},
	{id='mog100',key='mog',title='MOGG MACHINE',target=100,xp=350,cash=1800},
	{id='firstjob',key='jobs',title='FIRST PAYCHECK',target=1,xp=50,cash=200},
	{id='jobs10',key='jobs',title='CITY PROFESSIONAL',target=10,xp=180,cash=900},
	{id='jobs50',key='jobs',title='HARD WORK PAYS',target=50,xp=450,cash=2500},
	{id='firstRaid',key='raids',title='FIRST SCORE',target=1,xp=100,cash=350},
	{id='raids10',key='raids',title='RAID MASTER',target=10,xp=350,cash=2000},
	{id='escapes5',key='escapes',title='OUT OF SIGHT',target=5,xp=180,cash=900},
	{id='firstCar',key='cars',title='FIRST SET OF WHEELS',target=1,xp=60,cash=250},
	{id='allCars',key='cars',title='FULL GARAGE',target=4,xp=250,cash=1500},
	{id='firstPvp',key='pvp',title='WORTHY RIVAL',target=1,xp=70,cash=250},
	{id='level10',key='level',title='LOCAL ICON',target=10,xp=200,cash=1500},
	{id='level25',key='level',title='MOGG ELITE',target=25,xp=500,cash=3500},
	{id='level50',key='level',title='CITY LEGEND',target=50,xp=0,cash=10000}
}
function C.Starter()
		local d={cash=C.StartCash,bank=0,raceBest=0,raceBestVersion=2,owned={},equipped={},insured={},cars={},tuning={},wins=0,mission=false,pendingPursuit=false,protectionExpires=0,progress={xp=0,stats={},daily={day=0,counts={},claimed={}},claimed={}}}
		for _,slot in ipairs(C.Slots) do local id=slot..'_1'; d.owned[id]=true; d.equipped[slot]=id end
		return d
	end
	function C.Stats(d)
		local p,a,s=0,0,0
		for _,slot in ipairs(C.Slots) do
			local item=C.Items[d.equipped[slot]]
			if item and d.owned[item.id] then
				if item.category=='PSL' then p=p+item.bonus elseif item.category=='Appeal' then a=a+item.bonus else s=s+item.bonus end
			end
		end
		local carStatus=0
		for id in pairs(d.cars) do if C.Cars[id] then carStatus=carStatus+C.Cars[id].status end end
		-- Saturating wealth: no infinite stat growth from cash. Cash plus bank balance counts.
		local wealth=math.floor(65*(1-math.exp(-(d.cash+d.bank)/18000)))
		return math.min(100,s+carStatus+wealth),math.min(100,p),math.min(100,a)
	end
	function C.Level(d,aura)
		local s,p,a=C.Stats(d)
		return math.floor((s+p+a)/3+(aura or 0)+.5)
	end
	function C.Wanted(level)
		local n=0
		for i,v in ipairs(C.Thresholds) do if level>=v then n=i end end
		return n
	end
	-- Every tier changes something besides the Mogg score. All values derive from equipped, owned cosmetics.
	function C.Tier(d,slot)
		local i=C.Items[d.equipped[slot]]
		return i and i.slot==slot and d.owned[i.id] and i.tier or 1
	end
	function C.Perks(d)
		local f,h,m,b,hair,ch,style=C.Tier(d,'Frame')-1,C.Tier(d,'Height')-1,C.Tier(d,'Muscle')-1,C.Tier(d,'Brows')-1,C.Tier(d,'Hair')-1,C.Tier(d,'Cheeks')-1,C.Tier(d,'Style')-1
		return {maxHealth=100+12*f+9*h,walkBonus=.45*h,damage=1+.025*m,resist=.03*ch,regen=10+1.25*hair,cooldown=1-.035*b,mogReward=1+.05*style,knockResist=1-.07*f}
	end
	function C.AbilityStats(d,id)
		local a=C.AbilityById[id]; if not a then return nil end
		local t=a.universal and 1 or C.Tier(d,a.slot); local p=C.Perks(d)
		return {tier=t,unlocked=t>=a.tier,damage=(a.damage or 0)*C.TierDamage[t]*p.damage,energy=a.energy,
			cooldown=a.cooldown*(a.universal and 1 or p.cooldown),range=(a.range or 0)*(1+.035*(t-1)),
			knock=(a.knock or 0)*(1+.05*(t-1)),duration=a.duration and a.duration*(1+.08*(t-1)) or 0,
			slow=a.slow and a.slow*(1+.12*(t-1)) or nil,shieldReduction=id=='Shield' and (.55+.025*(t-1)) or 0}
	end
	function C.ItemPerk(item)
		local n=item.tier-1; local pct=math.floor((C.TierDamage[item.tier]-1)*100+.5)
		if item.slot=='Eyes' then return 'Laser +'..pct..'% damage / range +'..math.floor(n*3.5+.5)..'%'
		elseif item.slot=='Jaw' then return 'Jaw Slam +'..pct..'% damage / +'..n*5 ..'% knockback'
		elseif item.slot=='Cheeks' then return 'Damage reduction '..n*3 ..'% / stronger shield duration'
		elseif item.slot=='Brows' then return 'All cooldowns -'..math.floor(n*3.5+.5)..'% / Brow Lock'
		elseif item.slot=='Hair' then return string.format('Energy regen +%.2f/s / Hair Grapple',n*1.25)
		elseif item.slot=='Frame' then return '+'..n*12 ..' max HP / knockback resist '..n*7 ..'%'
		elseif item.slot=='Muscle' then return 'All damage +'..math.floor(n*2.5+.5)..'% / Muscle Punch +'..pct..'%'
		elseif item.slot=='Height' then return string.format('+%d max HP / +%.2f walk speed',n*9,n*.45)
		else return 'Mog cash +'..n*5 ..'% / sponsorship income' end
	end
	return C
end
local function loadConfig()
	local module=RS:FindFirstChild('MoggConfig') or RS:WaitForChild('MoggConfig',5)
	if module and module:IsA('ModuleScript') then
		local ok,value=pcall(require,module)
		if ok and type(value)=='table' and value.Version=='2.5' and type(value.Circuit)=='table' and type(value.Starter)=='function' and type(value.Stats)=='function' then return value end
		warn('[Mogg 2.5] MoggConfig could not be loaded:',tostring(value))
	else warn('[Mogg 2.5] MoggConfig missing or wrong instance type') end
	-- Local copy of exactly the same configuration. No client-authoritative state.
	return builtinConfig()
end
local C=loadConfig()
gui:SetAttribute('BootPhase','Config loaded; waiting for server')
print('[Mogg 2.5] Client configuration loaded:',C.Version)
local remote,request,update
local started=os.clock(); local notified=false
repeat
	remote=RS:FindFirstChild('MoggGameplay')
	request=remote and remote:FindFirstChild('Request')
	update=remote and remote:FindFirstChild('Update')
	if request and update and request:IsA('RemoteEvent') and update:IsA('RemoteEvent') and remote:GetAttribute('ServerReady')==true then break end
	local phase=RS:GetAttribute('MoggGameplayBoot') or 'Server has not started'
	boot.Text='MOGG CITY 2.5\n'..tostring(phase)..'\nWaiting for gameplay connection'
	if not notified and os.clock()-started>12 then notified=true; warn('[Mogg 2.5] Still waiting for server:',phase) end
	task.wait(.5)
until not gui.Parent
if not gui.Parent then return end
boot.Text='MOGG CITY 2.5\nBuilding HUD...'
gui:SetAttribute('BootPhase','Building HUD')
print('[Mogg 2.5] Building HUD')

local palette={base=Color3.fromRGB(20,20,20),card=Color3.fromRGB(32,32,32),line=Color3.fromRGB(62,62,62),text=Color3.fromRGB(246,246,246),muted=Color3.fromRGB(172,172,172),gold=Color3.fromRGB(225,225,225),teal=Color3.fromRGB(202,202,202),blue=Color3.fromRGB(186,186,186),green=Color3.fromRGB(211,211,211),red=Color3.fromRGB(194,194,194)}
-- Mobile uses landscape, standard Roblox thumbstick/jump and touch-first combat.
if UIS.TouchEnabled then pcall(function() playerGui.ScreenOrientation=Enum.ScreenOrientation.LandscapeSensor end) end
local function new(class,props,parent)
	local o=Instance.new(class); for k,v in pairs(props or {}) do o[k]=v end; o.Parent=parent; return o
end
local function rounded(o,r) new('UICorner',{CornerRadius=UDim.new(0,r or 7)},o) end
local function line(o,col) new('UIStroke',{Color=col or palette.line,Thickness=1,Transparency=.15},o) end
local function frame(parent,pos,size,col)
	local f=new('Frame',{Position=pos,Size=size,BackgroundColor3=col or palette.card,BorderSizePixel=0},parent); rounded(f); return f
end
local function label(parent,text,pos,size,font,col,align)
	return new('TextLabel',{Position=pos,Size=size,BackgroundTransparency=1,Text=text or '',TextColor3=col or palette.text,Font=font or Enum.Font.GothamMedium,TextSize=14,TextXAlignment=align or Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},parent)
end
local function button(parent,text,pos,size,fn,col)
	local upper=string.upper(text or '')
	local bg=palette.line
	if upper:match('^BUY') then bg=Color3.fromRGB(37,103,64)
	elseif upper:find('RAID',1,true) and not upper:find('CANCEL',1,true) then bg=Color3.fromRGB(130,48,48)
	elseif upper:match('^CLAIM$') then bg=Color3.fromRGB(37,103,64) end
	local b=new('TextButton',{Text=text,Position=pos,Size=size,BackgroundColor3=bg,TextColor3=palette.text,Font=Enum.Font.GothamBold,TextSize=13,BorderSizePixel=0,AutoButtonColor=true},parent); rounded(b,5); if fn then b.Activated:Connect(fn) end; return b
end
local function formatMoney(v)
	local str=tostring(math.floor(tonumber(v) or 0)); return '$'..str:reverse():gsub('(%d%d%d)','%1,'):reverse():gsub('^,','')
end
local function timeText(t) t=math.max(0,math.ceil(t or 0)); return string.format('%02d:%02d',math.floor(t/60),t%60) end
local function rarityColor(t) return Color3.fromHex(C.Colors[t] or C.Colors[1]) end
local function laserColor(t) return t==1 and Color3.fromRGB(255,77,64) or rarityColor(t) end
local state=nil; local combatPerks=nil; local combatStats={}; local lastStateAt=os.clock(); local menuKind=nil; local noticeAt=0; local captureUntil=0
local scalers={}
local function scalable(panel,baseWidth,baseHeight) scalers[#scalers+1]={object=new('UIScale',{Scale=1},panel),w=baseWidth,h=baseHeight} end
-- UI uses a single bounded scaling factor; narrow screens get smaller panels and scrollable lists.
local function scaleGui()
	local cam=W.CurrentCamera; if not cam then return end
	local vp=cam.ViewportSize; for _,v in ipairs(scalers) do v.object.Scale=math.clamp(math.min(vp.X/v.w,vp.Y/v.h),.40,1) end
end
scaleGui()
local cameraConnection
local function watchCamera()
	if cameraConnection then cameraConnection:Disconnect() end
	local cam=W.CurrentCamera; if cam then cameraConnection=cam:GetPropertyChangedSignal('ViewportSize'):Connect(scaleGui) end; scaleGui()
end
W:GetPropertyChangedSignal('CurrentCamera'):Connect(watchCamera); watchCamera()
local hud=frame(gui,UDim2.fromOffset(12,48),UDim2.fromOffset(212,187),palette.base); hud.BackgroundTransparency=.24; line(hud)
local cash=label(hud,'$...',UDim2.fromOffset(9,5),UDim2.fromOffset(108,24),Enum.Font.GothamBold,palette.gold); cash.TextSize=19
local level=label(hud,'MOGG —',UDim2.fromOffset(112,5),UDim2.fromOffset(91,24),Enum.Font.GothamBlack,palette.text,Enum.TextXAlignment.Right); level.TextSize=16
local stats={}
local function stat(name,x,col)
	local title=label(hud,name,UDim2.fromOffset(x,32),UDim2.fromOffset(64,13),Enum.Font.GothamBold,col,Enum.TextXAlignment.Center); title.TextSize=10
	local val=label(hud,'—',UDim2.fromOffset(x,44),UDim2.fromOffset(64,16),Enum.Font.GothamMedium,palette.text,Enum.TextXAlignment.Center); val.TextSize=12
	local track=frame(hud,UDim2.fromOffset(x+5,62),UDim2.fromOffset(54,3),palette.line); track.ClipsDescendants=true
	local fill=frame(track,UDim2.fromScale(0,0),UDim2.fromScale(0,1),col); rounded(fill,2)
	stats[name]={val=val,fill=fill}
end
stat('STATUS',7,palette.gold); stat('PSL',74,palette.blue); stat('APPEAL',141,palette.green)
local auraLabel=label(hud,'AURA +0',UDim2.fromOffset(9,69),UDim2.fromOffset(83,17),Enum.Font.GothamBold,palette.teal); auraLabel.TextSize=11
local inventoryButton,abilityButton
local statusText=label(hud,'Connecting...',UDim2.fromOffset(9,88),UDim2.fromOffset(194,16),Enum.Font.GothamMedium,palette.muted); statusText.TextSize=10
local pursuit=frame(gui,UDim2.new(.5,0,0,48),UDim2.fromOffset(236,44),palette.base); pursuit.AnchorPoint=Vector2.new(.5,0); pursuit.BackgroundTransparency=.2; line(pursuit,palette.red); pursuit.Visible=false
local star=label(pursuit,'★ ★ ★',UDim2.fromOffset(8,3),UDim2.fromOffset(140,18),Enum.Font.GothamBold,palette.gold); star.TextSize=15
local pursuitTitle=label(pursuit,'MOGG POLICE',UDim2.fromOffset(8,21),UDim2.fromOffset(145,17),Enum.Font.GothamBlack,palette.text); pursuitTitle.TextSize=11
local timer=label(pursuit,'02:00',UDim2.fromOffset(152,4),UDim2.fromOffset(75,35),Enum.Font.GothamBold,palette.red,Enum.TextXAlignment.Right); timer.TextSize=23
local notice=frame(gui,UDim2.new(.5,0,.74,0),UDim2.fromOffset(490,42),palette.base); notice.AnchorPoint=Vector2.new(.5,.5); line(notice,palette.gold); notice.Visible=false
local noticeText=label(notice,'',UDim2.fromOffset(12,4),UDim2.new(1,-24,1,-8),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center); noticeText.TextWrapped=true; noticeText.TextTruncate=Enum.TextTruncate.None
local function notify(text)
	noticeText.Text=tostring(text); notice.Visible=true; noticeAt=os.clock()+4.5
end
-- A separate queued toast for actual achievements and completed contracts.
local achievementToast={}
do
	local y=UIS.TouchEnabled and -18 or -112
	local target=UDim2.new(.5,0,1,y)
	local panel=frame(gui,target,UDim2.fromOffset(320,48),palette.base)
	panel.Name='AchievementToast'; panel.AnchorPoint=Vector2.new(.5,1); panel.BackgroundTransparency=.12
	panel.ZIndex=35; panel.Visible=false; panel.Active=false; line(panel)
	local symbol=label(panel,'✓',UDim2.fromOffset(8,3),UDim2.fromOffset(30,42),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center)
	symbol.TextSize=22; symbol.ZIndex=36
	local title=label(panel,'',UDim2.fromOffset(44,4),UDim2.new(1,-52,1,-8),Enum.Font.GothamBold,palette.text)
	title.TextSize=13; title.TextWrapped=true; title.TextTruncate=Enum.TextTruncate.None; title.ZIndex=36
	scalable(panel,700,390)
	local queue={}; local current=nil; local remaining=0; local animation=nil
	function achievementToast.push(name)
		if type(name)~='string' or name=='' then return end
		table.insert(queue,name)
	end
	function achievementToast.progress(previous,nextState)
		if not previous or not previous.progress or not nextState.progress then return end
		local prior={}
		for _,rows in ipairs({previous.progress.daily or {},previous.progress.achievements or {}}) do
			for _,q in ipairs(rows) do prior[q.id]=q end
		end
		for index,rows in ipairs({nextState.progress.daily or {},nextState.progress.achievements or {}}) do
			for _,q in ipairs(rows) do
				local before=prior[q.id]
				if before and before.value<before.target and q.value>=q.target and not q.claimed then
					achievementToast.push((index==1 and 'Daily Challenge: ' or '')..q.title)
				end
			end
		end
	end
	function achievementToast.notice(text)
		if type(text)~='string' then return end
		-- Server emits this format only after paying a completed contract.
		local name=text:match('^(.-) COMPLETE! %+%$')
		if not name then
			name=text:match('^STOLEN VEHICLE UNLOCKED: (.-) /')
			if name then name='Vehicle Unlocked: '..name
			elseif text:match('^ESCAPED!') then name='Police Escape'
			elseif text:match('^BOUNTY CLAIMED:') then name='Bounty Claimed' end
		end
		if name then achievementToast.push(name) end
	end
	function achievementToast.render(dt,blocked)
		if blocked then
			if animation then animation:Cancel(); animation=nil end
			panel.Visible=false; return
		end
		if current then
			remaining-=math.min(dt,.25)
			if remaining<=0 then current=nil; panel.Visible=false end
		end
		if not current and #queue>0 then
			current=table.remove(queue,1); remaining=3.6
			title.Text='Achievement Unlocked: '..current
			panel.Position=UDim2.new(.5,0,1,y+12); panel.Visible=true
			if animation then animation:Cancel() end
			animation=Tween:Create(panel,TweenInfo.new(.18,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Position=target}); animation:Play()
		elseif current and not panel.Visible then
			panel.Position=target; panel.Visible=true
		end
	end
end
local crosshair=label(gui,'+',UDim2.fromScale(.5,.5),UDim2.fromOffset(25,25),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center); crosshair.AnchorPoint=Vector2.new(.5,.5); crosshair.TextSize=20; crosshair.TextTransparency=.28
if UIS.TouchEnabled then crosshair.TextTransparency=.05; crosshair.TextStrokeTransparency=.35; crosshair.ZIndex=9 end
local hotbar=frame(gui,UDim2.new(.5,0,1,-18),UDim2.fromOffset(418,82),palette.base); hotbar.AnchorPoint=Vector2.new(.5,1); hotbar.BackgroundTransparency=.25; line(hotbar)
local energy=label(hotbar,'AURA ENERGY —',UDim2.fromOffset(8,2),UDim2.fromOffset(194,13),Enum.Font.GothamBold,palette.teal); energy.TextSize=11
local hp=label(hotbar,'HP —',UDim2.fromOffset(212,2),UDim2.fromOffset(198,13),Enum.Font.GothamBold,palette.red,Enum.TextXAlignment.Right); hp.TextSize=11
local energyTrack=frame(hotbar,UDim2.fromOffset(8,16),UDim2.fromOffset(194,3),palette.line); energyTrack.ClipsDescendants=true
local energyFill=frame(energyTrack,UDim2.fromScale(0,0),UDim2.fromScale(1,1),palette.teal)
local healthTrack=frame(hotbar,UDim2.fromOffset(212,16),UDim2.fromOffset(198,3),palette.line); healthTrack.ClipsDescendants=true
local healthFill=frame(healthTrack,UDim2.fromScale(0,0),UDim2.fromScale(1,1),palette.red)
local hotkeys={Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three,Enum.KeyCode.Four,Enum.KeyCode.Five,Enum.KeyCode.Six,Enum.KeyCode.Seven}
local hotIds={'Laser','Jaw','Charge','Stomp','Smash','Brow','Whip'}
local hotButtons={}; local mobile={slot=2,map=true}; local localCooldown={}; local holding=nil; local holdToken=nil; local nextLaser=0
local short={Laser='LASER',Jaw='JAW',Charge='CHARGE',Stomp='STOMP',Shield='SHIELD',Smash='PUNCH',Brow='LOCK',Whip='GRAPPLE',Dodge='DODGE'}
local function currentTier(slot)
	local item=state and C.Items[state.equipped[slot]]; return item and item.tier or 0
end
local function rig()
	local char=player.Character; local h=char and char:FindFirstChildOfClass('Humanoid'); local r=char and char:FindFirstChild('HumanoidRootPart')
	return char,h,r
end
local function inCar()
	local _,h=rig(); local seat=h and h.SeatPart; return not not (seat and seat.Parent and seat.Parent:GetAttribute('MoggVehicle')==true)
end
local fxRoot=W:FindFirstChild('MoggLocalCombatFX'); if fxRoot then fxRoot:Destroy() end
fxRoot=new('Folder',{Name='MoggLocalCombatFX'},W)
local fxCount=0
local function fxPart(name,colour)
	return new('Part',{Name=name,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Material=Enum.Material.Neon,Color=colour,Transparency=1,Size=Vector3.new(.1,.1,.1)},fxRoot)
end
local predicted={fxPart('LocalLaserLeft',palette.red),fxPart('LocalLaserRight',palette.red)}
local function beam(part,a,b,width,col)
	local delta=b-a; if delta.Magnitude<.05 then part.Transparency=1; return end
	part.Color=col:Lerp(Color3.new(1,1,1),.38); part.Size=Vector3.new(width,width,delta.Magnitude); part.CFrame=CFrame.lookAt((a+b)/2,b); part.Transparency=0
end
local function eyeOrigin(head,side)
	-- Read the actual equipped cosmetic rather than duplicating its position.
	-- Both the local predicted beam and other players' beams use this function.
	local char=head.Parent
	local cosmetics=char and char:FindFirstChild('MoggCosmetics')
	local core=cosmetics and cosmetics:FindFirstChild(side<0 and 'HunterEyeCoreLeft' or 'HunterEyeCoreRight')
	if core and core:IsA('BasePart') then
		return core.CFrame:PointToWorldSpace(Vector3.new(0,0,-core.Size.Z*.5-.015))
	end
	-- Starter eyes (no visible upgrade) and older server versions.
	return head.CFrame:PointToWorldSpace(Vector3.new(side*head.Size.X*.23,head.Size.Y*.12,-head.Size.Z*.5-.17))
end
-- Native camera-facing beams add a wide colored halo without extra light sources.
local halos={}
for i=1,2 do
	local a=fxPart('LaserOrigin'..i,palette.red); local b=fxPart('LaserEnd'..i,palette.red)
	local aa=new('Attachment',{},a); local bb=new('Attachment',{},b)
	local visual=new('Beam',{Attachment0=aa,Attachment1=bb,FaceCamera=true,LightEmission=1,LightInfluence=0,Segments=1,Width0=.65,Width1=.65,Transparency=NumberSequence.new(.2),Enabled=false},a)
	halos[i]={a=a,b=b,beam=visual}
end
local function hideBeam() for i,p in ipairs(predicted) do p.Transparency=1; halos[i].beam.Enabled=false end end
local aimParams=RaycastParams.new(); aimParams.FilterType=Enum.RaycastFilterType.Exclude; aimParams.RespectCanCollide=true; aimParams.IgnoreWater=true
local aimCache={at=0,target=nil,locked=false}
local function aimPoint()
	local cam=W.CurrentCamera; if not cam then return Vector3.zero,false end
	local vp=cam.ViewportSize; local cursor=not UIS.TouchEnabled and UIS.MouseEnabled and UIS.MouseBehavior==Enum.MouseBehavior.Default and UIS:GetMouseLocation() or Vector2.new(vp.X*.5,vp.Y*.5)
	local ray=cam:ViewportPointToRay(cursor.X,cursor.Y)
	local char,_,r=rig(); local filter={fxRoot}; if char then filter[#filter+1]=char end
	aimParams.FilterDescendantsInstances=filter
	local result=W:Raycast(ray.Origin,ray.Direction*500,aimParams)
	local point=result and result.Position or ray.Origin+ray.Direction*500
	-- Raw aim updates every render frame; only the expensive candidate scan is throttled.
	if r then
		local head=char:FindFirstChild('Head') or r; local now=os.clock()
		if now>=aimCache.at then
			aimCache.at=now+.075; aimCache.target=nil
			local best=math.huge
			local function consider(target,ignore,police)
				if not target then return end
				local worldDistance=(target.Position-head.Position).Magnitude; if worldDistance>116 then return end
				local screen,visible=cam:WorldToViewportPoint(target.Position); if not visible or screen.Z<=0 then return end
				local distance=(Vector2.new(screen.X,screen.Y)-cursor).Magnitude
				local limit=UIS.TouchEnabled and math.clamp(vp.Y*.095,24,58) or math.clamp(vp.Y*(police and .145 or .085),police and 70 or 35,police and 150 or 82)
				if police and worldDistance<23 then limit=limit*1.35 end
				if distance>limit then return end
				local score=distance+(police and 0 or 20)+worldDistance*.12
				if score>=best then return end
				aimParams.FilterDescendantsInstances={char,fxRoot,ignore}
				if not W:Raycast(head.Position,target.Position-head.Position,aimParams) then best=score; aimCache.target=target end
			end
			local actors=W:FindFirstChild('MoggGameplayNPCs')
			if actors then for _,m in ipairs(actors:GetChildren()) do
				local police=m:GetAttribute('Police') and m:GetAttribute('MoggPoliceTarget')==player.UserId
				if (police or (UIS.TouchEnabled and not m:GetAttribute('Police'))) and not m:GetAttribute('Airborne') and (m:GetAttribute('Health') or 0)>0 then
					consider(m:FindFirstChild('Head') or m.PrimaryPart,m,police)
				end
			end end
			local traffic=W:FindFirstChild('MoggTraffic')
			if traffic and state and state.wanted>0 then for _,m in ipairs(traffic:GetChildren()) do if m:IsA('Model') and m:GetAttribute('MoggPoliceTarget')==player.UserId and (m:GetAttribute('MoggPoliceHealth') or 0)>0 then consider(m.PrimaryPart,m,true) end end end
			for _,other in ipairs(Players:GetPlayers()) do if other~=player then local c=other.Character; local h=c and c:FindFirstChildOfClass('Humanoid'); local target=c and (c:FindFirstChild('Head') or c:FindFirstChild('HumanoidRootPart')); if h and h.Health>0 and target then consider(target,c,false) end end end
		end
		local target=aimCache.target
		if target and target.Parent then
			local owner=target.Parent
			if not owner:GetAttribute('Airborne') and (owner:GetAttribute('Health') or owner:GetAttribute('MoggPoliceHealth') or 1)>0 then
				aimParams.FilterDescendantsInstances={char,fxRoot,owner}
				local screen,visible=cam:WorldToViewportPoint(target.Position)
				if (not UIS.TouchEnabled or (visible and (Vector2.new(screen.X,screen.Y)-cursor).Magnitude<=math.clamp(vp.Y*.12,30,70))) and not W:Raycast(head.Position,target.Position-head.Position,aimParams) then return target.Position,true,cursor end
			end
		end
	end
	return point,false,cursor
end
local function canCast(id)
	local a=C.AbilityById[id]; local _,h=rig()
	if not state or not a or not h or h.Health<=0 or menuKind or inCar() or os.clock()<captureUntil or (state.job and state.job.frozen) then return false end
	if (state.disrupted or 0)>(os.clock()-lastStateAt) and id~='Shield' and id~='Dodge' then return false end
	local stat=combatStats[id]; return stat and stat.unlocked and state.energy>=stat.energy
end
local localActionUntil=0
local function cast(id,point)
	if not canCast(id) then return end
	local a=C.AbilityById[id]; local now=os.clock(); if now<(localCooldown[id] or 0) or (a.kind~='dodge' and a.kind~='shield' and now<localActionUntil) then return end
	local stat=combatStats[id]
	localCooldown[id]=now+stat.cooldown; state.energy=math.max(0,state.energy-stat.energy)
	if a.kind~='laser' then localActionUntil=now+((id=='Jaw' or id=='Smash' or id=='Stomp' or id=='Charge') and .30 or .20) end
	local aim=point or aimPoint()
	if id=='Dodge' then
		local _,h,r=rig(); if not r then return end
		local direction=h.MoveDirection
		if direction.Magnitude<.05 then direction=r.CFrame.LookVector end
		aim=r.Position+direction*15
	end
	request:FireServer('Ability',id,aim)
	return true
end
-- Touch laser: the firing finger is also a camera drag surface.
local function stopHolding()
	holding=nil; holdToken=nil; hideBeam()
	local a=mobile.laserAim; mobile.laserAim=nil
	if a then
		local cam=a.cam
		if cam==W.CurrentCamera and cam.CameraType==Enum.CameraType.Scriptable and not player:GetAttribute('MoggMissionCamera') then
			if a.subject and a.subject.Parent then cam.CameraSubject=a.subject end
			cam.CameraType=a.kind
		end
	end
end
function mobile.beginAim(input)
	if not UIS.TouchEnabled or input.UserInputType~=Enum.UserInputType.Touch then return end
	local cam=W.CurrentCamera; local _,h,r=rig()
	if not cam or not h or not r or cam.CameraType==Enum.CameraType.Scriptable then return end
	local look=cam.CFrame.LookVector
	local focus=cam.Focus.Position
	local offset=focus-r.Position
	if offset.Magnitude>7 then offset=Vector3.new(0,2,0); focus=r.Position+offset end
	local distance=math.clamp((cam.CFrame.Position-focus).Magnitude,.5,20)
	mobile.laserAim={cam=cam,kind=cam.CameraType,subject=cam.CameraSubject,yaw=math.atan2(-look.X,-look.Z),pitch=math.asin(math.clamp(look.Y,-1,1)),distance=distance,offset=offset,positions={[input]=Vector2.new(input.Position.X,input.Position.Y)}}
	cam.CameraType=Enum.CameraType.Scriptable
	aimCache.at=0
end
function mobile.updateAim()
	local a=mobile.laserAim
	if not a then return end
	local cam=W.CurrentCamera; local char,h,r=rig()
	if cam~=a.cam or not h or h.Health<=0 or not r or player:GetAttribute('MoggMissionCamera') then stopHolding(); return end
	local focus=r.Position+a.offset
	local rotation=CFrame.fromOrientation(a.pitch,a.yaw,0)
	local desired=focus-rotation.LookVector*a.distance
	local delta=desired-focus
	if delta.Magnitude>.01 then
		local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances={char,fxRoot}; params.RespectCanCollide=true; params.IgnoreWater=true
		local hit=W:Raycast(focus,delta,params)
		if hit then desired=focus+delta.Unit*math.max(.25,hit.Distance-.35) end
	end
	cam.CFrame=CFrame.lookAt(desired,desired+rotation.LookVector); cam.Focus=CFrame.new(focus)
end
UIS.TouchStarted:Connect(function(input,processed)
	local a=mobile.laserAim
	if a and not processed and input~=holdToken and input.Position.X>a.cam.ViewportSize.X*.45 then
		a.positions[input]=Vector2.new(input.Position.X,input.Position.Y)
	end
end)
UIS.TouchMoved:Connect(function(input)
	local a=mobile.laserAim
	if not a then return end
	local previous=a.positions[input]
	if not previous then return end
	local position=Vector2.new(input.Position.X,input.Position.Y)
	local delta=position-previous; a.positions[input]=position
	local sensitivity=2.8/math.max(300,a.cam.ViewportSize.Y)
	a.yaw-=delta.X*sensitivity
	a.pitch=math.clamp(a.pitch-delta.Y*sensitivity,-1.25,1.15)
	aimCache.at=0
end)
UIS.TouchEnded:Connect(function(input)
	local a=mobile.laserAim
	if a then a.positions[input]=nil end
	if input==holdToken then stopHolding() end
end)
local function startSlot(i,token)
	local id=hotIds[i] or (i==8 and 'Dodge' or i==9 and 'Shield'); if not id then return end; if id=='Laser' then
		if canCast(id) then
			holding=id; holdToken=token; nextLaser=os.clock()
			if token then mobile.beginAim(token) end
			if cast(id) then nextLaser=localCooldown[id] end
		end
	else cast(id) end
end
for i=1,#hotIds do
	local b=button(hotbar,'',UDim2.fromOffset(7+(i-1)*58,24),UDim2.fromOffset(54,39),nil,palette.card); line(b)
	local k=label(b,tostring(i),UDim2.fromOffset(3,1),UDim2.fromOffset(12,10),Enum.Font.GothamBold,palette.muted); k.TextSize=10
	local title=label(b,short[hotIds[i]],UDim2.fromOffset(2,11),UDim2.new(1,-4,0,14),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center); title.TextSize=10
	local info=label(b,'READY',UDim2.fromOffset(2,25),UDim2.new(1,-4,0,11),Enum.Font.GothamMedium,palette.teal,Enum.TextXAlignment.Center); info.TextSize=10
	hotButtons[i]={button=b,title=title,info=info}
	b.InputBegan:Connect(function(input)
		if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then startSlot(i,input) end
	end)
	b.InputEnded:Connect(function(input) if holdToken==input then stopHolding() end end)
end
local dodgeHint=button(hotbar,'X  DODGE',UDim2.fromOffset(7,65),UDim2.fromOffset(199,15),function() cast('Dodge') end,palette.card); dodgeHint.TextSize=10
local shieldHint=button(hotbar,'V  SHIELD',UDim2.fromOffset(212,65),UDim2.fromOffset(199,15),function() cast('Shield') end,palette.card); shieldHint.TextSize=10
-- Scrollable shop/inventory panel. The server verifies all shop distances again.
local modal=frame(gui,UDim2.fromScale(.5,.5),UDim2.fromOffset(620,476),palette.base); modal.AnchorPoint=Vector2.new(.5,.5); line(modal,palette.gold); modal.Visible=false; modal.ZIndex=10
local modalTitle=label(modal,'INVENTORY',UDim2.fromOffset(17,12),UDim2.fromOffset(520,30),Enum.Font.GothamBlack,palette.text); modalTitle.TextSize=23; modalTitle.ZIndex=11
local modalSub=label(modal,'',UDim2.fromOffset(17,47),UDim2.fromOffset(588,18),Enum.Font.GothamMedium,palette.muted); modalSub.TextSize=12; modalSub.ZIndex=11
local list=new('ScrollingFrame',{Position=UDim2.fromOffset(14,79),Size=UDim2.new(1,-28,1,-93),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=6,ScrollBarImageColor3=palette.gold,ClipsDescendants=true,ZIndex=11},modal)
local layout=new('UIListLayout',{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,6)},list)
new('UIPadding',{PaddingRight=UDim.new(0,7),PaddingBottom=UDim.new(0,8)},list)
local rowOrder=0; local signature=''; local renderMenu
local function closeMenu() menuKind=nil; modal.Visible=false; signature=''; stopHolding() end
local function openMenu(kind)
	if os.clock()<captureUntil or (inCar() and (kind=='Inventory' or kind=='Abilities')) then return end
	if menuKind==kind and modal.Visible then return end
	stopHolding(); menuKind=kind; modal.Visible=true; signature=''; list.CanvasPosition=Vector2.zero; if renderMenu then renderMenu() end
	if mobile.tutorialEvent then mobile.tutorialEvent('Menu',kind) end
end
local close=button(modal,'×',UDim2.new(1,-53,0,12),UDim2.fromOffset(39,34),closeMenu,palette.line); close.TextSize=22; close.ZIndex=12
inventoryButton=button(hud,'I  BAG',UDim2.fromOffset(99,69),UDim2.fromOffset(49,17),function() if menuKind=='Inventory' then closeMenu() else openMenu('Inventory') end end,palette.line); inventoryButton.TextSize=10
abilityButton=button(hud,'B  SKILL',UDim2.fromOffset(153,69),UDim2.fromOffset(50,17),function() if menuKind=='Abilities' then closeMenu() else openMenu('Abilities') end end,palette.line); abilityButton.TextSize=10
local jobsButton=button(hud,'J  CITY JOBS',UDim2.fromOffset(9,110),UDim2.fromOffset(103,26),function()
	if menuKind=='Jobs' then closeMenu() else openMenu('Jobs') end
end,Color3.fromRGB(105,83,44)); jobsButton.TextSize=10
local bountyButton=button(hud,'H  BOUNTIES',UDim2.fromOffset(116,110),UDim2.fromOffset(87,26),function() if menuKind=='Bounties' then closeMenu() else openMenu('Bounties') end end,Color3.fromRGB(106,54,51)); bountyButton.TextSize=10
local progressionButton=button(hud,'P  PROGRESSION',UDim2.fromOffset(9,142),UDim2.fromOffset(194,24),function() if menuKind=='Progression' then closeMenu() else openMenu('Progression') end end,palette.line)
progressionButton.TextSize=11
-- One entry point replaces five permanent navigation buttons.
inventoryButton.Visible=false; abilityButton.Visible=false; jobsButton.Visible=false; bountyButton.Visible=false; progressionButton.Visible=false
hud.Size=UDim2.fromOffset(212,137); statusText.Position=UDim2.fromOffset(9,87)
do
	local menuButton=button(hud,'MENU',UDim2.fromOffset(9,105),UDim2.fromOffset(194,25),function()
		if menuKind then closeMenu() else openMenu('Main Menu') end
	end,palette.line)
	menuButton.TextSize=12
	if UIS.TouchEnabled then
		mobile.menu=menuButton; menuButton.Position=UDim2.fromOffset(112,3); menuButton.Size=UDim2.fromOffset(57,32); menuButton.TextSize=12
		hud.Size=UDim2.fromOffset(173,38); hud.BackgroundTransparency=.45
		cash.Position=UDim2.fromOffset(7,1); cash.Size=UDim2.fromOffset(102,18); cash.TextSize=14
		level.Position=UDim2.fromOffset(7,19); level.Size=UDim2.fromOffset(102,15); level.TextSize=11; level.TextXAlignment=Enum.TextXAlignment.Left
		for _,obj in ipairs(hud:GetChildren()) do if obj:IsA('GuiObject') and obj~=cash and obj~=level and obj~=menuButton then obj.Visible=false end end
	end
end
local xpTrack=frame(hud,UDim2.fromOffset(99,77),UDim2.fromOffset(104,4),palette.line); xpTrack.ClipsDescendants=true
local xpFill=frame(xpTrack,UDim2.new(),UDim2.fromScale(0,1),palette.teal)
if UIS.TouchEnabled then xpTrack.Visible=false end
local function clearRows()
	for _,child in ipairs(list:GetChildren()) do if child:IsA('GuiObject') then child:Destroy() end end
	rowOrder=0
end
local function row(height,col)
	rowOrder=rowOrder+1
	local r=frame(list,UDim2.new(),UDim2.new(1,-3,0,height or 62),col or palette.card); r.LayoutOrder=rowOrder; r.ZIndex=12
	return r
end
local function section(text)
	local r=row(26,palette.base); local t=label(r,text,UDim2.fromOffset(8,3),UDim2.new(1,-16,1,-6),Enum.Font.GothamBold,palette.gold); t.TextSize=12; t.ZIndex=13
end
local function infoRow(title,subtitle)
	local r=row(68); local t=label(r,title,UDim2.fromOffset(10,7),UDim2.new(1,-20,0,21),Enum.Font.GothamBold,palette.text); t.TextSize=15; t.ZIndex=13
	local u=label(r,subtitle,UDim2.fromOffset(10,29),UDim2.new(1,-20,0,30),Enum.Font.GothamMedium,palette.muted); u.TextSize=12; u.TextWrapped=true; u.TextTruncate=Enum.TextTruncate.None; u.ZIndex=13
	return r
end
local function tx(action,id) request:FireServer(action,id or '') end
local function itemRow(item,mode)
	local r=row(76); local col=rarityColor(item.tier)
	local stripe=frame(r,UDim2.fromOffset(0,0),UDim2.fromOffset(4,76),col); stripe.ZIndex=13
	local name=label(r,item.name,UDim2.fromOffset(12,7),UDim2.new(1,-188,0,21),Enum.Font.GothamBold,palette.text); name.TextSize=15; name.ZIndex=13
	local d=label(r,item.rarity:upper()..'  /  +'..item.bonus..' '..item.category..'  /  '..formatMoney(item.price),UDim2.fromOffset(12,32),UDim2.new(1,-188,0,19),Enum.Font.GothamMedium,col); d.TextSize=11; d.ZIndex=13
	local perk=label(r,(item.slot=='Style' and 'Status / sponsorship income' or C.ItemPerk(item)),UDim2.fromOffset(12,52),UDim2.new(1,-180,0,18),Enum.Font.GothamMedium,palette.teal); perk.TextSize=11; perk.ZIndex=13
	local owned=state.owned[item.id]; local equipped=state.equipped[item.slot]==item.id
	local function b(text,x,width,fn,bg) local o=button(r,text,UDim2.new(1,-x,0,15),UDim2.fromOffset(width,33),fn,bg); o.ZIndex=13; return o end
	if mode=='Inventory' then
		if equipped then b('EQUIPPED',130,120,nil,palette.card) else b('EQUIP',130,120,function() tx('Equip',item.id) end,palette.line) end
		if state.insured[item.id] then d.Text=d.Text..'  • INSURED' end
	elseif mode=='Pawn' then b('SELL '..formatMoney(math.floor(item.price*.45)),150,140,function() tx('Sell',item.id) end,palette.line)
	elseif mode=='Insurance' then
		if state.insured[item.id] then b('INSURED',130,120,nil,palette.card) else b('INSURE '..formatMoney(math.max(80,math.floor(item.price*.22))),158,148,function() tx('Insure',item.id) end,palette.line) end
	elseif owned then
		b(equipped and 'EQUIPPED' or 'EQUIP',130,120,equipped and nil or function() tx('Equip',item.id) end,palette.card)
	else
		local required=C.Progress.ItemLevel(item); local unlocked=(state.progress and state.progress.level or 1)>=required
		b(unlocked and 'BUY' or 'LV '..required,130,120,unlocked and function() tx('Buy',item.id) end or nil,unlocked and Color3.fromRGB(47,93,81) or palette.line)
	end
end
local function makeSignature()
	if not state then return '' end
	local v={menuKind or '',tostring(state.mission),tostring(state.contract>0),state.job and state.job.id or '',tostring(state.raceBest or 0),tostring(state.progress and state.progress.level or 1)}
	if menuKind=='Progression' and state.progress then
		local p=state.progress; v[#v+1]=tostring(p.xp); v[#v+1]=tostring(p.day)
		for _,rows in ipairs({p.daily,p.achievements}) do for _,q in ipairs(rows or {}) do v[#v+1]=q.id..':'..q.value..':'..tostring(q.claimed) end end
	end
	for _,slot in ipairs(C.Slots) do
		v[#v+1]=state.equipped[slot] or ''; for i=1,7 do local id=slot..'_'..i; v[#v+1]=(state.owned[id] and '1' or '0')..(state.insured[id] and '1' or '0') end
	end
	for _,id in ipairs(C.CarOrder) do v[#v+1]=state.cars[id] and '1' or '0'; for _,u in ipairs(C.UpgradeOrder) do v[#v+1]=state.tuning and state.tuning[id] and state.tuning[id][u] and '1' or '0' end end
	for _,id in ipairs(hotIds) do v[#v+1]=id end
	if menuKind=='Bounties' then for _,b in ipairs(state.bounties or {}) do v[#v+1]=table.concat({b.id,b.reward,b.remaining,b.position.X,b.position.Z,b.age},':') end end
	return table.concat(v,'|')
end
renderMenu=function()
	if not menuKind or not state then return end
	local sig=makeSignature(); if sig==signature then return end; signature=sig
	local previous=list.CanvasPosition; clearRows()
	local k=menuKind; local jobSite=k:match('^Jobs:(.+)$'); local raidSite=k:match('^Raids:(.+)$')
	if k~='Main Menu' and k~='Settings' then
		local rr=row(42); local b=button(rr,'BACK TO MENU',UDim2.fromOffset(5,3),UDim2.new(1,-10,1,-6),function() openMenu('Main Menu') end,palette.line); b.ZIndex=13
	end
	modalTitle.Text=raidSite and ((C.ShopNames[raidSite] or raidSite)..' RAIDS') or jobSite and ((C.ShopNames[jobSite] or jobSite)..' JOBS') or k=='Inventory' and 'YOUR COSMETICS' or k=='Abilities' and 'SIGNATURE POWERS' or (C.ShopNames[k] or k)
	modalSub.Text='CASH '..formatMoney(state.cash)..'   /   BANK '..formatMoney(state.bank)
	if C.ShopNames[k] and k~='Jobs' then
		local r=row(42); local b=button(r,'VIEW THIS SHOP JOBS',UDim2.fromOffset(8,5),UDim2.new(1,-16,0,32),function() openMenu('Jobs:'..k) end,palette.line); b.ZIndex=13
		local rr=row(42); local rb=button(rr,'VIEW THIS SHOP RAIDS',UDim2.fromOffset(8,5),UDim2.new(1,-16,0,32),function() openMenu('Raids:'..k) end,Color3.fromRGB(105,54,49)); rb.ZIndex=13
	end
	if k=='Main Menu' then
		modalTitle.Text='MENU'
		local entries={{'Inventory','INVENTORY'},{'Abilities','ABILITIES'},{'Jobs','CITY JOBS'},{'Progression','PROGRESSION'},{'Bounties','BOUNTIES'},{'Nearby','NEARBY SHOP'},{'Raid','NEARBY RAIDS'},{'Settings','SETTINGS'},{'Tutorial','TUTORIAL'}}
		if UIS.TouchEnabled then
			infoRow('PLAYER STATS',('MOGG %s   /   STATUS %s   /   PSL %s   /   APPEAL %s   /   AURA +%s'):format(tostring(state.level),tostring(state.status or 0),tostring(state.psl or 0),tostring(state.appeal or 0),tostring(state.aura or 0)))
			local rr=row(48); local b=button(rr,mobile.map and 'HIDE MAP' or 'SHOW MAP',UDim2.fromOffset(5,3),UDim2.new(1,-10,1,-6),function() mobile.map=not mobile.map; closeMenu() end,palette.line); b.ZIndex=13
			if inCar() then
				local lights=row(48); local l=button(lights,'TOGGLE HEADLIGHTS',UDim2.fromOffset(5,3),UDim2.new(1,-10,1,-6),function()
					local event=RS:FindFirstChild('MoggVehicleInput'); if event and event:IsA('RemoteEvent') then event:FireServer('lights') end; closeMenu()
				end,palette.line); l.ZIndex=13
			end
		end
		for _,entry in ipairs(entries) do
			local key,title=entry[1],entry[2]
			if not inCar() or (key~='Inventory' and key~='Abilities') then
				local rr=row(48); local b=button(rr,title,UDim2.fromOffset(5,3),UDim2.new(1,-10,1,-6),function()
					if key=='Nearby' then closeMenu(); request:FireServer('OpenNearbyShop','')
					elseif key=='Raid' then closeMenu(); request:FireServer('OpenRaidMenu','')
					elseif key=='Tutorial' then closeMenu(); if mobile.tutorialStart then mobile.tutorialStart() end
					else openMenu(key) end
				end,palette.line); b.ZIndex=13
			end
		end
	elseif k=='Settings' then
		modalTitle.Text='SETTINGS'
		local rr=row(64); local b=button(rr,'TOGGLE DAY / NIGHT',UDim2.fromOffset(8,10),UDim2.new(1,-16,0,44),function()
			local event=RS:FindFirstChild('MoggDayNightEvent'); if event and event:IsA('RemoteEvent') then event:FireServer() end
		end,palette.line); b.ZIndex=13
		infoRow('CONTROLS',UIS.TouchEnabled and 'Move with the thumbstick. Drag to look. Tap the other power to attack. Hold it and slide to a power to equip it. Hold LASER and drag the same finger to aim; release to stop. Use the driving arrows and tap prompts.' or 'WASD to move. 1–7 abilities, X dodge, V shield, I inventory, B abilities, J jobs, R raids, N radio.')
		local back=row(48); local b2=button(back,'BACK TO MENU',UDim2.fromOffset(5,3),UDim2.new(1,-10,1,-6),function() openMenu('Main Menu') end,palette.line); b2.ZIndex=13
	elseif k=='Progression' then
		local p=state.progress
		if not p then infoRow('LOADING CAREER','Waiting for your profile.')
		else
			local done=0; for _,a in ipairs(p.achievements) do if a.claimed then done+=1 end end
			infoRow('LEVEL '..p.level..' / '..p.rank,p.level>=C.Progress.MaxLevel and 'MAX LEVEL / '..p.xp..' total XP' or (p.xp-p.floor)..' / '..(p.next-p.floor)..' XP to next level. '..p.xp..' total XP.')
			infoRow('UNLOCKS','Earn XP from mogging, jobs, raids, police escapes and new vehicle thefts. Level ups pay cash. Existing equipment stays usable.')
			section('DAILY CHALLENGES  /  RESETS 00:00 UTC')
			local function progressRow(q)
				local rr=row(96); local title=label(rr,q.title,UDim2.fromOffset(10,6),UDim2.new(1,-145,0,20),Enum.Font.GothamBold,palette.text); title.TextSize=14; title.ZIndex=13
				local desc=label(rr,q.description or '',UDim2.fromOffset(10,28),UDim2.new(1,-145,0,18),Enum.Font.GothamMedium,palette.muted); desc.TextSize=12; desc.ZIndex=13
				local subtitle=label(rr,q.value..' / '..q.target..'   |   '..formatMoney(q.cash)..' + '..q.xp..' XP',UDim2.fromOffset(10,47),UDim2.new(1,-145,0,18),Enum.Font.GothamMedium,palette.gold); subtitle.TextSize=12; subtitle.ZIndex=13
				local track=frame(rr,UDim2.fromOffset(10,74),UDim2.new(1,-150,0,8),palette.line); track.ZIndex=13; track.ClipsDescendants=true
				local fill=frame(track,UDim2.new(),UDim2.fromScale(math.clamp(q.value/math.max(1,q.target),0,1),1),palette.teal); fill.ZIndex=14
				local ready=q.value>=q.target and not q.claimed; local id=q.id
				local b=button(rr,q.claimed and 'CLAIMED' or ready and 'CLAIM' or 'IN PROGRESS',UDim2.new(1,-129,0,24),UDim2.fromOffset(118,34),ready and function() tx('ProgressClaim',id) end or nil,ready and Color3.fromRGB(47,93,81) or palette.line); b.ZIndex=13; b.TextSize=11
			end
			for _,q in ipairs(p.daily) do progressRow(q) end
			section('ACHIEVEMENTS  /  '..done..' OF '..#p.achievements..' CLAIMED')
			for _,q in ipairs(p.achievements) do progressRow(q) end
		end
	elseif k=='Bounties' then
		infoRow('RAID BOUNTY NETWORK','Defeat a wanted raider before the loot handoff. Intel updates every 12 seconds and shows an approximate 100-stud search area.')
		if #(state.bounties or {})==0 then infoRow('NO ACTIVE BOUNTIES','Raiders appear here when they collect unsecured loot.') end
		for _,b in ipairs(state.bounties or {}) do
			local district=b.position.Z<-150 and 'WATERFRONT' or b.position.Z>130 and 'NORTH / OUTER CITY' or b.position.X<-160 and 'WEST DISTRICT' or b.position.X>160 and 'EAST DISTRICT' or 'DOWNTOWN'
			infoRow((b.own and 'YOU / ' or '')..b.name..'  '..formatMoney(b.reward),district..'  /  INTEL '..b.age..'s AGO  /  '..timeText(b.remaining)..' LEFT. Orange ? on minimap.')
		end
		infoRow('FAIR PLAY','Safe zones and spawn protection still apply. Claim requires a meaningful hit contribution. Repeat-target payouts are limited.')
	elseif k=='Inventory' then
		for _,slot in ipairs(C.Slots) do
			section(slot:upper())
			for tier=7,1,-1 do local item=C.Items[slot..'_'..tier]; if state.owned[item.id] then itemRow(item,'Inventory') end end
		end
	elseif k=='Abilities' then
		infoRow('ONE POWER PER BODY PART','All signature powers are available from Common. Rarity increases their strength, range or duration; Style boosts income rather than granting another attack.')
		for _,a in ipairs(C.Abilities) do
			local rr=row(81); local ab=combatStats[a.id] or C.AbilityStats(state,a.id)
			local key=a.id=='Dodge' and 'X' or a.id=='Shield' and 'V' or '?'
			for i,id in ipairs(hotIds) do if id==a.id then key=tostring(i) end end
			local title=label(rr,'['..key..'] '..a.name,UDim2.fromOffset(10,6),UDim2.new(1,-20,0,20),Enum.Font.GothamBold,palette.text); title.TextSize=15; title.ZIndex=13
			local desc=label(rr,a.description or a.name,UDim2.fromOffset(10,28),UDim2.new(1,-20,0,19),Enum.Font.GothamMedium,palette.muted); desc.TextSize=12; desc.ZIndex=13
			local value=a.damage and ('DMG '..math.floor(ab.damage+.5)) or a.id=='Shield' and (math.floor(ab.shieldReduction*100+.5)..'% shield / '..string.format('%.1fs',ab.duration)) or 'Evade'
			local details=label(rr,(a.universal and 'UTILITY' or a.slot..' T'..ab.tier)..'  /  '..value..'  /  '..ab.energy..' energy  /  '..string.format('%.2fs CD',ab.cooldown),UDim2.fromOffset(10,50),UDim2.new(1,-20,0,19),Enum.Font.GothamMedium,palette.teal); details.TextSize=11; details.ZIndex=13
		end
	elseif k=='Jobs' or jobSite or raidSite then
		if raidSite then infoRow('RAID CONTRACTS','Enter through the sliding doors, start the raid at the checkout, disable security or avoid detection, and recover the artifact from the restricted area. Radio calls trigger a 20-second police countdown.') else infoRow('CITY JOBS','Enter the shop and start a contract at the checkout. Open nearby raids from the menu. Rewards are credited on completion.') end
		if jobSite then local rr=row(42); local b=button(rr,'VIEW '..(C.ShopNames[jobSite] or jobSite)..' RAIDS',UDim2.fromOffset(8,5),UDim2.new(1,-16,0,32),function() openMenu('Raids:'..jobSite) end,Color3.fromRGB(105,54,49)); b.ZIndex=13 end
		if state.job then infoRow('ACTIVE: '..state.job.name,'Use the job HUD to cancel or finish your current contract.') end
		if (not jobSite or jobSite=='Auto') and (state.raceBest or 0)>0 then infoRow('PERSONAL RACE RECORD',string.format('%.2f seconds',state.raceBest/100)) end
		local shown=0
		for _,id in ipairs(C.JobOrder) do
			local def=C.Jobs[id]; if raidSite then if not def.crime or def.site~=raidSite then continue end elseif def.crime or (jobSite and def.site~=jobSite) then continue end; shown+=1; local rr=row(100)
			local title=label(rr,def.name,UDim2.fromOffset(10,5),UDim2.new(1,-145,0,21),Enum.Font.GothamBold,palette.text); title.TextSize=15; title.ZIndex=13
			local desc=label(rr,def.description,UDim2.fromOffset(10,26),UDim2.new(1,-145,0,42),Enum.Font.GothamMedium,palette.muted); desc.TextSize=12; desc.TextWrapped=true; desc.ZIndex=13
			local reward=label(rr,C.ShopNames[def.site]..'  /  '..formatMoney(def.base)..' - '..formatMoney(def.max),UDim2.fromOffset(10,73),UDim2.new(1,-20,0,20),Enum.Font.GothamMedium,palette.gold); reward.TextSize=11; reward.ZIndex=13
			local jobId=id
			local required=C.Progress.JobLevel(jobId); local unlocked=(state.progress and state.progress.level or 1)>=required
			local b=button(rr,not unlocked and ('LEVEL '..required) or state.job and 'BUSY' or (raidSite and 'START RAID' or 'START'),UDim2.new(1,-126,0,21),UDim2.fromOffset(115,34),unlocked and not state.job and function() tx('JobStart',jobId); closeMenu() end or nil,palette.line); b.ZIndex=13
		end
		if shown==0 then infoRow('NO LOCAL CONTRACTS','No contracts of this type at this location.') end
	elseif k=='Auto' then
		infoRow('GARAGE','Purchased and registered stolen vehicles count toward Status. Recall a vehicle onto an available nearby road.')
		for _,id in ipairs(C.CarOrder) do
			local v=C.Cars[id]; local rr=row(62)
			local t=label(rr,id,UDim2.fromOffset(12,8),UDim2.new(1,-165,0,23),Enum.Font.GothamBold,palette.text); t.TextSize=16; t.ZIndex=13
			local u=label(rr,'+'..v.status..' Status  /  '..formatMoney(v.price),UDim2.fromOffset(12,34),UDim2.new(1,-165,0,18),Enum.Font.GothamMedium,palette.gold); u.TextSize=12; u.ZIndex=13
			local b=button(rr,state.cars[id] and 'RECALL' or 'BUY',UDim2.new(1,-140,0,14),UDim2.fromOffset(128,34),function() tx(state.cars[id] and 'Recall' or 'BuyCar',id) end,palette.line); b.ZIndex=13
			if state.cars[id] then
				for _,upgradeId in ipairs(C.UpgradeOrder) do
					local u=C.Upgrades[upgradeId]; local installed=state.tuning and state.tuning[id] and state.tuning[id][upgradeId]
					local ur=row(39); local name=label(ur,u.name..' / '..formatMoney(u.price),UDim2.fromOffset(10,4),UDim2.new(1,-140,0,30),Enum.Font.GothamMedium,palette.text); name.TextSize=12; name.ZIndex=13
					local ub=button(ur,installed and 'INSTALLED' or 'INSTALL',UDim2.new(1,-124,0,4),UDim2.fromOffset(114,30),not installed and function() request:FireServer('Tune',id,upgradeId) end or nil,palette.line); ub.ZIndex=13
				end
			end
		end
	elseif k=='Bank' then
		infoRow('AURA ACCOUNT','Your cash and bank balance both count toward Status. Bank deposits are not extra income.')
		local rr=row(80); local field=new('TextBox',{PlaceholderText='Amount',Text='',ClearTextOnFocus=false,Position=UDim2.fromOffset(10,16),Size=UDim2.fromOffset(216,42),BackgroundColor3=palette.line,TextColor3=palette.text,PlaceholderColor3=palette.muted,Font=Enum.Font.GothamBold,TextSize=17,ZIndex=13},rr); rounded(field,5)
		local a=button(rr,'DEPOSIT',UDim2.fromOffset(240,16),UDim2.fromOffset(145,42),function() tx('Deposit',field.Text) end,palette.line); a.ZIndex=13
		local b=button(rr,'WITHDRAW',UDim2.fromOffset(395,16),UDim2.fromOffset(145,42),function() tx('Withdraw',field.Text) end,palette.line); b.ZIndex=13
	elseif k=='Fight' then
		infoRow('RECRUITMENT CHALLENGE','Start a voluntary Mogg Police pursuit. Break visual contact and lose all stars. Ordinary police do not pay cash or drop cosmetics.')
		local r=row(52); local b=button(r,'START CHALLENGE',UDim2.fromOffset(12,8),UDim2.new(1,-24,0,36),function() tx('Challenge','Challenge'); closeMenu() end,Color3.fromRGB(109,55,50)); b.ZIndex=13
	elseif k=='Pawn' or k=='Insurance' then
		infoRow(k=='Pawn' and 'TRADE YOUR LOOT' or 'PROTECT YOUR AURA',k=='Pawn' and 'Sell cosmetics for 45% of their original price.' or 'Insured cosmetics cannot be stolen in PvP. Starter equipment is already protected.')
		for _,slot in ipairs(C.Slots) do for tier=7,2,-1 do local item=C.Items[slot..'_'..tier]; if state.owned[item.id] then itemRow(item,k) end end end
	else
		for _,slot in ipairs(C.Slots) do if C.SlotData[slot].shop==k then
				section(slot:upper()); for tier=2,7 do itemRow(C.Items[slot..'_'..tier],k) end
			end end
	end
	task.defer(function() if menuKind==k then list.CanvasPosition=previous end end)
end
if UIS.TouchEnabled then
	hud.Position=UDim2.fromOffset(10,64)
	-- Keep health/energy small and separate from the ability controls.
	hotbar.Size=UDim2.fromOffset(152,36); hotbar.Position=UDim2.fromOffset(10,107); hotbar.AnchorPoint=Vector2.zero; hotbar.BackgroundTransparency=.55
	energy.Position=UDim2.fromOffset(6,1); energy.Size=UDim2.fromOffset(140,12); energy.TextSize=9
	energyTrack.Position=UDim2.fromOffset(6,14); energyTrack.Size=UDim2.fromOffset(140,2)
	hp.Position=UDim2.fromOffset(6,18); hp.Size=UDim2.fromOffset(140,12); hp.TextSize=10; hp.TextXAlignment=Enum.TextXAlignment.Left
	healthTrack.Position=UDim2.fromOffset(6,31); healthTrack.Size=UDim2.fromOffset(140,2)
	for _,v in ipairs(hotButtons) do v.button.Visible=false end
	dodgeHint.Visible=false; shieldHint.Visible=false
	mobile.controls=frame(gui,UDim2.new(1,-12,1,-82),UDim2.fromOffset(158,58),palette.base)
	mobile.controls.AnchorPoint=Vector2.new(1,1); mobile.controls.BackgroundTransparency=1
	mobile.attack=button(mobile.controls,'JAW',UDim2.fromOffset(0,0),UDim2.fromOffset(76,58),nil,palette.line)
	mobile.attack.BackgroundTransparency=.25; mobile.attack.TextSize=12; mobile.attack.TextWrapped=true
	mobile.laser=button(mobile.controls,'LASER',UDim2.fromOffset(82,0),UDim2.fromOffset(76,58),nil,palette.line)
	mobile.laser.BackgroundTransparency=.25; mobile.laser.TextSize=13; mobile.laser.TextWrapped=true
	mobile.laser.InputBegan:Connect(function(input)
		if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then startSlot(1,input) end
	end)
	-- Tap the second button to cast. Hold briefly, slide to a power, release to equip.
	-- Selection never fires an attack and never interrupts a different laser finger.
	local picker=frame(mobile.controls,UDim2.new(1,0,0,-6),UDim2.fromOffset(232,100),palette.base)
	picker.AnchorPoint=Vector2.new(1,1); picker.BackgroundTransparency=.08; picker.Visible=false; picker.ZIndex=30; line(picker)
	local tiles={}
	local function slotId(i) return hotIds[i] or (i==8 and 'Dodge' or i==9 and 'Shield') end
	local function unlocked(i)
		local stat=combatStats[slotId(i)]
		return stat and stat.unlocked
	end
	for i=2,9 do
		local tile=button(picker,short[slotId(i)],UDim2.new(),UDim2.fromOffset(54,34),nil,palette.line)
		tile.TextSize=10; tile.ZIndex=31; tile.Visible=false; tile.Active=false
		tiles[i]=tile
	end
	local hint=label(picker,'SLIDE TO SELECT',UDim2.fromOffset(6,5),UDim2.new(1,-12,0,15),Enum.Font.GothamBold,palette.muted,Enum.TextXAlignment.Center)
	hint.TextSize=10; hint.ZIndex=31
	local token=nil; local opened=false; local hovered=nil
	local function cancel()
		token=nil; opened=false; hovered=nil; picker.Visible=false
	end
	mobile.cancelPicker=cancel
	local function showPicker()
		local count=0
		for i=2,9 do
			local tile=tiles[i]; tile.Visible=not not unlocked(i)
			if tile.Visible then
				local id=slotId(i); local remain=math.max(0,(localCooldown[id] or 0)-os.clock())
				tile.Text=short[id]..(remain>.1 and string.format('\n%.1fs',remain) or '')
				tile.TextWrapped=true
				tile.Position=UDim2.fromOffset(5+(count%4)*57,22+math.floor(count/4)*37)
				count+=1
			end
		end
		picker.Size=UDim2.fromOffset(232,27+math.max(1,math.ceil(count/4))*37)
		picker.Visible=true; opened=true
	end
	local function highlight(pos)
		hovered=nil
		for i=2,9 do
			local tile=tiles[i]; local a=tile.AbsolutePosition; local z=tile.AbsoluteSize
			if tile.Visible and unlocked(i) and pos.X>=a.X and pos.X<=a.X+z.X and pos.Y>=a.Y and pos.Y<=a.Y+z.Y then hovered=i end
		end
		for i=2,9 do
			local tile=tiles[i]
			tile.BackgroundColor3=i==hovered and palette.text or i==mobile.slot and palette.muted or palette.line
			tile.TextColor3=(i==hovered or i==mobile.slot) and palette.base or palette.text
		end
	end
	mobile.attack.InputBegan:Connect(function(input)
		if token or not mobile.controls.Visible then return end
		if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
		token=input
		task.delay(.16,function()
			if token~=input or not mobile.controls.Visible then return end
			showPicker(); highlight(input.Position)
		end)
	end)
	UIS.InputChanged:Connect(function(input)
		if opened and token and (input==token or (token.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement)) then highlight(input.Position) end
	end)
	UIS.InputEnded:Connect(function(input)
		if input~=token then return end
		local wasOpen=opened
		if wasOpen then highlight(input.Position) end
		local chosen=hovered
		cancel()
		if not mobile.controls.Visible then return end
		if wasOpen then
			if chosen and unlocked(chosen) then mobile.slot=chosen end
		elseif unlocked(mobile.slot) then startSlot(mobile.slot,input) end
	end)
	UIS.WindowFocusReleased:Connect(cancel)
	mobile.controls.Visible=false
	pursuit.Position=UDim2.new(.5,0,0,48)
	notice.Position=UDim2.new(.5,0,.24,0)
	scalable(hud,700,390); scalable(hotbar,700,390); scalable(mobile.controls,700,390)
else scalable(hud,850,590); scalable(hotbar,650,550) end
scalable(pursuit,900,570); scalable(notice,540,500); scalable(modal,650,530); scaleGui()
-- A short, non-blocking tutorial. All practical checks are local guidance only.
-- Completion/skip persists with the existing profile; no gameplay rewards are attached.
do
	local t={step=0,seenState=false,moved=0,pending=0,retryAt=0}
	mobile.tutorial=t
	local touch=UIS.TouchEnabled
	local steps={
		{title='WELCOME TO MOGG CITY',body='Mog opponents, earn cash and upgrade your looks. Learn the basics in a few steps.',next='START'},
		{title='MOVE AROUND',body=touch and 'Use the left thumbstick. Drag the screen to look around. Walk a short distance.' or 'Use WASD to move, Space to jump and the mouse to look around. Walk a short distance.',next='NEXT'},
		{title='YOUR FIRST MOG',body=touch and 'Hold LASER and drag to aim at an NPC. Hold the other power and slide to switch. Land a hit to continue.' or 'Aim at an NPC and hold 1 or left click to fire Laser Vision. Land a hit to continue.',next='NEXT'},
		{title='COSMETICS & UPGRADES',body='Open Menu > Inventory. Equip owned cosmetics; stronger tiers improve your stats and powers. No purchase is required.',next='NEXT'},
		{title='VISIT A SHOP',body=touch and 'Use the minimap to find a shop. Walk inside and tap its prompt. Buy upgrades with cash.' or 'Find a shop on the minimap. Walk inside and use the checkout prompt. Buy upgrades with cash.',next='NEXT'},
		{title='EARN CASH',body='Open Menu > City Jobs. Pick a contract at the correct business. Mogging NPCs also earns cash and XP.',next='NEXT'},
		{title='DRIVE THE CITY',body=touch and 'Approach a car and tap its entry prompt. Drive a short distance with the arrows and GAS. REV brakes or reverses. Tap the radio to switch stations.' or 'Approach a car and use its entry prompt. Drive a short distance with WASD. Space brakes, F exits, N switches radio.',next='NEXT'},
		{title='POLICE & RAIDS',body='Crime raises your wanted level. Break police line of sight and survive the search timer. Raids pay more but attract security.',next='FINISH'}
	}
	local panel=frame(gui,UDim2.new(.5,0,0,touch and 48 or 101),UDim2.fromOffset(320,125),palette.base)
	panel.Name='MoggTutorial'; panel.AnchorPoint=Vector2.new(.5,0); panel.BackgroundTransparency=.12; panel.Visible=false; panel.ZIndex=7; line(panel)
	local heading=label(panel,'',UDim2.fromOffset(10,6),UDim2.new(1,-20,0,21),Enum.Font.GothamBold,palette.text); heading.TextSize=13; heading.ZIndex=8
	local body=label(panel,'',UDim2.fromOffset(10,30),UDim2.new(1,-20,0,52),Enum.Font.GothamMedium,palette.text)
	body.TextSize=13; body.TextWrapped=true; body.TextTruncate=Enum.TextTruncate.None; body.TextYAlignment=Enum.TextYAlignment.Top; body.ZIndex=8
	local function finish()
		t.step=0; panel.Visible=false
		if state and not state.tutorialDone then t.pending=4; t.retryAt=0 end
	end
	local function advance()
		if t.step<1 then return end
		if t.step>=#steps then finish(); return end
		t.step+=1; t.moved=0; t.lastPosition=nil; t.lastCharacter=nil
	end
	local next=button(panel,'START',UDim2.new(1,-102,1,-37),UDim2.fromOffset(94,31),advance,palette.line); next.ZIndex=8
	local skip=button(panel,'SKIP TUTORIAL',UDim2.fromOffset(9,88),UDim2.fromOffset(117,31),finish,palette.line); skip.ZIndex=8; skip.TextSize=11
	function mobile.tutorialStart()
		t.step=1; t.moved=0; t.lastPosition=nil; t.lastCharacter=nil
	end
	function mobile.tutorialEvent(kind,value)
		if t.step==3 and kind=='Hit' then advance()
		elseif t.step==4 and kind=='Menu' and value=='Inventory' then advance()
		elseif t.step==5 and kind=='Menu' and C.ShopNames[value] and value~='Jobs' then advance()
		elseif t.step==6 and kind=='Menu' and (value=='Jobs' or value:match('^Jobs:')) then advance() end
	end
	function mobile.tutorialRender(char,h,r,driving,blocked)
		if state and not t.seenState then
			t.seenState=true
			if not state.tutorialDone then mobile.tutorialStart() end
		end
		if state and state.tutorialDone then t.pending=0 end
		if t.pending>0 and os.clock()>=t.retryAt then
			t.pending-=1; t.retryAt=os.clock()+2; request:FireServer('TutorialDone','')
		end
		if t.step==2 and r and h and h.Health>0 and not driving and not blocked then
			local pos=r.Position
			if t.lastCharacter==char and t.lastPosition then
				local delta=Vector3.new(pos.X-t.lastPosition.X,0,pos.Z-t.lastPosition.Z).Magnitude
				if delta<=6 and h.MoveDirection.Magnitude>.05 then t.moved+=delta end
			end
			t.lastPosition=pos; t.lastCharacter=char
			if t.moved>=12 then advance() end
		elseif t.step==7 and driving and not blocked and h and h.SeatPart then
			local car=h.SeatPart.Parent
			if car and math.abs(tonumber(car:GetAttribute('MoggDriveSpeed')) or 0)>=5 then advance() end
		end
		local step=steps[t.step]
		panel.Visible=step~=nil and not blocked and h~=nil and h.Health>0 and state~=nil
		if not panel.Visible then return end
		panel.Position=UDim2.new(.5,0,0,(state.wanted or 0)>0 and 100 or (touch and 48 or 101))
		heading.Text=string.format('%d/%d  |  %s',t.step,#steps,step.title)
		body.Text=step.body; next.Text=step.next
	end
	scalable(panel,touch and 780 or 950,touch and 480 or 600); scaleGui()
end
local capture=new('Frame',{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(9,12,16),BackgroundTransparency=.04,BorderSizePixel=0,Visible=false,Active=true,ZIndex=50},gui)
local capTitle=label(capture,'RECRUITED',UDim2.fromScale(.08,.27),UDim2.fromScale(.84,.13),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center); capTitle.TextScaled=true; capTitle.ZIndex=51
new('UITextSizeConstraint',{MaxTextSize=62},capTitle)
local capBody=label(capture,'',UDim2.fromScale(.1,.43),UDim2.fromScale(.8,.17),Enum.Font.GothamMedium,palette.text,Enum.TextXAlignment.Center); capBody.TextWrapped=true; capBody.TextTruncate=Enum.TextTruncate.None; capBody.TextSize=21; capBody.ZIndex=51
local capLoss=label(capture,'',UDim2.fromScale(.08,.62),UDim2.fromScale(.84,.19),Enum.Font.GothamBold,palette.red,Enum.TextXAlignment.Center); capLoss.TextWrapped=true; capLoss.TextTruncate=Enum.TextTruncate.None; capLoss.TextSize=17; capLoss.ZIndex=51
local captureId
local function showCapture(data)
	if type(data)~='table' or data.id==captureId then return end
	captureId=data.id; captureUntil=os.clock()+math.clamp(tonumber(data.remaining) or 6,1,20)
	closeMenu(); stopHolding(); capture.Visible=true
	capBody.Text='The Mogg Police forced you to star in a clinic advertisement. Your contract has been completed.'
	local items=type(data.items)=='table' and data.items or {}
	capLoss.Text='CONFISCATED: '..formatMoney(data.cash or 0)..'\n'..(#items>0 and table.concat(items,'  •  ') or 'No unprotected items lost')..'\nReturning to the city...'
end
-- Preview only: the server still advances the race strictly in order.
local racePreviewColors={Color3.fromRGB(178,140,64),Color3.fromRGB(120,94,44)}
local function upcomingRaceCheckpoint(j,offset)
	if not j or j.id~='Race' or j.mode~='race' or type(j.course)~='table' or type(j.index)~='number' then return nil end
	local index=j.index+offset
	if index>(j.total or #j.course) then return nil end
	local pos=j.course[index]
	if typeof(pos)=='Vector3' then return pos,index end
	return nil
end
gui:SetAttribute('BootPhase','Building mission HUD')
local jobUI={}
do
	local panel=frame(gui,UDim2.fromOffset(12,201),UDim2.fromOffset(274,122),palette.base)
	panel.AnchorPoint=Vector2.new(0,0); panel.BackgroundTransparency=.15; line(panel,palette.gold); panel.Visible=false
	local heading=label(panel,'CITY JOB',UDim2.fromOffset(10,5),UDim2.fromOffset(195,21),Enum.Font.GothamBlack,palette.gold); heading.TextSize=14
	local clockText=label(panel,'00:00',UDim2.fromOffset(204,5),UDim2.fromOffset(60,21),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Right); clockText.TextSize=15
	local objective=label(panel,'',UDim2.fromOffset(10,27),UDim2.fromOffset(254,39),Enum.Font.GothamBold,palette.text); objective.TextWrapped=true; objective.TextSize=13
	local distance=label(panel,'',UDim2.fromOffset(10,68),UDim2.fromOffset(254,19),Enum.Font.GothamMedium,palette.teal); distance.TextSize=12
	local cancel=button(panel,'CANCEL JOB',UDim2.fromOffset(10,90),UDim2.fromOffset(254,24),function() request:FireServer('JobCancel','') end,palette.line); cancel.TextSize=11
	-- One shared input path for mouse, touch and keyboard. The server still judges the timing.
	function jobUI.submitTiming()
		local j=state and state.job
		if not j or j.paused or j.mode~='challenge' or not j.timingServer or inCar() or os.clock()<captureUntil or UIS:GetFocusedTextBox() then return false end
		local now=os.clock()
		local key=j.id..':'..tostring(j.index)..':'..tostring(j.round or 0)
		if jobUI.lastTimingKey==key and now-(jobUI.lastTimingAt or 0)<.35 then return true end
		jobUI.lastTimingKey=key; jobUI.lastTimingAt=now
		request:FireServer('JobTiming',j.id); return true
	end
	-- Isolate the activity UI locals from the rest of the job HUD.
	do
		local actionPanel=frame(gui,UDim2.new(.5,0,1,-18),UDim2.fromOffset(470,166),palette.base)
		actionPanel.Name='MissionConsole'; actionPanel.AnchorPoint=Vector2.new(.5,1); actionPanel.BackgroundTransparency=.08; actionPanel.ZIndex=24; actionPanel.Active=true; actionPanel.Visible=false; line(actionPanel,palette.gold)
		local activityTitle=label(actionPanel,'',UDim2.fromOffset(12,6),UDim2.fromOffset(300,23),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center); activityTitle.TextSize=17; activityTitle.ZIndex=25
		local activityPrompt=label(actionPanel,'',UDim2.fromOffset(12,31),UDim2.fromOffset(446,27),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center); activityPrompt.TextSize=16; activityPrompt.TextWrapped=true; activityPrompt.TextTruncate=Enum.TextTruncate.None; activityPrompt.ZIndex=25
		local activityStatus=label(actionPanel,'',UDim2.fromOffset(320,7),UDim2.fromOffset(137,20),Enum.Font.GothamMedium,palette.teal,Enum.TextXAlignment.Center); activityStatus.TextSize=12; activityStatus.ZIndex=25
		local activityTrack=frame(actionPanel,UDim2.fromOffset(14,65),UDim2.fromOffset(442,13),palette.line); activityTrack.ZIndex=25; activityTrack.ClipsDescendants=true
		local targetZone=frame(activityTrack,UDim2.new(),UDim2.new(),Color3.fromRGB(61,131,86)); targetZone.ZIndex=26
		local cursor=frame(activityTrack,UDim2.new(),UDim2.fromOffset(5,20),palette.text); cursor.ZIndex=27
		local activityButtons={}
		function jobUI.chooseActivity(choice)
			local j=state and state.job; local a=j and j.activity
			if not jobUI.activityOpen or not a or a.progress>=a.goal or not a.options[choice] or a.options[choice]=='' or W:GetServerTimeNow()<a.readyAt or UIS:GetFocusedTextBox() or os.clock()<captureUntil then return false end
			local key=a.nonce..':'..a.rev; local now=os.clock()
			if jobUI.activityKey==key and now-(jobUI.activityAt or 0)<.8 then return true end
			jobUI.activityKey=key; jobUI.activityAt=now
			request:FireServer('JobActivity',j.id,{nonce=a.nonce,rev=a.rev,choice=choice}); return true
		end
		for i=1,3 do
			local choice=i
			local b=button(actionPanel,'',UDim2.fromOffset(12+(i-1)*150,86),UDim2.fromOffset(144,48),function() jobUI.chooseActivity(choice) end,palette.line)
			b.TextWrapped=true; b.TextSize=13; b.ZIndex=25; b.Modal=true; activityButtons[i]=b
		end
		local activityHelp=label(actionPanel,UIS.TouchEnabled and 'Tap an answer' or '1 / 2 / 3 or click',UDim2.fromOffset(12,139),UDim2.fromOffset(446,19),Enum.Font.GothamMedium,palette.muted,Enum.TextXAlignment.Center); activityHelp.TextSize=12; activityHelp.ZIndex=25
		scalable(actionPanel,660,550)
		local themes={
			strength={Color3.fromRGB(117,220,155),'IRON TEMPLE / LIFT CONTROL','LIFT IN THE GREEN ZONE'},
			pose={Color3.fromRGB(244,198,103),'ON AIR / DIRECTOR','HIT THE REQUESTED POSE'},
			photo={Color3.fromRGB(208,227,255),'CAMERA / SHUTTER','CAPTURE WHEN FOCUS LOCKS'},
			parcel={Color3.fromRGB(232,180,111),'DISPATCH / LABEL SCAN','MATCH THE SHIPPING LABEL'},
			cargo={Color3.fromRGB(107,201,220),'MARINA / LOAD MANIFEST','PLAN ALL SIX PACKAGES'},
			inspect={Color3.fromRGB(102,195,255),'AUTO / DIAGNOSTICS','SELECT THE FAULTY SYSTEM'},
			taxi={Color3.fromRGB(245,207,82),'CITY TAXI / METER','CONFIRM PASSENGER SERVICE'},
			scan={Color3.fromRGB(110,235,205),'ARTIFACT / SPECTRUM','SELECT THE MATCHING EMBLEM'},
			smash={Color3.fromRGB(255,108,100),'DISPLAY / AURA SEALS','STRIKE THE LIT SEAL IN GREEN'},
			memory={Color3.fromRGB(185,142,255),'ARCHIVE / EMBLEMS','MEMORIZE THEN REPEAT'},
			tune={Color3.fromRGB(106,202,255),'AURA / SYNCHRONIZER','ALIGN THE ENERGY WAVE'},
			pickup={Color3.fromRGB(242,192,87),'EXTRACTION / ARTIFACT','CONFIRM RECOVERY'},
			handoff={Color3.fromRGB(138,209,156),'HANDOFF / RECEIPT','CONFIRM DELIVERY'}}
		local statusBar=frame(actionPanel,UDim2.fromOffset(14,59),UDim2.fromOffset(442,3),palette.line); statusBar.ZIndex=25
		local statusFill=frame(statusBar,UDim2.new(),UDim2.fromScale(1,1),palette.gold); statusFill.ZIndex=26
		local glyphs={DIAMOND='◆',CIRCLE='●',TRIANGLE='▲',SUN='☀',MOON='☾',STAR='★'}
		local meters={}
		for i,b in ipairs(activityButtons) do
			local bar=frame(b,UDim2.new(0,4,1,-8),UDim2.new(1,-8,0,4),palette.line); bar.ZIndex=26
			local f=frame(bar,UDim2.new(),UDim2.fromScale(1,1),palette.teal); f.ZIndex=27
			meters[i]={bar=bar,fill=f}
		end
		function jobUI.drawActivity(j,now,driving)
			local a=j and j.activity; local _,h,r=rig(); local pos=r and r.Position
			if driving and h and h.SeatPart and h.SeatPart.Parent.PrimaryPart then pos=h.SeatPart.Parent.PrimaryPart.Position end
			local active=not not (a and not j.paused and pos and j.position and (Vector3.new(pos.X-j.position.X,0,pos.Z-j.position.Z)).Magnitude<=(j.radius or (j.mode=='carStop' and 12 or 10))+.5 and math.abs(pos.Y-j.position.Y)<=7.5 and now>=captureUntil and ((j.mode=='carStop')==(driving==true)))
			if active and not jobUI.activityOpen then
				if menuKind then closeMenu() end; stopHolding()
				print('[Mogg 2.5] Mission activity opened:',a.kind,j.id,j.index)
			end
			jobUI.activityOpen=active; actionPanel.Visible=active
			if not active then return end
			local t=W:GetServerTimeNow(); local ready=t>=a.readyAt and a.progress<a.goal and (a.kind~='pose' or t<=a.readyAt+1.65)
			local theme=themes[a.kind] or themes.handoff
			activityTitle.Text=theme[2]; activityTitle.TextColor3=theme[1]; activityPrompt.Text=a.progress>=a.goal and 'COMPLETE!' or a.prompt
			if a.kind=='memory' and a.sequence and t<(a.revealUntil or 0) then local seq={}; for _,i in ipairs(a.sequence) do seq[#seq+1]=glyphs[({'SUN','MOON','STAR'})[i]] end; activityPrompt.Text='MEMORIZE   '..table.concat(seq,'   ') end
			local timeLeft=a.kind=='pose' and math.min(a.deadline-t,a.readyAt+1.65-t) or a.deadline-t
			activityStatus.Text=string.format('%d/%d  |  %.1fs',a.progress,a.goal,math.max(0,timeLeft)); activityStatus.TextColor3=timeLeft<3 and palette.red or theme[1]
			statusFill.Size=UDim2.fromScale(a.progress/math.max(1,a.goal),1); statusFill.BackgroundColor3=theme[1]
			local meter=a.kind=='photo' or a.kind=='strength' or a.kind=='smash' or a.kind=='tune'
			activityTrack.Visible=meter
			if meter then
				local width=a.kind=='strength' and .20 or a.kind=='smash' and .23 or a.kind=='tune' and .18 or .15
				targetZone.Position=UDim2.fromScale(math.max(0,a.target-width),0); targetZone.Size=UDim2.fromScale(math.min(1,a.target+width)-math.max(0,a.target-width),1)
				local value=.5+.46*math.sin((t-a.readyAt)*a.speed+a.phase)
				cursor.Position=UDim2.new(value,-2,0,0); cursor.BackgroundColor3=ready and math.abs(value-a.target)<=width and Color3.fromRGB(105,245,181) or palette.text
			end
			for i,b in ipairs(activityButtons) do
				local option=a.options[i]; b.Visible=option~=nil and option~=''
				local display=option or ''
				if glyphs[display] then display=glyphs[display]..' '..display end
				if a.kind=='strength' then display=i==1 and 'L  •  CURL' or 'R  •  CURL'
				elseif a.kind=='photo' then display='◉  SHUTTER'
				elseif a.kind=='tune' then display='∿  SYNC'
				elseif a.kind=='smash' then display='▣ '..display
				elseif a.kind=='pose' then display=({'FLEX  •  POWER','HERO  •  FRAME','WAVE  •  STYLE'})[i]
				elseif a.kind=='inspect' then display=({'◉  BRAKES','∿  ENGINE','◎  TIRES'})[i]
				elseif a.kind=='parcel' then display='▥  '..display end
				b.Text=option and ('['..i..'] '..display) or ''
				b.BackgroundColor3=not ready and palette.line or a.correctDisplay==i and theme[1]:Lerp(palette.base,.35) or theme[1]:Lerp(palette.base,.76)
				meters[i].bar.Visible=a.kind=='cargo' and a.capacity~=nil
				if a.capacity then meters[i].fill.Size=UDim2.fromScale(math.clamp(a.capacity[i]/14,0,1),1) end
				b.Active=ready; b.AutoButtonColor=ready
			end
			activityHelp.Text=a.progress>=a.goal and 'COMPLETE / NEXT OBJECTIVE' or not ready and 'GET READY' or theme[3]..'   |   '..a.misses..'/3 ERRORS'
		end
	end -- activity UI scope
	local timingConsole=frame(gui,UDim2.new(.5,0,1,-18),UDim2.fromOffset(410,96),palette.base)
	timingConsole.AnchorPoint=Vector2.new(.5,1); timingConsole.ZIndex=24; timingConsole.Visible=false; line(timingConsole,palette.gold)
	local timingHeading=label(timingConsole,'PHOTO SHOOT  /  SHUTTER',UDim2.fromOffset(12,4),UDim2.fromOffset(386,22),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center); timingHeading.TextSize=15; timingHeading.ZIndex=25
	local timingButton=button(timingConsole,'Y / Z  TIMING',UDim2.fromOffset(12,30),UDim2.fromOffset(386,42),jobUI.submitTiming,palette.line); timingButton.ZIndex=25; timingButton.Modal=true; timingButton.Visible=false
	scalable(timingConsole,660,550)
	-- Centered arcade circuit, with visible energy and a moving interference column.
	local circuitPanel=frame(gui,UDim2.new(.5,0,1,-16),UDim2.fromOffset(394,460),palette.base)
	circuitPanel.AnchorPoint=Vector2.new(.5,1); circuitPanel.ZIndex=24; circuitPanel.Visible=false; circuitPanel.Active=true
	line(circuitPanel,palette.gold)
	local circuitTitle=label(circuitPanel,'AURA ENERGY CIRCUIT',UDim2.fromOffset(12,9),UDim2.fromOffset(370,25),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center)
	circuitTitle.TextSize=19; circuitTitle.ZIndex=25
	local circuitInfo=label(circuitPanel,'',UDim2.fromOffset(12,38),UDim2.fromOffset(370,26),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center)
	circuitInfo.TextSize=15; circuitInfo.ZIndex=25
	local circuitHint=label(circuitPanel,'Click a tile to turn it 90 degrees.',UDim2.fromOffset(12,66),UDim2.fromOffset(370,21),Enum.Font.GothamMedium,palette.muted,Enum.TextXAlignment.Center)
	circuitHint.TextSize=13; circuitHint.ZIndex=25
	local boardFrame=frame(circuitPanel,UDim2.fromOffset(46,91),UDim2.fromOffset(302,302),Color3.fromRGB(15,21,26))
	boardFrame.ZIndex=25
	local sourceLabel=label(circuitPanel,'IN',UDim2.fromOffset(5,91),UDim2.fromOffset(37,34),Enum.Font.GothamBlack,palette.teal,Enum.TextXAlignment.Center)
	sourceLabel.TextSize=14; sourceLabel.ZIndex=26
	local exitLabel=label(circuitPanel,'OUT',UDim2.fromOffset(350,91),UDim2.fromOffset(40,34),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center)
	exitLabel.TextSize=14; exitLabel.ZIndex=26
	local scannerHint=label(circuitPanel,'Red tiles are temporarily blocked.',UDim2.fromOffset(10,397),UDim2.fromOffset(374,20),Enum.Font.GothamMedium,palette.red,Enum.TextXAlignment.Center)
	scannerHint.TextSize=13; scannerHint.ZIndex=25
	local circuitCancel=button(circuitPanel,'CANCEL JOB',UDim2.fromOffset(100,421),UDim2.fromOffset(194,28),function() request:FireServer('JobCancel','') end,palette.line)
	circuitCancel.ZIndex=25; circuitCancel.Modal=true
	scalable(circuitPanel,650,550)
	local cells={}; local currentNonce=nil; local lastRev=nil; local lastColumn=nil
	function jobUI.rotateTile(tile)
		local j=state and state.job; local board=j and j.circuit
		if not jobUI.circuitOpen or not board or inCar() or UIS:GetFocusedTextBox() or os.clock()<captureUntil then return end
		if C.Circuit.scanner(board,W:GetServerTimeNow())==((tile-1)%board.size+1) then return end
		local now=os.clock(); local pending=jobUI.pendingCircuit
		if now-(jobUI.lastLockInput or -10)<.22 or (pending and pending.nonce==board.nonce and pending.rev==board.rev and now-pending.at<.7) then return end
		jobUI.lastLockInput=now; jobUI.pendingCircuit={nonce=board.nonce,rev=board.rev,at=now}
		request:FireServer('JobLock',j.id,{nonce=board.nonce,rev=board.rev,tile=tile})
	end
	local function drawCircuit(j,now,driving)
		local _,h,r=rig(); local board=j and j.circuit
		local active=board and not j.paused and r and h and h.Health>0 and not driving and now>=captureUntil and typeof(j.position)=='Vector3' and (Vector3.new(r.Position.X-j.position.X,0,r.Position.Z-j.position.Z)).Magnitude<=9 and math.abs(r.Position.Y-j.position.Y)<=7
		active=not not active
		if active and not jobUI.circuitOpen then if menuKind then closeMenu() end; stopHolding() end
		jobUI.circuitOpen=active; circuitPanel.Visible=active
		if not active then return end
		local n=board.size; local size=302/n; local serverNow=W:GetServerTimeNow()
		if currentNonce~=board.nonce then
			currentNonce=board.nonce; lastRev=nil; lastColumn=nil; jobUI.pendingCircuit=nil
			for _,cell in ipairs(cells) do cell.button:Destroy() end; table.clear(cells)
			for i=1,n*n do
				local index=i; local col=(i-1)%n; local row=math.floor((i-1)/n)
				local tile=button(boardFrame,'',UDim2.fromOffset(col*size+1,row*size+1),UDim2.fromOffset(size-2,size-2),function() jobUI.rotateTile(index) end,palette.card)
				tile.ZIndex=26; tile.AutoButtonColor=false
				local arms={}
				for d,rect in ipairs({{.43,0,.14,.5},{.5,.43,.5,.14},{.43,.5,.14,.5},{0,.43,.5,.14}}) do
					arms[d]=new('Frame',{Position=UDim2.fromScale(rect[1],rect[2]),Size=UDim2.fromScale(rect[3],rect[4]),BackgroundColor3=palette.muted,BorderSizePixel=0,ZIndex=27,Active=false},tile)
				end
				local core=new('Frame',{Position=UDim2.fromScale(.39,.39),Size=UDim2.fromScale(.22,.22),BackgroundColor3=palette.muted,BorderSizePixel=0,ZIndex=28,Active=false},tile)
				rounded(core,3); cells[i]={button=tile,arms=arms,core=core}
			end
			sourceLabel.Position=UDim2.fromOffset(5,91+(board.startRow-.5)*size-17)
			exitLabel.Position=UDim2.fromOffset(350,91+(board.exitRow-.5)*size-17)
		end
		local blocked=C.Circuit.scanner(board,serverNow)
		if lastRev~=board.rev or lastColumn~=blocked then
			lastRev=board.rev; lastColumn=blocked
			local powered,solved=C.Circuit.trace(board)
			exitLabel.TextColor3=solved and palette.teal or palette.gold
			for i,cell in ipairs(cells) do
				local disabled=(i-1)%n+1==blocked
				local col=powered[i] and Color3.fromRGB(105,245,181) or Color3.fromRGB(152,165,174)
				cell.button.BackgroundColor3=disabled and Color3.fromRGB(102,39,45) or powered[i] and Color3.fromRGB(37,69,60) or palette.card
				for d,arm in ipairs(cell.arms) do arm.Visible=bit32.band(board.masks[i],2^(d-1))~=0; arm.BackgroundColor3=col end
				cell.core.BackgroundColor3=col
			end
		end
		circuitInfo.Text=string.format('ROUND %d/%d  |  %.1fs',math.min((j.round or 0)+1,j.rounds or 1),j.rounds or 1,math.max(0,board.deadline-serverNow))
		circuitInfo.TextColor3=board.deadline-serverNow<8 and palette.red or palette.text
		scannerHint.Text=blocked and 'INTERFERENCE: wait for the red column to move.' or 'Connect IN to OUT. Green shows the powered route.'
	end
	local timingTrack=frame(timingConsole,UDim2.fromOffset(12,79),UDim2.fromOffset(386,7),palette.line); timingTrack.ZIndex=25; timingTrack.Visible=false
	local timingFill=frame(timingTrack,UDim2.fromScale(0,0),UDim2.fromScale(0,1),palette.gold); timingFill.ZIndex=26
	scalable(panel,870,570); scaleGui()
	local anchor=new('Part',{Name='JobWaypoint',Size=Vector3.new(.1,.1,.1),Transparency=1,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false},fxRoot)
	local ring=new('Part',{Name='JobCheckpoint',Shape=Enum.PartType.Cylinder,Size=Vector3.new(.13,16,16),Transparency=1,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Material=Enum.Material.Neon,Color=palette.gold},fxRoot)
	local lootCrate=new('Part',{Name='UnsecuredMissionLoot',Size=Vector3.new(2.2,1.3,1.5),Color=palette.gold,Material=Enum.Material.Metal,Transparency=1,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false},fxRoot)
	local marker=new('BillboardGui',{Size=UDim2.fromOffset(170,51),AlwaysOnTop=true,MaxDistance=1600,Enabled=false},anchor)
	local tag=label(marker,'▼ JOB',UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center); tag.TextWrapped=true; tag.TextSize=17; tag.TextStrokeTransparency=.1
	-- Two reusable previews, no physics and no extra checkpoint logic.
	local previews={}
	for i,col in ipairs(racePreviewColors) do
		local p=new('Part',{Name='RacePreview'..i,Shape=Enum.PartType.Cylinder,Size=Vector3.new(.14,22,22),Transparency=1,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Material=Enum.Material.SmoothPlastic,Color=col},fxRoot)
		local a=new('Part',{Name='RacePreviewAnchor'..i,Size=Vector3.new(.1,.1,.1),Transparency=1,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false},fxRoot)
		local b=new('BillboardGui',{Size=UDim2.fromOffset(130,40),AlwaysOnTop=true,MaxDistance=1600,Enabled=false},a)
		local t=label(b,'',UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBlack,col,Enum.TextXAlignment.Center); t.TextWrapped=true; t.TextSize=15; t.TextStrokeTransparency=.12
		previews[i]={ring=p,anchor=a,marker=b,tag=t}
	end
	local function drawRacePreviews(j)
		for i,v in ipairs(previews) do
			local pos,index=upcomingRaceCheckpoint(j,i)
			v.marker.Enabled=pos~=nil; v.ring.Transparency=pos and (i==1 and .45 or .58) or 1
			if pos then
				v.ring.CFrame=CFrame.new(pos+Vector3.new(0,.15,0))*CFrame.Angles(0,0,math.pi/2)
				v.anchor.Position=pos+Vector3.new(0,5,0)
				v.tag.Text='▼  '..(index==j.total and 'FINISH' or 'CHECKPOINT '..(index-1))
			end
		end
	end
	local arrow=label(panel,'',UDim2.fromOffset(10,68),UDim2.fromOffset(18,19),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center); arrow.TextSize=16
	distance.Position=UDim2.fromOffset(33,68); distance.Size=UDim2.fromOffset(231,19)
	-- A translucent race rival is a timed ghost, not another road traffic actor.
	local ghost=new('Model',{Name='MoggRaceRivalGhost'},fxRoot); local ghostParts={}
	local function ghostPiece(name,size,offset,col,shape)
		local piece=new('Part',{Name=name,Size=size,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=1,Color=col,Material=Enum.Material.SmoothPlastic},ghost)
		if shape then piece.Shape=shape end
		ghostParts[#ghostParts+1]={piece=piece,offset=offset}
		return piece
	end
	local body=ghostPiece('Body',Vector3.new(5.3,1.3,10),CFrame.new(0,0,0),Color3.fromRGB(164,125,236))
	ghostPiece('Cabin',Vector3.new(4.3,1.2,4.1),CFrame.new(0,1.1,.4),Color3.fromRGB(58,69,101))
	for _,x in ipairs({-2.45,2.45}) do for _,z in ipairs({-3.1,3.1}) do
			ghostPiece('Wheel',Vector3.new(.64,1.75,1.75),CFrame.new(x,-.48,z),Color3.fromRGB(31,35,46),Enum.PartType.Cylinder)
		end end
	local ghostTag=new('BillboardGui',{Size=UDim2.fromOffset(128,26),StudsOffsetWorldSpace=Vector3.new(0,2.7,0),AlwaysOnTop=false,MaxDistance=170,Enabled=false},body)
	local ghostLabel=label(ghostTag,'RIVAL GHOST',UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBlack,Color3.fromRGB(202,170,255),Enum.TextXAlignment.Center); ghostLabel.TextSize=13; ghostLabel.TextStrokeTransparency=.2
	local function hideGhost()
		ghostTag.Enabled=false; for _,v in ipairs(ghostParts) do v.piece.Transparency=1 end
	end
	local function drawGhost(j,now)
		if not j or not j.course or #j.course<2 or not j.raceTime or not j.rivalTime then hideGhost(); return end
		local elapsed=j.raceTime+math.max(0,now-lastStateAt); if elapsed>j.rivalTime+3 then hideGhost(); return end
		local total=0; for i=2,#j.course do total=total+(j.course[i]-j.course[i-1]).Magnitude end
		local dist=math.clamp(elapsed/j.rivalTime,0,1)*total
		local from,to=j.course[1],j.course[2]
		for i=2,#j.course do
			from,to=j.course[i-1],j.course[i]; local length=(to-from).Magnitude
			if dist<=length or i==#j.course then break end; dist=dist-length
		end
		local delta=to-from; local length=delta.Magnitude; if length<.01 then hideGhost(); return end
		local at=from+delta*math.clamp(dist/length,0,1)+Vector3.new(0,1.45,0)
		local direction=Vector3.new(delta.X,0,delta.Z); if direction.Magnitude<.01 then hideGhost(); return end
		local cf=CFrame.lookAt(at,at+direction.Unit)
		for _,v in ipairs(ghostParts) do v.piece.CFrame=cf*v.offset; v.piece.Transparency=.36 end; ghostTag.Enabled=true
	end
	-- Local waiting customer indicator at the taxi pickup (not a physical passenger seat).
	local customer=new('Model',{Name='TaxiCustomer'},fxRoot); local customerParts={}
	local function customerPiece(name,size,offset,col,shape)
		local p=new('Part',{Name=name,Size=size,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=1,Color=col},customer)
		if shape then p.Shape=shape end; customerParts[#customerParts+1]={p=p,offset=offset}; return p
	end
	local head=customerPiece('Head',Vector3.new(1,1,1),CFrame.new(0,3.6,0),Color3.fromRGB(220,180,144),Enum.PartType.Ball)
	customerPiece('Torso',Vector3.new(1.3,1.45,.7),CFrame.new(0,2.35,0),Color3.fromRGB(99,153,132))
	for _,side in ipairs({-1,1}) do
		customerPiece('Leg',Vector3.new(.5,1.4,.62),CFrame.new(side*.34,.85,0),Color3.fromRGB(50,60,67))
		customerPiece('Arm',Vector3.new(.35,1.3,.42),CFrame.new(side*.83,2.4,0),Color3.fromRGB(220,180,144))
	end
	local customerTag=new('BillboardGui',{Size=UDim2.fromOffset(130,24),StudsOffsetWorldSpace=Vector3.new(0,1.1,0),AlwaysOnTop=true,MaxDistance=85,Enabled=false},head)
	local customerLabel=label(customerTag,'TAXI CUSTOMER',UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBold,palette.gold,Enum.TextXAlignment.Center); customerLabel.TextSize=13; customerLabel.TextStrokeTransparency=.15
	local function drawCustomer(j)
		local waiting=j and j.id=='Taxi' and j.index%2==1 and typeof(j.position)=='Vector3'; customerTag.Enabled=not not waiting
		local _,h=rig(); local seat=h and h.SeatPart; local car=seat and seat.Parent
		local passenger=j and j.id=='Taxi' and j.index%2==0 and car and car:IsA('Model') and car.PrimaryPart and car:GetAttribute('MoggVehicle')
		for _,v in ipairs(customerParts) do
			v.p.Transparency=(waiting or passenger) and 0 or 1
			if waiting then v.p.CFrame=CFrame.new(j.position+Vector3.new(0,0,7))*v.offset
			elseif passenger then
				local body=car.PrimaryPart; local relative=v.offset.Position; v.p.CFrame=body.CFrame*CFrame.new(1.05,math.max(.25,relative.Y*.62-.95),.65)*CFrame.new(relative.X*.65,0,relative.Z)
			end
		end
	end
	function jobUI.render(now,driving)
		local j=state and state.job
		local visible=j and typeof(j.position)=='Vector3' and now>=captureUntil
		panel.Visible=not not visible; marker.Enabled=not not visible; ring.Transparency=visible and .64 or 1
		drawGhost(visible and j or nil,now); drawCustomer(visible and j or nil)
		drawRacePreviews(visible and j or nil)
		lootCrate.Transparency=visible and j.mode=='loot' and .12 or 1
		if visible and j.mode=='loot' then lootCrate.CFrame=CFrame.new(j.position+Vector3.new(0,.65,0)) end
		local _,_,timingRoot=rig()
		jobUI.timingOpen=not not (visible and not j.paused and j.mode=='challenge' and not driving and timingRoot and (timingRoot.Position-j.position).Magnitude<=12 and (j.pose or j.timingServer))
		timingConsole.Visible=jobUI.timingOpen; timingButton.Visible=jobUI.timingOpen; timingTrack.Visible=jobUI.timingOpen
		panel.Size=UDim2.fromOffset(274,122)
		drawCircuit(visible and j or nil,now,driving)
		jobUI.drawActivity(visible and j or nil,now,driving)
		if not visible then return end
		if timingButton.Visible then
			local delta=j.timingServer and j.timingServer-W:GetServerTimeNow() or nil
			local ready=delta and delta<=0 and delta>=-(j.window or 1.35)
			timingButton.Text=ready and (UIS.TouchEnabled and 'TAP NOW!' or 'Y / Z  NOW!') or delta and delta>0 and string.format('WAIT  %.1fs',delta) or 'HOLD POSITION AT TARGET'
			timingButton.BackgroundColor3=ready and Color3.fromRGB(66,128,80) or palette.line
			timingFill.Size=UDim2.fromScale(delta and math.clamp(delta>0 and 1-delta/4 or 1+delta/(j.window or 1.35),0,1) or 0,1)
		end
		heading.Text=j.name; clockText.Text=timeText(j.remaining-(now-lastStateAt))
		objective.Text=string.format('%d/%d  %s',j.index,j.total,j.objective)
		if j.mode=='challenge' then objective.Text=objective.Text..'  '..(j.round or 0)..'/'..(j.rounds or 0) elseif j.mode=='lock' then objective.Text=objective.Text..'  '..(j.round or 0)..'/'..(j.rounds or 0) elseif (j.mode=='escape' or j.requiresEscape) and not j.escaped then objective.Text='LOOT UNSECURED - ESCAPE POLICE FIRST' end
		anchor.Position=j.position+Vector3.new(0,5,0)
		local diameter=j.mode=='run' and (j.radius or 10)*2 or j.mode=='race' and 22 or j.mode=='carStop' and (j.radius or 10)*2 or j.mode=='loot' and 14 or 17
		ring.Size=Vector3.new(.14,diameter,diameter); ring.CFrame=CFrame.new(j.position+Vector3.new(0,.15,0))*CFrame.Angles(0,0,math.pi/2)
		local _,h,r=rig(); if not r then distance.Text=''; return end
		local at=r.Position; if driving and h.SeatPart and h.SeatPart.Parent.PrimaryPart then at=h.SeatPart.Parent.PrimaryPart.Position end
		local d=(j.position-at).Magnitude; local cam=W.CurrentCamera; local delta=j.position-at
		if cam and delta.Magnitude>1 then
			local localDir=cam.CFrame:VectorToObjectSpace(delta.Unit)
			local angle=math.atan2(localDir.X,-localDir.Z)
			arrow.Text='↑'; arrow.Rotation=math.deg(angle)
		else arrow.Text='•'; arrow.Rotation=0 end
		local detail=j.hold and j.hold>0 and (j.holdProgress or 0)>0 and string.format('  /  HOLD %.1f/%.1fs',j.holdProgress,j.hold) or j.raceTime and string.format(' / %.1fs vs %ds',j.raceTime+(now-lastStateAt),j.rivalTime or 0) or ''
		distance.Text=math.floor(d+.5)..' studs'..detail..(j.travelRemaining and (' / ETA '..math.max(0,math.ceil(j.travelRemaining-(now-lastStateAt)))..'s') or '')..(j.comfort and (' / COMFORT '..j.comfort..'%') or '')
		distance.TextColor3=j.travelRemaining and j.travelRemaining<8 and palette.red or palette.teal
		tag.Text='▼  '..math.floor(d+.5)..' studs\n'..(j.mode=='race' and 'CHECKPOINT' or j.mode=='carStop' and 'STOP HERE' or j.sprint and 'SPRINT THROUGH' or 'JOB TARGET')
	end
end
-- 1.4.5: Render a tiny static 3D city plan with a top-down camera. The
-- ViewportFrame itself is rounded; no rotating/clipped GuiObject descendants.
gui:SetAttribute('BootPhase','Building minimap')
local minimap={}
do
	local panel=new('Frame',{Name='MoggMinimap',Position=UDim2.new(0,12,1,-18),AnchorPoint=Vector2.new(0,1),Size=UDim2.fromOffset(176,190),BackgroundTransparency=1,BorderSizePixel=0},gui)
	local heading=label(panel,'CITY MAP',UDim2.fromOffset(13,2),UDim2.fromOffset(86,18),Enum.Font.GothamBlack,palette.text); heading.TextSize=12
	local info=label(panel,'',UDim2.fromOffset(99,2),UDim2.fromOffset(40,18),Enum.Font.GothamBold,palette.blue,Enum.TextXAlignment.Right); info.TextSize=10
	local toggle=button(panel,'−',UDim2.fromOffset(143,1),UDim2.fromOffset(20,19),nil,palette.line)
	local mapSize=150
	local mapClip=new('Frame',{Name='Radar',Position=UDim2.fromOffset(13,22),Size=UDim2.fromOffset(mapSize,mapSize),BackgroundColor3=Color3.fromRGB(48,48,48),BorderSizePixel=0},panel)
	new('UICorner',{CornerRadius=UDim.new(.5,0)},mapClip)
	new('UIStroke',{Color=Color3.fromRGB(112,112,112),Thickness=2,Transparency=.1},mapClip)
	local viewport=new('ViewportFrame',{Name='CityPlan',Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(48,48,48),BackgroundTransparency=0,BorderSizePixel=0,Ambient=Color3.new(1,1,1),LightColor=Color3.new(0,0,0),ZIndex=2},mapClip)
	new('UICorner',{CornerRadius=UDim.new(.5,0)},viewport)
	local world=new('WorldModel',{Name='StaticPlan'},viewport)
	local radarCamera=new('Camera',{Name='RadarCamera',FieldOfView=35},viewport)
	viewport.CurrentCamera=radarCamera
	local footer=label(panel,'+ CLINIC  G GYM  M MALL',UDim2.fromOffset(8,174),UDim2.fromOffset(160,14),Enum.Font.GothamBold,palette.muted,Enum.TextXAlignment.Center); footer.TextSize=9
	if UIS.TouchEnabled then panel.AnchorPoint=Vector2.new(1,0); panel.Position=UDim2.new(1,-12,0,50); footer.Visible=false end
	if UIS.TouchEnabled then scalable(panel,850,560) else scalable(panel,1000,650) end; scaleGui()
	local expanded=true
	local function registerRect(name,col,z,cx,cz,w,h,unusedHeading)
		-- All rectangles are expressed in world X/Z dimensions; vertical streets
		-- already have the narrow X dimension. Tiny height offsets avoid z-fighting.
		local top=(z-3)*.035
		new('Part',{Name=name,Size=Vector3.new(w,.08,h),CFrame=CFrame.new(cx,top-.04,cz),Color=col,Material=Enum.Material.SmoothPlastic,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false},world)
	end
	registerRect('Land',Color3.fromRGB(48,48,48),0,0,0,1800,1800)
	registerRect('Water',Color3.fromRGB(29,29,29),1,0,-905,1800,1190)
	-- Landmark / district masses.
	local blockColor=Color3.fromRGB(72,72,72)
	for _,b in ipairs({
		{-347,-159,54,78,0},{-241,-159,74,78,0},{241,-159,74,78,0},{347,-159,54,78,0},
		{-347,-61,54,78,0},{-241,-61,74,78,0},{241,-61,74,78,0},{347,-61,54,78,0},
		{-347,56,54,68,0},{-241,56,74,68,0},{241,56,74,68,0},{347,56,54,68,0},
		{-347,142,54,65,0},{-241,142,74,65,0},{241,142,74,65,0},{347,142,54,65,0},
		{-347,225,54,60,0},{-241,225,74,60,0},{241,225,74,60,0},{347,225,54,60,0},
		{0,142,350,56,0},{0,224,350,48,0},{0,-65,300,70,0},{0,65,300,70,0},
		{0,-269,728,34,0}
		}) do registerRect('Block',blockColor,2,table.unpack(b)) end
	local roadColor=Color3.fromRGB(136,136,136)
	for _,b in ipairs({
		{0,0,600,38,0},{0,0,300,44,0},{-300,26,38,503,90},{300,26,38,503,90},
		{0,-225,704,48,0},{0,278,600,38,0},{-190,26,24,503,90},{190,26,24,503,90},{0,185,380,24,0},
		{-271,-110,162,14,0},{271,-110,162,14,0},{-271,100,162,14,0},{-271,185,162,14,0},{271,100,162,14,0},{271,185,162,14,0},
		{0,-298,744,18,0}
		}) do registerRect('Road',roadColor,3,table.unpack(b)) end

	local center=Vector2.new(mapSize*.5,mapSize*.5)
	local zoom=135; local yaw=0; local origin=nil
	local function blip(name,col,size,text,zindex)
		return new('TextLabel',{Name=name,AnchorPoint=Vector2.new(.5,.5),Size=UDim2.fromOffset(size,size),BackgroundTransparency=1,Text=text,TextColor3=col,TextStrokeTransparency=.1,Font=Enum.Font.GothamBlack,TextSize=size,ZIndex=zindex,Visible=false},mapClip)
	end
	local you=blip('Player',Color3.new(1,1,1),16,'▲',10)
	local job=blip('Job',Color3.fromRGB(255,209,71),21,'◆',9)
	local futureJobs={}
	for i,col in ipairs(racePreviewColors) do futureJobs[i]=blip('RacePreviewBlip'..i,col,15-i*2,'◆',6) end
	local north=blip('North',palette.text,12,'N',8)
	local searchCenter=blip('LastKnown',Color3.fromRGB(255,151,66),15,'◎',8)
	local searchRing={}
	for i=1,36 do searchRing[i]=blip('SearchBoundary'..i,Color3.fromRGB(255,151,66),7,'•',4) end
	local cops,places={},{}; local bountyBlips={}; local aircraft={}
	local siteIcons={Tower={'T',Color3.fromRGB(255,209,71)},Hotel={'H',Color3.fromRGB(200,165,255)},Marina={'~',Color3.fromRGB(82,210,243)},Clinic={'+',Color3.fromRGB(104,236,163)},Gym={'G',Color3.fromRGB(255,147,72)},Mall={'M',Color3.fromRGB(255,161,219)},Auto={'A',Color3.fromRGB(92,218,237)},Barber={'B',Color3.fromRGB(200,165,255)},Bank={'$',Color3.fromRGB(113,233,134)},Pawn={'$',Color3.fromRGB(255,207,110)},Insurance={'I',Color3.fromRGB(109,223,208)},Fight={'F',Color3.fromRGB(255,105,105)},Police={'P',Color3.fromRGB(95,165,255)}}
	local function project(pos)
		local dx,dz=pos.X-origin.X,pos.Z-origin.Y
		local c,s=math.cos(yaw),math.sin(yaw)
		local scale=mapSize/(2*zoom)
		return Vector2.new((dx*c+dz*s)*scale,(-dx*s+dz*c)*scale)
	end
	local function place(marker,pos,edge)
		local delta=project(pos); local radius=mapSize*.5-marker.Size.X.Offset*.5-3
		if delta.Magnitude>radius then
			if not edge then marker.Visible=false; return end
			delta=delta.Unit*radius
		end
		local screen=center+delta
		marker.Position=UDim2.fromOffset(screen.X,screen.Y); marker.Visible=true
	end
	local function policeBody(m)
		if not m:IsA('Model') or tonumber(m:GetAttribute('MoggPoliceTarget'))~=player.UserId then return nil end
		local health=m:GetAttribute('MoggPoliceHealth')
		if health~=nil and (tonumber(health) or 0)<=0 then return nil end
		-- TrafficController 7.7 creates police as mode NPC, not Police.
		local body=m.PrimaryPart or m:FindFirstChild('Body')
		return body and body:IsA('BasePart') and body or nil
	end
	local scanTime=1
	local function scan()
		local traffic=W:FindFirstChild('MoggTraffic'); local seen={}
		if traffic then for _,m in ipairs(traffic:GetChildren()) do
				local body=policeBody(m)
				if body then
					local entry=cops[m]
					if not entry then
						local dot=new('Frame',{Name='Police',AnchorPoint=Vector2.new(.5,.5),Size=UDim2.fromOffset(9,9),BackgroundColor3=Color3.fromRGB(80,164,255),BorderSizePixel=0,ZIndex=7,Visible=false},mapClip)
						new('UICorner',{CornerRadius=UDim.new(.5,0)},dot)
						new('UIStroke',{Color=Color3.fromRGB(18,35,57),Thickness=1.5},dot)
						entry={marker=dot,pos=body.Position}; cops[m]=entry
					end
					entry.body=body; seen[m]=true
				end
			end end
		for m,v in pairs(cops) do if not seen[m] then v.marker:Destroy(); cops[m]=nil end end
		local air=W:FindFirstChild('MoggPoliceAir'); local airSeen={}
		if air then for _,m in ipairs(air:GetChildren()) do
			if m:IsA('Model') and m:GetAttribute('MoggPoliceTarget')==player.UserId and m.PrimaryPart then
				local entry=aircraft[m]
				if not entry then entry={marker=blip('AirSupport',Color3.fromRGB(114,210,255),17,'H',8),pos=m.PrimaryPart.Position}; aircraft[m]=entry end
				entry.body=m.PrimaryPart; airSeen[m]=true
			end
		end end
		for m,v in pairs(aircraft) do if not airSeen[m] then v.marker:Destroy(); aircraft[m]=nil end end
		local stations=W:FindFirstChild('MoggGameplayStations'); local siteSeen={}
		if stations then for _,m in ipairs(stations:GetChildren()) do
				local kind=m.Name:match('^(%w+)_Service$'); local icon=kind and siteIcons[kind]; local terminal=m:FindFirstChild('Terminal')
				if icon and terminal and terminal:IsA('BasePart') then
					local entry=places[m]
					if not entry then entry={marker=blip(kind,icon[2],14,icon[1],5)}; places[m]=entry end
					entry.pos=terminal.Position; siteSeen[m]=true
				end
			end end
		for m,v in pairs(places) do if not siteSeen[m] then v.marker:Destroy(); places[m]=nil end end
	end
	local function reset()
		origin=nil; scanTime=1; mapClip.Visible=false
	end
	toggle.Activated:Connect(function()
		expanded=not expanded; mapClip.Visible=expanded; footer.Visible=expanded and not UIS.TouchEnabled
		panel.Size=UDim2.fromOffset(176,expanded and 190 or 26); toggle.Text=expanded and '−' or '+'
		if not expanded then reset() end
	end)
	function minimap.render(dt,h,r,driving)
		if UIS.TouchEnabled then panel.Position=UDim2.new(1,-12,0,driving and 88 or 48) end
		panel.Visible=os.clock()>=captureUntil and (not UIS.TouchEnabled or (mobile.map and not menuKind and not gui:GetAttribute('TouchControlsBlocked')))
		if not expanded or not panel.Visible then reset(); return end
		local cam=W.CurrentCamera; local root=r; local car=nil
		if driving and h and h.SeatPart and h.SeatPart.Parent then car=h.SeatPart.Parent; root=car.PrimaryPart or r end
		if not root or not cam then reset(); return end
		local f=cam.CFrame.LookVector
		if f.X*f.X+f.Z*f.Z>.0001 then yaw=math.atan2(f.X,-f.Z) end
		local at=root.Position; local target=Vector2.new(at.X,at.Z)
		local velocity=root.AssemblyLinearVelocity
		local speed=car and (tonumber(car:GetAttribute('Speed')) or Vector2.new(velocity.X,velocity.Z).Magnitude) or 0
		local desired=135+math.clamp(math.abs(speed)/65,0,1)*145
		local alpha=1-math.exp(-math.clamp(dt,0,.1)*22)
		if not origin or (target-origin).Magnitude>75 then origin=target; zoom=desired
		else origin=origin:Lerp(target,alpha); zoom=zoom+(desired-zoom)*(1-math.exp(-4*math.clamp(dt,0,.1))) end
		-- Exactly the same projection is used for the camera and every blip.
		local focus=Vector3.new(origin.X,0,origin.Y)
		local height=zoom/math.tan(math.rad(radarCamera.FieldOfView*.5))
		radarCamera.CFrame=CFrame.lookAt(focus+Vector3.new(0,height,0),focus,Vector3.new(math.sin(yaw),0,-math.cos(yaw)))
		mapClip.Visible=true
		place(you,at,true)
		local facing=root.CFrame.LookVector; you.Rotation=math.deg(math.atan2(facing.X,-facing.Z)-yaw)
		place(north,focus+Vector3.new(0,0,-10000),true)
		local searching=state and state.wanted>0 and (state.policePhase=='search' or state.policePhase=='dispatch') and typeof(state.policeIntel)=='Vector3'
		searchCenter.Visible=false
		if searching then place(searchCenter,state.policeIntel,true) end
		for i,dot in ipairs(searchRing) do
			if searching then
				local angle=(i-1)/#searchRing*math.pi*2
				local radius=state.policeRadius or 85
				place(dot,state.policeIntel+Vector3.new(math.cos(angle)*radius,0,math.sin(angle)*radius),false)
			else dot.Visible=false end
		end
		local activeJob=state and state.job; job.Visible=false
		if activeJob and typeof(activeJob.position)=='Vector3' then
			place(job,activeJob.position,true); job.TextSize=19+2*math.sin(os.clock()*5)
		end
		-- Future checkpoints are only shown inside the map; the active one alone
		-- gets the edge indicator so the driver cannot confuse their directions.
		for i,b in ipairs(futureJobs) do
			local pos=upcomingRaceCheckpoint(activeJob,i)
			if pos then place(b,pos,false) else b.Visible=false end
		end
		-- Scan replicated actors at 5 Hz, then track their cached bodies each frame.
		scanTime=scanTime+dt
		if scanTime>=.2 then scanTime=0; scan() end
		for _,v in pairs(places) do place(v.marker,v.pos,false) end
		local bountySeen={}
		for _,b in ipairs(state and state.bounties or {}) do if not b.own and typeof(b.position)=='Vector3' then
				local marker=bountyBlips[b.id]
				if not marker then marker=blip('BountyArea',Color3.fromRGB(255,160,79),21,'?',11); bountyBlips[b.id]=marker end
				place(marker,b.position,true); bountySeen[b.id]=true
			end end
		for id,marker in pairs(bountyBlips) do if not bountySeen[id] then marker:Destroy(); bountyBlips[id]=nil end end
		local count=0
		for m,v in pairs(cops) do
			if v.body and v.body.Parent and m.Parent and policeBody(m) then
				local pos=v.body.Position
				v.pos=(v.pos-pos).Magnitude>75 and pos or v.pos:Lerp(pos,alpha)
				place(v.marker,v.pos,true); count=count+1
			else v.marker.Visible=false end
		end
		heading.Text=searching and 'SEARCH' or state and state.wanted>0 and 'PURSUIT' or 'CITY MAP'
		local airCount=0
		for m,v in pairs(aircraft) do
			if v.body and v.body.Parent and m.Parent then
				local pos=v.body.Position; v.pos=(v.pos-pos).Magnitude>100 and pos or v.pos:Lerp(pos,alpha)
				v.marker.TextColor3=m:GetAttribute('AirContact') and Color3.fromRGB(255,105,105) or Color3.fromRGB(114,210,255)
				place(v.marker,v.pos,true); airCount+=1
			else v.marker.Visible=false end
		end
		info.Text=airCount>0 and (count>0 and ('C'..count..' H'..airCount) or ('AIR '..airCount)) or count>0 and ('COPS '..count) or ''
		footer.Text=job.Visible and ('JOB '..math.floor((activeJob.position-at).Magnitude+.5)..' studs') or '+ CLINIC  G GYM  M MALL'
		footer.TextColor3=job.Visible and Color3.fromRGB(255,209,71) or palette.muted
	end
	-- Run after Roblox's camera update, independently of combat and job HUD.
	local binding='MoggMinimap_'..player.UserId
	Run:UnbindFromRenderStep(binding)
	Run:BindToRenderStep(binding,Enum.RenderPriority.Camera.Value+1,function(dt)
		if not gui.Parent then Run:UnbindFromRenderStep(binding); return end
		local _,h,r=rig(); minimap.render(dt,h,r,inCar())
	end)
end

local function updateHud()
	if not state then return end
	jobsButton.Text=state.job and 'J  JOB ACTIVE' or 'J  CITY JOBS'
	bountyButton.Text=(state.bountySelf or 0)>0 and 'H  WANTED' or 'H  BOUNTIES'
	if state.capture then showCapture(state.capture) end
	cash.Text=formatMoney(state.cash); level.Text='MOGG '..state.level
	local career=state.progress
	if career then
		local ready=0
		for _,rows in ipairs({career.daily,career.achievements}) do for _,q in ipairs(rows or {}) do if not q.claimed and q.value>=q.target then ready+=1 end end end
		progressionButton.Text='P  LV '..career.level..' / '..(ready>0 and (ready..' REWARDS') or career.rank)
		progressionButton.TextColor3=ready>0 and palette.gold or palette.text
		xpFill.Size=UDim2.fromScale(career.level>=C.Progress.MaxLevel and 1 or math.clamp((career.xp-career.floor)/math.max(1,career.next-career.floor),0,1),1)
	end
	for _,pair in ipairs({{'STATUS','status'},{'PSL','psl'},{'APPEAL','appeal'}}) do local x=stats[pair[1]]; local value=state[pair[2]] or 0; x.val.Text=tostring(value)..'/100'; x.fill.Size=UDim2.fromScale(math.clamp(value/100,0,1),1) end
	auraLabel.Text='AURA +'..state.aura
	local saveStatus=player:GetAttribute('MoggSaveStatus') or 'CONNECTING'
	statusText.Text=(state.bountySelf or 0)>0 and ('BOUNTY ON YOU '..formatMoney(state.bountySelf)) or ('SAVE: '..saveStatus)
	statusText.TextColor3=(saveStatus=='SESSION ONLY' or saveStatus:find('FAILED',1,true)) and palette.red or palette.muted
	pursuit.Visible=state.wanted>0
	if state.wanted>0 then
		star.Text=string.rep('★ ',state.wanted)..string.rep('☆ ',5-state.wanted)
		pursuitTitle.Text=(state.arrestProgress or 0)>0 and 'ARREST IN PROGRESS' or state.airContact and 'AIR CONTACT' or state.airActive and state.policePhase=='search' and 'AIR SEARCHING' or state.policePhase=='search' and 'SEARCHING' or state.policePhase=='dispatch' and 'POLICE DISPATCHED' or 'VISUAL CONTACT'
		pursuitTitle.TextColor3=state.policePhase=='search' and palette.gold or palette.red
		timer.TextSize=state.policePhase=='dispatch' and 12 or state.policePhase=='pursuit' and 15 or 23
		timer.Text=(state.arrestProgress or 0)>0 and (math.floor(state.arrestProgress*100)..'%') or state.policePhase=='pursuit' and 'CHASE' or state.policePhase=='dispatch' and 'EN ROUTE' or timeText(state.policeSearchDeadline and state.policeSearchDeadline-W:GetServerTimeNow() or state.pursuit)
	end
	energy.Text='AURA ENERGY  '..math.floor(state.energy+.5)..'/100'; energyFill.Size=UDim2.fromScale(math.clamp(state.energy/100,0,1),1)
	modalSub.Text='CASH '..formatMoney(state.cash)..'   /   BANK '..formatMoney(state.bank)
	if menuKind then renderMenu() end
end
-- Local audio and impact feedback: packaged Roblox sounds avoid external
-- uploaded audio dependencies. Pool limits and cooldowns prevent laser spam.
local combatFeedback={last={},chain=0,chainAt=0,shake=0}
combatFeedback.label=label(gui,'',UDim2.new(.5,-115,.64,0),UDim2.fromOffset(230,33),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center)
combatFeedback.label.TextSize=19; combatFeedback.label.TextStrokeTransparency=.25; combatFeedback.label.ZIndex=26; combatFeedback.label.Visible=false
-- Feedback sounds use built-in files; spatial environmental sounds use
-- Creator Store assets. If an asset cannot load, it does not block gameplay.
combatFeedback.sounds={
	-- Creator Store / Pro Sound Effects: separate air swings, physical impacts and energy.
	laser={'rbxassetid://9118792735',.19,.96,.78},heavy={'rbxassetid://9120729005',.27,.86,.55},hit={'rbxassetid://9119060148',.36,1.04,.5},
	jaw={'rbxassetid://9126229716',.32,.82,.62},stomp={'rbxassetid://9120729973',.35,.77,.9},charge={'rbxassetid://9126229490',.26,.94,.65},
	energy={'rbxassetid://9119902088',.20,.80,.62},ko={'rbxassetid://9117971909',.43,.86,.78},guard={'rbxassetid://9119902088',.18,.88,.55},mog={'electronicpingshort.wav',.26,1.05},
	click={'button.wav',.18,1.4},open={'electronicpingshort.wav',.18,1.35},cash={'electronicpingshort.wav',.35,1.45},success={'electronicpingshort.wav',.4,1.1},fail={'electronicpingshort.wav',.28,.6},alarm={'electronicpingshort.wav',.45,.72},warning={'electronicpingshort.wav',.27,.85},photo={'button.wav',.3,1.8},task={'button.wav',.25,1.12},door={'rbxassetid://9114143099',.23,1.15},crash={'rbxassetid://8125594257',.38,.94,.9},hurt={'rbxassetid://9119060148',.22,.84,.48},dodge={'rbxassetid://9126229715',.23,1.12,.48},collect={'electronicpingshort.wav',.25,1.6}
}
combatFeedback.activeSounds={}
function combatFeedback.sound(kind,position)
	local data=combatFeedback.sounds[kind]; if not data then return end
	local now=os.clock()
	local spatial=typeof(position)=='Vector3'
	local key=kind..(spatial and ':world' or ':local')
	local interval=kind=='laser' and .8 or (kind=='hit' or kind=='hurt') and .32 or .16
	if now-(combatFeedback.last[key] or -10)<interval then return end
	combatFeedback.last[key]=now
	-- Never stack another copy of the same combat effect on its own tail.
	local old=combatFeedback.activeSounds[key]
	if old and old.Parent then old:Stop(); old:Destroy() end
	local sound=Instance.new('Sound'); sound.Name='Mogg_'..kind
	sound.SoundId=data[1]:find('rbxassetid://',1,true) and data[1] or 'rbxasset://sounds/'..data[1]
	sound.Volume=data[2]*(spatial and .68 or 1)
	local variation=(kind=='hit' or kind=='hurt' or kind=='heavy' or kind=='jaw') and (.94+math.random()*.12) or 1
	sound.PlaybackSpeed=data[3]*variation
	if data[4] then
		local eq=Instance.new('EqualizerSoundEffect'); eq.LowGain=kind=='laser' and 0 or 3; eq.MidGain=-1; eq.HighGain=kind=='laser' and -5 or -3; eq.Parent=sound
	end
	local owner
	if spatial then
		local anchor=Instance.new('Part'); anchor.Name='MoggSoundAnchor'; anchor.Size=Vector3.new(.1,.1,.1); anchor.Transparency=1; anchor.Anchored=true; anchor.CanCollide=false; anchor.CanTouch=false; anchor.CanQuery=false; anchor.Position=position; anchor.Parent=fxRoot
		sound.RollOffMinDistance=5; sound.RollOffMaxDistance=65; sound.Parent=anchor; owner=anchor
	else sound.Parent=gui; owner=sound end
	combatFeedback.activeSounds[key]=sound
	-- Trim long sample tails and fade rather than sharply cutting the waveform.
	if data[4] then
		task.delay(data[4],function()
			if sound.Parent then Tween:Create(sound,TweenInfo.new(.12),{Volume=0}):Play() end
		end)
		Debris:AddItem(owner,data[4]+.16)
	else Debris:AddItem(owner,4) end
	sound:Play()
end
do
	local function connectButton(obj)
		if obj:IsA('GuiButton') then obj.Activated:Connect(function() combatFeedback.sound('click') end) end
	end
	for _,obj in ipairs(gui:GetDescendants()) do connectButton(obj) end
	gui.DescendantAdded:Connect(connectButton)
	game:GetService('ProximityPromptService').PromptTriggered:Connect(function(_,who)
		if who==player then combatFeedback.sound('click') end
	end)
	local ambient=Instance.new('Sound'); ambient.Name='MoggCityAmbience'; ambient.SoundId='rbxassetid://9112757705'; ambient.Looped=true; ambient.Volume=.13; ambient.Parent=gui; ambient:Play()
	local tracked={}; local scan=0
	-- Dedicated idle and running loops. Pitch stays near the recorded range.
	local engineProfiles={
		Sedan={idle=83837581406857,drive=6667206432,pitch=.90,max=44},
		SUV={idle=83837581406857,drive=6667206432,pitch=.78,max=40},
		Van={idle=83837581406857,drive=6667206432,pitch=.72,max=35},
		SportsCar={idle=83837581406857,drive=6667206432,pitch=1.04,max=56},
		MoggPoliceCruiser={idle=83837581406857,drive=6667206432,pitch=.87,max=64}
	}
	local function loop(parent,name,id,maxDistance)
		local snd=Instance.new('Sound'); snd.Name=name; snd.SoundId='rbxassetid://'..id; snd.Looped=true; snd.Volume=0; snd.RollOffMinDistance=6; snd.RollOffMaxDistance=maxDistance; snd.Parent=parent; snd:Play(); return snd
	end
	local function engineLayer(parent,name,id,profile)
		local snd=loop(parent,name,id,100); snd.RollOffMinDistance=18; snd.PlaybackSpeed=profile.pitch
		local eq=Instance.new('EqualizerSoundEffect'); eq.LowGain=3; eq.MidGain=0; eq.HighGain=-4; eq.Parent=snd
		return snd
	end
	local function playCollision(m,primary,own,impact)
		local speed=impact.Y
		local kind=impact.Z
		local force=math.clamp((speed-5)/43,0,1)
		local sound=Instance.new('Sound'); sound.Name='MoggVehicleCollision'
		-- Short metal hit for small bumps, metal crunch for props, car crash for high-speed collisions.
		sound.SoundId='rbxassetid://'..(kind==2 and '9116698826' or speed>=19 and '8125594257' or '9116669896')
		sound.Volume=(.26+.85*force)*(own and 1.35 or .65)
		sound.PlaybackSpeed=.94+math.random()*.12
		sound.RollOffMinDistance=12; sound.RollOffMaxDistance=85
		sound.Parent=own and gui or primary
		sound:Play(); Debris:AddItem(sound,5)
		if speed>=35 and kind~=2 then
			local glass=Instance.new('Sound'); glass.Name='MoggCollisionGlass'; glass.SoundId='rbxassetid://8113081527'
			glass.Volume=(.17+.20*force)*(own and 1 or .6); glass.RollOffMinDistance=12; glass.RollOffMaxDistance=75
			glass.Parent=own and gui or primary; glass:Play(); Debris:AddItem(glass,5)
		end
	end
	local function clear(m)
		local item=tracked[m]; if not item then return end
		for _,snd in pairs(item.sounds) do snd:Destroy() end; tracked[m]=nil
	end
	Run.Heartbeat:Connect(function(dt)
		scan+=dt
		-- Interpolate audio continuously, even though server speed arrives in snapshots.
		for m,item in pairs(tracked) do
			if not m.Parent then clear(m)
			elseif item.profile then
				local alpha=1-math.exp(-math.min(dt,.1)*8)
				item.speed+=(item.targetSpeed-item.speed)*alpha
				for key,snd in pairs(item.sounds) do
					if key=='idle' or key=='engine' then
						local level=math.clamp(item.speed/16,0,1)
						local rev=math.clamp(item.speed/item.profile.max,0,1.15)
						-- Soft gear-like RPM drops, no extreme chipmunk pitch.
						local gear=math.min(3,math.floor(rev*3))
						local rpm=math.clamp(rev*3-gear,0,1)
						local volume=item.audible*(key=='idle' and (.48*(1-level)+.08*level) or .68*level)
						snd.Volume+=(volume-snd.Volume)*alpha
						local pitch=item.profile.pitch*(key=='idle' and (.92+.12*level) or (.94+.26*rpm+.05*gear))
						snd.PlaybackSpeed+=(pitch-snd.PlaybackSpeed)*alpha
					end
				end
			end
		end
		if scan<.3 then return end; scan=0
		if not gui.Parent then for m in pairs(tracked) do clear(m) end; return end
		local _,h,r=rig(); if not r then for m in pairs(tracked) do clear(m) end; return end
		local ownCar=h and h.SeatPart and h.SeatPart.Parent
		local candidates={}
		for _,folderName in ipairs({'MoggTraffic','MoggPoliceAir'}) do
			local folder=W:FindFirstChild(folderName)
			if folder then for _,m in ipairs(folder:GetChildren()) do
				if m:IsA('Model') and m.PrimaryPart then
					local d=(m.PrimaryPart.Position-r.Position).Magnitude
					local air=m:GetAttribute('MoggPoliceAir')==true
					if (air or m:GetAttribute('VehicleMode')~='Parked' or m==ownCar) and d<(air and 270 or 85) then candidates[#candidates+1]={m=m,d=d,air=air,own=m==ownCar} end
				end
			end end
		end
		table.sort(candidates,function(a,b) if a.own~=b.own then return a.own end; return a.d<b.d end)
		local seen={}
		for i=1,math.min(5,#candidates) do
			local q=candidates[i]; local m=q.m; local primary=m.PrimaryPart; seen[m]=true
			local item=tracked[m]
			if not item then
				item={sounds={},impact=m:GetAttribute('MoggCollisionAudio')}; tracked[m]=item
				if q.air then item.sounds.rotor=loop(primary,'MoggRotor',9113417360,270)
				else
					local profile=engineProfiles[m.Name] or engineProfiles.Sedan
					item.profile=profile; item.speed=math.abs(tonumber(m:GetAttribute('MoggDriveSpeed')) or tonumber(m:GetAttribute('Speed')) or 0); item.targetSpeed=item.speed; item.audible=0
					item.sounds.idle=engineLayer(primary,'MoggEngineIdle',profile.idle,profile)
					item.sounds.engine=engineLayer(primary,'MoggEngineDrive',profile.drive,profile)
					if m:GetAttribute('MoggPoliceTarget') then item.sounds.siren=loop(primary,'MoggSiren',251931527,140) end
				end
			end
			local speed=math.abs(tonumber(m:GetAttribute('MoggDriveSpeed')) or tonumber(m:GetAttribute('Speed')) or 0)
			if item.profile then
				item.targetSpeed=speed
				-- Reduce only the player's motor when music is audible.
				local radio=game:GetService('SoundService'):FindFirstChild('MoggRadioPlayback')
				local radioOn=radio and radio:IsA('Sound') and radio.IsPlaying and radio.Volume>.05 and (not radio.SoundGroup or radio.SoundGroup.Volume>.01)
				item.audible=q.own and (radioOn and 0.57 or 1.15) or .40*math.clamp(1-q.d/110,0,1)
				-- Own motor is heard inside the car, independent of chase-camera distance.
				for key,snd in pairs(item.sounds) do
					if key=='idle' or key=='engine' then
						local desiredParent=q.own and gui or primary
						if snd.Parent~=desiredParent then snd.Parent=desiredParent; if not snd.IsPlaying then snd:Play() end end
					end
				end
				if m:GetAttribute('VehicleMode')=='Parked' and not q.own then item.audible=0 end
			end
			if item.sounds.siren then item.sounds.siren.Volume=.18 end
			if item.sounds.rotor then item.sounds.rotor.Volume=.35 end
			local impact=m:GetAttribute('MoggCollisionAudio')
			if typeof(impact)=='Vector3' and impact~=item.impact then
				item.impact=impact; playCollision(m,primary,q.own,impact)
			end
		end
		for m in pairs(tracked) do if not seen[m] then clear(m) end end
	end)
	gui.Destroying:Connect(function() for m in pairs(tracked) do clear(m) end end)
end
function combatFeedback.show(text,col)
	combatFeedback.label.Text=text; combatFeedback.label.TextColor3=col; combatFeedback.label.Visible=true; combatFeedback.untilAt=os.clock()+1.15
end
Run:BindToRenderStep('MoggCombatFeedback',Enum.RenderPriority.Camera.Value+1,function(dt)
	local now=os.clock()
	if combatFeedback.label.Visible and now>=(combatFeedback.untilAt or 0) then combatFeedback.label.Visible=false end
	local amp=combatFeedback.shake; combatFeedback.shake=amp*math.exp(-dt*15)
	local cam=W.CurrentCamera
	if cam and cam.CameraType~=Enum.CameraType.Scriptable and not player:GetAttribute('MoggMissionCamera') and not inCar() and amp>.005 then
		cam.CFrame=cam.CFrame*CFrame.Angles(math.sin(now*58)*amp,math.cos(now*47)*amp*.65,0)
	end
end)
gui.Destroying:Connect(function() Run:UnbindFromRenderStep('MoggCombatFeedback') end)
local function transient(kind,a,b,t,sourceId)
	if fxCount>=42 or typeof(a)~='Vector3' or typeof(b)~='Vector3' then return end
	if kind=='DoorOpen' or kind=='DoorClose' then combatFeedback.sound('door',a); return end
	local soundKind
	if kind=='Laser' or kind=='PoliceLaser' or kind=='TurretLaser' then soundKind='laser'
	elseif kind=='Jaw' then soundKind='jaw'
	elseif kind=='Charge' or kind=='Whip' then soundKind='charge'
	elseif kind=='Stomp' or kind=='PoliceAreaHit' or kind=='TurretPulse' then soundKind='stomp'
	elseif kind=='Smash' or kind=='PoliceHit' then soundKind='heavy'
	elseif kind=='Dodge' then soundKind='dodge'
	elseif kind=='Shield' then soundKind='guard'
	elseif kind=='Brow' then soundKind='energy'
	elseif kind=='Mog' then soundKind='mog'
	elseif kind:find('Warn',1,true) or kind:find('Lock',1,true) and kind:sub(1,6)=='Police' then soundKind='warning'
	elseif kind=='JobPhoto' then soundKind='photo'
	elseif kind=='JobMiss' then soundKind='fail'
	elseif kind:sub(1,3)=='Job' then soundKind='task' end
	if soundKind then
		if sourceId==player.UserId then
			if kind~='Laser' then combatFeedback.sound(soundKind) end -- local laser is handled once in the FX event
		else combatFeedback.sound(soundKind,a) end
	end
	if kind=='PoliceAimLock' then
		local p=fxPart('PoliceAimLock',Color3.fromRGB(255,87,68)); fxCount+=1
		beam(p,a,b,.30,palette.red); p.Transparency=.14
		local zone=fxPart('PoliceAimZone',Color3.fromRGB(225,100,88)); fxCount+=1; beam(zone,a,b,math.clamp(tonumber(t) or 5,2,8)*2,Color3.fromRGB(225,100,88)); zone.Transparency=.88
		Debris:AddItem(p,.65); Debris:AddItem(zone,.65); task.delay(.7,function() fxCount=math.max(0,fxCount-2) end); return
	end
	if kind=='PoliceAreaWarn' or kind=='PoliceAreaHit' or kind=='PoliceDisruptWarn' or kind=='PoliceDisruptHit' or kind=='PoliceAreaLock' or kind=='PoliceDisruptLock' then
		local lock=kind:find('Lock')~=nil; local warn=kind:find('Warn')~=nil or lock; local purple=kind:find('Disrupt')~=nil
		local col=purple and Color3.fromRGB(185,102,255) or Color3.fromRGB(255,119,74)
		local radius=math.clamp(tonumber(t) or 5,2,12); local p=fxPart(kind,col); fxCount+=1
		p.Shape=Enum.PartType.Cylinder; p.CFrame=CFrame.new(b-Vector3.new(0,2.3,0))*CFrame.Angles(0,0,math.pi/2); p.Size=Vector3.new(.15,radius*2,radius*2); p.Transparency=warn and .62 or .24
		local duration=lock and .55 or warn and 1.25 or .45
		Tween:Create(p,TweenInfo.new(duration),{Transparency=warn and .80 or 1,Size=Vector3.new(.15,radius*2,radius*2)}):Play()
		Debris:AddItem(p,duration); task.delay(duration+.05,function() fxCount=math.max(0,fxCount-1) end)
		if warn then
			local tag=new('BillboardGui',{Size=UDim2.fromOffset(100,24),StudsOffsetWorldSpace=Vector3.new(0,2.1,0),AlwaysOnTop=false,MaxDistance=75},p)
			local txt=label(tag,purple and 'DISRUPTION' or 'DODGE!',UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBlack,col,Enum.TextXAlignment.Center); txt.TextSize=14; txt.TextStrokeTransparency=.2
		end
		return
	end
	if kind:sub(1,3)=='Job' then
		local col=kind=='JobMiss' and palette.red or kind=='JobPhoto' and Color3.new(1,1,1) or kind=='JobLock' and palette.teal or kind=='JobCar' and Color3.fromRGB(90,180,255) or kind=='JobFitness' and palette.green or palette.gold
		local p=fxPart(kind,col); fxCount+=1; p.Shape=kind=='JobDelivery' and Enum.PartType.Block or Enum.PartType.Ball; p.Size=kind=='JobDelivery' and Vector3.new(1.5,1.2,1.5) or Vector3.new(.6,.6,.6); p.CFrame=CFrame.new(b+Vector3.new(0,1.3,0)); p.Transparency=.25
		local light=Instance.new('PointLight'); light.Color=col; light.Brightness=kind=='JobPhoto' and 6 or 2; light.Range=kind=='JobPhoto' and 18 or 9; light.Parent=p
		Tween:Create(p,TweenInfo.new(.32),{Transparency=1,Size=kind=='JobDelivery' and Vector3.new(.2,.2,.2) or Vector3.new(5,5,5),Position=p.Position+Vector3.new(0,kind=='JobDelivery' and 2 or .2,0)}):Play(); Debris:AddItem(p,.4); task.delay(.45,function() fxCount=math.max(0,fxCount-1) end)
		if kind=='JobPhoto' and sourceId==player.UserId then
			local flash=new('Frame',{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=.62,BorderSizePixel=0,ZIndex=40},gui)
			Tween:Create(flash,TweenInfo.new(.18),{BackgroundTransparency=1}):Play(); Debris:AddItem(flash,.25)
		end
		return
	elseif kind=='TurretLaser' or kind=='TurretPulse' then
		local p=fxPart(kind,kind=='TurretPulse' and Color3.fromRGB(255,154,65) or Color3.fromRGB(75,220,255)); fxCount+=1
		beam(p,a,b,kind=='TurretPulse' and .7 or .24,p.Color); Debris:AddItem(p,.18); task.delay(.22,function() fxCount=math.max(0,fxCount-1) end); return
	end
	local col=(kind=='PoliceLaser' or kind=='PoliceWarn' or kind=='PoliceWarnRanged' or kind=='PoliceHit') and palette.red or kind=='Dodge' and palette.teal or kind=='Laser' and laserColor(t or 1) or rarityColor(t or 1)
	if kind=='PoliceWarn' or kind=='PoliceWarnRanged' then
		local p=fxPart('PoliceWarning',palette.red); fxCount=fxCount+1; p.Shape=Enum.PartType.Cylinder; p.CFrame=CFrame.new(a-Vector3.new(0,2.2,0))*CFrame.Angles(0,0,math.pi/2); p.Size=Vector3.new(.12,6,6); p.Transparency=.58
		Tween:Create(p,TweenInfo.new(.68),{Size=Vector3.new(.12,11,11),Transparency=.85}):Play(); Debris:AddItem(p,.92); task.delay(1,function() fxCount=math.max(0,fxCount-1) end)
		local marker=new('BillboardGui',{Size=UDim2.fromOffset(28,32),StudsOffsetWorldSpace=Vector3.new(0,3.5,0),AlwaysOnTop=false,MaxDistance=80},p); local text=label(marker,'!',UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBlack,palette.red,Enum.TextXAlignment.Center); text.TextSize=27; text.TextStrokeTransparency=.2
		if kind=='PoliceWarnRanged' and fxCount<40 and (b-a).Magnitude>.1 then
			local telegraph=fxPart('IncomingLaser',palette.red); fxCount=fxCount+1; beam(telegraph,a,b,.095,palette.red); telegraph.Color=palette.red; telegraph.Transparency=.4
			Debris:AddItem(telegraph,.90); task.delay(1,function() fxCount=math.max(0,fxCount-1) end)
		end
	elseif kind=='Laser' and sourceId and fxCount<40 then
		local source=Players:GetPlayerByUserId(sourceId); local head=source and source.Character and source.Character:FindFirstChild('Head')
		for _,side in ipairs({-1,1}) do
			local p=fxPart('LaserPulse',col); fxCount=fxCount+1; local from=head and eyeOrigin(head,side) or a+Vector3.new(side*.18,0,0)
			beam(p,from,b,.24+(t or 1)*.035,col); Debris:AddItem(p,.22)
			task.delay(.25,function() fxCount=math.max(0,fxCount-1) end)
		end
	elseif kind=='Laser' or kind=='PoliceLaser' or kind=='Dodge' or kind=='Charge' then
		local p=fxPart('LaserPulse',col); fxCount=fxCount+1; beam(p,a,b,(kind=='Charge' or kind=='Dodge') and .7 or kind=='PoliceLaser' and .25 or .28+(t or 1)*.04,col); Debris:AddItem(p,.22)
		task.delay(.25,function() fxCount=math.max(0,fxCount-1) end)
	else
		local p=fxPart(kind,col); fxCount=fxCount+1; p.Shape=Enum.PartType.Ball; p.Transparency=.55
		local radius=kind=='Shield' and 5 or kind=='Mog' and 5 or kind=='Stomp' and (20*(1+.035*((t or 1)-1))) or 12
		local center=kind=='Shield' and a or b
		local endSize=Vector3.new(radius,radius,radius)
		if kind=='Brow' then
			p.CFrame=CFrame.new(b); p.Size=Vector3.new(4,4,4); endSize=Vector3.new(.3,.3,.3); p.Transparency=.38
		elseif kind=='Whip' then
			p.Shape=Enum.PartType.Cylinder; p.CFrame=CFrame.new(center-Vector3.new(0,1.3,0))*CFrame.Angles(0,0,math.pi/2); local diameter=34*(1+.035*((t or 1)-1)); p.Size=Vector3.new(.18,diameter,diameter); endSize=Vector3.new(.18,1,1)
		elseif kind=='Stomp' then
			p.Shape=Enum.PartType.Cylinder; p.CFrame=CFrame.new(center-Vector3.new(0,1.8,0))*CFrame.Angles(0,0,math.pi/2); p.Size=Vector3.new(.16,1,1); endSize=Vector3.new(.16,radius*2,radius*2)
		elseif kind=='Jaw' then p.Shape=Enum.PartType.Block; p.CFrame=(b-a).Magnitude>.05 and CFrame.lookAt(center,center+(b-a).Unit) or CFrame.new(center); p.Size=Vector3.new(2,.6,.6); endSize=Vector3.new(9,3,4)
		elseif kind=='Smash' then p.Shape=Enum.PartType.Ball; p.CFrame=CFrame.new(center); p.Size=Vector3.new(.7,.7,.7); endSize=Vector3.new(5,5,5)
		else p.CFrame=CFrame.new(center); p.Size=Vector3.new(1,1,1) end
		local tween=Tween:Create(p,TweenInfo.new(.3,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Size=endSize,Transparency=1}); tween:Play(); Debris:AddItem(p,.36)
		task.delay(.4,function() fxCount=math.max(0,fxCount-1) end)
	end
end
local hitCount=0; local hitFlash=0
local function damageNumber(pos,damage,defeated)
	if typeof(pos)~='Vector3' or type(damage)~='number' then return end
	local now=os.clock(); hitFlash=now+.18
	if defeated then combatFeedback.sound('ko')
	elseif holding~='Laser' then combatFeedback.sound('hit') end
	combatFeedback.shake=math.max(combatFeedback.shake,defeated and .027 or math.min(.016,.004+damage*.00013))
	combatFeedback.chain=now-combatFeedback.chainAt<1.6 and combatFeedback.chain+1 or 1; combatFeedback.chainAt=now
	if defeated then combatFeedback.show('MOGGED / KO',palette.gold)
	elseif combatFeedback.chain>=3 then combatFeedback.show('HIT STREAK  ×'..combatFeedback.chain,palette.teal) end
	-- Small confirmed-hit sparks are not created for a missed attack.
	if fxCount<36 and now-(combatFeedback.sparkAt or 0)>.12 then
		combatFeedback.sparkAt=now
		local col=defeated and palette.gold or Color3.fromRGB(255,230,161)
		for i=1,3 do
			local p=fxPart('HitSpark',col); fxCount+=1; p.Size=Vector3.new(.14,.14,.6); p.Transparency=.05
			local dir=Vector3.new(math.cos(i*2.4+now),.5,math.sin(i*2.4+now)); p.CFrame=CFrame.lookAt(pos,pos+dir)
			Tween:Create(p,TweenInfo.new(.21),{Position=pos+dir*2.5,Transparency=1,Size=Vector3.new(.05,.05,.1)}):Play()
			Debris:AddItem(p,.26); task.delay(.3,function() fxCount=math.max(0,fxCount-1) end)
		end
	end
	if hitCount>=16 then return end; hitCount=hitCount+1
	local anchor=new('Part',{Name='DamageNumber',Size=Vector3.new(.1,.1,.1),Position=pos+Vector3.new(0,1,0),Transparency=1,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false},fxRoot)
	local tag=new('BillboardGui',{Size=UDim2.fromOffset(75,30),AlwaysOnTop=false,MaxDistance=125},anchor)
	local text=label(tag,defeated and 'KO!' or tostring(math.floor(damage+.5)),UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBlack,defeated and palette.gold or palette.text,Enum.TextXAlignment.Center); text.TextSize=defeated and 20 or 17; text.TextStrokeTransparency=.12
	Tween:Create(anchor,TweenInfo.new(.65,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Position=anchor.Position+Vector3.new(0,2,0)}):Play()
	Tween:Create(text,TweenInfo.new(.25,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.38),{TextTransparency=1,TextStrokeTransparency=1}):Play()
	Debris:AddItem(anchor,.68); task.delay(.7,function() hitCount=math.max(0,hitCount-1) end)
end
update.OnClientEvent:Connect(function(kind,a,b,c,d,e)
	if kind=='State' and type(a)=='table' then
		if jobUI.restoreCamera and (not a.job or a.job.paused or (state and state.job and (state.job.id~=a.job.id or state.job.index~=a.job.index or (state.job.frozen and not a.job.frozen)))) then jobUI.restoreCamera() end
		local previous=state
		achievementToast.progress(previous,a)
		if previous then
			if (a.wanted or 0)>(previous.wanted or 0) then combatFeedback.sound('alarm')
			elseif (previous.wanted or 0)>0 and (a.wanted or 0)==0 then combatFeedback.sound('success')
			elseif a.policePhase=='search' and (previous.wanted or 0)>(a.wanted or 0) then combatFeedback.sound('collect') end
			if a.job and (not previous.job or a.job.id~=previous.job.id or a.job.index~=previous.job.index) then combatFeedback.sound('task') end
		end
		state=a; lastStateAt=os.clock(); combatPerks=C.Perks(state)
		for _,ability in ipairs(C.Abilities) do combatStats[ability.id]=C.AbilityStats(state,ability.id) end
		for id,remaining in pairs(state.cooldowns or {}) do if type(remaining)=='number' then localCooldown[id]=math.max(localCooldown[id] or 0,lastStateAt+remaining) end end
		updateHud()
	elseif kind=='ProgressNotice' and type(a)=='string' then
		combatFeedback.sound('ko'); combatFeedback.show(a,palette.gold)
		local newLevel=a:match('^LEVEL (%d+)')
		if newLevel then achievementToast.push('Career Level '..newLevel) end
	elseif kind=='CombatDefense' and type(a)=='string' then
		combatFeedback.sound('guard'); combatFeedback.show(a=='DODGE' and 'PERFECT DODGE' or a=='BLOCK' and 'SHIELD BLOCK' or 'COUNTER HIT',a=='COUNTER' and palette.gold or palette.teal)
	elseif kind=='PoliceDamage' and type(a)=='number' then
		combatFeedback.sound('hurt')
		combatFeedback.shake=math.max(combatFeedback.shake,math.min(.036,.008+a*.0005))
		local flash=new('Frame',{Size=UDim2.fromScale(1,1),BackgroundColor3=palette.red,BackgroundTransparency=.90,BorderSizePixel=0,ZIndex=30,Active=false},gui)
		local tag=label(flash,'-'..math.ceil(a)..' HP',UDim2.new(.5,-60,.5,70),UDim2.fromOffset(120,30),Enum.Font.GothamBlack,palette.red,Enum.TextXAlignment.Center); tag.TextSize=21; tag.ZIndex=31; tag.TextStrokeTransparency=.35
		Tween:Create(flash,TweenInfo.new(.3),{BackgroundTransparency=1}):Play(); Tween:Create(tag,TweenInfo.new(.55),{TextTransparency=1,TextStrokeTransparency=1,Position=UDim2.new(.5,-60,.5,45)}):Play(); Debris:AddItem(flash,.6)
	elseif kind=='Hit' then damageNumber(a,b,c); if mobile.tutorialEvent then mobile.tutorialEvent('Hit') end
	elseif kind=='Captured' then combatFeedback.sound('fail'); if jobUI.restoreCamera then jobUI.restoreCamera() end; showCapture(a)
	elseif kind=='Notice' then
		if type(a)=='string' then
			local text=a:upper()
			if a:sub(1,7)=='MOGGED!' then combatFeedback.sound('mog'); combatFeedback.show(a,palette.gold)
			elseif text:find('FAILED',1,true) or text:find('NOT ENOUGH',1,true) or text:find('OUTMOGGED',1,true) or text:find('CANCELLED',1,true) then combatFeedback.sound('fail')
			elseif text:find('RADIO CALL',1,true) or text:find('SECURITY CALLING',1,true) or text:find('VISUAL CONTACT',1,true) or text:find('AIR SUPPORT',1,true) then combatFeedback.sound('alarm')
			elseif text:find('COMPLETE!',1,true) or text:find('ALARM PREVENTED',1,true) then combatFeedback.sound('success')
			elseif text:find('PURCHASED',1,true) or text:find('SOLD',1,true) or text:find('+$',1,true) or text:find('UNLOCKED',1,true) then combatFeedback.sound('cash')
			elseif text:find('COLLECTED',1,true) or text:find('SECURITY DISABLED',1,true) then combatFeedback.sound('collect')
			else combatFeedback.sound('open') end
		end
		achievementToast.notice(a)
		notify(a)
	elseif kind=='Shop' and type(a)=='string' then combatFeedback.sound('open'); openMenu(a)
	elseif kind=='FX' then
		if a=='Laser' and e==player.UserId then combatFeedback.sound('laser') end
		if not (a=='Laser' and e==player.UserId and holding=='Laser' and predicted[1].Transparency<1) then transient(a,b,c,d,e) end
	elseif kind=='Car' and typeof(a)=='Vector3' then
		combatFeedback.sound('collect')
		local marker=new('Part',{Name='GarageMarker',Size=Vector3.new(.1,.1,.1),Position=a+Vector3.new(0,4,0),Transparency=1,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false},fxRoot)
		local billboard=new('BillboardGui',{Size=UDim2.fromOffset(140,32),AlwaysOnTop=true,MaxDistance=160},marker)
		local text=label(billboard,'▼ YOUR CAR',UDim2.new(),UDim2.fromScale(1,1),Enum.Font.GothamBold,palette.gold,Enum.TextXAlignment.Center); text.TextStrokeTransparency=.25
		Debris:AddItem(marker,25)
	end
end)
-- High-priority binding catches the timing keys even if a GUI or the default
-- control stack consumes the ordinary keyboard event. Z covers QWERTZ layouts.
game:GetService('ContextActionService'):BindActionAtPriority('MoggJobTiming',function(_,inputState)
	if UIS:GetFocusedTextBox() or os.clock()<captureUntil or inCar() then return Enum.ContextActionResult.Pass end
	local j=state and state.job
	if not j or j.mode~='challenge' or not j.timingServer then return Enum.ContextActionResult.Pass end
	if inputState==Enum.UserInputState.Begin then jobUI.submitTiming() end
	return Enum.ContextActionResult.Sink
end,false,3001,Enum.KeyCode.Y,Enum.KeyCode.Z)
UIS.InputBegan:Connect(function(input,processed)
	if UIS:GetFocusedTextBox() or os.clock()<captureUntil then return end
	if jobUI.circuitOpen or jobUI.activityOpen or jobUI.timingOpen or (state and state.job and state.job.frozen) then
		if input.KeyCode==Enum.KeyCode.Escape then request:FireServer('JobCancel',''); return end
		if input.KeyCode==Enum.KeyCode.Q and state and state.job and state.job.interior then request:FireServer('JobPause',''); return end
		if jobUI.circuitOpen then return end
		if jobUI.timingOpen and (input.KeyCode==Enum.KeyCode.Y or input.KeyCode==Enum.KeyCode.Z) then jobUI.submitTiming(); return end
		if not inCar() and not processed then
			if input.KeyCode==Enum.KeyCode.X then cast('Dodge'); return elseif input.KeyCode==Enum.KeyCode.V then cast('Shield'); return end
		end
		for i,k in ipairs({Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three}) do if input.KeyCode==k then jobUI.chooseActivity(i); return end end
		return
	end
	if input.KeyCode==Enum.KeyCode.R then
		if menuKind and C.ShopNames[menuKind] and menuKind~='Jobs' then openMenu('Raids:'..menuKind) else request:FireServer('OpenRaidMenu','') end; return
	end
	if input.KeyCode==Enum.KeyCode.H then if menuKind=='Bounties' then closeMenu() else openMenu('Bounties') end; return end
	if input.KeyCode==Enum.KeyCode.P and not processed then if menuKind=='Progression' then closeMenu() else openMenu('Progression') end; return end
	if input.KeyCode==Enum.KeyCode.Y or input.KeyCode==Enum.KeyCode.Z then
		if jobUI.submitTiming() then return end
	end
	if input.KeyCode==Enum.KeyCode.J and menuKind and C.ShopNames[menuKind] and menuKind~='Jobs' then openMenu('Jobs:'..menuKind); return end
	if inCar() then
		if input.KeyCode==Enum.KeyCode.J then
			request:FireServer('OpenJobMenu',''); return
		elseif input.KeyCode==Enum.KeyCode.G then
			request:FireServer('OpenNearbyShop',''); return
		end
	end
	if processed then return end
	if input.UserInputType==Enum.UserInputType.MouseButton1 and not menuKind and not inCar() then
		for i,id in ipairs(hotIds) do if id=='Laser' then startSlot(i,input); return end end
	end
	if input.KeyCode==Enum.KeyCode.I then if menuKind=='Inventory' then closeMenu() else openMenu('Inventory') end; return end
	if input.KeyCode==Enum.KeyCode.B then if menuKind=='Abilities' then closeMenu() else openMenu('Abilities') end; return end
	if input.KeyCode==Enum.KeyCode.J then request:FireServer('OpenJobMenu',''); return end
	if input.KeyCode==Enum.KeyCode.Escape and menuKind then closeMenu(); return end
	if menuKind or inCar() then return end
	if input.KeyCode==Enum.KeyCode.X then cast('Dodge'); return elseif input.KeyCode==Enum.KeyCode.V then cast('Shield'); return end
	for i,k in ipairs(hotkeys) do if input.KeyCode==k then startSlot(i,input); break end end
end)
UIS.InputEnded:Connect(function(input) if input==holdToken then stopHolding() end end)
UIS.WindowFocusReleased:Connect(stopHolding)
player.CharacterAdded:Connect(function() closeMenu(); stopHolding(); task.delay(.5,function() request:FireServer('Sync') end) end)
-- The server owns NPC position/health. Only local limb posing is animated here.
local vehicleHealth=frame(gui,UDim2.new(1,-12,0,48),UDim2.fromOffset(188,43),palette.base)
vehicleHealth.Name='VehicleHealth'; vehicleHealth.AnchorPoint=Vector2.new(1,0); vehicleHealth.Visible=false; line(vehicleHealth)
local vehicleHealthText=label(vehicleHealth,'VEHICLE',UDim2.fromOffset(9,3),UDim2.fromOffset(170,22),Enum.Font.GothamBold,palette.text); vehicleHealthText.TextSize=12
local vehicleTrack=frame(vehicleHealth,UDim2.fromOffset(9,29),UDim2.fromOffset(170,6),palette.line); vehicleTrack.ClipsDescendants=true
local vehicleFill=frame(vehicleTrack,UDim2.new(),UDim2.fromScale(1,1),palette.green)
scalable(vehicleHealth,850,590); scaleGui()
local function drawVehicleHealth(h,driving)
	local seat=driving and h and h.SeatPart; local car=seat and seat.Parent
	local maximum=car and tonumber(car:GetAttribute('MoggVehicleMaxHealth')) or nil
	vehicleHealth.Visible=maximum~=nil and maximum>0 and not capture.Visible and not UIS.TouchEnabled
	if not vehicleHealth.Visible then return end
	local value=math.clamp(tonumber(car:GetAttribute('MoggVehicleHealth')) or maximum,0,maximum)
	local ratio=value/maximum
	vehicleHealthText.Text='VEHICLE  '..math.ceil(value)..' / '..maximum
	vehicleFill.Size=UDim2.fromScale(ratio,1)
	vehicleFill.BackgroundColor3=ratio>.5 and palette.green or ratio>.25 and palette.gold or palette.red
end
local actorFolder=nil; local animElapsed=0; local hudElapsed=0; local syncElapsed=0
local function animateNPCs()
	actorFolder=W:FindFirstChild('MoggGameplayNPCs'); local cam=W.CurrentCamera; if not actorFolder or not cam then return end
	local p=cam.CFrame.Position; local now=os.clock()
	for _,m in ipairs(actorFolder:GetChildren()) do
		local root=m:IsA('Model') and m.PrimaryPart
		if root and (root.Position-p).Magnitude<105 and not m:GetAttribute('Airborne') then
			local scale=root.Size.X/.2; local cf=root.CFrame; local phase=m:GetAttribute('Walking') and now*(m:GetAttribute('Police') and 12 or 9) or 0
			for _,side in ipairs({-1,1}) do
				local k=side<0 and 'L' or 'R'; local swing=math.sin(phase)*side*.28
				local attack=m:GetAttribute('Windup') and m:GetAttribute('AttackKind') or nil
				local armSwing=attack and (attack=='laser' and -.65 or attack=='disrupt' and -1.0 or -1.55) or -swing
				local arm=m:FindFirstChild('Arm'..k); local leg=m:FindFirstChild('Leg'..k); local shoe=m:FindFirstChild('Shoe'..k)
				if arm and leg and shoe then
					arm.CFrame=cf*CFrame.new(side*.86*scale,3.10*scale,0)*CFrame.Angles(armSwing,0,attack and side*.2 or 0)*CFrame.new(0,-.57*scale,0)
					leg.CFrame=cf*CFrame.new(side*.31*scale,1.66*scale,0)*CFrame.Angles(swing,0,0)*CFrame.new(0,-.75*scale,0)
					shoe.CFrame=cf*CFrame.new(side*.31*scale,1.66*scale,0)*CFrame.Angles(swing,0,0)*CFrame.new(0,-1.51*scale,-.13*scale)
				end
			end
		end
	end
end
-- Local procedural poses run after Animator, no external animation IDs.
-- Synchronized pose intent, evaluated for both legacy and upgraded avatar joints.
do
	local cached={}
	local function roleOf(m)
		local n=m.Name:lower():gsub('[ _]',''); local child=nil
		if m:IsA('AnimationConstraint') then local att=m.Attachment1; child=att and att.Parent else child=m.Part1 end
		local cn=child and child.Name:lower():gsub('[ _]','') or ''
		local side=(n:find('left') or cn:find('left')) and -1 or 1
		local role=n:find('shoulder') and 'shoulder' or n:find('elbow') and 'elbow' or n=='neck' and 'neck' or n=='waist' and 'waist' or nil
		if not role then
			if cn:find('upperarm') or cn=='leftarm' or cn=='rightarm' then role='shoulder'
			elseif cn:find('lowerarm') then role='elbow' elseif cn=='head' then role='neck' elseif cn=='uppertorso' then role='waist' end
		end
		return role,side
	end
	local function angles(kind,role,side,t,progress,r6)
		local sway=math.sin(t*5); local lift=math.sin(math.pi*progress); local x,y,z=0,0,0
		if kind:sub(1,7)=='combat:' then
			local attack=kind:sub(8); local pulse=math.sin(math.pi*progress)
			local right=side==1
			if role=='shoulder' then
				if attack=='Smash' then x=right and -100*pulse or -25*pulse; z=side*18*pulse
				elseif attack=='Jaw' then x=-34*pulse; z=side*30*pulse
				elseif attack=='Charge' then x=right and -65*pulse or 25*pulse; z=side*16*pulse
				elseif attack=='Stomp' then x=-100*pulse; z=side*25*pulse
				elseif attack=='Shield' then x=-70*pulse; z=side*28*pulse
				elseif attack=='Whip' then x=-35*pulse; z=side*70*pulse
				elseif attack=='Dodge' then x=side*25*pulse; z=side*28*pulse
				else x=-10*pulse; z=side*12*pulse end
			elseif role=='elbow' then x=(attack=='Shield' and -80 or attack=='Smash' and right and -65 or -20)*pulse
			elseif role=='neck' then x=(attack=='Jaw' and -22 or attack=='Laser' and -8 or 4)*pulse
			elseif role=='waist' then x=(attack=='Charge' and -20 or attack=='Stomp' and -15 or 6)*pulse; y=(attack=='Smash' and 18 or attack=='Dodge' and 12 or 0)*pulse end
			return CFrame.Angles(math.rad(-x),math.rad(y),math.rad(z))
		end
		if role=='shoulder' then
			if kind=='workout' then x=-20; z=side*18
			elseif kind=='liftL' or kind=='liftR' then local a=kind=='liftL' and side==-1 or kind=='liftR' and side==1; x=a and (-25-85*lift) or -18; z=side*(a and 30 or 14)
			elseif kind=='flex' then z=side*(r6 and 140 or 88); x=-12
			elseif kind=='hero' then z=side*45; x=-10
			elseif kind=='wave' then z=side*(side==1 and 137 or 15); x=side==1 and -20+sway*25 or -5
			elseif kind=='model' then z=side*(side==1 and 72 or 24); x=side==1 and -22 or -32
			elseif kind=='photo' then x=-72; z=side*18
			elseif kind=='smash' then x=side==1 and -35-105*lift or -20; z=side*15
			elseif kind=='lock' then x=-65+sway*12; z=side*13
			else x=-58; z=side*15 end
		elseif role=='elbow' then
			if kind=='flex' then z=side*100; x=-8
			elseif kind=='liftL' or kind=='liftR' then x=(kind=='liftL' and side==-1 or kind=='liftR' and side==1) and -15-105*lift or -18
			elseif kind=='workout' then x=-18 elseif kind=='wave' then x=side==1 and -65 or -12 elseif kind=='hero' or kind=='model' then x=-48 else x=-35 end
		elseif role=='neck' then x=kind=='lock' and -16 or 5; y=kind=='model' and 12 or 0
		elseif role=='waist' then x=kind=='lock' and -9 or 3; y=kind=='model' and 15 or 0 end
		return CFrame.Angles(math.rad(-x),math.rad(y),math.rad(z))
	end
	Run.PreSimulation:Connect(function()
		local cam=W.CurrentCamera; local t=W:GetServerTimeNow()
		for _,other in ipairs(Players:GetPlayers()) do
			local char=other.Character; local root=char and char:FindFirstChild('HumanoidRootPart'); local kind=char and char:GetAttribute('MoggJobPose'); local cache=cached[other]
			local combatStart=char and char:GetAttribute('MoggCombatStart'); local combatDuration=char and char:GetAttribute('MoggCombatDuration')
			local combat=not kind and combatStart and combatDuration and t-combatStart<combatDuration and char:GetAttribute('MoggCombatPose')
			if combat then kind='combat:'..combat end
			if kind and root and (other==player or cam and (root.Position-cam.CFrame.Position).Magnitude<140) then
				if not cache or cache.char~=char then cache={char=char,joints={},scan=0}; cached[other]=cache end
				if t>=cache.scan then
					cache.scan=t+1; table.clear(cache.joints)
					for _,m in ipairs(char:GetDescendants()) do
						if m:IsA('Motor6D') or m:IsA('AnimationConstraint') then local role,side=roleOf(m); if role then cache.joints[#cache.joints+1]={m=m,role=role,side=side} end end
					end
					if other==player and not cache.reported and #cache.joints>0 then cache.reported=true; print('[Mogg 2.5] Animated avatar joints:',#cache.joints,cache.joints[1].m.ClassName) end
				end
				local start=combat and combatStart or char:GetAttribute('MoggPoseStart') or t; local duration=combat and combatDuration or char:GetAttribute('MoggPoseDuration') or 0; local progress=duration>0 and math.clamp((t-start)/duration,0,1) or 0
				local hum=char:FindFirstChildOfClass('Humanoid'); local r6=hum and hum.RigType==Enum.HumanoidRigType.R6
				for _,v in ipairs(cache.joints) do local m=v.m; if m.Parent then local jointFrame=nil; if m:IsA('AnimationConstraint') then local att=m.Attachment0; jointFrame=att and att.CFrame else jointFrame=m.C0 end; if jointFrame then local rotation=jointFrame.Rotation; m.Transform=rotation:Inverse()*angles(kind,v.role,v.side,t,progress,r6)*rotation end end end
			elseif cache then
				for _,v in ipairs(cache.joints) do if v.m.Parent then v.m.Transform=CFrame.identity end end; cached[other]=nil
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) cached[p]=nil end)
end
-- Camera direction and context-specific camera overlays.
do
	local overlay=new('Frame',{Name='MissionViewfinder',Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false,ZIndex=20,Active=false},gui)
	local borderColor=Color3.fromRGB(225,234,228)
	for _,v in ipairs({{.11,.12,1,1},{.89,.12,-1,1},{.11,.72,1,-1},{.89,.72,-1,-1}}) do
		local h=frame(overlay,UDim2.new(v[1],v[3]<0 and -43 or 0,v[2],0),UDim2.fromOffset(43,2),borderColor); h.ZIndex=21
		local bar=frame(overlay,UDim2.new(v[1],0,v[2],v[4]<0 and -35 or 0),UDim2.fromOffset(2,35),borderColor); bar.ZIndex=21
	end
	local focusMark=label(overlay,'┌     ┐\n\n└     ┘',UDim2.new(.5,-48,.42,-30),UDim2.fromOffset(96,60),Enum.Font.GothamMedium,borderColor,Enum.TextXAlignment.Center); focusMark.TextSize=17; focusMark.ZIndex=21; focusMark.TextTransparency=.28
	local top=label(overlay,'',UDim2.new(.5,-190,.08,0),UDim2.fromOffset(380,30),Enum.Font.GothamBold,borderColor,Enum.TextXAlignment.Center); top.TextSize=17; top.ZIndex=21; top.TextStrokeTransparency=.3
	local sub=label(overlay,'',UDim2.new(.5,-190,.13,0),UDim2.fromOffset(380,21),Enum.Font.GothamMedium,borderColor,Enum.TextXAlignment.Center); sub.TextSize=12; sub.ZIndex=21; sub.TextStrokeTransparency=.4
	local comfort=frame(gui,UDim2.new(.5,0,0,56),UDim2.fromOffset(300,64),palette.base); comfort.AnchorPoint=Vector2.new(.5,0); comfort.Visible=false; line(comfort,palette.gold)
	local comfortTitle=label(comfort,'PASSENGER COMFORT',UDim2.fromOffset(10,4),UDim2.fromOffset(280,20),Enum.Font.GothamBlack,palette.gold,Enum.TextXAlignment.Center); comfortTitle.TextSize=16
	local ct=frame(comfort,UDim2.fromOffset(12,27),UDim2.fromOffset(276,11),palette.line); local fill=frame(ct,UDim2.new(),UDim2.fromScale(1,1),palette.green)
	local alert=label(comfort,'',UDim2.fromOffset(10,40),UDim2.fromOffset(280,18),Enum.Font.GothamMedium,palette.text,Enum.TextXAlignment.Center); alert.TextSize=12
	scalable(comfort,660,550)
	local runHud=frame(gui,UDim2.new(.5,0,1,-18),UDim2.fromOffset(390,76),palette.base)
	runHud.AnchorPoint=Vector2.new(.5,1); runHud.Visible=false; line(runHud,palette.teal)
	local runTitle=label(runHud,'',UDim2.fromOffset(10,4),UDim2.fromOffset(370,23),Enum.Font.GothamBlack,palette.teal,Enum.TextXAlignment.Center); runTitle.TextSize=16
	local runTrack=frame(runHud,UDim2.fromOffset(12,32),UDim2.fromOffset(366,8),palette.line)
	local runFill=frame(runTrack,UDim2.new(),UDim2.fromScale(0,1),palette.teal)
	local runText=label(runHud,'',UDim2.fromOffset(10,45),UDim2.fromOffset(370,22),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center); runText.TextSize=13
	scalable(runHud,660,550)
	local sceneControls=frame(gui,UDim2.new(1,-16,.56,0),UDim2.fromOffset(175,88),palette.base)
	sceneControls.AnchorPoint=Vector2.new(1,.5); sceneControls.ZIndex=31; sceneControls.Visible=false; line(sceneControls,palette.gold)
	local cancelScene=button(sceneControls,'CANCEL MISSION',UDim2.fromOffset(8,8),UDim2.fromOffset(159,32),function() request:FireServer('JobCancel','') end,Color3.fromRGB(110,52,48)); cancelScene.ZIndex=32; cancelScene.Modal=true
	local pauseScene=button(sceneControls,'Q / FIGHT',UDim2.fromOffset(8,47),UDim2.fromOffset(159,32),function()
		local j=state and state.job; if j then request:FireServer(j.paused and 'JobResume' or 'JobPause','') end
	end,palette.line); pauseScene.ZIndex=32; pauseScene.Modal=true
	local alertPanel=frame(gui,UDim2.new(.5,0,0,100),UDim2.fromOffset(370,64),palette.base)
	alertPanel.AnchorPoint=Vector2.new(.5,0); alertPanel.ZIndex=31; alertPanel.Visible=false; line(alertPanel,palette.red)
	local alertTitle=label(alertPanel,'',UDim2.fromOffset(8,5),UDim2.fromOffset(354,23),Enum.Font.GothamBlack,palette.red,Enum.TextXAlignment.Center); alertTitle.ZIndex=32; alertTitle.TextSize=17
	local alertDetail=label(alertPanel,'',UDim2.fromOffset(8,31),UDim2.fromOffset(354,24),Enum.Font.GothamBold,palette.text,Enum.TextXAlignment.Center); alertDetail.ZIndex=32; alertDetail.TextSize=13
	scalable(sceneControls,660,550); scalable(alertPanel,660,550)
	local previous=nil
	local function restore()
		if previous then
			local camera=previous.camera
			if camera and camera.Parent then
				local _,hum=rig(); camera.FieldOfView=previous.fov
				if inCar() then camera.CameraType=Enum.CameraType.Scriptable else camera.CameraType=Enum.CameraType.Custom; if hum then camera.CameraSubject=hum end end
			end
			player:SetAttribute('MoggMissionCamera',false)
			previous=nil
		end
		overlay.Visible=false; jobUI.cinematic=false
	end
	function jobUI.direction(now,dt,driving)
		local j=state and state.job; local a=j and j.activity
		local eta=j and j.policeETA or state and state.raidPoliceETA
		local call=j and j.securityCall
		sceneControls.Visible=not not (j and (j.frozen or j.paused or jobUI.activityOpen or jobUI.timingOpen or jobUI.circuitOpen))
		pauseScene.Visible=not not (j and j.interior and (j.frozen or j.paused)); pauseScene.Text=j and j.paused and 'RESUME TASK' or (UIS.TouchEnabled and 'FIGHT' or 'Q / FIGHT')
		sceneControls.Size=UDim2.fromOffset(175,pauseScene.Visible and 88 or 48)
		alertPanel.Visible=not not (eta or call or (j and j.interior))
		if eta then local remaining=math.max(0,eta-(now-lastStateAt)); alertTitle.Text=remaining>20 and 'SECURITY RADIO CALL' or 'POLICE INBOUND'; alertTitle.TextColor3=palette.red; alertDetail.Text=string.format('ARRIVAL IN %.1f s',remaining)
		elseif call then alertTitle.Text='SECURITY RADIO CALL'; alertTitle.TextColor3=palette.red; alertDetail.Text=string.format('STOP CALLER / %.1f s / %d LEFT',math.max(0,call-(now-lastStateAt)),j.securityAlive or 0)
		elseif j and j.interior then local cleared=(j.securityAlive or 0)==0 and not j.radioSent
			alertTitle.Text=(state.wanted or 0)>0 and 'POLICE ON SITE' or cleared and 'ALARM PREVENTED' or 'SECURITY PATROL'; alertTitle.TextColor3=(state.wanted or 0)>0 and palette.red or cleared and palette.green or palette.gold; alertDetail.Text='GUARDS: '..tostring(j.securityAlive or 0)..'/'..tostring(j.securityTotal or 0)..(j.paused and '  /  TASK PAUSED' or '') end
		comfort.Visible=not not (j and j.id=='Taxi' and j.comfort~=nil and not jobUI.activityOpen and (state.wanted or 0)==0)
		if comfort.Visible then
			local v=math.clamp(j.comfort,0,100); fill.Size=UDim2.fromScale(v/100,1); fill.BackgroundColor3=v>70 and palette.green or v>35 and palette.gold or palette.red
			comfortTitle.Text='PASSENGER COMFORT  '..v..'%'; alert.Text=j.comfortAlert or (j.index%2==0 and 'Smooth driving earns a tip' or 'Find your next passenger'); alert.TextColor3=j.comfortAlert and palette.red or palette.text
		end
		local char,h,r=rig(); local cam=W.CurrentCamera
		runHud.Visible=not not (j and (j.mode=='race' or j.mode=='run') and not jobUI.activityOpen and (state.wanted or 0)==0)
		jobUI.routeHud=runHud.Visible
		if runHud.Visible then
			if j.mode=='race' then
				local remaining=j.rivalTime and math.max(0,j.rivalTime-(j.raceTime or 0)-(now-lastStateAt)) or nil
				runTitle.Text='CITY GRAND PRIX  •  '..j.index..'/'..j.total; runFill.Size=UDim2.fromScale((j.index-1)/math.max(1,j.total-1),1)
				runText.Text=remaining and ('RIVAL FINISH IN  '..string.format('%.1fs',remaining)) or 'DRIVE TO THE START LINE'; runText.TextColor3=remaining and remaining<10 and palette.red or palette.text
			else
				local speed=r and Vector3.new(r.AssemblyLinearVelocity.X,0,r.AssemblyLinearVelocity.Z).Magnitude or 0
				runTitle.Text='FITNESS CIRCUIT  •  '..j.index..'/'..j.total; runFill.Size=UDim2.fromScale(math.clamp(speed/16,0,1),1); runText.Text=(j.sprint and 'SPRINT GATE  ' or 'KEEP MOVING  ')..math.floor(speed)..' STUDS/S'; runText.TextColor3=speed>=(j.sprint and 10 or 7) and palette.green or palette.gold
			end
		end
		local kind=jobUI.timingOpen and 'model' or jobUI.activityOpen and a and a.kind or jobUI.circuitOpen and 'lock' or j and j.frozen and 'hold' or nil
		local parked=driving and kind and h and h.SeatPart and h.SeatPart.Parent.PrimaryPart
		local active=kind and j and not j.paused and (not driving or parked) and h and h.Health>0 and r and cam and now>=captureUntil and ((state.wanted or 0)==0 or j.interior or j.frozen)
		if j and j.mode=='carStop' and not driving then active=false end
		if parked and math.abs(tonumber(h.SeatPart.Parent:GetAttribute('Speed')) or 999)>5 then active=false end
		if not active then restore(); return end
		if not previous or previous.camera~=cam then restore(); previous={camera=cam,kind=cam.CameraType,fov=cam.FieldOfView,subject=cam.CameraSubject}; player:SetAttribute('MoggMissionCamera',true) end
		cam.CameraType=Enum.CameraType.Scriptable
		jobUI.cinematic=true
		local photo=kind=='photo' or kind=='model'; local performance=kind=='pose' or kind=='strength'
		local front=r.CFrame.LookVector; local right=r.CFrame.RightVector
		local focus=r.Position+Vector3.new(0,photo and 1.8 or .65,0)
		local desired=r.Position+front*(photo and 17 or performance and 12 or 10)+right*(kind=='strength' and 4 or photo and 0 or 2)+Vector3.new(0,photo and 4.2 or performance and 1.8 or 3,0)
		local ignored={char,fxRoot}
		if parked then local body=h.SeatPart.Parent.PrimaryPart; focus=body.Position+Vector3.new(0,1,0); desired=body.Position+body.CFrame.LookVector*10+body.CFrame.RightVector*12+Vector3.new(0,6,0); ignored[#ignored+1]=h.SeatPart.Parent end
		local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances=ignored; params.RespectCanCollide=true; params.IgnoreWater=true
		local hit=W:Raycast(focus,desired-focus,params); if hit then desired=hit.Position+(focus-hit.Position).Unit*.7 end
		if (desired-focus).Magnitude<2 then desired=focus+front*2.2 end
		local target=CFrame.lookAt(desired,focus); cam.CFrame=cam.CFrame:Lerp(target,1-math.exp(-math.clamp(dt,0,.1)*12)); cam.Focus=CFrame.new(focus); cam.FieldOfView=cam.FieldOfView+((photo and 58 or 49)-cam.FieldOfView)*math.min(1,dt*9)
		overlay.Visible=photo or kind=='pose'; focusMark.Visible=photo
		top.Text=photo and '● REC     DIGITAL CAMERA     HD' or '● ON AIR     COMMERCIAL SHOOT'
		local t=W:GetServerTimeNow(); local focused=kind=='model' and j.timingServer and t>=j.timingServer and t<=j.timingServer+(j.window or .4) or kind=='photo' and a and t>=a.readyAt and math.abs(.5+.46*math.sin((t-a.readyAt)*a.speed+a.phase)-a.target)<=.15
		focusMark.TextColor3=focused and palette.green or borderColor; sub.Text=photo and ((focused and 'AF LOCK' or 'AF SEARCH')..'  •  1/250  •  F2.8') or 'DIRECTOR  /  LIVE PERFORMANCE'
	end
	jobUI.restoreCamera=restore
	player.CharacterAdded:Connect(restore); gui.Destroying:Connect(function() restore(); Run:UnbindFromRenderStep('MoggMissionDirector') end)
	Run:BindToRenderStep('MoggMissionDirector',Enum.RenderPriority.Camera.Value+3,function(dt)
		local ok,err=pcall(jobUI.direction,os.clock(),dt,inCar()); if not ok then restore(); if not jobUI.cameraError then jobUI.cameraError=true; warn('[Mogg 2.5] Mission camera:',err) end end
	end)
end
Run.RenderStepped:Connect(function(dt)
	local now=os.clock(); local char,h,r=rig(); local driving=inCar()
	jobUI.render(now,driving)
	hud.Visible=not jobUI.cinematic and not capture.Visible
	drawVehicleHealth(h,driving)
	if state and combatPerks then state.energy=math.min(100,state.energy+dt*combatPerks.regen*((state.disrupted or 0)>(now-lastStateAt) and .25 or 1)) end
	if driving and (menuKind=='Inventory' or menuKind=='Abilities') then closeMenu() end
	if capture.Visible and now>=captureUntil then capture.Visible=false end
	local frozen=state and state.job and state.job.frozen
	local blockedControls=not not (menuKind or frozen or jobUI.circuitOpen or jobUI.activityOpen or jobUI.timingOpen or capture.Visible)
	if gui:GetAttribute('TouchControlsBlocked')~=blockedControls then gui:SetAttribute('TouchControlsBlocked',blockedControls) end
	if mobile.tutorialRender then mobile.tutorialRender(char,h,r,driving,blockedControls or jobUI.cinematic or jobUI.routeHud or (state and state.job~=nil)) end
	if UIS.TouchEnabled then
		local combatVisible=not driving and not blockedControls and not jobUI.routeHud and not jobUI.cinematic and h~=nil and h.Health>0 and state~=nil
		mobile.controls.Visible=combatVisible
		if not combatVisible and mobile.cancelPicker then mobile.cancelPicker() end
		local id=hotIds[mobile.slot] or (mobile.slot==8 and 'Dodge' or 'Shield')
		local stat=combatStats[id]
		if not stat or not stat.unlocked then
			for i=2,9 do local candidate=hotIds[i] or (i==8 and 'Dodge' or 'Shield'); if combatStats[candidate] and combatStats[candidate].unlocked then mobile.slot=i; id=candidate; stat=combatStats[id]; break end end
		end
		local remain=math.max(0,(localCooldown[id] or 0)-now)
		mobile.attack.Text=(stat and stat.unlocked and (short[id] or id) or 'POWER')..(remain>.1 and string.format('\n%.1fs',remain) or '\nHOLD: SWITCH')
		mobile.attack.BackgroundTransparency=(stat and stat.unlocked and remain<=.1 and state and state.energy>=stat.energy) and .25 or .55
		local laserStat=combatStats.Laser; local laserRemain=math.max(0,(localCooldown.Laser or 0)-now)
		mobile.laser.Text='LASER'..(laserRemain>.1 and not holding and string.format('\n%.1fs',laserRemain) or '')
		mobile.laser.BackgroundTransparency=(laserStat and laserStat.unlocked and state and state.energy>=laserStat.energy and (holding=='Laser' or laserRemain<=.1)) and .25 or .55
	end
	hotbar.Visible=not driving and not menuKind and not frozen and not jobUI.circuitOpen and not jobUI.activityOpen and not jobUI.timingOpen and not jobUI.routeHud and not capture.Visible; crosshair.Visible=not driving and not frozen and not menuKind and not jobUI.circuitOpen and not jobUI.activityOpen and not jobUI.timingOpen and not jobUI.routeHud and not capture.Visible and state~=nil and (not UIS.TouchEnabled or mobile.controls.Visible)
	if holding and (not r or not h or h.Health<=0 or driving or frozen or menuKind or jobUI.circuitOpen or jobUI.activityOpen or jobUI.timingOpen or capture.Visible) then stopHolding() end
	if crosshair.Visible then
		local cam=W.CurrentCamera; if cam then local vp=cam.ViewportSize; local cursor=not UIS.TouchEnabled and UIS.MouseEnabled and UIS.MouseBehavior==Enum.MouseBehavior.Default and UIS:GetMouseLocation() or Vector2.new(vp.X*.5,vp.Y*.5); crosshair.Position=UDim2.fromOffset(cursor.X,cursor.Y) end
	end
	if mobile.laserAim then mobile.updateAim() end
	if holding=='Laser' and r and canCast('Laser') then
		local head=char:FindFirstChild('Head') or r; local aim,locked=aimPoint(); local direction=aim-head.Position; local t=currentTier('Eyes')
		crosshair.TextColor3=now<hitFlash and palette.gold or locked and palette.green or palette.text
		if direction.Magnitude>.01 then
			local reach=combatStats.Laser.range; local d=direction.Unit
			aimParams.FilterDescendantsInstances={char,fxRoot}
			local hit=W:Raycast(head.Position,d*reach,aimParams); local endPoint=hit and hit.Position or head.Position+d*reach
			for i,side in ipairs({-1,1}) do
				local origin=eyeOrigin(head,side)
				local col=laserColor(t); beam(predicted[i],origin,endPoint,.24+t*.035,col)
				local v=halos[i]; v.a.Position=origin; v.b.Position=endPoint; v.beam.Color=ColorSequence.new(col); v.beam.Width0=.53+t*.055; v.beam.Width1=v.beam.Width0; v.beam.Enabled=(endPoint-origin).Magnitude>.1
			end
		else hideBeam() end
		if now>=nextLaser and now>=(localCooldown.Laser or 0) then
			if cast('Laser',aim) then nextLaser=localCooldown.Laser else nextLaser=now+.035 end
		end
	else hideBeam(); crosshair.TextColor3=now<hitFlash and palette.gold or aimCache.locked and palette.green or palette.text end
	crosshair.Text=now<hitFlash and '×' or '+'
	if notice.Visible and now>=noticeAt then notice.Visible=false end
	achievementToast.render(dt,blockedControls or jobUI.cinematic or jobUI.routeHud or capture.Visible)
	hudElapsed=hudElapsed+dt; animElapsed=animElapsed+dt; syncElapsed=syncElapsed+dt
	if hudElapsed>=.12 then
		hudElapsed=0
		local health=h and h.Health or 0; local max=h and math.max(1,h.MaxHealth) or 100; hp.Text='HP  '..math.ceil(health)..'/'..math.ceil(max); healthFill.Size=UDim2.fromScale(math.clamp(health/max,0,1),1)
		if state then
			local disrupted=(state.disrupted or 0)>(now-lastStateAt)
			energy.Text=disrupted and 'DISRUPTED - X / V READY' or 'AURA ENERGY  '..math.floor(state.energy+.5)..'/100'; energy.TextColor3=disrupted and Color3.fromRGB(200,125,255) or palette.teal
			energyFill.Size=UDim2.fromScale(math.clamp(state.energy/100,0,1),1)
			if state.wanted>0 then
				if (state.arrestProgress or 0)>0 then timer.Text=math.floor(state.arrestProgress*100)..'%'
				elseif state.policePhase=='pursuit' then timer.Text='CHASE'
				elseif state.policePhase=='dispatch' then timer.Text='EN ROUTE'
				else timer.Text=timeText(state.policeSearchDeadline and state.policeSearchDeadline-W:GetServerTimeNow() or math.max(0,state.pursuit-(now-lastStateAt))) end
			elseif state.mission and state.contract>0 then timer.Text=timeText(state.contract-(now-lastStateAt)) end
			local dodgeLeft=(localCooldown.Dodge or 0)-now; local shieldLeft=(localCooldown.Shield or 0)-now
			local counterLeft=(state.counter or 0)-(now-lastStateAt)
			dodgeHint.Text=counterLeft>0 and 'COUNTER  +25% DMG' or dodgeLeft>0 and string.format(UIS.TouchEnabled and 'DODGE %.1fs' or 'X DODGE %.1fs',dodgeLeft) or (UIS.TouchEnabled and 'DODGE READY' or 'X  DODGE READY'); dodgeHint.TextColor3=counterLeft>0 and palette.gold or palette.text
			shieldHint.Text=shieldLeft>0 and string.format('V SHIELD %.1fs',shieldLeft) or 'V  SHIELD READY'
			if not holding and crosshair.Visible then local _,locked=aimPoint(); aimCache.locked=locked end
			for i,v in ipairs(hotButtons) do
				local id=hotIds[i]; local a=C.AbilityById[id]; local t=currentTier(a.slot); local cool=(localCooldown[id] or 0)-now
				v.title.Text=short[id]; v.title.TextColor3=t>=a.tier and rarityColor(t) or palette.muted
				local affordable=state.energy>=a.energy
				v.info.Text=t<a.tier and 'LOCKED' or cool>.06 and string.format('%.1fs',cool) or not affordable and 'LOW EN.' or 'READY'; v.info.TextColor3=t<a.tier and palette.muted or cool>.06 and palette.gold or not affordable and palette.red or palette.teal
			end
		end
	end
	if animElapsed>=1/12 then animElapsed=0; animateNPCs() end
	if syncElapsed>=2 then
		syncElapsed=0
		if not state or now-lastStateAt>4 then
			request:FireServer('Sync')
			statusText.Text='PROFILE: '..tostring(player:GetAttribute('MoggProfileStatus') or 'Waiting for server')
		end
	end
end)
boot:Destroy()
gui:SetAttribute('GameplayHUDReady',true)
gui:SetAttribute('BootPhase','1.8.3: Ready')
request:FireServer('Sync')
notify('Q Mog  •  I Bag  •  1–7 Combat  •  X Dodge  •  V Shield  •  LMB Laser')
print('[Mogg 2.5] Gameplay HUD ready')
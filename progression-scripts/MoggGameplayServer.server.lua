-- ServerScriptService / Services / MoggGameplayServer (Script)
-- MOGG CITY GAMEPLAY 1.7: authoritative economy, combat, NPCs, pursuit and loot.
local Players=game:GetService('Players')
local RS=game:GetService('ReplicatedStorage')
local SS=game:GetService('ServerStorage')
local W=game:GetService('Workspace')
local Run=game:GetService('RunService')
local DS=game:GetService('DataStoreService')
local PFS=game:GetService('PathfindingService')
local Http=game:GetService('HttpService')
print('[Mogg 2.5] Server boot')
RS:SetAttribute('MoggGameplayBoot','1.8.2: Server starting')
print('[Mogg 2.5] Server script entered')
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
RS:SetAttribute('MoggGameplayBoot','1.8.2: Config loaded')
print('[Mogg 2.5] Configuration loaded:',C.Version)
local rng=Random.new()
local function instance(class,name,parent)
	local o=Instance.new(class); o.Name=name; o.Parent=parent; return o
end
local function rootFolder(parent,name)
	local old=parent:FindFirstChild(name); if old then old:Destroy() end
	return instance('Folder',name,parent)
end
-- Reuse an existing connection folder: destroying it at boot can leave a client
-- holding stale RemoteEvents. The server alone owns all handler connections.
local function ensure(parent,class,name)
	local o=parent:FindFirstChild(name)
	if o and not o:IsA(class) then o:Destroy(); o=nil end
	return o or instance(class,name,parent)
end
local remotes=ensure(RS,'Folder','MoggGameplay')
local request=ensure(remotes,'RemoteEvent','Request')
local update=ensure(remotes,'RemoteEvent','Update')
remotes:SetAttribute('Version',C.Version)
RS:SetAttribute('MoggGameplayBoot','1.8.2: Remotes available')
local actors=rootFolder(W,'MoggGameplayNPCs')
local lootRoot=rootFolder(W,'MoggGameplayLoot')
local stations=rootFolder(W,'MoggGameplayStations')
local states, npcs, drops, shops, routes = {},{},{},{},{}
local loading={}
local Jobs={rooms={}} -- session-owned job service; all completion and payment on the server
local MAX_CIVILIANS,MAX_POLICE,MAX_DROPS=28,24,32
local MAX_MONEY=1000000000
local clock=os.clock
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function unit(v) return v.Magnitude>.001 and v.Unit or Vector3.new(0,0,-1) end
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<1e9 end
local function vector(v) return typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
local function bounded(n) return finite(n) and math.clamp(math.floor(n),0,MAX_MONEY) or 0 end
local function count(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end
local function color(hex) return Color3.fromHex(hex) end
local function rig(p)
	local char=p.Character; local h=char and char:FindFirstChildOfClass('Humanoid'); local r=char and char:FindFirstChild('HumanoidRootPart')
	if h and r and h.Health>0 then return char,h,r end
end
local function carFor(h)
	local seat=h and h.SeatPart; local car=seat and seat.Parent
	if car and car:IsA('Model') and car:GetAttribute('MoggVehicle') and car.PrimaryPart then return car end
end
local function posOf(p)
	local _,h,r=rig(p); if not r then return nil end
	local car=carFor(h); return car and car.PrimaryPart.Position or r.Position
end
local function message(p,text) if p.Parent==Players then update:FireClient(p,'Notice',text) end end
local function spend(s,n) if s.d.cash<n then return false end; s.d.cash=s.d.cash-n; return true end
local function addCash(s,n) s.d.cash=math.clamp(s.d.cash+n,0,MAX_MONEY) end
-- Server-owned progression. Daily rollover uses UTC and persisted claim flags.
function Jobs.progressDaily(d)
	local day=math.floor(os.time()/86400); local p=d.progress
	if p.daily.day~=day then p.daily={day=day,counts={},claimed={}} end
	return p.daily
end
function Jobs.progressXP(p,s,amount)
	local d=s.d.progress; local before=C.Progress.Level(d.xp)
	local max=C.Progress.XPFor(C.Progress.MaxLevel)
	d.xp=math.min(max,d.xp+math.max(0,math.floor(amount or 0)))
	local after=C.Progress.Level(d.xp)
	if after>before then
		local bonus=0
		for lv=before+1,after do bonus+=100+50*lv end
		addCash(s,bonus)
		if p.Parent==Players then update:FireClient(p,'ProgressNotice','LEVEL '..after..' / +$'..bonus) end
	end
end
function Jobs.progressEvent(p,s,key,xp)
	local progress=s.d.progress; local daily=Jobs.progressDaily(s.d)
	progress.stats[key]=math.min(1000000,(progress.stats[key] or 0)+1)
	daily.counts[key]=math.min(1000000,(daily.counts[key] or 0)+1)
	Jobs.progressXP(p,s,xp)
end
function Jobs.progressValue(s,key,daily)
	if daily then return daily.counts[key] or 0 end
	if key=='cars' then return count(s.d.cars) end
	if key=='level' then return C.Progress.Level(s.d.progress.xp) end
	return s.d.progress.stats[key] or 0
end
function Jobs.progressSnapshot(s)
	local d=s.d.progress; local daily=Jobs.progressDaily(s.d); local level=C.Progress.Level(d.xp)
	local function rows(defs,isDaily)
		local out={}
		for _,def in ipairs(defs) do
			local progress=math.min(def.target,Jobs.progressValue(s,def.key,isDaily and daily or nil))
			local claimed=isDaily and daily.claimed[def.id]==true or not isDaily and d.claimed[def.id]==true
			local description=({mog='Mog NPCs',jobs='Complete ordinary jobs',raids='Complete raids',escapes='Escape the police',guards='Defeat security during raids',pvp='Win rewarded PvP fights',cars='Own different vehicle types',level='Reach career level'})[def.key] or def.key
			out[#out+1]={id=isDaily and ('d:'..daily.day..':'..def.id) or ('a:'..def.id),title=def.title,description=description,target=def.target,value=progress,xp=def.xp,cash=def.cash,claimed=claimed}
		end
		return out
	end
	return {xp=d.xp,level=level,rank=C.Progress.Rank(level),floor=C.Progress.XPFor(level),next=C.Progress.XPFor(math.min(C.Progress.MaxLevel,level+1)),day=daily.day,daily=rows(C.Progress.Daily(daily.day),true),achievements=rows(C.Progress.Achievements,false)}
end
function Jobs.progressClaim(p,s,id)
	local progress=s.d.progress; local daily=Jobs.progressDaily(s.d)
	local isDaily=id:sub(1,2)=='d:'
	local defs=isDaily and C.Progress.Daily(daily.day) or C.Progress.Achievements
	for _,def in ipairs(defs) do
		local key=isDaily and ('d:'..daily.day..':'..def.id) or ('a:'..def.id)
		if key==id then
			local claimed=isDaily and daily.claimed or progress.claimed
			if claimed[def.id] or Jobs.progressValue(s,def.key,isDaily and daily or nil)<def.target then return false end
			claimed[def.id]=true
			addCash(s,def.cash); Jobs.progressXP(p,s,def.xp)
			message(p,def.title..' / +$'..def.cash..' / +'..def.xp..' XP')
			return true
		end
	end
	return false
end
-- Only recent actions increase police heat; permanent wealth/PSL/Appeal never do.
local function aura(s,n)
	s.aura=math.clamp(s.aura+n,0,C.MaxAura)
	if n>0 then s.lastAuraGain=clock(); s.lastAuraPeak=s.aura end
end
local function wantedFromAura(heat)
	local level=0
	for i,threshold in ipairs({20,30,40,50,60}) do if heat>=threshold then level=i end end
	return level
end
-- Mogging is a meaningful income source, bounded against repeated farming.
-- $600 initial burst capacity and $300 per minute refill; jobs are uncapped.
local function mogCash(s,requested)
	local now=clock()
	local budget=math.min(600,(s.mogCashBudget or 600)+math.max(0,now-(s.mogCashAt or now))*5)
	local paid=math.min(math.max(0,math.floor(requested)),math.floor(budget))
	s.mogCashBudget=budget-paid; s.mogCashAt=now
	addCash(s,paid); return paid
end
-- Session-owned raid bounties. Clients receive only delayed, quantized positions.
local Bounty={pairCooldown={},hunterBudget={}}
function Bounty.power(s)
	local sum,peak=0,1
	for _,slot in ipairs(C.Slots) do
		local best=1; for i=7,2,-1 do if s.d.owned[slot..'_'..i] then best=i; break end end
		sum+=best; peak=math.max(peak,best)
	end
	return .55*peak+.45*sum/#C.Slots
end
function Bounty.active(s,now)
	return s and s.bounty and now<s.bounty.expires
end
function Bounty.canFight(attacker,as,victim,vs,now)
	if Bounty.active(vs,now) then return true end
	if as.retaliate and (as.retaliate[victim.UserId] or 0)>now then return true end
	local low=Bounty.power(vs)
	return not (low<=2.7 and Bounty.power(as)-low>=2)
end
function Bounty.updatePosition(p,s,now)
	local b=s.bounty; if not b then return end
	if now>=b.expires then s.bounty=nil; return end
	if now<(b.nextPing or 0) then return end
	local pos=posOf(p)
	if pos then
		local cell=100
		b.position=Vector3.new(math.floor(pos.X/cell)*cell+cell/2,0,math.floor(pos.Z/cell)*cell+cell/2)
		b.nextPing=now+12; b.pingAt=now
	end
end
function Bounty.begin(p,s,j,now)
	local reward=({BreakIn=700,AuraRush=1300,BankHeist=2200,TowerHeist=3500})[j.id] or math.floor(C.Jobs[j.id].base*.65)
	s.bounty={reward=reward,expires=j.deadline,nextPing=0,job=j.id}
	Bounty.updatePosition(p,s,now)
	for other,profile in pairs(states) do
		if other~=p and not profile.closing then message(other,'BOUNTY ALERT: '..p.Name..' / $'..reward..' / Open H for intel.') end
	end
	message(p,'BOUNTY ACTIVE: other players can hunt you until handoff!')
end
function Bounty.list(p,now)
	local out={}
	for other,profile in pairs(states) do
		local b=profile.bounty
		if not profile.closing and Bounty.active(profile,now) and b.position then
			out[#out+1]={id=other.UserId,name=other.Name,reward=b.reward,position=b.position,remaining=math.ceil(b.expires-now),age=math.floor(now-(b.pingAt or now)),own=other==p}
		end
	end
	table.sort(out,function(a,b) if a.reward==b.reward then return a.id<b.id end; return a.reward>b.reward end)
	while #out>12 do table.remove(out) end
	return out
end
function Bounty.claim(victim,vs,attacker,as,last,maxHealth,now)
	if not Bounty.active(vs,now) or not as or as.closing or attacker==victim or not last or now-last.time>12 or (last.damage or 0)<maxHealth*.15 then return 0 end
	local key=tostring(math.min(attacker.UserId,victim.UserId))..':'..tostring(math.max(attacker.UserId,victim.UserId))
	if now<(Bounty.pairCooldown[key] or 0) then return 0 end
	local budget=Bounty.hunterBudget[attacker.UserId]
	if not budget or now>=budget.reset then budget={cash=7000,reset=now+900}; Bounty.hunterBudget[attacker.UserId]=budget end
	local reward=vs.bounty.reward
	if budget.cash<reward then return 0 end
	Bounty.pairCooldown[key]=now+900; budget.cash-=reward
	addCash(as,reward); as.d.wins+=1
	return reward
end
local function own(s,id) return C.Items[id] and s.d.owned[id]==true end
local function tier(s,slot) local i=C.Items[s.d.equipped[slot]]; return i and i.tier or 1 end
local function fallbackEquip(s,slot)
	local best=slot..'_1'
	for i=2,#C.Rarities do local id=slot..'_'..i; if own(s,id) then best=id end end
	s.d.equipped[slot]=best
end
local function cleanData(raw)
	local d=C.Starter(); d.tutorialDone=false; d.startCashFixApplied=true
	if type(raw)~='table' then return d end
	d.tutorialDone=raw.tutorialDone==true
	if finite(raw.cash) then d.cash=bounded(raw.cash) end
	-- One-time correction for the exact legacy test starting balance.
	-- Keep other balances, bank funds, equipment, garage and progression intact.
	if raw.startCashFixApplied~=true and raw.cash==5000000 then
		d.cash=C.StartCash
	end
	d.bank=bounded(raw.bank); d.wins=bounded(raw.wins); d.raceBest=raw.raceBestVersion==2 and math.min(60000,bounded(raw.raceBest)) or 0; d.raceBestVersion=2
	d.mission=raw.mission==true; d.pendingPursuit=raw.pendingPursuit==true; d.protectionExpires=0
	if type(raw.owned)=='table' then for id,v in pairs(raw.owned) do if v==true and C.Items[id] then d.owned[id]=true end end end
	if type(raw.equipped)=='table' then for _,slot in ipairs(C.Slots) do local id=raw.equipped[slot]; if type(id)=='string' and d.owned[id] and C.Items[id].slot==slot then d.equipped[slot]=id end end end
	if type(raw.insured)=='table' then for id,v in pairs(raw.insured) do if v==true and d.owned[id] and C.Items[id].tier>1 then d.insured[id]=true end end end
	if type(raw.cars)=='table' then for id,v in pairs(raw.cars) do if v==true and C.Cars[id] then d.cars[id]=true end end end
	if type(raw.tuning)=='table' then for id,upgrades in pairs(raw.tuning) do
			if d.cars[id] and type(upgrades)=='table' then
				d.tuning[id]={}; for k,v in pairs(upgrades) do if C.Upgrades[k] and v==true then d.tuning[id][k]=true end end
			end
		end end
	-- Backward-compatible migration: preserve prior equipment, garage and money.
	-- Legacy wins cannot distinguish NPCs from PvP, so grant only seed XP.
	local old=type(raw.progress)=='table' and raw.progress or nil
	local p=d.progress; local day=math.floor(os.time()/86400)
	p.daily.day=day
	if old then
		p.xp=math.min(C.Progress.XPFor(C.Progress.MaxLevel),bounded(old.xp))
		for _,key in ipairs(C.Progress.Keys) do
			p.stats[key]=math.min(1000000,bounded(type(old.stats)=='table' and old.stats[key] or 0))
			if type(old.daily)=='table' and old.daily.day==day then
				p.daily.counts[key]=math.min(1000000,bounded(type(old.daily.counts)=='table' and old.daily.counts[key] or 0))
			end
		end
		for _,def in ipairs(C.Progress.Achievements) do if type(old.claimed)=='table' and old.claimed[def.id]==true then p.claimed[def.id]=true end end
		if type(old.daily)=='table' and old.daily.day==day and type(old.daily.claimed)=='table' then
			for _,def in ipairs(C.Progress.Daily(day)) do if old.daily.claimed[def.id]==true then p.daily.claimed[def.id]=true end end
		end
	else
		p.xp=math.min(2400,d.wins*12+count(d.cars)*90+(d.raceBest>0 and 150 or 0))
	end
	return d
end
-- Studio uses a separate test store; never overwrite production profiles.
local store
local studio=Run:IsStudio()
local storeName=studio and 'MoggGameplay_StudioTest_v1' or 'MoggGameplay_v1'
do
	local ok,result=pcall(function() return DS:GetDataStore(storeName) end)
	if ok then store=result else warn('[Mogg] DataStore unavailable:',result) end
end
local session=game.JobId..':'..Http:GenerateGUID(false)
local LEASE=180
local function load(p)
	if studio and game.GameId==0 then
		warn('[Mogg] Unpublished place: progress is session-only. Publish a private test experience and enable Studio API access.')
		return C.Starter(),false
	end
	if not store then return nil,false end
	for i=1,3 do
		local locked=false
		local ok,result=pcall(function()
			return store:UpdateAsync('u_'..p.UserId,function(old)
				if type(old)=='table' and old.session and old.session~=session and (tonumber(old.expires) or 0)>os.time() then locked=true; return nil end
				local d=cleanData(type(old)=='table' and old.data or nil)
				return {data=d,session=session,expires=os.time()+LEASE}
			end)
		end)
		if ok and result and result.session==session then return cleanData(result.data),true end
		if not ok then
			local err=tostring(result); local lower=err:lower()
			warn('[Mogg] Profile load attempt '..i..': '..err)
			if studio and (lower:find('studioaccesstoapisnotallowed',1,true) or lower:find('api access is not enabled',1,true) or lower:find('studio access to api services',1,true) or lower:find('403',1,true)) then
				warn('[Mogg] Studio API disabled: session-only test. No existing save will be overwritten.')
				return C.Starter(),false
			end
		end
		if i<3 and p.Parent==Players then task.wait(2*i) end
	end
	return nil,false
end
local function save(p,s,release)
	if not s.persist or not store then return true end
	if s.saving then
		if not release then return false end
		local untilTime=clock()+8
		while s.saving and clock()<untilTime do task.wait(.1) end
		if s.saving then return false end
	end
	s.saving=true; s.nextSaveAttempt=clock()+8
	if p.Parent==Players then p:SetAttribute('MoggSaveStatus','SAVING') end
	local revision=s.saveRevision or 0
	local snapshot=cleanData(s.d)
	local lost=false; local ok,result
	for attempt=1,(release and 3 or 2) do
		ok,result=pcall(function()
			return store:UpdateAsync('u_'..p.UserId,function(old)
				if type(old)~='table' or old.session~=session then lost=true; return nil end
				if release then return {data=snapshot,expires=0} end
				return {data=snapshot,session=session,expires=os.time()+LEASE}
			end)
		end)
		if lost or (ok and result) then break end
		if attempt<(release and 3 or 2) then task.wait(attempt) end
	end
	s.saving=false
	if not ok or lost or not result then
		warn('[Mogg] Save failed:',p.UserId, lost and 'lease lost' or tostring(result))
		if p.Parent==Players then p:SetAttribute('MoggSaveStatus','SAVE FAILED / RETRY') end
		if lost and p.Parent==Players and not s.closing then s.closing=true; p:Kick('Your profile was opened elsewhere. Please rejoin.') end
		return false
	end
	s.lastSave=clock(); s.savedRevision=revision
	if p.Parent==Players then p:SetAttribute('MoggSaveStatus',(s.saveRevision or 0)==revision and (studio and 'TEST SAVED' or 'SAVED') or 'SAVE PENDING') end
	return true
end
local function snapshot(p,s)
	local status,psl,appeal=C.Stats(s.d)
	local n=clock(); local cd={}
	for id,untilTime in pairs(s.cooldowns) do if untilTime>n then cd[id]=untilTime-n end end
	return {tutorialDone=s.d.tutorialDone==true,progress=Jobs.progressSnapshot(s),job=Jobs.snapshot(s,n),raidPoliceETA=s.raidPoliceAt and math.max(0,s.raidPoliceAt-n) or nil,bounties=Bounty.list(p,n),bountySelf=Bounty.active(s,n) and s.bounty.reward or 0,disrupted=math.max(0,(s.disruptedUntil or 0)-n),raceBest=s.d.raceBest or 0,cooldowns=cd,counter=math.max(0,(s.counterUntil or 0)-n),cash=s.d.cash,bank=s.d.bank,owned=s.d.owned,equipped=s.d.equipped,insured=s.d.insured,cars=s.d.cars,tuning=s.d.tuning,wins=s.d.wins,
		status=status,psl=psl,appeal=appeal,level=C.Level(s.d,s.aura),aura=math.floor(s.aura+.5),energy=math.floor(s.energy+.5),
		wanted=s.wanted or 0,pursuit=s.policePhase=='search' and math.max(0,math.ceil((s.policeSearchUntil or n)-n)) or 0,policeSearchDeadline=s.policePhase=='search' and W:GetServerTimeNow()+math.max(0,(s.policeSearchUntil or n)-n) or nil,policePhase=s.policePhase,policeIntel=s.policeIntel,policeRadius=100+(s.wanted or 0)*15,arrestProgress=s.policeArrestProgress or 0,airActive=s.policeAir~=nil,airContact=s.policeAir and s.policeAir.contact==true or false,protection=0,
		mission=false,contract=0,capture=s.capture and (s.captureUntil or 0)>n and {cash=s.capture.cash,items=s.capture.items,remaining=math.max(0,s.captureUntil-n),id=s.capture.id} or nil,shield=math.max(0,(s.shieldUntil or 0)-n),buff=math.max(0,(s.buffUntil or 0)-n),saved=s.persist}
end
local function send(p,s)
	if p.Parent~=Players or s.closing then return end
	local data=snapshot(p,s)
	for _,k in ipairs({'cash','status','psl','appeal','level','wanted'}) do
		local name='Mogg'..k:sub(1,1):upper()..k:sub(2)
		if p:GetAttribute(name)~=data[k] then p:SetAttribute(name,data[k]) end
	end
	update:FireClient(p,'State',data)
end
local function setLeader(p,s)
	local leader=p:FindFirstChild('leaderstats') or instance('Folder','leaderstats',p)
	for name,value in pairs({Cash=s.d.cash,Mogg=C.Level(s.d,s.aura),Level=C.Progress.Level(s.d.progress.xp)}) do
		local v=leader:FindFirstChild(name) or instance('IntValue',name,leader); if v:IsA('IntValue') then v.Value=value end
	end
end
local function changed(p,s)
	s.saveRevision=(s.saveRevision or 0)+1
	if s.persist and not s.saving and p.Parent==Players then p:SetAttribute('MoggSaveStatus','SAVE PENDING') end
	send(p,s); setLeader(p,s)
end
-- Shared perks apply on equip and respawn. Preserve HP percentage to prevent swap-healing.
local function applyPerks(p,s)
	s.perks=C.Perks(s.d)
	local char,h=rig(p); if not char then return end
	local q=s.perks
	if h.MaxHealth~=q.maxHealth then
		local ratio=math.clamp(h.Health/math.max(1,h.MaxHealth),0,1)
		h.MaxHealth=q.maxHealth; h.Health=q.maxHealth*ratio
	end
	if s.baseWalkHum~=h then s.baseWalkHum=h; s.originalWalk=h.WalkSpeed end
	s.baseWalkSpeed=(s.originalWalk or 16)+q.walkBonus
	h.WalkSpeed=(s.slowUntil or 0)>clock() and math.min(9,s.baseWalkSpeed) or s.baseWalkSpeed
end
-- Sculpted, layered cosmetics, welded to the player's existing rig. No collidable cosmetic geometry.
-- Sculpted skin shell; front is -Z in normalized Head.Size coordinates.
-- This shell intentionally covers the whole face and skull, with only two
-- recessed eye openings left visible.
local function shellGeometry(jaw,cheek)
	local j=jaw>1 and (.34+.66*(jaw-2)/5) or 0
	local c=cheek>1 and (.34+.66*(cheek-2)/5) or 0
	local function smooth(a,b,x)
		local t=math.clamp((x-a)/(b-a),0,1); return t*t*(3-2*t)
	end
	local function signedPow(v,p) return (v<0 and -1 or 1)*math.abs(v)^p end
	-- Ordered heights prevent overlapping horizontal rings. Width and depth
	-- describe the undeformed rounded head; only local areas grow with tiers.
	local rows={
		{-.485,.13,.16}, {-.470,.25,.29}, {-.450,.35,.38},
		{-.425,.40,.44}, {-.395,.43,.47}, {-.360,.45,.475},
		{-.325,.462,.475}, {-.285,.470,.475}, {-.245,.475,.475},
		{-.205,.478,.476}, {-.165,.480,.476}, {-.125,.480,.476},
		{-.085,.480,.476}, {-.045,.480,.476}, {-.005,.480,.476},
		{ .035,.479,.475}, { .075,.478,.475}, { .115,.476,.473},
		{ .155,.472,.470}, { .195,.468,.468}, { .235,.462,.462},
		{ .275,.452,.452}, { .315,.438,.438}, { .350,.418,.418},
		{ .385,.388,.388}, { .420,.325,.325}, { .450,.228,.228},
		{ .474,.116,.116},
	}
	local steps=64; local verts,faces={},{}
	local function vertex(x,y,z) verts[#verts+1]={x,y,z}; return #verts end
	local function triangle(a,b,c) faces[#faces+1]=a; faces[#faces+1]=b; faces[#faces+1]=c end
	local bottom=vertex(0,-.492-.035*j,0)
	local lowerProfile={.175,.186,.202,.223,.248,.240,.130}
	for ringIndex,row in ipairs(rows) do
		for k=0,steps-1 do
			local theta=2*math.pi*k/steps
			local sa,co=math.sin(theta),math.cos(theta)
			local s,q=math.abs(sa),math.max(0,co)
			local y=row[1]
			local x=row[2]*signedPow(sa,.72)
			local z=-row[3]*signedPow(co,.72)

			-- A soft full-head shell so the front is covered instead of leaving the
			-- default face visible. This is subtle on the sides and stronger on the face.
			local faceWrap=smooth(.0,.46,q)*(0.40+0.60*(1-math.abs(y)*1.35))
			z=z-.020*math.max(0,faceWrap)

			-- Fuller lower jaw: broad connection into the face, with the strongest
			-- growth pointing forward, not flaring sideways like horns.
			local jawBand=math.exp(-((y+.285)/.135)^2)*smooth(.14,.58,q)*(0.45+0.55*s^.85)*j
			x=x+signedPow(sa,1)*.030*jawBand
			z=z-.082*jawBand

			-- Chin volume sits higher and grows forward, with only mild widening.
			local chinCore=math.exp(-((y+.365)/.105)^2)*smooth(.20,.78,q)*(1-.42*s)*j
			x=x+signedPow(sa,1)*.015*chinCore
			z=z-.175*chinCore

			-- Transition from the chin into the lower face to avoid the "hanging on"
			-- look and keep the mask attached under the mouth area.
			local chinBlend=math.exp(-((y+.245)/.115)^2)*smooth(.14,.66,q)*(1-.25*s)*j
			z=z-.070*chinBlend

			-- Save the undeformed cheek surface. The hollow must not cut through it
			-- into the original head (which would expose pieces of the old face).
			local cheekBaseZ=z
			-- Broad cheek pads under the eyes: they lie on the front of the face,
			-- not as sharp side spikes.
			local cheekSide=math.exp(-((s-.73)/.17)^2)
			local cheekHeight=math.exp(-((y-.025)/.11)^2)
			local cheekFront=smooth(.14,.56,q)
			local cheekWeight=cheekSide*cheekHeight*cheekFront*c
			x=x+signedPow(sa,1)*.024*cheekWeight
			z=z-.092*cheekWeight

			-- Gentle upper-cheek blend so the bones feel integrated into the mask.
			local midFace=math.exp(-((s-.58)/.22)^2)*math.exp(-((y+.025)/.15)^2)*smooth(.10,.48,q)*c
			z=z-.040*midFace

			-- Hollow cheeks: a wide, shallow subzygomatic depression running from
			-- the outer cheek diagonally towards the mouth. The existing zygomatic
			-- pad above and a subtle lower transition define the valley in real 3D.
			-- It gets deeper with Cheeks tier only, never with the Jaw tier.
			if cheek>1 and co>0 then
				local strength=((cheek-1)/6)^1.08
				local sideWeight=math.exp(-((s-.69)/.27)^2)*smooth(.14,.46,q)
				local hollowY=-.170+.115*(s-.69)
				local hollow=math.exp(-((y-hollowY)/.057)^2)
				local upper=math.exp(-((y-(hollowY+.105))/.079)^2)
				local lower=math.exp(-((y-(hollowY-.105))/.065)^2)
				local window=smooth(-.32,-.27,y)*(1-smooth(-.025,.055,y))
				-- Shape the depression relative to the surrounding tissue, rather than
				-- puncturing the mask. Only the cheek relief is reduced, not jaw volume.
				local blend=strength*sideWeight*window
				local relief=cheekBaseZ-z
				local rim=(.100*upper+.061*lower)*(1-.96*hollow)
				z=cheekBaseZ-relief*(1-.98*blend*hollow)-blend*rim
			end

			if co>0 then
				-- Two oval eye openings only. In those regions the shell is pushed back
				-- inside the head so the eyes remain visible while the rest of the face stays covered.
				local eyeLeft=math.exp(-(((x+.185)/.092)^2 + ((y-.125)/.098)^2))
				local eyeRight=math.exp(-(((x-.185)/.092)^2 + ((y-.125)/.098)^2))
				local eyeHole=math.max(eyeLeft,eyeRight)
				local eyeMask=smooth(.22,.72,eyeHole)
				if eyeMask>0 then
					local recess=-.110
					z=z+(math.max(z,recess)-z)*eyeMask
				end
			end

			-- Shape a nearly planar underside and a steeper front wall, rather
			-- than stretching the rounded chin. Only Y changes. The first five
			-- rings form the underside; ring five is the defined chin edge.
			local drop=lowerProfile[ringIndex] or 0
			local anterior=smooth(-.62,.65,co)
			y=y-j*drop*anterior
			-- The new mouth is drawn on the shell, not on the original head. A tiny
			-- feathered clearance avoids the old head intersecting the lip surface.
			if co>0 then
				local lipZone=(1-smooth(.16,.23,math.abs(x)))*smooth(-.225,-.195,y)*(1-smooth(-.105,-.075,y))
				z=z+(math.min(z,-.510)-z)*lipZone
			end
			vertex(x,y,z)
		end
	end
	local top=vertex(0,.488,0)
	for k=0,steps-1 do
		local nextK=(k+1)%steps
		triangle(bottom,2+k,2+nextK)
		for ring=0,#rows-2 do
			local a,b=2+ring*steps+k,2+ring*steps+nextK
			local d,e=a+steps,b+steps
			triangle(a,d,e); triangle(a,e,b)
		end
		local a,b=2+(#rows-1)*steps+k,2+(#rows-1)*steps+nextK
		triangle(a,top,b)
	end
	return verts,faces
end
-- Project the mouth onto the outermost actual triangle in head space.
-- The projected XY grid is shared by every tier, but Z follows its surface.
local function mouthSurface(raw,faces,x,y)
	local best
	for i=1,#faces,3 do
		local a,b,c=raw[faces[i]],raw[faces[i+1]],raw[faces[i+2]]
		local ux,uy=b[1]-a[1],b[2]-a[2]
		local vx,vy=c[1]-a[1],c[2]-a[2]
		local det=ux*vy-uy*vx
		if math.abs(det)>1e-10 then
			local px,py=x-a[1],y-a[2]
			local u=(px*vy-py*vx)/det; local v=(ux*py-uy*px)/det
			if u>=-1e-7 and v>=-1e-7 and u+v<=1+1e-7 then
				local z=a[3]+u*(b[3]-a[3])+v*(c[3]-a[3])
				if not best or z<best then best=z end
			end
		end
	end
	return best and {x,y,best} or nil
end
local function mouthLayout(raw,faces,jaw,cheek)
	local n=(jaw-1)/6; local c=(cheek-1)/6
	local half=.137+.008*n+.008*c
	local y0=-.145-.014*n
	local strips={}
	-- Narrow closed-mouth crease, subtle upper and lower lip contours.
	-- Taper to zero at the corners, not a floating oval or a new mouth hole.
	for _,spec in ipairs({{name='UpperLip',dy=.010,h=.015,depth=.009},{name='LowerLip',dy=-.012,h=.017,depth=.009},{name='MouthLine',dy=0,h=.007,depth=.010}}) do
		local segments={}
		local function at(t)
			local taper=math.max(0,1-t*t)
			local x=half*t
			local y=y0+.006*t*t+spec.dy*taper
			return mouthSurface(raw,faces,x,y)
		end
		for i=0,11 do
			local t0=-1+2*i/12; local t1=-1+2*(i+1)/12; local tm=(t0+t1)*.5
			local a,b,m=at(t0),at(t1),at(tm)
			if a and b and m then
				local taper=math.max(.25,1-tm*tm)
				segments[#segments+1]={a=a,b=b,m=m,h=spec.h*taper,depth=spec.depth}
			end
		end
		strips[#strips+1]={name=spec.name,segments=segments}
	end
	return strips
end
-- Cache a bounded number of combined shapes. Each avatar uses one MeshPart
-- for both slots; a cached template is cloned and resized to the current head.
local faceMeshCache={}
local faceMeshWarned=false
local faceMeshUnavailable=false
local function scaleFace(v,size)
	return Vector3.new(v.X*size.X,v.Y*size.Y,v.Z*size.Z)
end
local function bakeFace(jaw,cheek)
	local raw,faces=shellGeometry(jaw,cheek)
	local mouth=mouthLayout(raw,faces,jaw,cheek)
	local verts,normal,ids,nids={},{},{},{}
	local lo=Vector3.new(math.huge,math.huge,math.huge)
	local hi=Vector3.new(-math.huge,-math.huge,-math.huge)
	for _,point in ipairs(raw) do
		local v=Vector3.new(point[1],point[2],point[3])
		verts[#verts+1]=v; normal[#normal+1]=Vector3.zero
		lo=Vector3.new(math.min(lo.X,v.X),math.min(lo.Y,v.Y),math.min(lo.Z,v.Z))
		hi=Vector3.new(math.max(hi.X,v.X),math.max(hi.Y,v.Y),math.max(hi.Z,v.Z))
	end
	local center=(lo+hi)*.5; local size=hi-lo
	local creaseFirst,creaseLast=2+4*64,1+5*64
	local lowerNormals,upperNormals={},{}
	local function creaseWeight(i)
		if jaw<=1 or i<creaseFirst or i>creaseLast then return 0 end
		local co=math.cos(2*math.pi*(i-creaseFirst)/64)
		local t=math.clamp((co-.05)/.60,0,1)
		return t*t*(3-2*t)*(.70+.30*(jaw-2)/5)
	end
	for j=1,#faces,3 do
		local a,b,c=faces[j],faces[j+1],faces[j+2]
		local n=(verts[b]-verts[a]):Cross(verts[c]-verts[a])
		normal[a]=normal[a]+n; normal[b]=normal[b]+n; normal[c]=normal[c]+n
		local group=math.max(a,b,c)<=creaseLast and lowerNormals or upperNormals
		for _,i in ipairs({a,b,c}) do
			if creaseWeight(i)>0 then group[i]=(group[i] or Vector3.zero)+n end
		end
	end
	local service=game:GetService('AssetService')
	local ok,mesh=pcall(function() return service:CreateEditableMesh() end)
	if not ok or not mesh then
		faceMeshUnavailable=true
		error('CreateEditableMesh unavailable: '..tostring(mesh))
	end
	local built,result=pcall(function()
		local lowerIds,upperIds={},{}
		for i,v in ipairs(verts) do
			ids[i]=mesh:AddVertex(v-center)
			local n=normal[i]; local averaged=n.Magnitude>1e-8 and n.Unit or Vector3.new(0,1,0)
			nids[i]=mesh:AddNormal(averaged)
			local w=creaseWeight(i)
			if w>0 then
				local loN,hiN=lowerNormals[i],upperNormals[i]
				if loN and hiN and loN.Magnitude>1e-8 and hiN.Magnitude>1e-8 then
					local lower=averaged:Lerp(loN.Unit,w)
					local upper=averaged:Lerp(hiN.Unit,w)
					lowerIds[i]=mesh:AddNormal(lower.Magnitude>1e-8 and lower.Unit or averaged)
					upperIds[i]=mesh:AddNormal(upper.Magnitude>1e-8 and upper.Unit or averaged)
				end
			end
		end
		for j=1,#faces,3 do
			local a,b,c=faces[j],faces[j+1],faces[j+2]
			local id=mesh:AddTriangle(ids[a],ids[b],ids[c])
			local group=math.max(a,b,c)<=creaseLast and lowerIds or upperIds
			mesh:SetFaceNormals(id,{group[a] or nids[a],group[b] or nids[b],group[c] or nids[c]})
		end
		local status,content=service:CreateDataModelContentAsync(Content.fromObject(mesh))
		if status~=Enum.CreateContentResult.Success then error('Mesh baking: '..tostring(status)) end
		local part=service:CreateMeshPartAsync(content,{CollisionFidelity=Enum.CollisionFidelity.Box,RenderFidelity=Enum.RenderFidelity.Precise})
		assert(part and part:IsA('MeshPart'),'No baked MeshPart')
		part.Name='FaceShellTemplate'; part.Archivable=true
		return part
	end)
	mesh:Destroy()
	if not built then error(result) end
	return {part=result,center=center,size=size,mouth=mouth}
end
local function configureFacePart(piece,head,container,localCF)
	piece.Color=head.Color; piece.Material=Enum.Material.SmoothPlastic
	piece.Massless=true; piece.CanCollide=false; piece.CanTouch=false; piece.CanQuery=false; piece.CastShadow=false
	piece.Anchored=false; piece.CFrame=head.CFrame*localCF
	local weld=instance('WeldConstraint','Attachment',piece); weld.Part0=head; weld.Part1=piece
	piece.Parent=container
end
-- Compatibility shell uses standard WedgeParts (no asset permissions or EditableMesh).
-- It samples the same sculpt as the high-detail mesh instead of attaching detached ovals.
local function faceFallback(container,head,jaw,cheek)
	if not container.Parent or not head.Parent or container.Parent.Parent~=head.Parent then return end
	local raw=shellGeometry(jaw,cheek)
	local vertices,faces={},{}
	local function point(p)
		vertices[#vertices+1]={p[1],p[2],p[3]}; return #vertices
	end
	local function tri(a,b,c) faces[#faces+1]=a; faces[#faces+1]=b; faces[#faces+1]=c end
	-- Preserve chin edge, mouth, cheek hollow, cheekbone and eye recess;
	-- the back of the skull needs fewer angular samples.
	local rows={1,5,8,11,15,18,21,25,28}
	local angles={0,4,8,12,16,24,32,40,48,52,56,60}
	local count=#angles
	local bottom=point(raw[1])
	for _,row in ipairs(rows) do
		for _,k in ipairs(angles) do point(raw[2+(row-1)*64+k]) end
	end
	local top=point(raw[#raw])
	for k=0,count-1 do
		local nextK=(k+1)%count
		tri(bottom,2+k,2+nextK)
		for ring=0,#rows-2 do
			local a,b=2+ring*count+k,2+ring*count+nextK
			local d,e=a+count,b+count
			tri(a,d,e); tri(a,e,b)
		end
		tri(2+(#rows-1)*count+k,top,2+(#rows-1)*count+nextK)
	end
	local size=head.Size
	local function worldPoint(i)
		local p=vertices[i]; return scaleFace(Vector3.new(p[1],p[2],p[3]),size)
	end
	local function wedgeTriangle(a,b,c)
		-- Split each triangle at its altitude to fit two right-triangle wedges.
		local ab,ac,bc=b-a,c-a,c-b
		local abl,acl,bcl=ab:Dot(ab),ac:Dot(ac),bc:Dot(bc)
		if abl>=acl and abl>=bcl then c,a=a,c
		elseif acl>=bcl and acl>=abl then a,b=b,a end
		ab,ac,bc=b-a,c-a,c-b
		local cross=ac:Cross(ab)
		if cross.Magnitude<1e-7 or bc.Magnitude<1e-5 then return end
		local right=cross.Unit; local back=bc.Unit; local up=bc:Cross(right).Unit
		local height=math.abs(ab:Dot(up))
		if height<.001 then return end
		local thickness=math.max(.008,math.min(size.X,size.Y,size.Z)*.012)
		local function wedge(origin,xAxis,zAxis,length)
			if length<.001 then return end
			local p=Instance.new('WedgePart'); p.Name='ShellFacet'
			p.Size=Vector3.new(thickness,height,length)
			configureFacePart(p,head,container,CFrame.fromMatrix(origin,xAxis,up,zAxis))
		end
		wedge((a+b)*.5,right,back,math.abs(ab:Dot(back)))
		wedge((a+c)*.5,-right,-back,math.abs(ac:Dot(back)))
	end
	for i=1,#faces,3 do wedgeTriangle(worldPoint(faces[i]),worldPoint(faces[i+1]),worldPoint(faces[i+2])) end
	container:SetAttribute('FaceMode','CompatibilityShell')
	return {mouth=mouthLayout(vertices,faces,jaw,cheek)}
end
local function installShellMouth(container,head,template)
	local folder=instance('Folder','SculptedMouth',container)
	local skin=head.Color; local size=head.Size
	local colors={UpperLip=skin:Lerp(Color3.fromRGB(151,96,88),.22),LowerLip=skin:Lerp(Color3.fromRGB(173,112,102),.24),MouthLine=skin:Lerp(Color3.fromRGB(45,28,26),.80)}
	local function point(v) return Vector3.new(v[1]*size.X,v[2]*size.Y,v[3]*size.Z) end
	for _,strip in ipairs(template.mouth) do
		for i,seg in ipairs(strip.segments) do
			local a,b,m=point(seg.a),point(seg.b),point(seg.m)
			local axis=b-a
			if axis.Magnitude>.001 then
				local right=axis.Unit
				local up=Vector3.new(0,0,1):Cross(right).Unit
				local back=right:Cross(up).Unit
				local depth=math.max(.003,seg.depth*size.Z)
				-- Centre slightly outside the actual triangle so the back intersects
				-- the skin. Short overlapping segments follow curvature at the corners.
				local offset=strip.name=='MouthLine' and depth*.44 or depth*.16
				local piece=Instance.new('Part'); piece.Name=strip.name..i
				piece.Size=Vector3.new(axis.Magnitude*1.07,math.max(.002,seg.h*size.Y),depth)
				configureFacePart(piece,head,folder,CFrame.fromMatrix(m-back*offset,right,up,back))
				piece.Color=colors[strip.name]
			end
		end
	end
end
local function installFaceMesh(container,head,template)
	if not container.Parent or not head.Parent or container.Parent.Parent~=head.Parent then return end
	local part=template.part:Clone(); part.Name='SculptedFaceShell'
	part.Size=scaleFace(template.size,head.Size)
	configureFacePart(part,head,container,CFrame.new(scaleFace(template.center,head.Size)))
	container:SetAttribute('FaceMode','Mesh')
	for _,child in ipairs(container:GetChildren()) do if child~=part then child:Destroy() end end
	installShellMouth(container,head,template)
end
local function pruneFaceCache()
	local count=0; local oldestKey,oldestTime
	for key,entry in pairs(faceMeshCache) do
		if entry.template then
			count=count+1
			if not oldestTime or entry.used<oldestTime then oldestKey,oldestTime=key,entry.used end
		end
	end
	if count>16 and oldestKey then
		faceMeshCache[oldestKey].template.part:Destroy(); faceMeshCache[oldestKey]=nil
	end
end
local function showFaceMesh(model,head,jaw,cheek)
	if jaw<=1 and cheek<=1 then return end
	local container=instance('Folder','FaceSculpt',model)
	container:SetAttribute('FaceMode','Loading')
	local function compatibility()
		if not container.Parent or not head.Parent or container.Parent.Parent~=head.Parent then return end
		if container:GetAttribute('FaceMode')=='CompatibilityShell' then return end
		for _,child in ipairs(container:GetChildren()) do child:Destroy() end
		local ok,template=pcall(faceFallback,container,head,jaw,cheek)
		if ok and template then
			local mouthOk,mouthError=pcall(installShellMouth,container,head,template)
			if not mouthOk then warn('[Mogg Faces] Compatibility mouth: '..tostring(mouthError)) end
		elseif not ok then warn('[Mogg Faces] Compatibility shell: '..tostring(template)) end
	end
	if faceMeshUnavailable then compatibility(); return end
	local key=jaw..':'..cheek; local entry=faceMeshCache[key]
	local function apply(template)
		if not template then compatibility(); return end
		local ok,err=pcall(installFaceMesh,container,head,template)
		if not ok then warn('[Mogg Faces] Shell attach failed: '..tostring(err)); compatibility() end
	end
	if entry then
		entry.used=clock()
		if entry.template then apply(entry.template)
		elseif entry.waiters then entry.waiters[#entry.waiters+1]=apply end
		return
	end
	entry={waiters={apply},used=clock()}; faceMeshCache[key]=entry
	task.spawn(function()
		local ok,template=pcall(bakeFace,jaw,cheek)
		if ok then entry.template=template; entry.used=clock()
		elseif not faceMeshWarned then
			faceMeshWarned=true
			warn('[Mogg Faces] Using compatibility shell. Enable Allow Mesh / Image APIs in Experience Settings > Security. '..tostring(template))
		end
		local waiters=entry.waiters; entry.waiters=nil
		if ok then
			for _,callback in ipairs(waiters) do callback(template) end
			pruneFaceCache()
		else
			faceMeshCache[key]=nil -- allow retry on transient baking failures
			for _,callback in ipairs(waiters) do callback(nil) end
		end
	end)
end

local function appearance(p,s)
	if Jobs.clearPose then Jobs.clearPose(p,s) end
	applyPerks(p,s)
	local char,h,r=rig(p); if not char then return end
	local old=char:FindFirstChild('MoggCosmetics'); if old then old:Destroy() end
	local model=instance('Folder','MoggCosmetics',char)
	local height,frame,muscle=tier(s,'Height'),tier(s,'Frame'),tier(s,'Muscle')
	if s.scaleHum~=h then s.scaleHum=h; s.baseScales={} end
	for name,factor in pairs({BodyHeightScale=1+(height-1)*.075,BodyWidthScale=1+(frame-1)*.045,BodyDepthScale=1+(muscle-1)*.025}) do
		local scale=h:FindFirstChild(name)
		if scale and scale:IsA('NumberValue') then
			if not s.baseScales[name] then s.baseScales[name]=scale.Value end
			scale.Value=s.baseScales[name]*factor
		end
	end
	local head=char:FindFirstChild('Head'); local torso=char:FindFirstChild('UpperTorso') or char:FindFirstChild('Torso')
	local metal=Enum.Material.Metal; local neon=Enum.Material.Neon; local ball=Enum.PartType.Ball
	local dark=Color3.fromRGB(28,30,35); local graphite=Color3.fromRGB(51,55,61); local hairColor=Color3.fromRGB(43,32,28); local bright=Color3.fromRGB(255,244,215)
	local function attach(name,target,size,offset,col,mat,shape,wedge)
		if not target or not target:IsA('BasePart') then return end
		local piece=Instance.new(wedge and 'WedgePart' or 'Part'); piece.Name=name; piece.Size=size; piece.CFrame=target.CFrame*offset
		piece.Color=col; piece.Material=mat or Enum.Material.SmoothPlastic; piece.Massless=true; piece.CanCollide=false; piece.CanTouch=false; piece.CanQuery=false; piece.CastShadow=false
		if shape and not wedge then piece.Shape=shape end
		piece.Parent=model
		local weld=instance('WeldConstraint','Attachment',piece); weld.Part0=target; weld.Part1=piece
	end
	if head then
		local x,y,z=head.Size.X,head.Size.Y,head.Size.Z; local face=-z/2; local skin=head.Color
		local eye,jaw,cheek,brow,hair=tier(s,'Eyes'),tier(s,'Jaw'),tier(s,'Cheeks'),tier(s,'Brows'),tier(s,'Hair')
		for _,side in ipairs({-1,1}) do
			if eye>1 then
				-- The dark, flattened oval covers the original eye printed on a classic
				-- head. It is wider and taller than the glowing slit, without covering the mouth.
				-- Keep both eye centres consistent with the named laser emitter parts.
				local n=(eye-1)/6
				local xx=side*x*.205; local yy=y*.155; local angle=side*.10
				local suffix=side<0 and 'Left' or 'Right'
				local socketW=x*(.355+.025*n); local socketH=y*(.30+.015*n)
				local socketDepth=z*.15; local socketZ=face-z*.045
				local coreDepth=z*.046; local coreZ=socketZ-socketDepth*.5-coreDepth*.34
				attach('HunterSocket'..suffix,head,Vector3.new(socketW,socketH,socketDepth),CFrame.new(xx,yy,socketZ)*CFrame.Angles(0,0,angle),dark,nil,ball)
				attach('HunterEyeCore'..suffix,head,Vector3.new(socketW*.82,y*(.105+.022*n),coreDepth),CFrame.new(xx,yy,coreZ)*CFrame.Angles(0,0,angle),color(C.Colors[eye]),neon,ball)
				if eye>=5 then attach('HunterEyeSpark'..suffix,head,Vector3.new(socketW*.16,y*.048,z*.025),CFrame.new(xx,yy,coreZ-coreDepth*.48),bright,neon,ball) end
			end
			if brow>1 then
				attach('AngledBrow',head,Vector3.new(x*(.24+brow*.022),y*(.065+brow*.013),.13),CFrame.new(side*x*.23,y*.29,face-.075)*CFrame.Angles(0,0,side*.25),hairColor,nil,nil,true)
				if brow>=5 then attach('BrowAccent',head,Vector3.new(x*.25,.037,.06),CFrame.new(side*x*.23,y*.33,face-.14)*CFrame.Angles(0,0,side*.25),color(C.Colors[brow]),metal) end
			end
		end
		showFaceMesh(model,head,jaw,cheek)
		if hair>1 then
			attach('SculptedHairBase',head,Vector3.new(x*(1+hair*.035),y*(.36+hair*.09),z*1.02),CFrame.new(0,y*(.43+hair*.045),z*.035),hairColor,nil,ball)
			for k=-1,1 do
				attach('SweptHairLock',head,Vector3.new(x*(.33+hair*.025),y*(.28+hair*.12),z*.65),CFrame.new(k*x*.26,y*(.66+hair*.055),-z*.14)*CFrame.Angles(-.30,0,-.24+k*.10),hairColor,nil,nil,true)
				if hair>=5 then attach('HairStreak',head,Vector3.new(.06,y*(.19+hair*.05),z*.32),CFrame.new(k*x*.26,y*(.69+hair*.07),-z*.42)*CFrame.Angles(-.30,0,-.24+k*.10),color(C.Colors[hair]),hair>=7 and neon or metal,nil,true) end
			end
		end
	end
	if torso then
		local tx,ty,tz=torso.Size.X,torso.Size.Y,torso.Size.Z; local style=tier(s,'Style')
		for _,side in ipairs({-1,1}) do
			if frame>1 then
				local offset=side*(tx*.50+frame*.10); local width=.48+frame*.22
				attach('ShoulderMantle',torso,Vector3.new(width,ty*(.35+frame*.025),tz*(1+frame*.035)),CFrame.new(offset,ty*.30,0)*CFrame.Angles(0,0,-side*.12),graphite,nil,ball)
				attach('ShoulderPlate',torso,Vector3.new(width*.95,ty*.23,tz*.97),CFrame.new(offset,ty*.45,0)*CFrame.Angles(0,0,-side*.12),color(C.Colors[frame]),metal,nil,true)
				if frame>=4 then attach('ShoulderTrim',torso,Vector3.new(width*.75,.065,tz*.15),CFrame.new(offset,ty*.39,-tz*.54),color(C.Colors[frame]),frame>=6 and neon or metal) end
			end
			if muscle>1 then
				local arm=char:FindFirstChild(side<0 and 'LeftUpperArm' or 'RightUpperArm') or char:FindFirstChild(side<0 and 'Left Arm' or 'Right Arm')
				if arm then
					attach('Bicep',arm,Vector3.new(arm.Size.X*(1+muscle*.14),arm.Size.Y*.68,arm.Size.Z*(1+muscle*.13)),CFrame.new(0,arm.Size.Y*.12,-arm.Size.Z*.11),arm.Color,nil,ball)
					attach('Tricep',arm,Vector3.new(arm.Size.X*(.72+muscle*.10),arm.Size.Y*.57,arm.Size.Z*.76),CFrame.new(0,arm.Size.Y*.08,arm.Size.Z*.25),arm.Color,nil,ball)
					if muscle>=4 then attach('PowerCuff',arm,Vector3.new(arm.Size.X*1.19,.12,arm.Size.Z*1.18),CFrame.new(0,-arm.Size.Y*.25,0),color(C.Colors[muscle]),metal) end
				end
				attach('Pectoral',torso,Vector3.new(tx*(.44+muscle*.018),ty*(.29+muscle*.014),tz*(.35+muscle*.04)),CFrame.new(side*tx*.25,ty*.17,-tz*.48),torso.Color,nil,ball)
			end
			if style>1 then
				attach('TailoredLapel',torso,Vector3.new(tx*.19,ty*.54,.075),CFrame.new(side*tx*.18,ty*.20,-tz*.55)*CFrame.Angles(0,0,side*.28),style>=4 and color(C.Colors[style]) or graphite,nil,nil,true)
				if style>=4 then attach('GoldBraid',torso,Vector3.new(.06,ty*.38,.065),CFrame.new(side*tx*.30,ty*.16,-tz*.61)*CFrame.Angles(0,0,side*.28),color(C.Colors[style]),metal) end
			end
		end
		if style>1 then
			attach('AmbassadorMedallion',torso,Vector3.new(.22+style*.065,.23+style*.065,.12),CFrame.new(0,-ty*.06,-tz*.61)*CFrame.Angles(0,0,math.pi/4),color(C.Colors[style]),metal)
			attach('MedallionInset',torso,Vector3.new(.14+style*.036,.14+style*.036,.055),CFrame.new(0,-ty*.06,-tz*.70)*CFrame.Angles(0,0,math.pi/4),dark)
		end
	end
	if height>1 then for _,side in ipairs({'Left','Right'}) do
			local foot=char:FindFirstChild(side..'Foot') or char:FindFirstChild(side..' Leg')
			if foot then
				local x,y,z=foot.Size.X,foot.Size.Y,foot.Size.Z; local sole=.12+height*.065
				attach('PlatformBoot',foot,Vector3.new(x*1.14,sole,z*1.14),CFrame.new(0,-y*.5+sole*.15,-z*.05),dark)
				attach('BootAccent',foot,Vector3.new(x*1.16,.06,z*1.16),CFrame.new(0,-y*.5-sole*.14,-z*.05),color(C.Colors[height]),metal)
				if height>=4 then attach('BootHeel',foot,Vector3.new(x*.86,sole*.55,z*.4),CFrame.new(0,-y*.5-sole*.27,z*.31),graphite) end
			end
		end end
end
local function part(parent,name,size,cf,col,material)
	local p=Instance.new('Part'); p.Name=name; p.Size=size; p.CFrame=cf; p.Color=col; p.Material=material or Enum.Material.SmoothPlastic
	p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false; p.Parent=parent; return p
end
local function billboard(parent,text,col)
	local b=Instance.new('BillboardGui'); b.Name='MoggName'; b.Size=UDim2.fromOffset(150,45); b.StudsOffsetWorldSpace=Vector3.new(0,2.4,0); b.MaxDistance=65; b.AlwaysOnTop=false; b.Parent=parent
	local t=Instance.new('TextLabel'); t.BackgroundTransparency=1; t.Size=UDim2.fromScale(1,1); t.Text=text; t.TextColor3=col; t.TextStrokeTransparency=.3; t.TextScaled=true; t.Font=Enum.Font.GothamBold; t.Parent=b; return t
end
local function prompt(parent,key,action,object,range,hold,fn)
	local p=Instance.new('ProximityPrompt'); p.Name='MoggPrompt'; p.KeyboardKeyCode=key; p.ActionText=action; p.ObjectText=object; p.MaxActivationDistance=range; p.HoldDuration=hold or 0; p.RequiresLineOfSight=false; p.Parent=parent
	p.Triggered:Connect(fn); return p
end
local function effect(kind,origin,endpoint,tierNumber,sourceId)
	if not vector(origin) or not vector(endpoint) then return end
	for p in pairs(states) do local pos=posOf(p); if pos and (pos-origin).Magnitude<190 then update:FireClient(p,'FX',kind,origin,endpoint,tierNumber,sourceId) end end
end
local function lineClear(a,b,exclude)
	local delta=b-a; if delta.Magnitude<.1 then return true end
	local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances=exclude or {}; params.RespectCanCollide=true; params.IgnoreWater=true
	return W:Raycast(a,delta,params)==nil
end
-- A ranged attack is aimed during its windup, not homed onto the player at the last frame.
local function inWarningLine(origin,locked,target,width)
	local axis=flat(locked-origin); local off=flat(target-origin)
	if axis.Magnitude<.1 then return off.Magnitude<=width end
	local direction=axis.Unit; local projected=off:Dot(direction)
	return projected>=0 and (off-direction*projected).Magnitude<=width and math.abs(target.Y-locked.Y)<=7
end
local function excludes(source,target)
	local list={actors,lootRoot,stations}
	for _,p in ipairs({source or false,target or false}) do if p then local char,h=rig(p); if char then list[#list+1]=char; local car=carFor(h); if car then list[#list+1]=car end end end end
	return list
end
local spawnPart
local function isSafe(pos)
	if not pos then return true end
	for _,shop in ipairs(shops) do
		if (pos-shop.position).Magnitude<=12 then return true end
		if shop.room and not shop.room.active then local q=shop.room.cf:PointToObjectSpace(pos); if math.abs(q.X)<shop.room.w/2 and math.abs(q.Z)<shop.room.d/2 and q.Y>=0 and q.Y<10 then return true end end
	end
	-- Actual original spawn location, not the whole central city.
	if not spawnPart or not spawnPart.Parent then spawnPart=W:FindFirstChild('MoggCitySpawn',true) end
	if spawnPart and spawnPart:IsA('BasePart') and (pos-spawnPart.Position).Magnitude<=16 then return true end
	return false
end
-- A seated player can open a nearby terminal from the curb; physical shop
-- transactions still use the original on-foot requirement.
local function shopDistance(shop,pos,vehicle)
	if vehicle then return (pos-shop.position).Magnitude end
	if not shop.room then return (pos-shop.position).Magnitude end
	local q=shop.room.cf:PointToObjectSpace(pos)
	if math.abs(q.X)>shop.room.w/2-0.4 or math.abs(q.Z)>shop.room.d/2-.4 or q.Y<0 or q.Y>10 then return math.huge end
	return (pos-shop.counter).Magnitude
end
local function shopNear(p,kind)
	local pos=posOf(p); if not pos then return false end
	local _,h=rig(p); local range=carFor(h) and 18 or 12
	for _,shop in ipairs(shops) do if shop.kind==kind and shopDistance(shop,pos,carFor(h))<=range then return true end end
	return false
end
local function interact(p,s,kind,allowVehicle)
	local _,h=rig(p); return h and (allowVehicle or not carFor(h)) and shopNear(p,kind) and not s.closing and (s.captureUntil or 0)<=clock()
end
local map,core,city
local groundFilter=RaycastParams.new(); groundFilter.FilterType=Enum.RaycastFilterType.Include; groundFilter.RespectCanCollide=false; groundFilter.IgnoreWater=true
local function groundRefresh()
	local supports={}
	if core then for _,p in ipairs(core:GetChildren()) do if p:IsA('BasePart') and (p.Name=='CityGround' or p.Name=='GrassArea' or p.Name=='Sidewalk' or p.Name=='BuildingWalkway' or p.Name=='MainRoad') then supports[#supports+1]=p end end end
	if city then for _,name in ipairs({'Ground','Roads'}) do local f=city:FindFirstChild(name); if f then supports[#supports+1]=f end end; local d=city:FindFirstChild('StreetDetails'); if d then local sw=d:FindFirstChild('Sidewalks'); if sw then supports[#supports+1]=sw end end end
	groundFilter.FilterDescendantsInstances=supports
end
local function floorAt(pos)
	local hit=W:Raycast(Vector3.new(pos.X,math.max(8,pos.Y+6),pos.Z),Vector3.new(0,-math.max(26,pos.Y+20),0),groundFilter)
	return hit and hit.Normal.Y>.7 and hit.Position.Y or nil
end
-- Stations are placed on existing building approaches. They are non-colliding and do not replace architecture.
local function stationClear(pos)
	local function test(folder,roadOnly)
		if not folder then return true end
		for _,p in ipairs(folder:GetDescendants()) do
			if p:IsA('BasePart') then
				local relevant=roadOnly and p.Material==Enum.Material.Asphalt and p.Name~='CityGround' or not roadOnly and p.Size.Y>.25 and p.Position.Y+p.Size.Y/2>pos.Y+.18 and p.Position.Y-p.Size.Y/2<pos.Y+2.6
				if relevant then
					local cf=p.CFrame; local h=p.Size/2; local rx=math.abs(cf.RightVector.X)*h.X+math.abs(cf.UpVector.X)*h.Y+math.abs(cf.LookVector.X)*h.Z
					local rz=math.abs(cf.RightVector.Z)*h.X+math.abs(cf.UpVector.Z)*h.Y+math.abs(cf.LookVector.Z)*h.Z
					if math.abs(pos.X-p.Position.X)<rx+1 and math.abs(pos.Z-p.Position.Z)<rz+1 then return false end
				end
			end
		end
		return true
	end
	if core then
		local road=core:FindFirstChild('MainRoad'); if road then local v=road.CFrame:PointToObjectSpace(pos); if math.abs(v.X)<road.Size.X/2+1 and math.abs(v.Z)<road.Size.Z/2+1 then return false end end
		for _,obj in ipairs(core:GetChildren()) do if obj:IsA('Folder') or obj:IsA('Model') then if not test(obj,false) then return false end end end
	end
	if city then
		if not test(city:FindFirstChild('Roads'),true) then return false end
		for _,name in ipairs({'GeneratedBuildings','StreetFurniture','CityLighting','TrafficSystem','LooksmaxSatireAds','Vegetation','CityLife','Districts'}) do if not test(city:FindFirstChild(name),false) then return false end end
	end
	return true
end
-- Persistent public ground-floor stores in the existing building shells.
do
	local paletteByKind={
		Gym={Color3.fromRGB(28,32,40),Color3.fromRGB(224,74,63),'IRON / TRAINING'},
		Barber={Color3.fromRGB(91,60,44),Color3.fromRGB(226,173,104),'STYLE / STUDIO'},
		Clinic={Color3.fromRGB(225,232,231),Color3.fromRGB(27,163,151),'AESTHETIC / LAB'},
		Pawn={Color3.fromRGB(83,65,48),Color3.fromRGB(216,171,83),'RARE / EXCHANGE'},
		Fight={Color3.fromRGB(38,32,45),Color3.fromRGB(218,61,97),'ARENA / CLUB'},
		Insurance={Color3.fromRGB(71,87,105),Color3.fromRGB(104,186,230),'POLICY / OFFICE'},
		Auto={Color3.fromRGB(65,69,75),Color3.fromRGB(66,192,218),'CUSTOM / GARAGE'},
		Mall={Color3.fromRGB(216,204,194),Color3.fromRGB(196,83,151),'PREMIUM / RETAIL'},
		Bank={Color3.fromRGB(84,78,67),Color3.fromRGB(212,177,95),'AURA / RESERVE'},
		Tower={Color3.fromRGB(36,47,63),Color3.fromRGB(100,190,240),'MOGG / HQ'},
		Hotel={Color3.fromRGB(132,104,75),Color3.fromRGB(232,190,112),'VIP / RECEPTION'},
		Marina={Color3.fromRGB(75,107,117),Color3.fromRGB(81,211,196),'MARINA / SUPPLY'}
	}
	local function interior(kind,building,body,forward)
		local size=body.Size; local floorY=1.05
		local cf=CFrame.lookAt(Vector3.new(body.Position.X,floorY,body.Position.Z),Vector3.new(body.Position.X,floorY,body.Position.Z)-forward)
		local w=math.abs(cf.RightVector:Dot(body.CFrame.RightVector))*size.X+math.abs(cf.RightVector:Dot(body.CFrame.LookVector))*size.Z
		local d=math.abs(cf.LookVector:Dot(body.CFrame.RightVector))*size.X+math.abs(cf.LookVector:Dot(body.CFrame.LookVector))*size.Z
		if w<18 or d<18 then return end
		local color,accent,brand=table.unpack(paletteByKind[kind])
		local folder=Instance.new('Model'); folder.Name='WalkIn_'..kind; folder.Parent=building
		local dark=Color3.fromRGB(30,34,41); local cream=Color3.fromRGB(231,228,218)
		local function p(name,sz,x,y,z,col,mat,collide)
			local obj=part(folder,name,sz,cf*CFrame.new(x,y,z),col,mat)
			obj.CanCollide=collide~=false; obj.CanQuery=collide~=false; obj.CastShadow=true
			return obj
		end
		-- Preserve upper facade, replace only the solid lower block.
		local top=body.Position.Y+size.Y/2; local oldColor=body.Color; local oldMat=body.Material
		body:Destroy()
		if top>floorY+10.5 then p('UpperBuildingBody',Vector3.new(w,top-floorY-10.5,d),0,(top-floorY+10.5)/2,0,oldColor,oldMat) end
		local gap=math.min(8,w*.3)
		-- Remove original solid decorative door and any facade parts occupying its passage.
		for _,obj in ipairs(building:GetDescendants()) do
			if obj:IsA('BasePart') and not obj:IsDescendantOf(folder) then
				local q=cf:PointToObjectSpace(obj.Position)
				local rx=math.abs(cf.RightVector:Dot(obj.CFrame.RightVector))*obj.Size.X/2+math.abs(cf.RightVector:Dot(obj.CFrame.UpVector))*obj.Size.Y/2+math.abs(cf.RightVector:Dot(obj.CFrame.LookVector))*obj.Size.Z/2
				local rz=math.abs(cf.LookVector:Dot(obj.CFrame.RightVector))*obj.Size.X/2+math.abs(cf.LookVector:Dot(obj.CFrame.UpVector))*obj.Size.Y/2+math.abs(cf.LookVector:Dot(obj.CFrame.LookVector))*obj.Size.Z/2
				local bottom=obj.Position.Y-obj.Size.Y/2; local upper=obj.Position.Y+obj.Size.Y/2
				if obj.Name=='FacadeBand' or (bottom<floorY+7.5 and upper>floorY+.2 and math.abs(q.X)<gap/2+rx+.1 and math.abs(q.Z-d/2)<rz+3.5) then
					if obj.Name~='Foundation' and obj.Name~='FloorTrim' then obj:Destroy() end
				end
			end
		end
		p('InteriorFloor',Vector3.new(w-.4,.16,d-.4),0,-.04,0,(kind=='Gym' or kind=='Auto' or kind=='Fight') and dark or color,Enum.Material.SmoothPlastic)
		p('Ceiling',Vector3.new(w, .4,d),0,10.3,0,dark,Enum.Material.SmoothPlastic)
		for _,side in ipairs({-1,1}) do p('SideWall',Vector3.new(.65,10.5,d),side*(w/2-.32),5.25,0,oldColor,oldMat) end
		p('BackWall',Vector3.new(w,10.5,.65),0,5.25,-d/2+.32,oldColor,oldMat)
		local wing=(w-gap)/2
		for _,side in ipairs({-1,1}) do
			local x=side*(gap/2+wing/2)
			p('ShopfrontBase',Vector3.new(wing,1.3,.6),x,.65,d/2,oldColor,oldMat)
			local glass=p('ShopfrontGlass',Vector3.new(wing-.7,6.6,.38),x,4.6,d/2,Color3.fromRGB(151,192,199),Enum.Material.Glass); glass.Transparency=.43
			p('ShopfrontHeader',Vector3.new(wing,2.5,.65),x,9.25,d/2,oldColor,oldMat)
		end
		p('DoorLintel',Vector3.new(gap,2.5,.65),0,9.25,d/2,oldColor,oldMat)
		for _,side in ipairs({-1,1}) do p('DoorJamb',Vector3.new(.22,8,.7),side*gap/2,4,d/2,accent,Enum.Material.Metal) end
		local doors={}
		for _,side in ipairs({-1,1}) do
			local leaf=p('SlidingGlassDoor',Vector3.new(gap/2-.14,7.8,.26),side*gap/4,3.9,d/2+.08,Color3.fromRGB(135,184,193),Enum.Material.Glass)
			leaf.Transparency=.34; doors[#doors+1]={part=leaf,side=side}
		end
		local sign=p('StoreSign',Vector3.new(math.min(w-2,22),1.6,.25),0,8.75,d/2+.43,dark,Enum.Material.Metal,false)
		local function surface(obj,title,col,face)
			local sg=Instance.new('SurfaceGui'); sg.Face=face or Enum.NormalId.Back; sg.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud=45; sg.Parent=obj
			local label=Instance.new('TextLabel'); label.Size=UDim2.fromScale(1,1); label.BackgroundTransparency=1; label.Text=title; label.TextColor3=col; label.Font=Enum.Font.GothamBlack; label.TextScaled=true; label.Parent=sg
		end
		surface(sign,C.ShopNames[kind]:upper(),accent)
		local strip=p('BrandWall',Vector3.new(w-2,2,.15),0,7.7,-d/2+.75,accent,Enum.Material.SmoothPlastic,false); surface(strip,brand,dark)
		-- Central aisle, tactile flooring and recessed lighting.
		p('AisleRunner',Vector3.new(math.min(7,w*.26),.035,d-2),0,.065,0,accent:Lerp(dark,.55),Enum.Material.Fabric,false)
		for _,x in ipairs({-w*.28,w*.28}) do for _,z in ipairs({-d*.28,0,d*.28}) do
			local light=p('RecessedLight',Vector3.new(math.min(5,w*.18),.15,1.8),x,10.03,z,cream,Enum.Material.Neon,false)
			local l=Instance.new('PointLight'); l.Color=cream; l.Brightness=1.8; l.Range=18; l.Shadows=true; l.Parent=light
		end end
		local counterX=-w*.28; local counterZ=d*.20
		p('ServiceCounter',Vector3.new(math.min(6,w*.23),2.65,2.1),counterX,1.325,counterZ,dark,Enum.Material.Wood)
		p('CounterTop',Vector3.new(math.min(6.4,w*.24),.22,2.35),counterX,2.75,counterZ,accent,Enum.Material.SmoothPlastic)
		local screen=p('CheckoutDisplay',Vector3.new(1.45,.95,.25),counterX,3.35,counterZ+.55,dark,Enum.Material.Metal,false); surface(screen,'OPEN',accent)
		local cashier=p('CashierTorso',Vector3.new(1.1,1.4,.65),counterX,2.65,counterZ-1.6,accent,Enum.Material.SmoothPlastic,false)
		p('CashierHead',Vector3.new(.85,.85,.85),counterX,3.78,counterZ-1.6,Color3.fromRGB(217,180,145),Enum.Material.SmoothPlastic,false).Shape=Enum.PartType.Ball
		for _,side in ipairs({-1,1}) do p('CashierArm',Vector3.new(.32,1.25,.42),counterX+side*.73,2.65,counterZ-1.6,accent,Enum.Material.SmoothPlastic,false) end
		local counter=cf:PointToWorldSpace(Vector3.new(counterX,0,counterZ+2.6))
		local function productShelf(x,z)
			p('ShelfBase',Vector3.new(2.2,.3,4.6),x,.3,z,dark,Enum.Material.Metal)
			for _,y in ipairs({1.2,2.5,3.8}) do
				p('Shelf',Vector3.new(2.2,.16,4.6),x,y,z,cream,Enum.Material.SmoothPlastic)
				for k=1,3 do
					local item=p('Product',Vector3.new(.65,.75,.68),x,y+.46,z+(k-2)*1.3,accent:Lerp(cream,k*.18),Enum.Material.SmoothPlastic,false)
					if kind=='Clinic' or kind=='Barber' then item.Shape=Enum.PartType.Cylinder; item.CFrame*=CFrame.Angles(0,0,math.pi/2); item.Size=Vector3.new(.75,.55,.55) end
				end
			end
			p('ShelfBack',Vector3.new(.18,4.5,4.6),x+math.sign(x)*1.05,2.25,z,dark,Enum.Material.Metal)
		end
		-- Shop-specific furnishings, not the same grey boxes in every store.
		for _,z in ipairs({-d*.15,d*.23}) do
			local x=w*.34
			if kind=='Gym' or kind=='Fight' then
				p('WorkoutBench',Vector3.new(2,.35,4.2),x,1.5,z,dark,Enum.Material.SmoothPlastic); p('BenchLeg',Vector3.new(1.2,1.5,2.2),x,.75,z,accent,Enum.Material.Metal)
				p('WeightBar',Vector3.new(4,.18,.18),x,2.6,z-1.3,cream,Enum.Material.Metal,false)
				for _,side in ipairs({-1,1}) do p('WeightPlate',Vector3.new(.48,1.5,1.5),x+side*1.6,2.6,z-1.3,dark,Enum.Material.Metal,false).Shape=Enum.PartType.Cylinder end
			elseif kind=='Barber' or kind=='Clinic' then
				p(kind=='Clinic' and 'TreatmentChair' or 'SalonChair',Vector3.new(1.8,.42,2),x,1.9,z,accent,Enum.Material.SmoothPlastic)
				p('ChairBase',Vector3.new(1.35,1.8,1.35),x,.9,z,dark,Enum.Material.Metal)
				p('ChairBack',Vector3.new(.4,2.2,1.8),x-.85,2.7,z,accent,Enum.Material.SmoothPlastic)
				local mirror=p('Mirror',Vector3.new(.18,4.2,3.2),w/2-.8,4.3,z,Color3.fromRGB(187,218,225),Enum.Material.Glass,false); mirror.Reflectance=.3
			elseif kind=='Auto' or kind=='Marina' then
				p('Workbench',Vector3.new(2.4,2.6,4.4),x,1.3,z,dark,Enum.Material.Metal)
				for i=1,3 do p(kind=='Auto' and 'ModChip' or 'CargoCrate',Vector3.new(1.3,1.1,1.1),x,3.18,z+(i-2)*1.4,accent,Enum.Material.Metal,false) end
			elseif kind=='Hotel' or kind=='Insurance' or kind=='Tower' or kind=='Bank' then
				p('SofaSeat',Vector3.new(2.3,.55,4.3),x,1,z,accent,Enum.Material.SmoothPlastic)
				p('SofaBack',Vector3.new(.5,1.8,4.3),x+.9,1.85,z,accent,Enum.Material.SmoothPlastic)
				p('CoffeeTable',Vector3.new(1.3,.3,2.1),x-2.2,1.1,z,dark,Enum.Material.Wood)
			else productShelf(x,z) end
		end
		productShelf(-w*.35,-d*.20)
		-- Restricted rear area: clear center corridor and physical security desk.
		local rear=-d/2+4
		local panelWidth=(w-14)/2
		for _,side in ipairs({-1,1}) do
			local x=side*(7+panelWidth/2)
			p('StaffPartition',Vector3.new(panelWidth,3.8,.45),x,1.9,-d*.08,dark,Enum.Material.Metal)
			local g=p('StaffPartitionGlass',Vector3.new(panelWidth,3.4,.28),x,5.5,-d*.08,Color3.fromRGB(152,192,200),Enum.Material.Glass); g.Transparency=.6
		end
		local staffSign=p('StaffSign',Vector3.new(12,1,.2),0,8.3,-d*.08,dark,Enum.Material.Metal,false); surface(staffSign,'STAFF ONLY  /  SECURITY',accent)
		for _,side in ipairs({-1,1}) do p('AisleEdge',Vector3.new(.18,.04,d-3),side*3,.08,0,accent,Enum.Material.Neon,false) end
		local vault=p('RestrictedDisplay',Vector3.new(math.min(7,w*.3),2.8,1.6),0,1.4,rear-1.4,dark,Enum.Material.Metal)
		if kind=='Bank' or kind=='Tower' then
			local safe=p('AuraVault',Vector3.new(5.5,5.5,.65),0,3,-d/2+.85,Color3.fromRGB(112,122,134),Enum.Material.Metal)
			local dial=p('VaultDial',Vector3.new(.4,2.1,2.1),0,3,-d/2+1.35,dark,Enum.Material.Metal,false); dial.Shape=Enum.PartType.Cylinder; dial.CFrame*=CFrame.Angles(0,math.pi/2,0)
		elseif kind=='Clinic' then
			for _,x in ipairs({-2,2}) do local tank=p('SpecimenCapsule',Vector3.new(2.1,3.4,2.1),x,4.6,rear-1.5,accent,Enum.Material.Glass,false); tank.Transparency=.32; p('SpecimenCore',Vector3.new(.85,1.5,.85),x,4.6,rear-1.5,cream,Enum.Material.Neon,false) end
		elseif kind=='Marina' or kind=='Auto' then
			for _,x in ipairs({-2,2}) do p('RecoveredCargo',Vector3.new(1.7,1.3,1.4),x,3.5,rear-1.5,accent,Enum.Material.Metal,false) end
		else
			local g=p('RareDisplayGlass',Vector3.new(math.min(7,w*.3),2.2,1.6),0,3.9,rear-1.4,Color3.fromRGB(157,195,205),Enum.Material.Glass,false); g.Transparency=.68
			for _,x in ipairs({-1.6,0,1.6}) do p('RareArtifact',Vector3.new(.8,.95,.8),x,3.35,rear-1.4,accent,Enum.Material.Neon,false) end
		end
		local face=p('RestrictedPanel',Vector3.new(math.min(5,w*.25),1.2,.18),0,2.4,rear-.53,accent,Enum.Material.Neon,false); surface(face,'AUTHORIZED STAFF',dark)
		for _,side in ipairs({-1,1}) do
			local x=side*(w*.22)
			p('RestrictedCabinet',Vector3.new(2.8,4.2,2.6),x,2.1,-d/2+2.1,dark,Enum.Material.Metal)
			p('CabinetAccent',Vector3.new(2.5,.12,2.3),x,4.27,-d/2+2.1,accent,Enum.Material.Neon,false)
		end
		local entry=cf:PointToWorldSpace(Vector3.new(0,0,d/2-3))
		local outside=cf:PointToWorldSpace(Vector3.new(0,-1,d/2+4))
		local room={model=folder,cf=cf,w=w,d=d,center=cf.Position,entry=entry,outside=outside,face=forward,kind=kind,doors=doors,gap=gap,desk=rear+1.6}
		local record={kind=kind,position=outside,counter=counter,room=room,model=folder}; room.record=record
		shops[#shops+1]=record
		-- Minimap's existing scanner expects <kind>_Service/Terminal in this folder.
		-- A tiny invisible, non-interactive marker restores that contract without
		-- placing the old physical terminals back in the city or blocking sidewalks.
		local mapSite=Instance.new('Model'); mapSite.Name=kind..'_Service'
		mapSite.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
		local marker=part(mapSite,'Terminal',Vector3.new(.1,.1,.1),CFrame.new(outside),Color3.new(1,1,1))
		marker.Transparency=1; mapSite.Parent=stations
		-- All three actions share one screen, but need separate screen-space rows.
		local function counterPrompt(key,gamepad,action,offset,fn)
			local q=prompt(screen,key,action,C.ShopNames[kind],10,.12,fn)
			q.Exclusivity=Enum.ProximityPromptExclusivity.OnePerButton
			q.GamepadKeyCode=gamepad
			q.UIOffset=Vector2.new(0,offset)
			q.ClickablePrompt=true
			return q
		end
		counterPrompt(Enum.KeyCode.G,Enum.KeyCode.ButtonX,'Shop',-84,function(player)
			local state=states[player]; if not state or not interact(player,state,kind,false) then return end
			send(player,state); update:FireClient(player,'Shop',(kind=='Tower' or kind=='Hotel' or kind=='Marina') and ('Jobs:'..kind) or kind)
		end)
		counterPrompt(Enum.KeyCode.J,Enum.KeyCode.ButtonY,'Jobs',0,function(player)
			local state=states[player]; if not state or not interact(player,state,kind,false) then return end
			send(player,state); update:FireClient(player,'Shop','Jobs:'..kind)
		end)
		counterPrompt(Enum.KeyCode.R,Enum.KeyCode.ButtonR1,'Raids',84,function(player)
			local state=states[player]; if not state or not interact(player,state,kind,false) then return end
			send(player,state); update:FireClient(player,'Shop','Raids:'..kind)
		end)
		return record
	end
	function Jobs.buildShops()
		local coreMap={GYM='Gym',BARBERSHOP='Barber',CLINIC='Clinic',['PAWN SHOP']='Pawn',['FIGHT CLUB']='Fight',['POLICE STATION']='Insurance',['AUTO SHOP']='Auto',['24/7 MARKET']='Mall',MOTEL='Bank'}
		local expandedMap={['Jawline Clinic']='Clinic',['Iron Temple Gym']='Gym',['Mega Mall']='Mall',['Auto Workshop']='Auto',['Underground Fight Club']='Fight',['Old Bank']='Bank',['Fashion District']='Barber',['Office Block A']='Insurance',['MOGG Tower']='Tower',['Waterfront Hotel']='Hotel',['Marina Services']='Marina'}
		for _,building in ipairs(core:GetChildren()) do
			local kind=coreMap[building.Name]; local body=building:FindFirstChild('MainBuilding')
			if kind and body then local ok,err=pcall(interior,kind,building,body,Vector3.new(0,0,body.Position.Z>0 and -1 or 1)); if not ok then warn('[Mogg 2.5] Core interior:',building.Name,err) end end
		end
		local buildings=city and city:FindFirstChild('GeneratedBuildings')
		if buildings then for _,building in ipairs(buildings:GetChildren()) do
			local name=building.Name:gsub('_Building$',''):gsub('^[^_]+_',''):lower():gsub('[^%w]',''); local kind=nil
			for label,k in pairs(expandedMap) do if label:lower():gsub('[^%w]','')==name then kind=k; break end end
			local body=building:FindFirstChild('BuildingBody')
			if kind and body then
				local forward=({N=Vector3.new(0,0,-1),S=Vector3.new(0,0,1),E=Vector3.new(1,0,0),W=Vector3.new(-1,0,0)})[building:GetAttribute('Front')] or Vector3.new(0,0,-1)
				local ok,err=pcall(interior,kind,building,body,forward); if not ok then warn('[Mogg 2.5] Expanded interior:',building.Name,err) end
			end
		end end
		print('[Mogg 2.5] Public walk-in shops:',#shops)
	end
	function Jobs.updateDoors()
		for _,shop in ipairs(shops) do local room=shop.room; if room then
			local open=false
			for _,player in ipairs(Players:GetPlayers()) do local pos=posOf(player); if pos then local q=room.cf:PointToObjectSpace(pos); if math.abs(q.X)<room.gap*.75 and math.abs(q.Z-room.d/2)<8 and math.abs(q.Y)<7 then open=true; break end end end
			if room.open~=open then
				if room.open~=nil then effect(open and 'DoorOpen' or 'DoorClose',room.entry,room.entry,1) end
				room.open=open; for _,v in ipairs(room.doors) do
				v.part.CanCollide=not open; v.part.CanQuery=not open
				v.part.CFrame=room.cf*CFrame.new(v.side*(room.gap/4+(open and room.gap/2 or 0)),3.9,room.d/2+.08)
			end end
		end end
	end
end
local function setupShops() Jobs.buildShops() end
-- Job service: immutable destination lists, one active contract per player,
-- server-observed checkpoints, same-car enforcement and exactly-once payouts.
do
	local function nearestSite(kind,pos)
		local best,dist
		for _,site in ipairs(shops) do if site.kind==kind then
				local d=(site.position-pos).Magnitude
				if not dist or d<dist then best,dist=site,d end
			end end
		return best,dist
	end
	local function selectSite(from,kinds,used,minDistance)
		local candidates={}
		for _,site in ipairs(shops) do
			local valid=not kinds or kinds[site.kind]
			if valid and not used[site] and (site.position-from).Magnitude>=(minDistance or 48) then candidates[#candidates+1]=site end
		end
		if #candidates==0 then return nil end
		return candidates[rng:NextInteger(1,#candidates)]
	end
	local function checkpoint(pos,name,mode,radius,hold)
		return {position=pos,name=name,mode=mode or 'foot',radius=radius or 10,hold=hold or 0}
	end
	local function street(x,z)
		local at=Vector3.new(x,0,z); local y=floorAt(at)
		return y and Vector3.new(x,y,z) or nil
	end
	-- Real landmark approaches, not random downtown coordinates.
	local landmarkSites={Tower={241,-122},Hotel={-334,-252},Marina={129,-252},Mall={-240,21},Clinic={-145,173},Gym={27,173},Bank={319,-176},Fight={-319,-75},Auto={-240,-19}}
	local function landmark(kind)
		local anchor=landmarkSites[kind]; if not anchor then return nil end
		local p=Vector3.new(anchor[1],0,anchor[2]); local best,d=nearestSite(kind,p)
		if best and d<24 then return best.position end
		for _,o in ipairs({{0,0},{3,0},{-3,0},{0,3},{0,-3},{6,0},{-6,0},{0,6},{0,-6},{9,0},{-9,0},{0,9},{0,-9},{12,0},{-12,0},{0,12},{0,-12},{6,6},{-6,-6},{12,6},{-12,-6}}) do
			local q=street(anchor[1]+o[1],anchor[2]+o[2]); if q and stationClear(q) then return q end
		end
	end
	local function driverCar(p,h)
		local car=carFor(h)
		if car and car:GetAttribute('VehicleMode')=='Player' then
			local seat=car:FindFirstChild('DriverSeat')
			if seat and seat.Occupant==h then return car end
		end
	end
	-- Mission poses use replicated C0 offsets, not just local Motor6D.Transform.
	-- Restore movement independently of pose cleanup (appearance can refresh mid-task).
	function Jobs.release(p,s)
		local f=s.sceneFreeze; if not f then return end; s.sceneFreeze=nil
		if f.car and f.car.Parent then f.car:SetAttribute('MoggMissionFreeze',nil); f.car:SetAttribute('MoggMissionStopPosition',nil) end
		if f.root and f.root.Parent then f.root.Anchored=f.anchored end
		if f.h and f.h.Parent then f.h.AutoRotate=f.auto end
	end
	function Jobs.clearPose(p,s)
		local cache=s.jobPoseCache
		if cache then
			-- No joint offsets are changed on the server. Clients evaluate replicated pose state.
			if cache.char and cache.char.Parent then
				cache.char:SetAttribute('MoggJobPose',nil); cache.char:SetAttribute('MoggPoseStart',nil); cache.char:SetAttribute('MoggPoseDuration',nil)
				local props=cache.char:FindFirstChild('MoggMissionProps'); if props then props:Destroy() end
			end
		end
		s.jobPoseCache=nil
	end
	function Jobs.leaveRoom(p,s,returnOutside)
		local room=s.raidRoom; if not room then return end
		Jobs.release(p,s); s.raidRoom=nil; room.active=nil
		local _,h,r=rig(p)
		-- A surviving caller still completes its radio call if the raider leaves.
		local j=s.job
		if returnOutside and r and j and not j.radioCalled and not s.raidPoliceAt then
			local earliest=nil
			for _,n in pairs(npcs) do if n.room==room and n.security and n.callAt and n.hp>0 then earliest=math.min(earliest or math.huge,n.callAt) end end
			if earliest then j.radioCalled=true; s.raidPoliceAt=math.max(clock(),earliest)+20; s.raidPoliceHeat=C.Jobs[j.id].heat; message(p,'Security is still calling - police response pending.') end
		end
		if Jobs.clearRoomNPCs then Jobs.clearRoomNPCs(p,room) end
		-- The shop remains open and the player stays at their real world position.
	end
	local function posePart(folder,anchor,name,size,offset,col,shape)
		if not anchor or not anchor:IsA('BasePart') then return end
		local item=Instance.new('Part'); item.Name=name; item.Size=size; item.Color=col
		item.Material=Enum.Material.SmoothPlastic; if shape then item.Shape=shape end
		item.CanCollide=false; item.CanQuery=false; item.CanTouch=false; item.Massless=true; item.CastShadow=false
		item.CFrame=anchor.CFrame*offset; item.Parent=folder
		local weld=Instance.new('WeldConstraint'); weld.Part0=anchor; weld.Part1=item; weld.Parent=item
	end
	local function buildMissionProps(char,kind)
		local folder=Instance.new('Folder'); folder.Name='MoggMissionProps'; folder.Parent=char
		local right=char:FindFirstChild('RightHand') or char:FindFirstChild('Right Arm')
		local left=char:FindFirstChild('LeftHand') or char:FindFirstChild('Left Arm')
		local torso=char:FindFirstChild('UpperTorso') or char:FindFirstChild('Torso')
		if kind=='liftL' or kind=='liftR' or kind=='workout' then
			for _,hand in ipairs({right or false,left or false}) do if hand then
					local off=CFrame.new(0,-hand.Size.Y*.35,-.10)
					posePart(folder,hand,'WeightHandle',Vector3.new(.78,.15,.15),off,Color3.fromRGB(182,185,194))
					for _,side in ipairs({-1,1}) do posePart(folder,hand,'WeightPlate',Vector3.new(.25,.55,.55),off*CFrame.new(side*.39,0,0),Color3.fromRGB(45,50,59),Enum.PartType.Cylinder) end
				end end
		elseif kind=='parcel' or kind=='cargo' or kind=='loot' then
			if torso then
				local off=CFrame.new(0,-.55,-torso.Size.Z*.5-.55)
				posePart(folder,torso,'Parcel',Vector3.new(1.45,.85,.85),off,kind=='loot' and Color3.fromRGB(205,166,63) or Color3.fromRGB(164,112,68))
				posePart(folder,torso,'Tape',Vector3.new(.18,.87,.87),off,Color3.fromRGB(224,207,147))
			end
		elseif kind=='photo' and right then
			posePart(folder,right,'Camera',Vector3.new(.48,.35,.30),CFrame.new(0,-right.Size.Y*.35,-.14),Color3.fromRGB(35,42,49))
		elseif kind=='wave' and right then
			posePart(folder,right,'PromoMic',Vector3.new(.16,.42,.16),CFrame.new(0,-right.Size.Y*.35,-.1),Color3.fromRGB(50,56,66))
		end
	end
	function Jobs.animate(p,s,now)
		local char,h,r=rig(p); local j=s.job; local kind=nil
		if char and h and not carFor(h) and not (j and j.paused) and (s.captureUntil or 0)<=now then
			if (s.jobPoseUntil or 0)>now then kind=s.jobPoseKind
			elseif j and j.poseActive then
				local cp=j.points[j.index]
				if cp then
					if cp.mode=='challenge' then kind=({'model','flex','hero'})[(j.round or 0)%3+1]
					elseif cp.mode=='lock' then kind='lock'
					elseif cp.mode=='loot' then kind='loot'
					elseif cp.activity=='strength' then kind='workout'
					elseif cp.activity=='pose' then kind='hero'
					elseif cp.activity=='photo' then kind=({'model','hero','flex'})[((j.activity and j.activity.progress or 0)%3)+1]
					elseif cp.activity=='parcel' then kind='parcel'
					elseif cp.activity=='cargo' then kind='cargo'
					elseif cp.activity=='pickup' then kind='loot'
					elseif cp.activity=='handoff' then kind='parcel'
					elseif cp.activity=='smash' then kind='smash'
					elseif cp.activity=='scan' or cp.activity=='memory' or cp.activity=='tune' then kind='lock' end
				end
			end
		end
		local cache=s.jobPoseCache
		if not kind then if cache then Jobs.clearPose(p,s) end; return end
		if not cache or cache.char~=char then
			Jobs.clearPose(p,s); cache={char=char}; s.jobPoseCache=cache
		end
		if cache.kind~=kind then
			cache.kind=kind; char:SetAttribute('MoggJobPose',kind)
			local propKind=(kind=='liftL' or kind=='liftR' or kind=='workout') and 'weights' or kind
			if cache.propKind~=propKind then
				cache.propKind=propKind; local props=char:FindFirstChild('MoggMissionProps'); if props then props:Destroy() end
				buildMissionProps(char,kind)
			end
		end
		local pulse=(s.jobPoseUntil or 0)>now
		local start=pulse and s.jobPoseStart or 0
		if cache.start~=start then
			cache.start=start; char:SetAttribute('MoggPoseStart',pulse and (W:GetServerTimeNow()+start-now) or 0)
			char:SetAttribute('MoggPoseDuration',pulse and (s.jobPoseUntil-start) or 0)
		end
	end
	local function posePulse(s,kind,now,duration)
		s.jobPoseKind=kind; s.jobPoseStart=now; s.jobPoseUntil=now+(duration or .78)
	end
	-- Each activity is server-generated, with revision tokens and a deadline.
	local activityNames={parcel='PARCEL SORT',cargo='CARGO LOAD',strength='WEIGHT SET',pose='LIVE DIRECTOR',photo='PHOTO FRAME',inspect='VALET DIAGNOSTIC',taxi='PASSENGER SERVICE',pickup='COLLECT LOOT',handoff='HANDOFF',scan='ARTIFACT SCANNER',smash='AURA DISPLAY',memory='EMBLEM MEMORY',tune='AURA SYNCHRONIZER'}
	local function packable(capacity,weights,index)
		if index>#weights then return true end
		local weight=weights[index]; local tried={}
		for i,space in ipairs(capacity) do
			if space>=weight and not tried[space] then
				tried[space]=true; capacity[i]-=weight
				local possible=packable(capacity,weights,index+1); capacity[i]+=weight
				if possible then return true end
			end
		end
		return false
	end
	local function activityRound(a,now)
		a.rev+=1; a.readyAt=now+.40; a.phase=rng:NextNumber(0,math.pi*2); a.target=rng:NextNumber(.23,.77)
		a.speed=rng:NextNumber(1.7,2.7); a.options={}
		a.correct=rng:NextInteger(1,3)
		if a.kind=='strength' then
			a.correct=a.progress%2+1; a.options={'LEFT LIFT','RIGHT LIFT',''}; a.prompt=a.correct==1 and 'LEFT ARM - lift in green!' or 'RIGHT ARM - lift in green!'
			a.speed=rng:NextNumber(2.0,2.6); a.target=.62
		elseif a.kind=='photo' then
			a.correct=1; a.options={'TAKE PHOTO','',''}; a.prompt='Frame the landmark: capture in green'
		elseif a.kind=='pose' then
			a.options={'FLEX','HERO','WAVE'}; a.prompt='DIRECTOR: '..a.options[a.correct]
		elseif a.kind=='parcel' then
			local codes={}; while #codes<3 do local code=tostring(rng:NextInteger(100,999)); if not table.find(codes,code) then codes[#codes+1]=code end end
			a.options=codes; a.prompt='MATCH DELIVERY LABEL: '..codes[a.correct]
		elseif a.kind=='cargo' then
			local weight=a.weights[a.progress+1]; local remaining={}
			for i=a.progress+2,#a.weights do remaining[#remaining+1]=tostring(a.weights[i]) end
			for i,v in ipairs(a.capacity) do a.options[i]=string.char(64+i)..': '..v..' KG FREE' end
			a.prompt='LOAD '..weight..' KG | Next: '..(#remaining>0 and table.concat(remaining,', ') or 'last parcel')
		elseif a.kind=='inspect' then
			a.options={'BRAKES','ENGINE','TIRES'}
			a.prompt=({'PARK TEST: stopping power LOW','MOTOR TEST: torque LOW','GRIP TEST: tread LOW'})[a.correct]
		elseif a.kind=='scan' then
			a.options={'DIAMOND','CIRCLE','TRIANGLE'}; a.prompt='RECOVER EMBLEM: '..a.options[a.correct]
		elseif a.kind=='smash' then
			a.options={'LEFT SEAL','CENTER SEAL','RIGHT SEAL'}; a.prompt='SMASH GLOWING '..a.options[a.correct]; a.target=.62; a.speed=3.0
		elseif a.kind=='memory' then
			a.options={'SUN','MOON','STAR'}; a.correct=a.sequence[a.progress+1]; a.prompt='REPEAT THE EMBLEM SEQUENCE'
		elseif a.kind=='tune' then
			a.options={'SYNC','',''}; a.correct=1; a.prompt='SYNCHRONIZE THE AURA WAVE'; a.speed=3.4
		elseif a.kind=='taxi' then a.correct=1; a.options={a.pickup and 'BOARD' or 'DROP OFF','',''}; a.prompt=a.pickup and 'Passenger ready - confirm boarding' or 'Passenger arrived - confirm drop-off'
		elseif a.kind=='pickup' then a.correct=1; a.options={'TAKE LOOT','',''}; a.prompt='Collect the unlocked aura artifact'
		else a.correct=1; a.options={'HAND OVER','',''}; a.prompt='Confirm the handoff' end
	end
	local function makeActivity(j,cp)
		local kind=cp.activity
		local goal=kind=='strength' and 5 or kind=='pose' and 3 or kind=='cargo' and 6 or kind=='parcel' and 2 or kind=='photo' and 2 or kind=='inspect' and 2 or kind=='memory' and 4 or kind=='smash' and 3 or kind=='scan' and 3 or kind=='tune' and 3 or 1
		local duration=kind=='strength' and 16 or kind=='photo' and 10 or kind=='pose' and 9 or kind=='cargo' and 19 or kind=='parcel' and 7 or kind=='inspect' and 7 or kind=='memory' and 10 or kind=='smash' and 10 or kind=='tune' and 10 or kind=='scan' and 8 or 5
		local t=W:GetServerTimeNow()
		local a={kind=kind,name=activityNames[kind],goal=goal,progress=0,misses=0,nonce=Http:GenerateGUID(false),rev=0,deadline=t+duration,pickup=j.index%2==1}
		if kind=='cargo' then
			a.capacity={}; a.weights={}
			for i=1,3 do
				local x=rng:NextInteger(2,7); local y=rng:NextInteger(2,7)
				a.capacity[i]=x+y; a.weights[#a.weights+1]=x; a.weights[#a.weights+1]=y
			end
			for i=#a.weights,2,-1 do local k=rng:NextInteger(1,i); a.weights[i],a.weights[k]=a.weights[k],a.weights[i] end
		end
		if kind=='memory' then a.sequence={}; for i=1,4 do a.sequence[i]=rng:NextInteger(1,3) end; a.revealUntil=t+2.6 end
		activityRound(a,t); if kind=='memory' then a.readyAt=a.revealUntil end; return a
	end
	local function activitySnapshot(a)
		if not a then return nil end
		-- Do not send the answer index. The displayed prompt is enough to play.
		return {kind=a.kind,name=a.name,goal=a.goal,progress=a.progress,misses=a.misses,nonce=a.nonce,rev=a.rev,deadline=a.deadline,
			prompt=a.prompt,options=a.options,readyAt=a.readyAt,phase=a.phase,target=a.target,speed=a.speed,capacity=a.capacity,weights=a.weights,sequence=a.kind=='memory' and W:GetServerTimeNow()<(a.revealUntil or 0) and a.sequence or nil,revealUntil=a.revealUntil,correctDisplay=(a.kind=='smash' or a.kind=='scan') and a.correct or nil}
	end
	function Jobs.activityInput(p,s,id,extra)
		local j=s.job; local a=j and j.activity; local now=W:GetServerTimeNow()
		if not a or j.paused or j.id~=id or type(extra)~='table' or extra.nonce~=a.nonce or extra.rev~=a.rev or not finite(extra.choice) or extra.choice%1~=0 or extra.choice<1 or extra.choice>3 or now<a.readyAt or now>=a.deadline then return end
		local cp=j.points[j.index]; local _,h,r=rig(p); if not r or not cp or not cp.activity or a.progress>=a.goal or (cp.roomOffset and not s.sceneFreeze) then return end
		local car=driverCar(p,h); local pos=car and car.PrimaryPart.Position or r.Position
		if flat(pos-cp.position).Magnitude>cp.radius or math.abs(pos.Y-cp.position.Y)>7 then return end
		if cp.mode=='carStop' then
			if not car or (j.car and j.car~=car) or math.abs(tonumber(car:GetAttribute('Speed')) or 999)>5 or (cp.requiresEscape and (s.wanted>0 or not j.escaped)) then return end
		elseif carFor(h) or (not s.sceneFreeze and (h.MoveDirection.Magnitude>.2 or flat(r.AssemblyLinearVelocity).Magnitude>5)) then return end
		local choice=extra.choice; if a.options[choice]=='' or not a.options[choice] then return end
		local hit=choice==a.correct
		if a.kind=='pose' and now>a.readyAt+1.65 then return end
		if a.kind=='cargo' then
			local weight=a.weights[a.progress+1]; local free=a.capacity[choice]
			hit=free>=weight
			if hit then
				local nextCap=table.clone(a.capacity); nextCap[choice]-=weight
				hit=packable(nextCap,a.weights,a.progress+2)
				if hit then a.capacity=nextCap end
			end
		end
		if a.kind=='strength' or a.kind=='photo' or a.kind=='smash' or a.kind=='tune' then
			local cursor=.5+.46*math.sin((now-a.readyAt)*a.speed+a.phase)
			hit=hit and math.abs(cursor-a.target)<=(a.kind=='strength' and .20 or a.kind=='smash' and .23 or a.kind=='tune' and .18 or .15)
		end
		if hit then
			a.progress+=1; j.activityHits=(j.activityHits or 0)+1
			local animation=a.kind=='photo' and ({'model','flex','hero'})[(a.progress-1)%3+1] or a.kind=='strength' and (choice==1 and 'liftL' or 'liftR') or a.kind=='pose' and ({'flex','hero','wave'})[choice] or a.kind=='photo' and 'photo' or a.kind=='cargo' and 'cargo' or a.kind=='pickup' and 'loot' or a.kind=='smash' and 'smash' or (a.kind=='scan' or a.kind=='memory' or a.kind=='tune') and 'lock' or 'parcel'
			if cp.mode~='carStop' then posePulse(s,animation,clock()) end
			effect(a.kind=='photo' and 'JobPhoto' or a.kind=='strength' and 'JobFitness' or a.kind=='pose' and 'JobPose' or 'JobCheckpoint',pos,pos,1,p.UserId)
			if a.progress>=a.goal then
				a.done=true; a.rev+=1; a.readyAt=now+.8
				if a.kind=='strength' then posePulse(s,'flex',clock(),1.45); a.readyAt=now+1.55; effect('JobPose',pos,pos,1,p.UserId)
				elseif a.kind=='pose' then posePulse(s,animation,clock(),1.15); a.readyAt=now+1.25 end
				message(p,a.name..' COMPLETE!'); send(p,s); return
			end
			activityRound(a,now); a.readyAt=now+.75
			if a.kind=='pose' then posePulse(s,animation,clock(),.9); a.readyAt=now+1.0 end
		else
			a.misses+=1; j.activityMisses=(j.activityMisses or 0)+1; a.rev+=1; a.readyAt=now+.65
			effect('JobMiss',pos,pos,1,p.UserId); message(p,'TRY AGAIN - watch the prompt!')
			if a.misses>=3 then if s.raidRoom then j.activity=nil; j.deadline-=5; message(p,'Console reset - five seconds lost.'); send(p,s) else Jobs.cancel(p,s,'Job failed: too many mistakes.') end; return end
		end
		send(p,s)
	end
	local function finish(p,s,j,now)
		if s.job~=j then return end
		-- Claim the contract before crediting; no client-supplied amounts or finish events.
		Jobs.release(p,s); Jobs.leaveRoom(p,s,true); s.job=nil; s.jobPoseUntil=0; Jobs.clearPose(p,s); s.jobCooldown=s.jobCooldown or {}; s.jobCooldown[j.id]=now+(C.Jobs[j.id].crime and 180 or j.id=='Race' and 45 or 40)
		local status,psl,appeal=C.Stats(s.d)
		local elapsed=now-j.started; local def=C.Jobs[j.id]; local reward=def.base; local extra=''
		if j.id=='Delivery' then reward=300+math.floor(j.distance*.28)+math.floor(math.max(0,200-elapsed)*.6)
		elseif j.id=='Taxi' then reward=400+math.floor(j.distance*.35)+math.floor(math.max(0,210-elapsed)*.8)
		elseif j.id=='Model' then
			local score=math.min(100,math.floor((j.hits or 0)*6+math.min(j.stat,psl)*.35)); local place=1
			for _,rival in ipairs(j.modelRivals or {}) do if rival>score then place=place+1 end end
			if (j.hits or 0)<7 or place==3 then message(p,'MODEL SHOOT FAILED: improve your timing and PSL.'); changed(p,s); return end
			reward=500+math.floor(15*score)+(place==1 and 500 or 0)
			extra=' / AUDITION RANK '..place..'/3'
		elseif j.id=='Fitness' then reward=350+math.floor(5*math.min(j.stat,appeal))
		elseif j.id=='Sponsor' then reward=700+23*math.min(j.stat,status)
		elseif j.id=='Race' then
			local time=math.max(1,now-(j.raceStarted or now)); local record=math.floor(time*100+.5)
			if not j.rivalTime or time>j.rivalTime then message(p,'RACE LOST: the rival finished first.'); changed(p,s); return end
			reward=850+math.floor(math.max(0,j.rivalTime-time)*36)
			if (s.d.raceBest or 0)==0 or record<s.d.raceBest then
				s.d.raceBest=record; reward=reward+200; extra=string.format(' / NEW RECORD %.2fs',record/100)
			else extra=string.format(' / %.2fs',record/100) end
			if j.rivalTime and time<j.rivalTime then reward=reward+200; extra=extra..' / RIVAL BEATEN'
			else extra=extra..' / RIVAL FINISHED FIRST' end
		elseif j.id=='Tour' or j.id=='Cargo' or j.id=='Courier' or j.id=='Promo' or j.id=='Strength' or j.id=='Patrol' or j.id=='Campaign' then reward=def.base+math.floor(j.distance*.45)+math.floor(math.max(0,160-elapsed)*.7)
		elseif def.crime then
			if not j.escaped then return end
			reward=def.base+math.floor((j.hits or 0)*150)+math.floor(math.min(1200,j.distance*.5))
			if j.id~='BankHeist' then
				local pool=j.id=='BreakIn' and {'Jaw_2','Cheeks_2','Eyes_2','Jaw_3','Cheeks_3'} or {'Eyes_4','Jaw_4','Cheeks_4','Frame_4','Style_4'}
				if def.lootSlots then pool={}; local t=def.heat>=40 and 4 or def.heat>=25 and 3 or 2; for _,slot in ipairs(def.lootSlots) do for tierNumber=math.max(2,t-1),t do pool[#pool+1]=slot..'_'..tierNumber end end end
				local missing={}; for _,itemId in ipairs(pool) do if not s.d.owned[itemId] then missing[#missing+1]=itemId end end
				if #missing>0 then local itemId=missing[rng:NextInteger(1,#missing)]; s.d.owned[itemId]=true; extra=' / LOOT: '..C.Items[itemId].name end
			end
		end
		if def.crime then s.bounty=nil
		elseif j.id=='Taxi' then reward+=math.floor((j.comfort or 100)*2); extra=' / COMFORT '..math.floor(j.comfort or 100)..'%'
		elseif (j.activityHits or 0)>0 then reward+=math.max(0,math.min(250,(j.activityHits or 0)*16-(j.activityMisses or 0)*22)); extra=' / SKILL BONUS' end
		reward=math.clamp(math.floor(reward),def.base,def.max); addCash(s,reward)
		local xp=def.crime and (100+math.floor((def.heat or 20)*4)) or (j.id=='Race' and 150 or math.clamp(80+math.floor(reward/25),100,170))
		Jobs.progressEvent(p,s,def.crime and 'raids' or 'jobs',xp)
		message(p,def.name..' COMPLETE! +$'..reward..' / +'..xp..' XP'..extra); changed(p,s)
	end
	function Jobs.cancel(p,s,reason)
		if not s.job then return end
		local id=s.job.id; Jobs.release(p,s); Jobs.leaveRoom(p,s,true); s.job=nil; s.jobPoseUntil=0; Jobs.clearPose(p,s); s.jobCooldown=s.jobCooldown or {}; s.jobCooldown[id]=clock()+(C.Jobs[id].crime and 90 or 15)
		message(p,reason or 'JOB CANCELLED'); send(p,s)
	end
	function Jobs.snapshot(s,now)
		local j=s.job; if not j then return nil end
		local cp=j.points[j.index]; if not cp then return nil end
		return {id=j.id,name=C.Jobs[j.id].name,objective=cp.mode=='guard' and ('SECURITY '..math.min(j.guardKills or 0,cp.kills)..'/'..cp.kills) or cp.name,position=cp.position,mode=cp.mode,
			index=j.index,total=#j.points,travelRemaining=not j.arrived and j.travelDeadline and cp.mode~='race' and cp.mode~='guard' and cp.mode~='escape' and not cp.requiresEscape and math.max(0,math.ceil(j.travelDeadline-now)) or nil,radius=cp.radius,sprint=cp.sprint==true,requiresEscape=cp.requiresEscape==true,remaining=math.max(0,math.ceil(j.deadline-now)),
			hold=cp.hold,holdProgress=math.min(cp.hold,j.holdProgress or 0),raceTime=j.raceStarted and now-j.raceStarted or nil,
			rivalTime=j.rivalTime,course=j.id=='Race' and j.course or nil,
			timing=j.timingAt and math.max(0,j.timingAt-now) or nil,window=cp.mode=='challenge' and (j.timingWindow or .48) or nil,
			circuit=not j.paused and j.lock or nil,pose=j.poseActive==true,activity=not j.paused and activitySnapshot(j.activity) or nil,paused=j.paused==true,frozen=s.sceneFreeze~=nil,interior=s.raidRoom~=nil,securityCall=j.callRemaining,policeETA=s.raidPoliceAt and math.max(0,s.raidPoliceAt-now) or nil,securityAlive=j.securityAlive,securityTotal=j.securityTotal,radioSent=j.radioCalled==true,activityKind=cp.activity,comfort=j.id=='Taxi' and math.floor(j.comfort or 100) or nil,comfortAlert=(j.comfortAlertUntil or 0)>now and j.comfortAlert or nil,
			round=j.round or 0,rounds=cp.rounds,hits=j.hits or 0,escaped=j.escaped==true,alarmed=j.alarmed==true,
			timingServer=j.timingAt and W:GetServerTimeNow()+j.timingAt-now or nil}
	end
	-- Travel budgets account for detours, traffic and ordinary starter speed.
	-- Only sport and explicitly time-sensitive deliveries keep tight timings.
	function Jobs.travelBudget(id,cp,from)
		local d=flat(cp.position-from).Magnitude
		if cp.mode=='run' then return math.max(12,math.ceil(d/12)+13) end
		if id=='Race' and cp.mode=='race' then return math.max(45,math.ceil(d/15)+35) end
		if cp.mode=='guard' then return 75 end
		if cp.mode=='escape' or cp.requiresEscape then return math.max(85,math.ceil(d/8)+45) end
		if cp.roomOffset and cp.mode~='leave' then return math.max(40,math.ceil(d/8)+28) end
		local speed,margin,factor
		if cp.mode=='carStop' then
			speed=18; margin=30; factor=1.5
			if id=='Taxi' or id=='Delivery' or id=='Courier' then speed=23; margin=22; factor=1.4 end
		elseif id=='Delivery' or id=='Courier' then speed=12; margin=20; factor=1.35
		else speed=11; margin=35; factor=1.5 end
		return math.max(margin+8,math.ceil(d*factor/speed)+margin)
	end
	function Jobs.start(p,s,id)
		local def=C.Jobs[id]; if not def then return end
		local required=C.Progress.JobLevel(id)
		if C.Progress.Level(s.d.progress.xp)<required then message(p,'Unlock this contract at LEVEL '..required); return end
		if s.job then message(p,'Finish or cancel your active job first.'); return end
		if def.crime and (s.raidPoliceAt or Bounty.active(s,clock()) or s.wanted>0 or wantedFromAura(s.aura)>0) then message(p,'Lose the police before starting this contract.'); return end
		local _,h,r=rig(p); if not r or (s.captureUntil or 0)>clock() then return end
		local vehicle=carFor(h)
		if vehicle and def.crime then message(p,'Exit the vehicle before entering a raid.'); return end
		if vehicle and (id=='Fitness' or id=='Strength') then message(p,'Exit your car before starting the fitness circuit.'); return end
		local driver=driverCar(p,h); local startPosition=driver and driver.PrimaryPart.Position or r.Position
		local origin,near=nil,math.huge
		for _,site in ipairs(shops) do if site.kind==def.site then local dist=shopDistance(site,startPosition,vehicle); if dist<near then origin,near=site,dist end end end
		if not origin or near>(vehicle and 18 or 12) then message(p,'Start at '..C.ShopNames[def.site]..' [J].'); return end
		local now=clock(); local ready=s.jobCooldown and s.jobCooldown[id] or 0
		if now<ready then message(p,'Next job available in '..math.ceil(ready-now)..'s.'); return end
		local status,psl,appeal=C.Stats(s.d)
		if id=='Sponsor' and status<25 then message(p,'Sponsor contracts require 25 Status.'); return end
		local points={}; local used={[origin]=true}; local distance=0; local last=origin.position
		local function addSite(kinds,name,mode,hold,minDistance)
			local site=selectSite(last,kinds,used,minDistance); if not site then return false end
			used[site]=true; distance=distance+(site.position-last).Magnitude; last=site.position
			points[#points+1]=checkpoint(site.position,name..' - '..C.ShopNames[site.kind],mode,10,hold); return true
		end
		local function addLandmark(kind,name,mode,hold,rounds)
			local at=landmark(kind); if not at then return false end
			distance=distance+(at-last).Magnitude; last=at
			local cp=checkpoint(at,name..' - '..C.ShopNames[kind],mode,9,hold); cp.rounds=rounds; points[#points+1]=cp; return true
		end
		local function returnOrigin(name,mode,hold)
			distance=distance+(last-origin.position).Magnitude; last=origin.position; points[#points+1]=checkpoint(last,name,mode,10,hold)
		end
		local function shuffled(list)
			for i=#list,2,-1 do local k=rng:NextInteger(1,i); list[i],list[k]=list[k],list[i] end
			return list
		end
		local limit=300; local stat=0; local modelRivals; local coursePositions
		if id=='Delivery' then
			for i=1,rng:NextInteger(2,4) do if not addSite(nil,'Deliver package '..i,'foot',2,75) then return message(p,'No delivery route available yet.') end end; returnOrigin('Return to dispatch','foot',1); limit=360
		elseif id=='Taxi' then
			local road={}; for _,xy in ipairs({{-122,-10},{-42,10},{42,-10},{125,10},{-190,-70},{190,-70},{-190,110},{190,110}}) do
				if math.abs(xy[1])<150 or city then local q=street(xy[1],xy[2]); if q then road[#road+1]=q end end
			end
			local picks={}; for _,q in ipairs(road) do if (q-origin.position).Magnitude>35 then picks[#picks+1]=q end end
			if #picks==0 then return message(p,'No taxi pickup available yet.') end
			local pickup=picks[rng:NextInteger(1,#picks)]; local destinations={}
			for _,q in ipairs(road) do if (q-pickup).Magnitude>=120 then destinations[#destinations+1]=q end end
			if #destinations==0 then return message(p,'No taxi destination available yet.') end
			local destination=destinations[rng:NextInteger(1,#destinations)]
			local pickup2,drop2
			for _,q in ipairs(road) do if q~=pickup and q~=destination and (q-destination).Magnitude>=85 then pickup2=q; break end end
			if pickup2 then for _,q in ipairs(road) do if q~=pickup and q~=destination and q~=pickup2 and (q-pickup2).Magnitude>=120 then drop2=q; break end end end
			if not drop2 then return message(p,'Taxi route unavailable.') end
			distance=(destination-pickup).Magnitude+(pickup2-destination).Magnitude+(drop2-pickup2).Magnitude
			points={checkpoint(pickup,'Pick up passenger 1','carStop',10,3),checkpoint(destination,'Drop off passenger 1','carStop',10,3),checkpoint(pickup2,'Pick up passenger 2','carStop',10,3),checkpoint(drop2,'Drop off passenger 2','carStop',10,3)}; limit=360
		elseif id=='Model' then
			stat=psl; modelRivals={rng:NextInteger(52,66),rng:NextInteger(70,84)}; limit=600
			for _,kind in ipairs(shuffled({'Tower','Hotel','Mall','Marina'})) do if not addLandmark(kind,'Photo shoot','challenge',1,3) then return message(p,'Photo shoot location not ready.') end end
			returnOrigin('Return to the agency','foot',1)
		elseif id=='Fitness' then
			stat=appeal; limit=420
			for i=1,rng:NextInteger(3,5) do if not addSite(nil,'Run checkpoint '..i,'run',0,85) then return message(p,'No fitness route available yet.') end end; returnOrigin('Return to gym','run',0)
		elseif id=='Sponsor' then
			stat=status; limit=540
			for _,kind in ipairs(shuffled({'Tower','Gym','Hotel'})) do if not addLandmark(kind,'Film campaign','pose',9) then return message(p,'Campaign location not ready.') end end; returnOrigin('Return to sponsor','foot',1)
		elseif id=='Race' then
			if not city then return message(p,'The city race route is still loading.') end
			-- Fixed route on existing roads: start at MainRoad, use the two avenues and coastal boulevard.
			-- Two full laps via the coastal boulevard and southern city loop.
			local lap={{-300,100},{-300,185},{-300,258},{-280,278},{-190,278},{0,278},{190,278},{280,278},{300,258},{300,185},{300,100},{300,0},{300,-110},{300,-225},{190,-225},{0,-225},{-190,-225},{-300,-225},{-300,-110},{-300,0}}
			local course={{-300,0}}
			if rng:NextInteger(1,2)==1 then
				for _=1,2 do for _,xy in ipairs(lap) do course[#course+1]=xy end end
			else
				for _=1,2 do for i=#lap-1,1,-1 do course[#course+1]=lap[i] end; course[#course+1]=lap[#lap] end
			end
			for i,xy in ipairs(course) do
				local at=street(xy[1],xy[2]); if not at then return message(p,'Race route is not ready.') end
				if i>1 then distance=distance+(at-points[i-1].position).Magnitude end
				points[i]=checkpoint(at,i==1 and 'Drive to start line' or i==#course and 'Finish line' or 'Race checkpoint '..(i-1),'race',11,0)
			end
			coursePositions={}; for _,cp in ipairs(points) do coursePositions[#coursePositions+1]=cp.position end
			limit=180
		elseif id=='Tour' then
			limit=540; for _,kind in ipairs(shuffled({'Tower','Mall','Gym','Marina'})) do if not addLandmark(kind,'Check in','foot',3) then return message(p,'Landmark not ready.') end end; returnOrigin('Return to hotel','foot',2)
		elseif id=='Cargo' then
			limit=480; for _,kind in ipairs(shuffled({'Hotel','Mall','Auto'})) do if not addLandmark(kind,'Deliver cargo','foot',4) then return message(p,'Cargo route unavailable.') end end; returnOrigin('Return to marina','foot',2)
		elseif id=='Courier' or id=='Promo' or id=='Strength' or id=='Campaign' then
			limit=id=='Courier' and 300 or 440
			for i=1,3 do
				if not addSite(nil,id=='Courier' and 'Deliver VIP gift' or id=='Strength' and 'Strength demo' or 'Promotional pose',id=='Courier' and 'foot' or 'pose',id=='Courier' and 2 or rng:NextInteger(3,6),70) then return message(p,'Contract route unavailable.') end
			end
			returnOrigin('Return to dispatch','foot',1)
		elseif id=='Patrol' then
			limit=300
			local candidates=shuffled({{-122,-10},{-42,10},{42,-10},{125,10},{-190,-70},{190,-70},{-190,110},{190,110}})
			for _,xy in ipairs(candidates) do
				local q=street(xy[1],xy[2])
				if q and (q-last).Magnitude>55 then distance=distance+(q-last).Magnitude; last=q; points[#points+1]=checkpoint(q,'Stop for valet inspection','carStop',12,3) end
				if #points==3 then break end
			end
			if #points<3 then return message(p,'Inspection route unavailable.') end
		elseif def.crime then
			limit=145
			local kind=def.site~='Fight' and def.site or id=='BreakIn' and 'Clinic' or id=='BankHeist' and 'Bank' or id=='AuraRush' and 'Gym' or id=='TowerHeist' and 'Tower' or 'Fight'
			local raid=def.raid or 'circuit'
			local target=origin; if kind~=origin.kind then target=nearestSite(kind,origin.position) end
			if not target or not target.room then return message(p,'Raid location unavailable.') end
			if target.room.active then return message(p,'Another raid is already active here.') end
			if now<(target.room.restockAt or 0) then return message(p,'Security shift change - wait '..math.ceil(target.room.restockAt-now)..'s.') end
			local at=target.position
			distance+=(at-last).Magnitude; last=at
			local entrance=checkpoint(target.room.entry,'Enter '..C.ShopNames[kind],'enter',math.max(7,target.room.d*.30),0); entrance.raidKind=kind; entrance.siteRoom=target.room; points[#points+1]=entrance
			local function taskAt(offset,activity,name,mode)
				local cp=checkpoint(at,name,mode or 'foot',7,0); cp.activity=activity; cp.roomOffset=offset; points[#points+1]=cp; return cp
			end
			if raid=='circuit' then
				local cp=taskAt(Vector3.new(0,0,-12),nil,'Connect prototype circuit','lock'); cp.rounds=2
				taskAt(Vector3.new(10,0,-8),'pickup','Extract prototype')
			elseif raid=='arena' then
				local cp=taskAt(Vector3.new(0,0,0),nil,'Defeat arena security','guard'); cp.kills=Jobs.guardProfile(kind)
				taskAt(Vector3.new(0,0,-12),'pickup','Recover arena trophy')
			elseif raid=='smash' then
				taskAt(Vector3.new(-10,0,-9),'smash','Break the glowing display seals')
				if kind=='Mall' then taskAt(Vector3.new(10,0,-9),'smash','Clear second display') end
			elseif raid=='memory' then taskAt(Vector3.new(0,0,-12),'memory','Recover the emblem archive')
			elseif raid=='scan' then
				taskAt(Vector3.new(0,0,-12),'scan','Locate the matching artifact')
				if kind=='Marina' then taskAt(Vector3.new(10,0,-8),'cargo','Load recovered cargo') end
			else taskAt(Vector3.new(0,0,-12),'tune','Synchronize the fictional aura device')
				if kind=='Auto' then taskAt(Vector3.new(10,0,-8),'cargo','Pack the recovered chip') end
			end
			points[#points].loot=true
			local leave=taskAt(Vector3.new(0,0,15),nil,'Leave through the entrance','leave'); leave.radius=5
			local handoff=selectSite(at,{Fight=true,Pawn=true,Marina=true,Hotel=true},used,65) or selectSite(at,nil,used,50)
			if not handoff then return message(p,'No handoff location available.') end
			distance+=(handoff.position-at).Magnitude; last=handoff.position
			local exit=checkpoint(last,'Deliver recovered loot','escape',10,0); exit.activity='handoff'
			if kind=='Auto' then
				local best,d=nil,math.huge
				for _,xy in ipairs({{-122,-10},{-42,10},{42,-10},{125,10},{-190,-70},{190,-70},{-190,110},{190,110},{-300,0},{300,0},{-300,-225},{300,-225},{0,-225}}) do local q=street(xy[1],xy[2]); if q then local delta=(q-exit.position).Magnitude; if delta<d then best,d=q,delta end end end
				if best then exit.position=best end; exit.mode='carStop'; exit.radius=15; exit.requiresEscape=true; exit.name='Bring recovered mod chip in a vehicle'
			end
			points[#points+1]=exit
		end
		if #points==0 then return end
		if id=='Fitness' then
			-- Choose real sidewalk samples rather than placing sprint gates in buildings.
			local expanded={}; local previous=origin.position
			for index,cp in ipairs(points) do
				if index<#points then
					local candidates={}
					for _,route in ipairs(routes) do
						local q=route.mid; local d=(q-cp.position).Magnitude
						if d>=15 and d<=36 and (q-previous).Magnitude>14 and math.abs(q.Y-cp.position.Y)<2.5 then candidates[#candidates+1]=q end
					end
					for attempt=1,math.min(8,#candidates) do
						local q=table.remove(candidates,rng:NextInteger(1,#candidates)); local offset=Vector3.new(0,2.4,0)
						if lineClear(q+offset,cp.position+offset,{actors,lootRoot,stations}) then
							local gate=checkpoint(q,'Sprint gate - keep moving','run',5,0); gate.sprint=true; expanded[#expanded+1]=gate
							distance+=math.max(0,(q-previous).Magnitude+(cp.position-q).Magnitude-(cp.position-previous).Magnitude); previous=q; break
						end
					end
				end
				expanded[#expanded+1]=cp; previous=cp.position
			end
			points=expanded
		end
		-- Replace passive waits with active destination tasks. Race and circuit rules stay intact.
		for index,cp in ipairs(points) do
			local final=index==#points
			if cp.mode=='loot' then cp.activity='pickup'; cp.hold=0
			elseif id=='Taxi' then cp.activity='taxi'; cp.hold=0
			elseif id=='Patrol' then cp.activity='inspect'; cp.hold=0
			elseif id=='Fitness' and final then cp.activity='strength'; cp.mode='foot'; cp.hold=0; cp.name='Final gym weight set'
			elseif not def.crime and id~='Race' and cp.mode~='challenge' and cp.mode~='run' then
				if final then cp.activity='handoff'
				elseif id=='Delivery' or id=='Courier' then cp.activity='parcel'
				elseif id=='Cargo' then cp.activity='cargo'
				elseif id=='Strength' then cp.activity='strength'
				elseif id=='Sponsor' or id=='Promo' or id=='Campaign' then cp.activity='pose'
				elseif id=='Tour' then cp.activity='photo' end
				if cp.activity then cp.hold=0; cp.mode='foot' end
			end
		end
		-- Delivery contracts started in a vehicle use nearby road stops, not sidewalk teleports.
		if driver and (id=='Delivery' or id=='Courier' or id=='Cargo') then
			local roadSamples={{-122,-10},{-42,10},{42,-10},{125,10},{-190,-70},{190,-70},{-190,110},{190,110},{-300,0},{300,0},{-300,-225},{300,-225},{0,-225},{0,278}}
			local previous=startPosition; local totalDistance=0
			for _,cp in ipairs(points) do
				local best,d=nil,math.huge
				for _,xy in ipairs(roadSamples) do local q=street(xy[1],xy[2]); if q then local delta=(q-cp.position).Magnitude; if delta<d then best,d=q,delta end end end
				if best then cp.position=best; cp.mode='carStop'; cp.radius=14; cp.name=cp.name..' / CURBSIDE' end
				totalDistance+=(cp.position-previous).Magnitude; previous=cp.position
			end
			distance=totalDistance
		end
		-- Give the entire mission at least the sum of its travel windows and
		-- separate activity allowances, so the global timer cannot cut a leg short.
		if id~='Race' then
			local total=0; local previous=startPosition
			for _,cp in ipairs(points) do
				local allowance=cp.mode=='guard' and 60 or cp.mode=='lock' and 100 or cp.activity and 45 or cp.mode=='challenge' and 35 or cp.hold+8
				total+=Jobs.travelBudget(id,cp,previous)+allowance
				previous=cp.position
			end
			limit=math.max(def.crime and 220 or 120, total+25)
		else limit=math.max(limit,Jobs.travelBudget(id,points[1],startPosition)+30) end
		s.job={id=id,points=points,index=1,started=now,deadline=now+limit,stat=stat,distance=distance,
			lastPos=startPosition,lastSample=now,stageAt=now,holdProgress=0,modelRivals=modelRivals,course=coursePositions,hits=0,round=0,comfort=100,guardKills=0,travelDeadline=now+Jobs.travelBudget(id,points[1],startPosition)}
		message(p,def.name..' STARTED - follow the gold marker.'); send(p,s)
	end
	function Jobs.timing(p,s,id)
		local j=s.job; if not j or j.paused or id~=j.id or not j.timingAt then return end
		local cp=j.points[j.index]; local _,h,r=rig(p); local now=clock()
		if not cp or cp.mode~='challenge' or not r or carFor(h) or flat(r.Position-cp.position).Magnitude>cp.radius or math.abs(r.Position.Y-cp.position.Y)>7 or (not s.sceneFreeze and h.MoveDirection.Magnitude>.15) then return end
		-- A round is consumed by the first attempt, even if early. No repeated key spam.
		local window=j.timingWindow or .48
		local hit=now>=j.timingAt and now<=j.timingAt+window
		j.round=(j.round or 0)+1; j.timingAt=nil; j.nextTiming=now+1.5; if hit then posePulse(s,({'model','hero','flex'})[(j.round-1)%3+1],now,1.05) end
		if hit then j.hits=(j.hits or 0)+1; j.stageHits=(j.stageHits or 0)+1; effect('JobPhoto',r.Position,r.Position,1,p.UserId) else effect('JobMiss',r.Position,r.Position,1,p.UserId) end
		message(p,hit and 'PERFECT TIMING!' or 'MISSED TIMING'); send(p,s)
	end
	-- Construct a guaranteed route, fill empty cells with decoys, then scramble.
	local function makeCircuit(j)
		local round=j.round or 0
		local size=j.id=='BreakIn' and 4 or j.id=='TowerHeist' and (round==0 and 5 or 6) or j.id=='BankHeist' and (round<2 and 5 or 6) or (round==0 and 4 or 5)
		local masks=table.create(size*size,0)
		local function add(row,col,direction)
			local i=(row-1)*size+col; masks[i]=bit32.bor(masks[i],direction)
		end
		local startRow=rng:NextInteger(1,size)
		local row=startRow; local turned=false
		add(row,1,8)
		for col=1,size do
			local goal=rng:NextInteger(1,size)
			if col==size and not turned then goal=row%size+1 end
			if goal~=row then turned=true end
			while row~=goal do
				if goal<row then add(row,col,1); row-=1; add(row,col,4)
				else add(row,col,4); row+=1; add(row,col,1) end
			end
			add(row,col,2)
			if col<size then add(row,col+1,8) end
		end
		local decoys={3,5,6,9,10,12}
		for i=1,#masks do
			if masks[i]==0 then masks[i]=decoys[rng:NextInteger(1,#decoys)] end
			for _=1,rng:NextInteger(0,3) do masks[i]=C.Circuit.rotate(masks[i]) end
		end
		local now=W:GetServerTimeNow()
		local board={size=size,masks=masks,startRow=startRow,exitRow=row,epoch=now+1.5,
			period=math.max(.65,1.35-round*.12-(j.id=='TowerHeist' and .24 or 0)),
			phase=rng:NextInteger(0,size-1),direction=rng:NextInteger(0,1)==0 and -1 or 1,
			deadline=now+(size==4 and 27 or size==5 and 36 or 44),nonce=Http:GenerateGUID(false),rev=0}
		local _,solved=C.Circuit.trace(board)
		if solved then
			local i=(startRow-1)*size+1
			repeat masks[i]=C.Circuit.rotate(masks[i]) until bit32.band(masks[i],8)==0
		end
		-- Every real route tile retains its original shape, so the scrambled
		-- board can always be solved using rotations alone.
		return board
	end
	function Jobs.lockInput(p,s,id,extra)
		local j=s.job; local lock=j and j.lock; local now=W:GetServerTimeNow()
		if not lock or j.paused or j.id~=id or type(extra)~='table' or extra.nonce~=lock.nonce or extra.rev~=lock.rev or not finite(extra.tile) or extra.tile%1~=0 or extra.tile<1 or extra.tile>lock.size*lock.size then return end
		local cp=j.points[j.index]; local _,h,r=rig(p)
		if not cp or cp.mode~='lock' or not r or carFor(h) or (cp.roomOffset and not s.sceneFreeze) or flat(r.Position-cp.position).Magnitude>cp.radius or math.abs(r.Position.Y-cp.position.Y)>7 or now>=lock.deadline then return end
		local column=(extra.tile-1)%lock.size+1
		if C.Circuit.scanner(lock,now)==column then send(p,s); return end
		lock.masks[extra.tile]=C.Circuit.rotate(lock.masks[extra.tile]); lock.rev+=1
		local _,solved=C.Circuit.trace(lock)
		if solved then
			j.lock=nil; j.round+=1; j.hits+=1; j.stageHits=(j.stageHits or 0)+1; j.nextLock=clock()+1.25
			effect('JobLock',r.Position,r.Position,1,p.UserId); message(p,'ENERGY CIRCUIT CONNECTED!')
		end
		send(p,s)
	end
	local function faceAt(cp)
		if cp.roomFace then return cp.roomFace end
		local closest,dist=nil,30
		for kind,xy in pairs(landmarkSites) do local d=(flat(cp.position)-Vector3.new(xy[1],0,xy[2])).Magnitude; if d<dist then closest,dist=kind,d end end
		if closest=='Tower' or closest=='Hotel' or closest=='Marina' or closest=='Clinic' or closest=='Gym' then return Vector3.new(0,0,1) end
		if closest=='Mall' then return Vector3.new(0,0,-1) end
		if math.abs(cp.position.Z)<65 then return Vector3.new(0,0,cp.position.Z>0 and -1 or 1) end
		return Vector3.new(cp.position.X>0 and -1 or 1,0,0)
	end
	local function stageScene(p,s,j,cp,r,h,now,car)
		if s.sceneFreeze then return end
		if cp.mode=='run' or cp.mode=='race' or cp.mode=='enter' or cp.mode=='leave' or cp.mode=='guard' then return end
		if not cp.activity and cp.mode~='challenge' and cp.mode~='lock' and cp.hold<=0 then return end
		if car then
			car:SetAttribute('MoggMissionStopPosition',cp.position); car:SetAttribute('MoggMissionFreeze',true); s.sceneFreeze={car=car}; j.sceneIndex=j.index; return
		end
		local face=faceAt(cp); local height=math.max(3,h.HipHeight+r.Size.Y/2)
		if not cp.fixed then
			if cp.roomOffset then cp.fixed=cp.position end
			for _,off in ipairs({face*3,face*5,Vector3.new(-face.Z,0,face.X)*3,Vector3.zero}) do
				local q=cp.position+off; local y=cp.roomOffset and cp.position.Y or floorAt(q)
				if not cp.fixed and y and (cp.roomOffset or stationClear(Vector3.new(q.X,y,q.Z))) then cp.fixed=Vector3.new(q.X,y,q.Z); break end
			end
			cp.fixed=cp.fixed or cp.position
		end
		local at=cp.fixed+Vector3.new(0,height,0)
		if (at-r.Position).Magnitude<=cp.radius+9 and (not cp.roomOffset or lineClear(r.Position,at,excludes(p,nil))) then
			s.sceneFreeze={root=r,h=h,anchored=r.Anchored,auto=h.AutoRotate}
			r.CFrame=CFrame.lookAt(at,at+face); r.AssemblyLinearVelocity=Vector3.zero; r.AssemblyAngularVelocity=Vector3.zero; r.Anchored=true; h.AutoRotate=false
			j.lastPos=at; j.lastSample=now; j.sceneIndex=j.index
		end
	end
	function Jobs.openRoom(p,s,j,cp,r,h,now)
		local room=cp.siteRoom
		if not room or room.active then Jobs.cancel(p,s,'This shop is occupied by another raid.'); return false end
		room.active=p; s.raidRoom=room
		local function world(offset)
			return room.cf:PointToWorldSpace(Vector3.new(offset.X*math.min(1,room.w/44),0,offset.Z<0 and math.max(-room.d/2+6,offset.Z*room.d/42) or offset.Z*room.d/42))
		end
		for _,point in ipairs(j.points) do if point.roomOffset then
			point.position=point.mode=='leave' and room.outside or world(point.roomOffset)
			if point.mode~='leave' then point.radius=math.min(point.radius,5) end
			point.roomFace=room.face
		end end
		j.lastPos=r.Position; j.lastSample=now; j.securityAlive=0; s.spawnProtect=0
		Jobs.spawnRoomGuards(p,s,j,room)
		message(p,'RAID ACTIVE - reach the restricted displays. Security is patrolling.')
		return true
	end
	function Jobs.pause(p,s)
		local j=s.job; if not j or not s.raidRoom or not s.sceneFreeze then return end
		Jobs.release(p,s); j.paused=true; j.poseActive=false; s.jobPoseUntil=0; Jobs.clearPose(p,s); send(p,s)
	end
	function Jobs.resume(p,s)
		local j=s.job; if not j or not j.paused or not s.raidRoom then return end
		local _,h,r=rig(p); local cp=j.points[j.index]
		if not r or not cp or (flat(r.Position-cp.position)).Magnitude>cp.radius+1 or math.abs(r.Position.Y-cp.position.Y)>7 then message(p,'Return to the mission marker to resume.'); return end
		j.paused=false; send(p,s)
	end
	function Jobs.step(p,s,now)
		local j=s.job; if not j then return end
		local _,h,r=rig(p); if not r or (s.captureUntil or 0)>now then Jobs.cancel(p,s,'Job failed: character unavailable.'); return end
		if now>j.deadline then Jobs.cancel(p,s,'Job failed: time expired.'); return end
		local car=driverCar(p,h); local pos=car and car.PrimaryPart.Position or r.Position
		if s.sceneFreeze and s.sceneFreeze.car and s.sceneFreeze.car~=car then Jobs.cancel(p,s,'Job failed: vehicle left during task.'); return end
		local dt=math.max(.01,now-j.lastSample); local moved=(pos-j.lastPos).Magnitude
		-- Large discontinuities invalidate jobs rather than letting teleporting finish a route.
		-- Entering/leaving a normal car shifts the observed position a few studs.
		if moved>30+dt*110 then Jobs.cancel(p,s,'Job failed: invalid movement.'); return end
		j.lastPos=pos; j.lastSample=now
		if j.id=='Taxi' and car and j.index%2==0 and not s.sceneFreeze then
			local speed=math.abs(tonumber(car:GetAttribute('MoggDriveSpeed')) or tonumber(car:GetAttribute('Speed')) or 0)
			local impact=car:GetAttribute('MoggHardImpact') or 0
			if not j.comfortSample or j.comfortCar~=car then
				j.comfortCar=car; j.comfortSample=now; j.comfortSpeed=speed; j.comfortImpact=impact; j.comfortFast=0; j.comfortRough=0; j.comfortCalm=now
			elseif now-j.comfortSample>=.5 then
				local elapsed=math.min(1.5,now-j.comfortSample)
				local acceleration=math.abs(speed-j.comfortSpeed)/math.max(.5,now-j.comfortSample)
				j.comfortSample=now; j.comfortSpeed=speed
				j.comfortFast=speed>62 and (j.comfortFast or 0)+elapsed or 0
				j.comfortRough=acceleration>36 and math.max(speed,j.comfortPrevious or speed)>12 and (j.comfortRough or 0)+elapsed or 0
				local penalty,reason=0,nil
				if impact~=j.comfortImpact then penalty=7; reason='COLLISION'
				elseif j.comfortFast>=2 then penalty=1.5*elapsed; reason='EXCESSIVE SPEED'
				elseif j.comfortRough>=1 then penalty=2*elapsed; reason='HARSH DRIVING' end
				j.comfortImpact=impact; j.comfortPrevious=speed
				if penalty>0 then
					j.comfort=math.max(0,(j.comfort or 100)-penalty); j.comfortAlert=reason; j.comfortAlertUntil=now+1.8; j.comfortCalm=now
				elseif now-(j.comfortCalm or now)>=3 then
					j.comfort=math.min(100,(j.comfort or 100)+1.2*elapsed)
				end
			end
		else j.comfortSample=nil; j.comfortCar=nil; j.comfortPrevious=nil end
		if (j.id=='Fitness' or j.id=='Strength') and carFor(h) then Jobs.cancel(p,s,'Fitness circuit must be completed on foot.'); return end
		if j.car and (not j.car.Parent or (tonumber(j.car:GetAttribute('MoggVehicleHealth')) or 1)<=0) then Jobs.cancel(p,s,'Job failed: vehicle destroyed.'); return end
		if j.car and car~=j.car then
			j.leftAt=j.leftAt or now; j.holdProgress=0
			if now-j.leftAt>3 then Jobs.cancel(p,s,'Job failed: stay in the same car.'); end
			return
		end
		j.leftAt=nil
		local cp=j.points[j.index]; if not cp then return end
		if j.travelDeadline and not j.arrived and now>j.travelDeadline and cp.mode~='guard' and cp.mode~='race' and cp.mode~='escape' and not cp.requiresEscape then Jobs.cancel(p,s,'Job failed: travel time expired.'); return end
		local near=flat(pos-cp.position).Magnitude<=cp.radius and math.abs(pos.Y-cp.position.Y)<=7
		local allowed=near and now-j.stageAt>=.65
		if cp.mode=='carStop' or cp.mode=='race' then
			allowed=allowed and car~=nil
			if allowed and cp.mode=='carStop' then allowed=math.abs(tonumber(car:GetAttribute('Speed')) or 999)<=5 end
		else
			allowed=allowed and not carFor(h)
			-- Entering the marked radius starts the fixed scene, no manual stop needed.
		end
		if cp.mode=='escape' or cp.requiresEscape then allowed=allowed and not s.raidPoliceAt and j.escaped==true and s.wanted==0 end
		if cp.mode=='guard' then allowed=(j.guardKills or 0)>=(cp.kills or 2) end
		if cp.mode=='leave' and s.raidRoom then allowed=allowed and s.raidRoom.cf:PointToObjectSpace(r.Position).Z>s.raidRoom.d/2+.5 end
		if s.sceneFreeze then allowed=not (cp.mode=='escape' or cp.requiresEscape) or (not s.raidPoliceAt and j.escaped and s.wanted==0) end
		if j.paused then allowed=false end
		if cp.mode=='run' then allowed=allowed and flat(r.AssemblyLinearVelocity).Magnitude>=(cp.sprint and 10 or 7) and moved/dt>=4 end
		if allowed and cp.roomOffset and cp.mode~='leave' and cp.mode~='guard' and not s.sceneFreeze then
		allowed=lineClear(r.Position,cp.position+Vector3.new(0,3,0),excludes(p,nil))
	end
	if allowed then
			j.arrived=true; stageScene(p,s,j,cp,r,h,now,car)
			if cp.roomOffset and (cp.activity or cp.mode=='lock') and not s.sceneFreeze then allowed=false end
		end
		j.poseActive=allowed and (cp.mode=='challenge' or cp.mode=='pose' or cp.mode=='lock' or cp.mode=='loot' or cp.activity~=nil)
		if j.activity and not j.activity.done and W:GetServerTimeNow()>=j.activity.deadline then if s.raidRoom then j.activity=nil; j.deadline-=5; message(p,'Console timed out - try again.'); send(p,s) else Jobs.cancel(p,s,'Job failed: activity time expired.') end; return end
		-- The timer continues even when a player walks away. No free rerolls.
		if cp.mode=='lock' and j.lock and W:GetServerTimeNow()>=j.lock.deadline then
			effect('JobMiss',pos,pos,1,p.UserId); if s.raidRoom then j.lock=nil; j.nextLock=now+1; j.deadline-=5; message(p,'CIRCUIT RESET - five seconds lost.'); send(p,s) else Jobs.cancel(p,s,'CIRCUIT OVERLOADED') end; return
		end
		if not allowed then
			j.holdProgress=0
			if cp.mode=='challenge' and j.timingAt then j.timingAt=nil; j.nextTiming=now+2; send(p,s) end
			return
		end
		if cp.activity then
			if not j.activity then j.activity=makeActivity(j,cp); send(p,s); return end
			local a=j.activity; local serverNow=W:GetServerTimeNow()
			if a.kind=='pose' and not a.done and serverNow>a.readyAt+1.65 then
				a.misses+=1; j.activityMisses=(j.activityMisses or 0)+1
				if a.misses>=3 then Jobs.cancel(p,s,'Job failed: director ended the shoot.'); return end
				activityRound(a,serverNow); a.readyAt=serverNow+.65; effect('JobMiss',pos,pos,1,p.UserId); send(p,s); return
			end
			if not a.done or serverNow<a.readyAt then return end
		elseif cp.mode=='challenge' then
			if j.timingAt and now>j.timingAt+(j.timingWindow or .48) then
				j.round=j.round+1; j.timingAt=nil; j.nextTiming=now+1.5; message(p,'MISSED TIMING'); send(p,s)
			end
			if j.round<(cp.rounds or 3) then
				if not j.timingAt and now>=(j.nextTiming or 0) then j.timingWindow=rng:NextNumber(.34,.46); j.timingAt=now+rng:NextNumber(.65,1.45); send(p,s) end
				return
			end
		elseif cp.mode=='lock' then
			if j.round<(cp.rounds or 3) then
				if not j.lock and now>=(j.nextLock or 0) then j.lock=makeCircuit(j); send(p,s) end
				return
			end
		end
		if cp.mode=='enter' then
			local q=cp.siteRoom.cf:PointToObjectSpace(r.Position)
			if math.abs(q.X)>cp.siteRoom.w/2-1 or math.abs(q.Z)>cp.siteRoom.d/2-1 then return end
			if not Jobs.openRoom(p,s,j,cp,r,h,now) then return end
		elseif cp.mode=='leave' then Jobs.leaveRoom(p,s,true); j.escaped=s.wanted==0 and not s.raidPoliceAt; j.deadline=now+math.max((s.wanted>0 or s.raidPoliceAt) and 270 or 85,Jobs.travelBudget(j.id,j.points[#j.points],r.Position)+30)+(s.raidPoliceAt and math.max(0,s.raidPoliceAt-now) or 0); if s.bounty then s.bounty.expires=j.deadline end end
		j.holdProgress=j.holdProgress+math.min(dt,.25)
		if j.holdProgress<cp.hold then return end
		if j.id=='Race' and j.index==1 then
			j.car=car; j.raceStarted=now
			local speed=({SportsCar=42,Sedan=33,SUV=30,Van=26})[car.Name] or 30
			j.rivalTime=math.ceil(j.distance/speed)+12; j.deadline=now+j.rivalTime
			message(p,'Race started! Beat the '..j.rivalTime..' second ghost rival.')
		elseif (j.id=='Taxi' or j.id=='Patrol') and j.index==1 then j.car=car end
		-- The ordered route cannot finish on the same tick as a start/previous checkpoint.
		-- Minimum elapsed time is proportional to planned travel (very generous speed cap).
		if j.index==#j.points then
			local travelTime=now-(j.raceStarted or j.started)
			if travelTime<math.max(2,j.distance/85) then return end
			effect('JobComplete',pos,pos,1,p.UserId); finish(p,s,j,now); return
		end
		if cp.sprint then j.activityHits=(j.activityHits or 0)+1; effect('JobFitness',pos,pos,1,p.UserId) end
		effect(cp.mode=='pose' and (j.id=='Strength' and 'JobFitness' or 'JobPose') or cp.mode=='carStop' and 'JobCar' or cp.mode=='run' and 'JobFitness' or cp.mode=='loot' and 'JobLoot' or (j.id=='Delivery' or j.id=='Courier' or j.id=='Cargo') and 'JobDelivery' or 'JobCheckpoint',pos,pos,1,p.UserId)
		if cp.loot then
			j.lootTaken=true; j.escaped=s.wanted==0 and not s.raidPoliceAt
			if s.wanted>0 and not s.bounty then Bounty.begin(p,s,j,now) end
			message(p,'LOOT RECOVERED - reach the exit.')
		end
		Jobs.release(p,s); j.paused=false
		j.index=j.index+1; j.arrived=false; j.stageAt=now; local nextCp=j.points[j.index]; j.travelDeadline=nextCp and now+Jobs.travelBudget(j.id,nextCp,j.lastPos) or nil; j.holdProgress=0; j.round=0; j.stageHits=0; j.timingAt=nil; j.nextTiming=nil; j.lock=nil; j.nextLock=nil; j.poseActive=false; j.activity=nil
		if j.id=='Taxi' then message(p,j.index%2==0 and 'Passenger aboard. Drive to the drop-off.' or 'Passenger delivered. Pick up the next fare.') end
		send(p,s)
	end
end

-- Shared pedestrian routes: real sidewalk top surfaces, split at solid obstacles.
local routeKeys={}
local function rebuildRoutes()
	local surfaces={}
	local function collect(f) if not f then return end; for _,p in ipairs(f:GetDescendants()) do if p:IsA('BasePart') and p.Name=='Sidewalk' then surfaces[#surfaces+1]=p end end end
	collect(core); local detail=city and city:FindFirstChild('StreetDetails'); collect(detail and detail:FindFirstChild('Sidewalks'))
	if #surfaces==0 then return false end
	local nextRoutes={}; local keys={}
	local obstacleGrid={}
	local cell=12
	-- Non-queryable street furniture/signs need explicit footprint tests too.
	local function collectObstacles(f)
		if not f then return end
		for _,p in ipairs(f:GetDescendants()) do
			if p:IsA('BasePart') and p.Size.Y>.25 and p.Position.Y-p.Size.Y/2<4.2 and p.Position.Y+p.Size.Y/2>.35 then
				local cf=p.CFrame; local h=p.Size/2
				local rx=math.abs(cf.RightVector.X)*h.X+math.abs(cf.UpVector.X)*h.Y+math.abs(cf.LookVector.X)*h.Z
				local rz=math.abs(cf.RightVector.Z)*h.X+math.abs(cf.UpVector.Z)*h.Y+math.abs(cf.LookVector.Z)*h.Z
				local o={x=p.Position.X,z=p.Position.Z,rx=rx+.65,rz=rz+.65}
				for gx=math.floor((o.x-o.rx)/cell),math.floor((o.x+o.rx)/cell) do for gz=math.floor((o.z-o.rz)/cell),math.floor((o.z+o.rz)/cell) do
						local key=gx..':'..gz; local bucket=obstacleGrid[key]; if not bucket then bucket={}; obstacleGrid[key]=bucket end; bucket[#bucket+1]=o
					end end
			end
		end
	end
	if city then for _,name in ipairs({'StreetFurniture','TrafficSystem','CityLighting','LooksmaxSatireAds','Vegetation','CityLife','GeneratedBuildings'}) do collectObstacles(city:FindFirstChild(name)) end end
	collectObstacles(stations)
	local function clear(v)
		local bucket=obstacleGrid[math.floor(v.X/cell)..':'..math.floor(v.Z/cell)] or {}
		for _,o in ipairs(bucket) do if math.abs(v.X-o.x)<o.rx and math.abs(v.Z-o.z)<o.rz then return false end end
		return true
	end
	for _,p in ipairs(surfaces) do
		local alongX=p.Size.X>=p.Size.Z; local len=alongX and p.Size.X or p.Size.Z; local width=alongX and p.Size.Z or p.Size.X
		if len>=7 and width>=1.6 then
			local offsets=width>=5 and {-width*.23,width*.23} or {0}
			for _,off in ipairs(offsets) do
				local function point(d) return p.CFrame:PointToWorldSpace(alongX and Vector3.new(d,p.Size.Y/2,off) or Vector3.new(off,p.Size.Y/2,d)) end
				local n=math.max(1,math.ceil((len-2)/2)); local start=nil
				local function add(a,b)
					if (b-a).Magnitude<6 then return end
					local seg=math.max(1,math.ceil((b-a).Magnitude/28))
					for i=1,seg do
						local x,y=a:Lerp(b,(i-1)/seg),a:Lerp(b,i/seg)
						local key=string.format('%.1f:%.1f:%.1f:%.1f',x.X,x.Z,y.X,y.Z)
						if not keys[key] then keys[key]=true; nextRoutes[#nextRoutes+1]={a=x,b=y,mid=(x+y)/2,length=(y-x).Magnitude,key=key} end
					end
				end
				local last
				for i=0,n do
					local v=point(-len/2+1+(len-2)*i/n)
					if clear(v) then if not start then start=v end; last=v else if start and last then add(start,last) end; start=nil; last=nil end
				end
				if start and last then add(start,last) end
			end
		end
	end
	-- If every narrow sidewalk is occupied, the wider core walkways remain usable.
	if #nextRoutes==0 then
		for _,p in ipairs(surfaces) do if p.Size.X>=15 and p.Size.Z>=5 then
				local a=p.CFrame:PointToWorldSpace(Vector3.new(-p.Size.X/2+2,p.Size.Y/2,0)); local b=p.CFrame:PointToWorldSpace(Vector3.new(p.Size.X/2-2,p.Size.Y/2,0))
				local key='core'..tostring(p.Position.Z); keys[key]=true; nextRoutes[#nextRoutes+1]={a=a,b=b,mid=(a+b)/2,length=(b-a).Magnitude,key=key}
			end end
	end
	if #nextRoutes==0 then return false end
	routes=nextRoutes; routeKeys=keys
	remotes:SetAttribute('RouteCount',#routes)
	print('[Mogg 2.5] Sidewalk parts:',#surfaces,'Shared routes:',#routes)
	return true
end
local skins={Color3.fromRGB(227,184,145),Color3.fromRGB(181,132,88),Color3.fromRGB(112,77,54),Color3.fromRGB(240,205,172)}
local shirts={Color3.fromRGB(104,77,59),Color3.fromRGB(67,94,100),Color3.fromRGB(169,152,112),Color3.fromRGB(82,88,69),Color3.fromRGB(60,64,76),Color3.fromRGB(197,193,179)}
-- Roles have fixed archetype stats, not equipment-based scaling.
local PoliceRoles={
	Recruiter={name='RECRUITER',hp=70,speed=20,range=10,stand=4.5,damage=11,windup=.65,interval=1.65,kind='melee',radius=6,scale=1,color=Color3.fromRGB(39,70,111)},
	Hunter={name='HUNTER',hp=88,speed=19,range=48,stand=23,damage=15,windup=.8,interval=2.2,kind='laser',radius=4.8,scale=1,color=Color3.fromRGB(40,102,151)},
	Sprinter={name='SPRINTER',hp=72,speed=28,range=14,stand=4.5,damage=17,windup=.62,interval=1.75,kind='rush',radius=6.5,scale=.96,color=Color3.fromRGB(36,133,126)},
	Juggernaut={name='JUGGERNAUT',hp=190,speed=14,range=17,stand=8,damage=27,windup=.95,interval=2.7,kind='area',radius=10,scale=1.28,color=Color3.fromRGB(91,70,57)},
	Disruptor={name='DISRUPTOR',hp=95,speed=20,range=31,stand=14,damage=8,windup=.9,interval=3.6,kind='disrupt',radius=8.5,scale=1.03,color=Color3.fromRGB(112,65,161)},
	Commander={name='GIGACHAD COMMANDER',hp=280,speed=21,range=49,stand=15,damage=24,windup=.95,interval=2.6,kind='commander',radius=11,scale=1.36,color=Color3.fromRGB(121,49,65)}
}
local mogCivilian -- forward declaration for prompt callback
local function createNPC(at,route,owner,level,roleId,guardMode)
	local police=owner~=nil or guardMode==true; local role=police and (PoliceRoles[roleId] or PoliceRoles.Recruiter) or nil
	local m=Instance.new('Model'); m.Name=role and role.name or 'Civilian'; m.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	local scale=role and role.scale or rng:NextNumber(.87,1.06)
	local skin=skins[rng:NextInteger(1,#skins)]; local shirt=role and role.color or shirts[rng:NextInteger(1,#shirts)]
	local pants=Color3.fromRGB(42,46,52); local pieces={}
	local function limb(name,size,offset,col,shape,mat)
		local p=part(m,name,size*scale,CFrame.new(offset*scale),col,mat); if shape then p.Shape=shape end; pieces[name]={p=p,offset=offset*scale}; return p
	end
	local base=limb('Root',Vector3.new(.2,.2,.2),Vector3.zero,shirt); base.Transparency=1; m.PrimaryPart=base
	local torso=limb('Torso',Vector3.new(1.38,1.5,.75),Vector3.new(0,2.48,0),shirt)
	local head=limb('Head',Vector3.new(.91,.94,.88),Vector3.new(0,3.75,0),skin,Enum.PartType.Ball)
	limb('Hair',Vector3.new(.93,.40,.89),Vector3.new(0,4.03,.02),police and shirt or Color3.fromRGB(53,40,30),Enum.PartType.Ball)
	for _,side in ipairs({-1,1}) do
		local k=side<0 and 'L' or 'R'; limb('Arm'..k,Vector3.new(.39,1.35,.42),Vector3.new(side*.86,2.53,0),shirt)
		limb('Leg'..k,Vector3.new(.55,1.56,.57),Vector3.new(side*.31,.91,0),pants)
		limb('Shoe'..k,Vector3.new(.58,.27,.85),Vector3.new(side*.31,.15,-.13),Color3.fromRGB(32,34,37))
	end
	if police then
		limb('Badge',Vector3.new(.25,.25,.07),Vector3.new(-.38,2.75,-.4),Color3.fromRGB(230,189,78),nil,Enum.Material.Metal)
		if roleId=='Hunter' or roleId=='Commander' or roleId=='Disruptor' then
			for _,side in ipairs({-1,1}) do limb('Eye'..side,Vector3.new(.22,.12,.08),Vector3.new(side*.22,3.82,-.45),roleId=='Disruptor' and Color3.fromRGB(196,120,255) or Color3.fromRGB(255,87,68),nil,Enum.Material.Neon) end
		end
		if roleId=='Juggernaut' or roleId=='Commander' then
			limb('JawArmor',Vector3.new(1.02,.37,.76),Vector3.new(0,3.42,-.19),skin)
			for _,side in ipairs({-1,1}) do limb('ShoulderArmor'..side,Vector3.new(.58,.42,.71),Vector3.new(side*.91,3.04,0),shirt:Lerp(Color3.new(1,1,1),.3),nil,Enum.Material.Metal) end
		elseif roleId=='Disruptor' then
			limb('AuraCore',Vector3.new(.55,.55,.13),Vector3.new(0,2.50,-.43),Color3.fromRGB(200,111,255),nil,Enum.Material.Neon)
		elseif roleId=='Sprinter' then
			for _,side in ipairs({-1,1}) do limb('BoostStrip'..side,Vector3.new(.12,.7,.12),Vector3.new(side*.51,.75,-.24),Color3.fromRGB(94,255,221),nil,Enum.Material.Neon) end
		end
	end
	local score=police and level*19 or rng:NextInteger(10,32)
	if not police then local roll=rng:NextNumber(); if roll<.40 then score=rng:NextInteger(4,9) elseif roll>.85 then score=rng:NextInteger(33,70) end end
	local hp=role and (role.hp+math.max(0,level-1)*7) or 100
	local n={model=m,base=base,head=head,pieces=pieces,pos=at,scale=scale,dir=Vector3.new(0,0,-1),route=route,routeT=0,routeSign=1,speed=rng:NextNumber(2.4,3.5),police=police,owner=owner,level=level,role=role,roleId=roleId,score=score,hp=hp,maxHp=hp,attackAt=clock()+1,created=clock()}
	m:SetAttribute('MoggNPC',true); m:SetAttribute('Police',police); if owner then m:SetAttribute('MoggPoliceTarget',owner.UserId); m:SetAttribute('PoliceRole',roleId or 'Recruiter') end; m:SetAttribute('MoggLevel',score); m:SetAttribute('Health',hp)
	m:PivotTo(CFrame.new(at)); m.Parent=actors; npcs[m]=n
	n.label=billboard(head,role and (role.name..'  '..hp) or ('MOGG '..score),role and role.color:Lerp(Color3.new(1,1,1),.55) or Color3.fromRGB(229,219,192))
	local tag=n.label.Parent; tag.Size=UDim2.fromOffset(police and 180 or 48,police and 22 or 17); tag.StudsOffsetWorldSpace=Vector3.new(0,1.05,0); tag.MaxDistance=police and 38 or 19
	n.label.TextScaled=false; n.label.TextSize=police and 12 or 11; n.label.Text=role and (role.name..' '..hp) or tostring(score)
	if not police then n.prompt=prompt(torso,Enum.KeyCode.Q,'Mog', 'Mogg Level '..score,9,.12,function(p) if mogCivilian then mogCivilian(p,n) end end); n.prompt.Exclusivity=Enum.ProximityPromptExclusivity.OnePerButton end
	return n
end
local function destroyNPC(n)
	if n and npcs[n.model] then npcs[n.model]=nil; n.model:Destroy() end
end
local function pose(n,phase,fall,roll)
	local cf=CFrame.lookAt(n.pos,n.pos+unit(flat(n.dir)))
	if fall then cf=cf*CFrame.new(0,2*n.scale,0)*CFrame.Angles(fall,0,roll or 0)*CFrame.new(0,-2*n.scale,0) end
	n.model:PivotTo(cf)

	if n.model:GetAttribute('Walking')~=(not fall and phase~=0) then n.model:SetAttribute('Walking',not fall and phase~=0) end
end
local function knockNPC(n,dir,power,respawn)
	if n.flight then return end
	n.dir=unit(flat(dir)); n.flight={v=n.dir*math.clamp(power,12,43),vy=math.clamp(8+power*.33,12,24),age=0,ground=n.pos.Y,respawn=respawn,spin=rng:NextNumber(5,9),roll=rng:NextNumber(-2,2)}
	n.model:SetAttribute('Airborne',true)
	if n.prompt then n.prompt.Enabled=false end
end
local function flightStep(n,dt)
	local f=n.flight; f.age=f.age+dt
	if f.age>=3.3 then destroyNPC(n); return end
	if not f.landed then
		local move=f.v*dt+Vector3.new(0,f.vy*dt-24*dt*dt,0); f.vy=f.vy-48*dt
		local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances={actors,lootRoot,stations}; params.RespectCanCollide=true
		local hit=W:Raycast(n.pos+Vector3.new(0,2*n.scale,0),move,params)
		if hit and math.abs(hit.Normal.Y)<.65 then
			move=unit(move)*math.max(0,hit.Distance-.7); local normal=unit(flat(hit.Normal)); f.v=(f.v-2*f.v:Dot(normal)*normal)*.3
		end
		n.pos=n.pos+move; local ground=floorAt(n.pos) or f.ground
		if f.vy<0 and n.pos.Y<=ground-1.45*n.scale then n.pos=Vector3.new(n.pos.X,ground-1.45*n.scale,n.pos.Z); f.landed=true; f.v=f.v*.24 end
	else
		local step=f.v*dt; if lineClear(n.pos+Vector3.new(0,2*n.scale,0),n.pos+Vector3.new(0,2*n.scale,0)+step,{actors,lootRoot,stations}) then n.pos=n.pos+step end; f.v=f.v*math.exp(-5*dt)
		n.pos=Vector3.new(n.pos.X,(floorAt(n.pos) or f.ground)-1.45*n.scale,n.pos.Z)
	end
	pose(n,0,f.landed and math.pi/2 or f.age*f.spin,f.landed and 0 or f.age*f.roll)
end
local function addDrop(id,at,sourceId,priorityId)
	local item=C.Items[id]; if not item or item.tier==1 then return false end
	if count(drops)>=MAX_DROPS then return false end
	local m=instance('Model','Loot_'..id,lootRoot); m.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	local y=floorAt(at) or at.Y; local p=part(m,'CosmeticCrate',Vector3.new(1.7,1.1,1.7),CFrame.new(at.X,y+.55,at.Z),color(C.Colors[item.tier]),Enum.Material.Metal)
	billboard(p,item.name,color(C.Colors[item.tier]))
	local d={model=m,id=id,source=sourceId,priority=priorityId,created=clock(),position=p.Position,claimed=false}; drops[m]=d
	prompt(p,Enum.KeyCode.T,'Collect',item.name,9,.25,function(player)
		local s=states[player]; local pos=posOf(player); local _,h=rig(player)
		if not s or s.closing or (s.captureUntil or 0)>clock() or not pos or not h or carFor(h) or d.claimed or not drops[m] or (pos-d.position).Magnitude>10 then return end
		if player.UserId==d.source and clock()-d.created<8 then return end
		if d.priority and player.UserId~=d.priority and clock()-d.created<2.5 then return end
		if own(s,id) then message(player,'You already own this cosmetic.'); return end
		d.claimed=true; drops[m]=nil; s.d.owned[id]=true; m:Destroy(); message(player,'Collected '..item.name); changed(player,s)
	end)
	return true
end
mogCivilian=function(p,n)
	local s=states[p]; local pos=posOf(p); local char,h=rig(p)
	if not s or s.closing or (s.captureUntil or 0)>clock() or not pos or not h or carFor(h) or not npcs[n.model] or n.police or n.flight or n.mogged or (pos-n.pos).Magnitude>11 then return end
	if clock()-(s.lastMog or 0)<2.5 then return end; s.lastMog=clock()
	if not lineClear(pos,n.pos+Vector3.new(0,2,0),excludes(p,nil)) then message(p,'Move closer to the NPC.'); return end
	local level=C.Level(s.d,s.aura)
	if level<n.score then message(p,'OUTMOGGED — improve your stats ('..level..' vs '..n.score..')'); aura(s,1); changed(p,s); return end
	n.mogged=true; n.moggedAt=clock(); n.prompt.Enabled=false
	local reward=mogCash(s,math.clamp(math.floor((35+n.score*1.1)*(s.perks or C.Perks(s.d)).mogReward+.5),35,125)); aura(s,5+math.min(4,math.floor(n.score/15))); s.d.wins=s.d.wins+1
	n.label.Text='MOGGED!'; n.label.TextColor3=Color3.fromRGB(236,186,87)
	local xp=reward>0 and math.clamp(10+math.floor(n.score/4),12,30) or 0
	Jobs.progressEvent(p,s,'mog',xp)
	effect('Mog',pos,n.pos+Vector3.new(0,2,0),1); message(p,'MOGGED! +$'..reward..' / +'..xp..' XP / +Aura'); changed(p,s)
end
local function policeFor(p)
	local n=0; for _,a in pairs(npcs) do if a.police and not a.security and not a.roomPolice and a.owner==p and not a.flight then n=n+1 end end; return n
end
local function clearPolice(p)
	local bridge=SS:FindFirstChild('MoggPoliceTraffic'); if bridge then bridge:Fire('Clear',p) end
	for _,n in pairs(npcs) do if n.police and n.owner==p and not n.security then destroyNPC(n) end end
end
-- Shared police intelligence is updated only by reports or a unit with sight.
function Jobs.policeStation()
	for _,shop in ipairs(shops) do
		if shop.model and shop.model.Parent and shop.model.Parent.Name=='POLICE STATION' then return shop.position end
	end
	local building=core and core:FindFirstChild('POLICE STATION')
	if building then
		local body=building:FindFirstChild('MainBuilding') or building:FindFirstChild('UpperBuildingBody',true)
		if body and body:IsA('BasePart') then return body.Position end
	end
	return Vector3.new(0,0,0)
end
-- ServerStorage keeps precise police intelligence off other clients.
function Jobs.policeForget(s)
	if s.policeRecord then s.policeRecord:Destroy(); s.policeRecord=nil end
	if Jobs.airClear then Jobs.airClear(s) end
end
function Jobs.policePublish(p,s)
	if s.wanted<=0 then Jobs.policeForget(s); return end
	local folder=SS:FindFirstChild('MoggPoliceIntelligence')
	if not folder then folder=Instance.new('Folder'); folder.Name='MoggPoliceIntelligence'; folder.Parent=SS end
	local record=s.policeRecord
	if not record or record.Parent~=folder then
		record=Instance.new('Folder'); record.Name=tostring(p.UserId); record.Parent=folder; s.policeRecord=record
	end
	record:SetAttribute('Position',s.policeIntel)
	record:SetAttribute('Phase',s.policePhase)
	record:SetAttribute('Station',Jobs.policeStation())
end
-- Responding units must actually reach the reported area before the
-- no-contact dispatch window can count as a completed response.
function Jobs.policeCoverage(p,s)
	local intel=s.policeIntel; if not intel then return false end
	for _,n in pairs(npcs) do
		if n.owner==p and n.police and not n.security and not n.roomPolice and not n.flight and flat(n.pos-intel).Magnitude<=65 then return true end
	end
	local traffic=W:FindFirstChild('MoggTraffic')
	if traffic then for _,m in ipairs(traffic:GetChildren()) do
		if m:IsA('Model') and m.PrimaryPart and m:GetAttribute('MoggPoliceTarget')==p.UserId and (m:GetAttribute('MoggPoliceHealth') or 0)>0 and flat(m.PrimaryPart.Position-intel).Magnitude<=65 then return true end
	end end
	return false
end
function Jobs.policeSight(p,s,pos,now,close)
	if s.wanted<=0 or not pos then return end
	s.policeIntel=pos; s.policeLastSeen=now
	if close then s.policeCloseAt=now end
	if s.policePhase~='pursuit' then
		s.policePhase='pursuit'; s.policeSearchUntil=nil
		message(p,'POLICE HAVE VISUAL CONTACT!'); Jobs.policePublish(p,s); send(p,s)
	end
end
-- Unarmed aerial reconnaissance. Separate from damageable NPCs and cars:
-- the helicopter has no weapon, hitbox, arrest logic, or damage handler.
do
	local airRoot=rootFolder(W,'MoggPoliceAir')
	local active={}
	local MAX_AIR=4
	local function remove(s)
		local a=s.policeAir
		if a then
			if a.model then active[a.model]=nil; a.model:Destroy() end
			s.policeAir=nil
		end
	end
	function Jobs.airClear(s)
		remove(s); s.policeAirReady=nil; s.policeAirSearchAt=nil
	end
	local function roofAt(pos)
		if not map then return 0 end
		local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances={map}; params.RespectCanCollide=true; params.IgnoreWater=true
		local hit=W:Raycast(Vector3.new(pos.X,650,pos.Z),Vector3.new(0,-750,0),params)
		return hit and hit.Position.Y or 0
	end
	local function clearance(pos)
		return math.max(78,roofAt(pos)+26)
	end
	local function makeAircraft(p,s,now)
		if count(active)>=MAX_AIR then return end
		local intel=s.policeIntel; if not intel then return end
		local angle=rng:NextNumber(0,math.pi*2)
		local start=intel+Vector3.new(math.cos(angle)*170,0,math.sin(angle)*170)
		start=Vector3.new(start.X,clearance(start)+8,start.Z)
		local m=Instance.new('Model'); m.Name='MoggPoliceHelicopter'
		m.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
		m:SetAttribute('MoggPoliceTarget',p.UserId); m:SetAttribute('MoggPoliceAir',true); m:SetAttribute('AirContact',false)
		local navy=Color3.fromRGB(34,55,83); local white=Color3.fromRGB(222,232,240); local dark=Color3.fromRGB(20,29,39); local glass=Color3.fromRGB(67,123,155)
		local function piece(name,size,offset,col,mat,rot)
			return part(m,name,size,CFrame.new(offset)*(rot or CFrame.new()),col,mat)
		end
		local body=piece('Fuselage',Vector3.new(4.5,3.2,8),Vector3.zero,navy,Enum.Material.Metal)
		m.PrimaryPart=body
		piece('LowerHull',Vector3.new(4.1,.65,6.6),Vector3.new(0,-1.5,.1),white,Enum.Material.Metal)
		piece('Cockpit',Vector3.new(4,2.25,2.6),Vector3.new(0,.35,-3.3),glass,Enum.Material.Glass)
		piece('Nose',Vector3.new(3.2,1.55,1.65),Vector3.new(0,-.35,-4.35),navy,Enum.Material.Metal)
		for _,side in ipairs({-1,1}) do
			piece('SideWindow',Vector3.new(.12,1.4,2.2),Vector3.new(side*2.28,.45,-.3),glass,Enum.Material.Glass)
			local stripe=piece('PoliceStripe',Vector3.new(.13,.6,4.6),Vector3.new(side*2.3,-.67,.9),white,Enum.Material.SmoothPlastic)
			local label=Instance.new('SurfaceGui'); label.Face=side==1 and Enum.NormalId.Right or Enum.NormalId.Left; label.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud; label.PixelsPerStud=45; label.Parent=stripe
			local text=Instance.new('TextLabel'); text.BackgroundTransparency=1; text.Size=UDim2.fromScale(1,1); text.Text='MOGG POLICE'; text.Font=Enum.Font.GothamBlack; text.TextScaled=true; text.TextColor3=navy; text.Parent=label
			piece('Skid',Vector3.new(.38,.38,8.1),Vector3.new(side*2.55,-2.65,-.25),dark,Enum.Material.Metal)
			for _,z in ipairs({-2,2}) do piece('SkidStrut',Vector3.new(.3,1.4,.35),Vector3.new(side*1.95,-2,z),dark,Enum.Material.Metal,CFrame.Angles(0,0,side*.4)) end
		end
		piece('TailBoom',Vector3.new(1.3,1.3,8.6),Vector3.new(0,.2,7.3),navy,Enum.Material.Metal)
		piece('TailFin',Vector3.new(.4,3.3,2.4),Vector3.new(0,1.4,11.3),white,Enum.Material.Metal,CFrame.Angles(.2,0,0))
		piece('Tailplane',Vector3.new(4.2,.3,1.2),Vector3.new(0,.3,9.5),navy,Enum.Material.Metal)
		piece('RotorMast',Vector3.new(.55,1.15,.55),Vector3.new(0,2.05,.25),dark,Enum.Material.Metal)
		local mainA=piece('MainRotorA',Vector3.new(15,.14,.42),Vector3.new(0,2.65,.25),dark,Enum.Material.Metal)
		local mainB=piece('MainRotorB',Vector3.new(.42,.14,15),Vector3.new(0,2.65,.25),dark,Enum.Material.Metal)
		local tailA=piece('TailRotorA',Vector3.new(.12,3.4,.25),Vector3.new(.4,1.2,11.2),dark,Enum.Material.Metal)
		local tailB=piece('TailRotorB',Vector3.new(.12,.25,3.4),Vector3.new(.4,1.2,11.2),dark,Enum.Material.Metal)
		local lamp=piece('Searchlight',Vector3.new(.9,.6,.9),Vector3.new(0,-1.9,-2.4),Color3.fromRGB(255,244,198),Enum.Material.Neon)
		local emitter=Instance.new('Attachment'); emitter.Parent=lamp
		local endpoint=piece('LightTarget',Vector3.new(.1,.1,.1),Vector3.new(0,-60,0),white); endpoint.Transparency=1
		local targetAttachment=Instance.new('Attachment'); targetAttachment.Parent=endpoint
		local beam=Instance.new('Beam'); beam.Name='SearchBeam'; beam.Attachment0=emitter; beam.Attachment1=targetAttachment; beam.FaceCamera=true; beam.Width0=.7; beam.Width1=24
		beam.Color=ColorSequence.new(Color3.fromRGB(255,242,196)); beam.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.65),NumberSequenceKeypoint.new(1,.94)}); beam.LightEmission=.45; beam.Parent=lamp
		local beacon=piece('Beacon',Vector3.new(.7,.4,.7),Vector3.new(0,1.8,-1.5),Color3.fromRGB(67,154,255),Enum.Material.Neon)
		local dir=unit(flat(intel-start)); m:PivotTo(CFrame.lookAt(start,start+dir)); endpoint.Position=Vector3.new(start.X,roofAt(start),start.Z)
		m.Parent=airRoot; active[m]=true
		s.policeAir={model=m,pos=start,dir=dir,angle=angle,mainA=mainA,mainB=mainB,tailA=tailA,tailB=tailB,endpoint=endpoint,lamp=lamp,beam=beam,beacon=beacon,contact=false,seenFor=0,scanAt=0,spawned=now}
		message(p,'AIR SUPPORT INBOUND - stay out of the helicopter searchlight.'); send(p,s)
	end
	function Jobs.airStep(p,s,now,dt)
		if s.closing or s.wanted<2 or not s.policeIntel then
			if s.policeAir then remove(s); send(p,s) end
			s.policeAirSearchAt=nil; return
		end
		if s.policePhase=='search' then s.policeAirSearchAt=s.policeAirSearchAt or now
		else s.policeAirSearchAt=nil end
		local a=s.policeAir
		if not a then
			local eligible=s.wanted>=3 or (s.policeAirSearchAt and now-s.policeAirSearchAt>=12)
			if eligible and now>=(s.policeAirReady or 0) then
				s.policeAirReady=now+4; makeAircraft(p,s,now)
			end
			return
		end
		if not a.model.Parent then remove(s); return end
		local actual=posOf(p); if not actual then return end
		local intel=s.policeIntel
		-- The aircraft's navigation target uses shared last-known intelligence,
		-- never the current hidden location. Reacquire only via a clear ray.
		local orbit=s.policePhase=='search' and math.min(125,68+s.wanted*10) or 38
		a.angle+=dt*(s.policePhase=='search' and .24 or .45)
		local target=intel+Vector3.new(math.cos(a.angle)*orbit,0,math.sin(a.angle)*orbit)
		local delta=flat(target-a.pos); local d=delta.Magnitude
		if d>1 then
			local move=delta.Unit*math.min(d,dt*(s.policePhase=='search' and 43 or 58))
			local nextPos=a.pos+move
			-- Look ahead along the actual flight path and climb before a roof.
			if now>=(a.heightAt or 0) then
				a.heightAt=now+.25
				a.heightGoal=math.max(clearance(nextPos),clearance(nextPos+delta.Unit*32),clearance(nextPos+delta.Unit*58))
			end
			local height=a.heightGoal or clearance(nextPos)
			local y=a.pos.Y+math.clamp(height-a.pos.Y,-dt*24,dt*46)
			-- Do not fly horizontally into a tower while still climbing.
			if y>=clearance(nextPos)-10 then a.pos=Vector3.new(nextPos.X,y,nextPos.Z)
			else a.pos=Vector3.new(a.pos.X,y,a.pos.Z) end
			local blend=a.dir:Lerp(delta.Unit,math.min(1,dt*3)); if blend.Magnitude>.01 then a.dir=blend.Unit end
		end
		local cf=CFrame.lookAt(a.pos,a.pos+a.dir)
		a.model:PivotTo(cf)
		local spin=now*14; local main=cf*CFrame.new(0,2.65,.25)*CFrame.Angles(0,spin,0)
		a.mainA.CFrame=main; a.mainB.CFrame=main
		local tail=cf*CFrame.new(.4,1.2,11.2)*CFrame.Angles(spin*1.4,0,0)
		a.tailA.CFrame=tail; a.tailB.CFrame=tail
		a.beacon.Color=math.floor(now*4)%2==0 and Color3.fromRGB(74,164,255) or Color3.fromRGB(231,68,77)
		-- Scan from under the helicopter at 5 Hz. Roofs, walls and other
		-- collidable city geometry block the sight ray; no position revelation
		-- through buildings. Require sustained sight, not one-frame glimpses.
		if now>=a.scanAt then
			local elapsed=math.min(.3,now-(a.lastScan or now-.2)); a.lastScan=now; a.scanAt=now+.2
			local from=a.lamp.Position; local range=110+s.wanted*10
			local visible=flat(actual-from).Magnitude<=range and (actual-from).Magnitude<=250 and actual.Y<from.Y+4 and lineClear(from,actual,excludes(nil,p))
			a.seenFor=visible and math.min(1,a.seenFor+elapsed) or 0
			local contact=visible and a.seenFor>=.55
			if contact then Jobs.policeSight(p,s,actual,now,false) end
			if contact~=a.contact then
				a.contact=contact; a.model:SetAttribute('AirContact',contact)
				if contact then message(p,'HELICOPTER HAS VISUAL CONTACT - ground units alerted!') end
				send(p,s)
			end
			-- Spotlight scans an open area when there is no contact and follows
			-- a confirmed target only. Stop the beam at the first solid surface.
			local sweep=a.pos+a.dir*(22+math.sin(now*.8)*18)
			local aim=contact and actual or Vector3.new(sweep.X,0,sweep.Z)
			local ray=RaycastParams.new(); ray.FilterType=Enum.RaycastFilterType.Exclude; ray.FilterDescendantsInstances=excludes(nil,p); ray.RespectCanCollide=true; ray.IgnoreWater=true
			local hit=W:Raycast(from,aim-from,ray); a.lightEnd=hit and hit.Position or aim
			a.beam.Color=ColorSequence.new(contact and Color3.fromRGB(255,171,97) or Color3.fromRGB(255,242,196))
		end
		if a.lightEnd then a.endpoint.Position=a.lightEnd end
	end
end
local function startPursuit(p,s,level)
	local now=clock()
	s.wanted=math.clamp(level,1,5); s.policePeak=s.wanted; s.pursuitEnd=0; s.d.pendingPursuit=true
	s.policePhase='dispatch'; s.policeIntel=posOf(p); s.policeLastSeen=nil; s.policeAirReady=now+8; s.policeAirSearchAt=nil
	s.policeDispatchUntil=now+12; s.policeDispatchMax=now+50; s.policeSearchUntil=nil
	s.policeCrimeAt=s.lastAuraGain; s.policeCloseAt=nil; s.policeArrestSince=nil; s.policeArrestProgress=0; s.policeSample=nil
	s.nextPolice=0; s.nextPoliceCar=0; s.pursuitDriving=false; s.nextPoliceStrike=0; s.nextPoliceWindup=0; s.footPressureUntil=0; s.disruptedUntil=0
	Jobs.policePublish(p,s)
	message(p,'MOGG POLICE DISPATCHED - break visual contact and lose every star.'); changed(p,s)
end
function Jobs.alarm(p,s,heat)
	aura(s,heat); if s.wanted==0 then startPursuit(p,s,wantedFromAura(s.aura)) else s.wanted=math.max(s.wanted,wantedFromAura(s.aura)) end
end
-- Confiscation is server-owned. Never remove starter or insured equipment.
local function confiscate(d)
	local fine=math.floor(d.cash*.25); d.cash=d.cash-fine
	local candidates={}
	for id,owned in pairs(d.owned) do local item=C.Items[id]; if owned and item and item.tier>1 and not d.insured[id] then candidates[#candidates+1]=id end end
	table.sort(candidates)
	local lost={}; local amount=math.min(2,#candidates)
	for i=1,amount do
		local index=rng:NextInteger(1,#candidates); local id=table.remove(candidates,index); local item=C.Items[id]
		d.owned[id]=nil; d.insured[id]=nil; lost[#lost+1]=item.name
		if d.equipped[item.slot]==id then fallbackEquip({d=d},item.slot) end
	end
	d.mission=false; d.pendingPursuit=false
	return fine,lost
end
local function endPursuit(p,s,survived)
	local escapedStars=math.max(s.wanted or 0,s.policePeak or 0)
	s.policePeak=nil; s.wanted=0; s.pursuitEnd=0; s.contractEnd=nil; s.aura=0; s.lastAuraGain=nil; s.lastAuraPeak=nil; s.d.protectionExpires=0; s.d.pendingPursuit=false; clearPolice(p)
	s.mission=false; s.d.mission=false; s.disruptedUntil=0; s.footPressureUntil=0
	s.policePhase=nil; s.policeIntel=nil; s.policeSearchUntil=nil; s.policeDispatchUntil=nil; s.policeLastSeen=nil; s.policeArrestSince=nil; s.policeArrestProgress=0; s.policeCloseAt=nil; s.policeSample=nil
	Jobs.policePublish(p,s)
	if survived then
		if s.job and s.job.alarmed then
			s.job.escaped=true; s.job.deadline=math.max(s.job.deadline,clock()+25+math.ceil(s.job.distance/28))
			if s.bounty then s.bounty.expires=s.job.deadline end
		end
		Jobs.progressEvent(p,s,'escapes',40+escapedStars*20)
		message(p,'ESCAPED! / +'..(40+escapedStars*20)..' XP')
	else
		local fine,lost=confiscate(s.d)
		s.capture={cash=fine,items=lost,id=tostring(clock())}; s.captureUntil=clock()+math.max(6,(tonumber(Players.RespawnTime) or 5)+1)
		if p.Parent==Players then update:FireClient(p,'Captured',{cash=fine,items=lost,id=s.capture.id,remaining=s.captureUntil-clock()}) end
	end
	changed(p,s)
end
-- One authoritative transition per slow tick. A new report or fresh sight
-- cancels the current search; only unseen time can remove a star.
function Jobs.policeTick(p,s,now)
	local _,h,r=rig(p); if not r or s.wanted<=0 then return end
	local pos=posOf(p)
	local desired=wantedFromAura(s.aura)
	if desired>s.wanted then s.wanted=desired end
	s.policePeak=math.max(s.policePeak or 0,s.wanted)
	if s.lastAuraGain~=s.policeCrimeAt then
		s.policeCrimeAt=s.lastAuraGain
		if s.policePhase=='search' then
			s.policePhase='dispatch'; s.policeIntel=pos; s.policeLastSeen=nil
			s.policeDispatchUntil=now+10; s.policeDispatchMax=now+50; s.policeSearchUntil=nil; s.nextPolice=0; s.nextPoliceCar=0
			message(p,'NEW INCIDENT REPORTED - search interrupted.')
		end
	end
	local oldSample=s.policeSample; s.policeSample=pos
	local still=oldSample and (flat(pos-oldSample)).Magnitude<2.5 and flat(r.AssemblyLinearVelocity).Magnitude<3
	local close=now-(s.policeCloseAt or -1000)<1.2
	if close and still and not carFor(h) and not s.sceneFreeze and now>=math.max(s.spawnProtect or 0,s.vehicleExitGrace or 0) then
		s.policeArrestSince=s.policeArrestSince or now
		s.policeArrestProgress=math.clamp((now-s.policeArrestSince)/5,0,1)
		if s.policeArrestProgress>=1 then
			s.lastHit=nil; message(p,'ARRESTED!'); h.Health=0; return
		end
	else s.policeArrestSince=nil; s.policeArrestProgress=0 end
	if s.raidRoom then
		s.policePhase='pursuit'; s.policeSearchUntil=nil; s.policeLastSeen=now
	elseif s.policePhase=='dispatch' then
		if now>=(s.policeDispatchUntil or now) then
			if Jobs.policeCoverage(p,s) or now>=(s.policeDispatchMax or now) then
				s.policePhase='search'; s.policeSearchUntil=now+22+s.wanted*4
				message(p,'POLICE SEARCHING THE REPORTED AREA.')
			end
		end
	elseif s.policePhase=='pursuit' and now-(s.policeLastSeen or -1000)>=5 then
		s.policePhase='search'; s.policeSearchUntil=now+22+s.wanted*4
		message(p,'VISUAL CONTACT LOST - stay out of sight.')
	elseif s.policePhase=='search' and now>=(s.policeSearchUntil or math.huge) then
		-- A displayed search deadline is final. Coverage is checked only
		-- during dispatch, never used to restart an expired star countdown.
		if s.wanted<=1 then endPursuit(p,s,true); return end
		s.wanted-=1; s.aura=10+s.wanted*10; s.lastAuraPeak=s.aura
		s.policeSearchUntil=now+22+s.wanted*4
		-- De-escalate the remaining fleet without using the hidden player's position.
		local keep={}; local intel=s.policeIntel or Jobs.policeStation()
		for _,n in pairs(npcs) do if n.police and n.owner==p and not n.security and not n.roomPolice and not n.flight then keep[#keep+1]=n end end
		table.sort(keep,function(a,b) return (a.pos-intel).Magnitude<(b.pos-intel).Magnitude end)
		local cap=carFor(h) and math.min(5,s.wanted+1) or math.min(7,s.wanted+1+(s.wanted>=3 and 1 or 0))
		for i,n in ipairs(keep) do if i>cap or (n.roleId=='Commander' and s.wanted<5) or (n.roleId=='Disruptor' and s.wanted<4) or (n.roleId=='Juggernaut' and s.wanted<3) or ((n.roleId=='Hunter' or n.roleId=='Sprinter') and s.wanted<2) then destroyNPC(n) end end
		local bridge=SS:FindFirstChild('MoggPoliceTraffic'); if bridge then bridge:Fire('Trim',p,s.wanted) end
		message(p,'STAR LOST - keep hiding!')
	end
	Jobs.policePublish(p,s)
end
local function playerDamage(attacker,victim,damage,knockDir,knock,slow)
	local vs=states[victim]; local char,h,r=rig(victim); if not vs or not h or vs.closing then return false end
	local now=clock(); if (vs.spawnProtect or 0)>now or char:FindFirstChildOfClass('ForceField') then return false end
	if attacker then
		local as=states[attacker]; if not as or as.closing or attacker==victim or (as.spawnProtect or 0)>now or isSafe(posOf(attacker)) or isSafe(posOf(victim)) or not Bounty.canFight(attacker,as,victim,vs,now) then return false end
	end
	local car=carFor(h)
	if car then
		local maxHP=tonumber(car:GetAttribute('MoggVehicleMaxHealth')) or 160
		local hp=math.clamp(tonumber(car:GetAttribute('MoggVehicleHealth')) or maxHP,0,maxHP)
		if hp<=0 then return false end
		local actual=math.min(hp,math.max(1,damage)); local remaining=hp-actual
		vs.lastDamageAt=now
		car:SetAttribute('MoggVehicleHealth',remaining)
		if attacker and attacker.Parent==Players then update:FireClient(attacker,'Hit',car.PrimaryPart.Position+Vector3.new(0,2,0),actual,remaining<=0) end
		if remaining<=0 then
			vs.lastHit=nil; vs.vehicleExitGrace=now+2.2
			if vs.wanted>=3 then vs.footPressureUntil=now+22; vs.nextPolice=0; message(victim,'VEHICLE LOST - elite foot squad incoming! Dodge, shield, and move.') else message(victim,'VEHICLE DESTROYED! Escape or fight on foot.') end
		end
		return true
	end
	if now<(vs.vehicleExitGrace or 0) then return false end
	if (vs.dodgeUntil or 0)>now then
		if vs.counterEarnedAt~=vs.dodgeUntil then
			vs.counterEarnedAt=vs.dodgeUntil; vs.counterUntil=now+3; vs.energy=math.min(100,vs.energy+4)
			message(victim,'PERFECT DODGE  /  NEXT HEAVY HIT +25%'); update:FireClient(victim,'CombatDefense','DODGE'); send(victim,vs)
		end
		return false
	end
	local perks=vs.perks or C.Perks(vs.d)
	damage=damage*(1-perks.resist)
	if (vs.shieldUntil or 0)>now then
		damage=damage*(1-(vs.shieldReduction or .55))
		if now>=(vs.shieldFeedbackAt or 0) then vs.shieldFeedbackAt=now+.4; update:FireClient(victim,'CombatDefense','BLOCK') end
	end
	local actual=math.min(h.Health,math.max(1,damage)); vs.lastDamageAt=now
	if attacker then
		local previous=vs.lastHit; local total=previous and previous.player==attacker and now-previous.time<12 and (previous.damage or 0) or 0
		vs.lastHit={player=attacker,time=now,damage=total+actual}
		vs.retaliate=vs.retaliate or {}; vs.retaliate[attacker.UserId]=now+30
	else
		-- Preserve recent contribution during nonlethal police hits; police finishing blows never pay a bounty.
		if actual>=h.Health then vs.lastHit=nil end
	end
	local before=h.Health; h:TakeDamage(actual)
	if h.Health<before and victim.Parent==Players then update:FireClient(victim,'PoliceDamage',before-h.Health) end
	if attacker and attacker.Parent==Players and h.Health<before then update:FireClient(attacker,'Hit',r.Position,before-h.Health,h.Health<=0) end
	if h.Health>=before then return false end
	if not carFor(h) then
		if knock and knock>0 and knockDir then r.AssemblyLinearVelocity=r.AssemblyLinearVelocity+unit(flat(knockDir))*math.min(knock,32)*perks.knockResist+Vector3.new(0,5,0) end
		if slow then vs.slowUntil=math.max(vs.slowUntil or 0,now+slow); h.WalkSpeed=9 end
	end
	return true
end
local function hitPolice(p,s,n,damage,knockDir,knock,slow)
	if not npcs[n.model] or not n.police or n.flight or n.owner~=p then return false end
	if n.security then
		-- Fixed, scoutable guard strength. Hits interrupt a radio transmission
		-- briefly, with a cooldown so sustained laser ticks cannot freeze it forever.
		n.attacked=true
		local now=clock()
		if n.callAt and now<n.callAt and now>=(n.radioInterruptAt or 0) then
			n.radioInterruptAt=now+3; n.callAt+=1.5
			if s.job then s.job.callRemaining=math.max(0,n.callAt-now) end
		end
	end
	local actual=math.min(n.hp,damage)
	n.hp=math.max(0,n.hp-damage); n.model:SetAttribute('Health',math.ceil(n.hp)); n.label.Text=(n.security and 'SECURITY' or n.role and n.role.name or 'RECRUITER')..' '..math.ceil(n.hp)
	if p.Parent==Players then update:FireClient(p,'Hit',n.pos+Vector3.new(0,2.7*n.scale,0),actual,n.hp<=0) end
	if slow then n.slowUntil=clock()+slow end
	if n.hp<=0 then
		if n.security then
			local j=s.job
			if j then
				j.guardKills=(j.guardKills or 0)+1; j.securityAlive=math.max(0,(j.securityAlive or 1)-1)
				if n.callAt and not j.radioCalled then
					j.radioCaller=nil; j.callRemaining=nil; j.radioReady=clock()+4
				end
			end
			destroyNPC(n)
			Jobs.progressEvent(p,s,'guards',8)
			s.energy=math.min(100,s.energy+12)
			if j and j.securityAlive==0 and not j.radioCalled then
				j.radioCaller=nil; j.callRemaining=nil; message(p,'ALL SECURITY DISABLED - alarm prevented!')
			elseif n.callAt and j and not j.radioCalled then message(p,'RADIO CALL INTERRUPTED - disable remaining security!')
			else message(p,'SECURITY DISABLED') end
			send(p,s); return true
		end
		if n.roomPolice then destroyNPC(n); s.energy=math.min(100,s.energy+9); send(p,s); return true end
		if s.job and s.job.alarmed then s.job.guardKills=(s.job.guardKills or 0)+1; send(p,s) end
		aura(s,2); s.energy=math.min(100,s.energy+(n.roleId=='Commander' and 22 or 9))
		local _,h=rig(p); if h then h.Health=math.min(h.MaxHealth,h.Health+h.MaxHealth*(n.roleId=='Commander' and .08 or .018)) end
		message(p,(n.role and n.role.name or 'Recruiter')..' defeated! +ENERGY') -- ordinary police are not a cash or sellable loot farm
		knockNPC(n,knockDir or n.dir,math.max(18,knock or 0),true); changed(p,s)
	elseif knock and knock>0 and not n.security then
		-- Heavy hits interrupt the next swing, but a short immunity prevents permanent stun-lock.
		local now=clock(); if now>=(n.staggerReady or 0) then n.staggerUntil=now+.65; n.staggerReady=now+2.1; n.windupAt=nil; n.windupTarget=nil; n.attackAt=math.max(n.attackAt,now+.75); n.model:SetAttribute('Windup',false) end
		local step=unit(flat(knockDir or n.dir))*math.min(4,knock*.075)
		if lineClear(n.pos+Vector3.new(0,2,0),n.pos+step+Vector3.new(0,2,0),{actors,lootRoot,stations}) then n.pos=n.pos+step end
	end
	return true
end
local function ability(p,s,id,aim)
	local a=C.AbilityById[id]; local char,h,r=rig(p); if not a or not h or carFor(h) or (s.captureUntil or 0)>clock() or s.closing then return end
	local stat=C.AbilityStats(s.d,id); local t=stat.tier; local now=clock()
	if not stat.unlocked or s.energy<stat.energy or now<(s.cooldowns[id] or 0) or (a.kind~='dodge' and a.kind~='shield' and now<(s.actionUntil or 0)) then return end
	if s.sceneFreeze then return end
	if (s.spawnProtect or 0)>now and a.kind~='shield' and a.kind~='dodge' then return end
	if now<(s.disruptedUntil or 0) and a.kind~='shield' and a.kind~='dodge' then return end
	local origin=(char:FindFirstChild('Head') or r).Position; local dir=vector(aim) and unit(aim-origin) or r.CFrame.LookVector
	local horizontal=unit(flat(dir)); local reach=stat.range
	if flat(dir).Magnitude<.05 then horizontal=unit(flat(r.CFrame.LookVector)) end
	s.energy=s.energy-stat.energy; s.cooldowns[id]=now+stat.cooldown
	if a.kind~='laser' then s.actionUntil=now+((id=='Jaw' or id=='Smash' or id=='Stomp' or id=='Charge') and .30 or .20) end
	-- Accepted casts drive replicated short combat poses, not client claims.
	char:SetAttribute('MoggCombatPose',id)
	char:SetAttribute('MoggCombatStart',W:GetServerTimeNow())
	char:SetAttribute('MoggCombatDuration',a.kind=='laser' and .32 or id=='Shield' and .55 or .48)
	local function glow(name,colour,duration)
		local old=char:FindFirstChild(name); if old then old:Destroy() end
		local mark=Instance.new('Highlight'); mark.Name=name; mark.Adornee=char; mark.DepthMode=Enum.HighlightDepthMode.Occluded; mark.FillColor=colour; mark.OutlineColor=colour; mark.FillTransparency=.82; mark.OutlineTransparency=.25; mark.Parent=char
		task.delay(duration,function() if mark.Parent then mark:Destroy() end end)
	end
	local function dash(direction,distance,velocity)
		local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances=excludes(p,nil); params.RespectCanCollide=true; params.IgnoreWater=true
		local hit=W:Raycast(r.Position,direction*distance,params)
		if hit then distance=math.max(0,hit.Distance-3) end
		if distance>0 then r.AssemblyLinearVelocity=direction*math.min(velocity,distance*6)+Vector3.new(0,2,0) end
	end
	if a.kind=='dodge' then
		-- Direction comes from client movement intent, not a destination teleport. Short invulnerability is server-timed.
		s.dodgeUntil=now+.40; s.slowUntil=0; h.WalkSpeed=s.baseWalkSpeed or 16
		dash(horizontal,10+(.45*(t-1)),48); glow('MoggDodgeGlow',Color3.fromRGB(138,222,230),.40)
		effect('Dodge',r.Position,r.Position+horizontal*7,t,p.UserId); send(p,s); return
	end
	if a.kind=='shield' then s.shieldUntil=now+stat.duration; s.shieldReduction=stat.shieldReduction; glow('MoggShieldGlow',color(C.Colors[t]),stat.duration); effect(id,r.Position,r.Position,t); send(p,s); return end
	local damage=stat.damage
	local counter=a.kind~='laser' and now<(s.counterUntil or 0); local landed=false
	if counter then damage=damage*1.25 end
	local endpoint=origin+dir*reach
	if a.kind=='charge' then dash(horizontal,math.min(15,reach*.70),49+2*t) end
	local function qualifies(point,victim,ignoreModel)
		local delta=point-origin; local distance=delta.Magnitude; local planar=flat(delta)
		if distance>reach+2 or distance<.05 then return false end
		if a.kind=='laser' then
			local laserDir=unit(flat(dir)); local projected=planar:Dot(laserDir)
			if projected<0 or projected>reach then return false end
			local expectedY=origin.Y+projected*dir.Y/math.max(.15,flat(dir).Magnitude)
			if (planar-laserDir*projected).Magnitude>4.2+t*.32 or math.abs(point.Y-expectedY)>7 then return false end
		elseif a.kind=='charge' then
			local forward=planar:Dot(horizontal)
			if math.abs(delta.Y)>8 or forward<0 or forward>reach or (planar-horizontal*forward).Magnitude>3.5+t*.35 then return false end
		elseif a.kind=='cone' then
			if math.abs(delta.Y)>8 or planar.Magnitude>reach or unit(planar):Dot(horizontal)<.15 then return false end
		elseif a.kind=='single' then
			if math.abs(delta.Y)>7 or planar.Magnitude>reach or unit(planar):Dot(horizontal)<.72 then return false end
		elseif a.kind=='precision' then
			local projected=delta:Dot(dir)
			if projected<0 or projected>reach or (delta-dir*projected).Magnitude>3.0+t*.22 then return false end
		elseif a.kind=='pull' then
			if math.abs(delta.Y)>8 or planar.Magnitude<2 or planar.Magnitude>reach then return false end
		elseif math.abs(delta.Y)>11 or planar.Magnitude>reach then return false end
		local ignore=excludes(p,victim); if ignoreModel then ignore[#ignore+1]=ignoreModel end
		return lineClear(origin,point,ignore)
	end
	-- Single-target powers choose the closest aligned valid enemy before applying any hits.
	local function push(point)
		if a.kind=='pull' then return unit(flat(r.Position-point)) end
		if a.kind=='area' or id=='Jaw' then return unit(flat(point-r.Position)) end
		return horizontal
	end
	local targets={}
	local function target(point,victim,model,apply)
		if not qualifies(point,victim,model) then return end
		local delta=point-origin; local score=delta.Magnitude
		if a.kind=='precision' then score=(delta-dir*delta:Dot(dir)).Magnitude*10+score*.025
		elseif a.kind=='single' then score=(1-unit(flat(delta)):Dot(horizontal))*8+score end
		targets[#targets+1]={point=point,score=score,apply=apply}
	end
	for other in pairs(states) do if other~=p then
			local _,vh,vr=rig(other); local vs=states[other]
			if vh and vr and vs and not vs.closing and (vs.spawnProtect or 0)<=now and not isSafe(posOf(other)) and not isSafe(posOf(p)) and Bounty.canFight(p,s,other,vs,now) then
				local victimCar=carFor(vh); local point=victimCar and victimCar.PrimaryPart.Position or vr.Position
				target(point,other,victimCar,function() return playerDamage(p,other,damage,push(point),stat.knock,stat.slow) end)
			end
		end end
	for _,n in pairs(npcs) do if n.police and n.owner==p and not n.flight then
			target(n.pos+Vector3.new(0,2.4*n.scale,0),nil,nil,function() return hitPolice(p,s,n,damage,push(n.pos),stat.knock,stat.slow) end)
		end end
	local traffic=W:FindFirstChild('MoggTraffic')
	if traffic then for _,m in ipairs(traffic:GetChildren()) do
			if m:IsA('Model') and m:GetAttribute('MoggPoliceTarget')==p.UserId and m.PrimaryPart and (m:GetAttribute('MoggPoliceHealth') or 0)>0 then
				target(m.PrimaryPart.Position,nil,m,function()
					local hp=m:GetAttribute('MoggPoliceHealth') or 0; if hp<=0 or not m.PrimaryPart then return false end
					local actual=math.min(hp,damage); hp=math.max(0,hp-damage); m:SetAttribute('MoggPoliceHealth',hp); m:SetAttribute('MoggVehicleHealth',hp)
					update:FireClient(p,'Hit',m.PrimaryPart.Position+Vector3.new(0,2,0),actual,hp<=0)
					if hp<=0 then
						local bridge=SS:FindFirstChild('MoggPoliceTraffic'); if bridge then bridge:Fire('Defeat',p,m) end
						aura(s,2); s.energy=math.min(100,s.energy+13); message(p,'Police cruiser disabled! +ENERGY'); changed(p,s)
					end
					return true
				end)
			end
		end end
	local focused=a.kind=='single' or a.kind=='precision'
	if focused then table.sort(targets,function(x,y) return x.score<y.score end) end
	local hitPoint
	for _,candidate in ipairs(targets) do
		if candidate.apply() then landed=true; hitPoint=candidate.point end
		if focused then break end
	end
	if a.kind=='laser' then
		local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances=excludes(p,nil); params.RespectCanCollide=true
		local hit=W:Raycast(origin,dir*reach,params); if hit then endpoint=hit.Position end
		if (endpoint-origin).Magnitude<.1 then endpoint=origin+dir*.1 end
	elseif a.kind=='area' or a.kind=='pull' then endpoint=r.Position
	elseif a.kind=='precision' then endpoint=hitPoint or origin+dir*reach
	elseif a.kind=='single' then endpoint=hitPoint or r.Position+horizontal*math.min(reach,7)
	elseif a.kind=='charge' then endpoint=r.Position+horizontal*math.min(reach,15)
	else endpoint=r.Position+horizontal*math.min(reach,9) end
	effect(id,origin,endpoint,t,p.UserId)
	if counter and landed then
		s.counterUntil=0; update:FireClient(p,'CombatDefense','COUNTER')
	end
	if a.kind~='laser' then send(p,s) end
end
-- Server validated transaction dispatcher. The client never supplies costs, rewards or damage.
local function transact(p,s,action,id,extra)
	if (s.captureUntil or 0)>clock() or type(id)~='string' or #id>64 then return end
	if action=='OpenNearbyShop' or action=='OpenJobMenu' or action=='OpenRaidMenu' then
		local _,h=rig(p); if not h then return end
		local pos=posOf(p); if not pos then return end
		local nearest,dist=nil,carFor(h) and 18 or 12
		for _,shop in ipairs(shops) do
			local d=shopDistance(shop,pos,carFor(h))
			if d<=dist then nearest,dist=shop,d end
		end
		if nearest and interact(p,s,nearest.kind,true) then
			local kind=nearest.kind
			send(p,s); update:FireClient(p,'Shop',action=='OpenRaidMenu' and ('Raids:'..kind) or (action=='OpenJobMenu' or kind=='Tower' or kind=='Hotel' or kind=='Marina') and ('Jobs:'..kind) or kind)
		elseif action=='OpenJobMenu' then send(p,s); update:FireClient(p,'Shop','Jobs')
		else message(p,action=='OpenRaidMenu' and 'Stand near a business entrance to view its raids [R].' or 'Drive closer to a shop terminal [G].') end
		return
	end
	-- Do not silently ignore physical purchases/equipment changes while seated.
	if action=='Buy' or action=='Equip' or action=='Sell' or action=='Insure' or action=='BuyCar' or action=='Recall' or action=='Deposit' or action=='Withdraw' or action=='Challenge' or action=='Tune' then
		local _,h=rig(p)
		if carFor(h) then message(p,'Exit your car to complete this shop transaction.'); return end
	end
	local item=C.Items[id]
	if action=='ProgressClaim' then
		if Jobs.progressClaim(p,s,id) then changed(p,s) else send(p,s) end
	elseif action=='JobPause' then Jobs.pause(p,s)
	elseif action=='JobResume' then Jobs.resume(p,s)
	elseif action=='JobActivity' then Jobs.activityInput(p,s,id,extra)
	elseif action=='JobLock' then Jobs.lockInput(p,s,id,extra)
	elseif action=='JobTiming' then Jobs.timing(p,s,id)
	elseif action=='JobStart' then Jobs.start(p,s,id)
	elseif action=='JobCancel' then Jobs.cancel(p,s)
	elseif action=='Equip' then
		local _,h=rig(p); if item and own(s,id) and h and not carFor(h) then s.d.equipped[item.slot]=id; appearance(p,s); changed(p,s) end
	elseif action=='Buy' and item and interact(p,s,item.shop) then
		if own(s,id) then message(p,'Already owned. Equip it in your inventory.'); return end
		local required=C.Progress.ItemLevel(item)
		if C.Progress.Level(s.d.progress.xp)<required then message(p,'Unlock this cosmetic at LEVEL '..required); return end
		if spend(s,item.price) then s.d.owned[id]=true; s.d.equipped[item.slot]=id; appearance(p,s); message(p,'Purchased '..item.name); changed(p,s) else message(p,'Not enough cash.') end
	elseif action=='Steal' then
		message(p,'Plan a raid at the Fight Club using CITY JOBS [J].')
	elseif action=='Sell' and item and item.tier>1 and own(s,id) and interact(p,s,'Pawn') then
		s.d.owned[id]=nil; s.d.insured[id]=nil; if s.d.equipped[item.slot]==id then fallbackEquip(s,item.slot); appearance(p,s) end
		addCash(s,math.floor(item.price*.45)); message(p,'Sold '..item.name); changed(p,s)
	elseif action=='Insure' and item and item.tier>1 and own(s,id) and not s.d.insured[id] and interact(p,s,'Insurance') then
		local price=math.max(80,math.floor(item.price*.22))
		if spend(s,price) then s.d.insured[id]=true; message(p,'Protected: '..item.name); changed(p,s) else message(p,'Not enough cash.') end
	elseif action=='BuyCar' and C.Cars[id] and interact(p,s,'Auto') then
		if s.d.cars[id] then message(p,'Already owned. Use Recall.'); return end
		if spend(s,C.Cars[id].price) then s.d.cars[id]=true; message(p,'Vehicle purchased: '..id..' — use Recall to spawn it.'); changed(p,s) else message(p,'Not enough cash.') end
	elseif action=='Tune' and C.Cars[id] and s.d.cars[id] and interact(p,s,'Auto') and type(extra)=='string' and C.Upgrades[extra] then
		local u=C.Upgrades[extra]; s.d.tuning[id]=s.d.tuning[id] or {}; local owned=s.d.tuning[id]
		if owned[extra] then message(p,'Upgrade already installed. Recall your car.'); return end
		if spend(s,u.price) then owned[extra]=true; message(p,'Installed '..u.name..' - recall your car to apply.'); changed(p,s) else message(p,'Not enough cash.') end
	elseif action=='Recall' and C.Cars[id] and s.d.cars[id] and interact(p,s,'Auto') then
		if clock()<(s.recallAt or 0) then message(p,'Garage is preparing your vehicle.'); return end
		s.recallAt=clock()+8
		local bridge=SS:FindFirstChild('MoggGarageSpawn')
		if bridge and bridge:IsA('BindableFunction') then
			local ok,result=pcall(function() return bridge:Invoke(p,id,s.d.tuning[id] or {}) end)
			if ok and result then message(p,'Your '..id..' is waiting on the nearby road.'); update:FireClient(p,'Car',result) else message(p,'No free road space. Try again.') end
		else message(p,'Garage bridge missing — install TrafficController 7.4.') end
	elseif (action=='Deposit' or action=='Withdraw') and interact(p,s,'Bank') then
		local value=tonumber(id); if not finite(value) or value<1 then return end; value=math.floor(value)
		if action=='Deposit' then if value>s.d.cash or s.d.bank+value>MAX_MONEY then return end; s.d.cash=s.d.cash-value; s.d.bank=s.d.bank+value
		else if value>s.d.bank or s.d.cash+value>MAX_MONEY then return end; s.d.bank=s.d.bank-value; s.d.cash=s.d.cash+value end; changed(p,s)
	elseif action=='Challenge' and interact(p,s,'Fight') then
		if s.wanted>0 or s.mission then message(p,'Finish your current recruitment attempt first.'); return end
		if clock()<(s.challengeAt or 0) then message(p,'The next fight is not ready yet.'); return end
		s.challengeAt=clock()+120; aura(s,30); startPursuit(p,s,math.max(2,wantedFromAura(s.aura)))
	end
end
request.OnServerEvent:Connect(function(p,action,id,extra)
	local s=states[p]; if not s or s.closing or type(action)~='string' or #action>32 then return end
	local now=clock(); s.tokens=math.min(24,(s.tokens or 24)+(now-(s.tokenAt or now))*15); s.tokenAt=now
	if s.tokens<1 then return end; s.tokens=s.tokens-1
	if action=='Sync' then if now-(s.lastSync or 0)>=.5 then s.lastSync=now; send(p,s) end; return end
	if action=='Ability' then if type(id)=='string' and #id<32 and vector(extra) then ability(p,s,id,extra) end; return end
	-- Onboarding preference only, never grants money, XP, equipment or mission credit.
	if action=='TutorialDone' then
		if not s.d.tutorialDone then s.d.tutorialDone=true; changed(p,s) else send(p,s) end
		return
	end
	if now-(s.lastTransaction or 0)<.18 then return end; s.lastTransaction=now
	transact(p,s,action,id,extra)
end)
local function onCharacter(p,s,char)
	local h=char:WaitForChild('Humanoid',10); local r=char:WaitForChild('HumanoidRootPart',10); if not h or not r or p.Character~=char or s.closing then return end
	Jobs.release(p,s); Jobs.clearPose(p,s); s.jobPoseUntil=0; s.spawnProtect=clock()+12; s.disruptedUntil=0; s.retaliate={}; s.energy=100; s.shieldUntil=0; s.buffUntil=0; s.slowUntil=0; s.dodgeUntil=0; s.counterUntil=0; s.counterEarnedAt=nil; s.actionUntil=0; s.lastDamageAt=clock(); s.lastHit=nil; s.vehicleExitGrace=0; s.baseWalkSpeed=h.WalkSpeed; applyPerks(p,s)
	h.Died:Connect(function()
		if s.closing or p.Character~=char then return end
		local now=clock(); local last=s.lastHit; local attacker=last and last.player; local killer=attacker and states[attacker]
		local hadBounty=Bounty.active(s,now)
		local eligible=last and now-last.time<12 and killer and attacker~=p and not killer.closing and not isSafe(r.Position)
		if hadBounty and eligible then
			local reward=Bounty.claim(p,s,attacker,killer,last,h.MaxHealth,now)
			if reward>0 then
				Jobs.progressEvent(attacker,killer,'pvp',120)
				message(attacker,'BOUNTY CLAIMED: '..p.Name..' +$'..reward..' / +120 XP'); changed(attacker,killer)
				message(p,'Bounty claimed. Unsecured raid loot lost.')
			else message(attacker,'Bounty not paid: contribution or repeat-target limit.') end
		elseif not hadBounty and s.wanted==0 and eligible then
			local fair=Bounty.power(killer)-Bounty.power(s)<2
			if fair then
				local candidates={}
				for _,slot in ipairs(C.Slots) do local id=s.d.equipped[slot]; local i=C.Items[id]; if i and i.tier>1 and own(s,id) and not s.d.insured[id] then candidates[#candidates+1]=id end end
				if #candidates>0 then
					local id=candidates[rng:NextInteger(1,#candidates)]
					if addDrop(id,r.Position,p.UserId,attacker.UserId) then
						s.d.owned[id]=nil; s.d.insured[id]=nil; fallbackEquip(s,C.Items[id].slot); message(p,'Dropped '..C.Items[id].name)
					end
				end
				killer.pvpRewards=killer.pvpRewards or {}; local reward=now>(killer.pvpRewards[p.UserId] or 0) and mogCash(killer,120) or 0; killer.pvpRewards[p.UserId]=now+60
				aura(killer,8); killer.d.wins+=1
				if reward>0 then Jobs.progressEvent(attacker,killer,'pvp',60) end
				message(attacker,'PvP victory! +$'..reward..(reward>0 and ' / +60 XP' or '')); changed(attacker,killer)
			else aura(killer,8); message(attacker,'Uneven fight: no loot or cash reward.'); changed(attacker,killer) end
		end
		s.bounty=nil; s.raidPoliceAt=nil; s.raidPoliceHeat=nil
		Jobs.cancel(p,s,'Job failed: you were defeated.')
		s.lastHit=nil; s.energy=100; s.contractEnd=nil
		if s.wanted>0 then endPursuit(p,s,false) else s.aura=math.max(0,s.aura-8); changed(p,s) end
	end)
	-- Wait briefly for Roblox avatar accessories/scales to be applied.
	task.delay(.8,function() if states[p]==s and p.Character==char then appearance(p,s) end end)
end
local function playerAdded(p)
	if states[p] or loading[p] then return end
	loading[p]=true
	p:SetAttribute('MoggProfileStatus','Loading')
	local ok,d,persist=pcall(load,p)
	loading[p]=nil
	if not ok then
		warn('[Mogg 2.5] Profile load error for',p.UserId,tostring(d))
		d=nil -- Unexpected load errors must never replace a saved profile with defaults.
	end
	if not d then p:SetAttribute('MoggProfileStatus','Load failed') end
	if not d then if p.Parent==Players then p:Kick('Unable to safely load Mogg profile. Please rejoin.') end; return end
	local pendingCapture
	if d.pendingPursuit then
		local fine,lost=confiscate(d); pendingCapture={cash=fine,items=lost,id=tostring(clock())}
		d.protectionExpires=0
	end
	d.mission=false
	local s={d=d,persist=persist,aura=0,energy=100,wanted=0,pursuitEnd=0,mission=d.mission==true,cooldowns={},lastSave=clock(),tokens=24,tokenAt=clock(),spawnProtect=clock()+8}
	if p.Parent~=Players then save(p,s,true); return end
	if pendingCapture then s.capture=pendingCapture; s.captureUntil=clock()+6 end
	states[p]=s; p:SetAttribute('MoggProfileStatus','Ready'); p:SetAttribute('MoggSaveStatus',persist and (studio and 'TEST SAVED' or 'SAVED') or 'SESSION ONLY'); print('[Mogg 2.5] Profile ready:',p.Name); setLeader(p,s)
	p.CharacterAdded:Connect(function(char) onCharacter(p,s,char) end)
	if p.Character then task.spawn(onCharacter,p,s,p.Character) end
	changed(p,s)
end
local function startPlayer(p)
	local ok,err=xpcall(function() playerAdded(p) end,debug.traceback)
	if not ok then loading[p]=nil; p:SetAttribute('MoggProfileStatus','Initialization error'); warn('[Mogg 2.5] Player initialization:',err) end
end
Players.PlayerAdded:Connect(startPlayer)
for _,p in ipairs(Players:GetPlayers()) do task.spawn(startPlayer,p) end
Players.PlayerRemoving:Connect(function(p)
	local s=states[p]; if not s then return end
	s.closing=true; Jobs.release(p,s); Jobs.leaveRoom(p,s,false); Jobs.clearPose(p,s); clearPolice(p); Jobs.policeForget(s); save(p,s,true); states[p]=nil
end)
game:BindToClose(function()
	local pending=0
	for p,s in pairs(states) do if not s.closing then s.closing=true; pending=pending+1; task.spawn(function() save(p,s,true); pending=pending-1 end) end end
	local untilTime=clock()+25; while pending>0 and clock()<untilTime do task.wait(.1) end
end)
-- NPC AI: one bounded simulation loop; police pathfinding is limited to 2 concurrent jobs.
local jobs=0
local function pathTo(n,target)
	if jobs>=2 or n.pathBusy or clock()<(n.pathAt or 0) then return end
	n.pathAt=clock()+2.1; n.pathBusy=true; jobs=jobs+1
	task.spawn(function()
		local ok,waypoints=pcall(function()
			local path=PFS:CreatePath({AgentRadius=1.1,AgentHeight=4.5,AgentCanJump=false,WaypointSpacing=5})
			path:ComputeAsync(n.pos+Vector3.new(0,.15,0),target)
			return path.Status==Enum.PathStatus.Success and path:GetWaypoints() or nil
		end)
		if npcs[n.model] then n.pathBusy=false; if ok and waypoints then n.waypoints=waypoints; n.waypoint=2 end end
		jobs=math.max(0,jobs-1)
	end)
end
-- Predict ordinary movement only for a short, bounded lead. Never track after lock.
local function policeLead(r,target,seconds)
	local v=flat(r.AssemblyLinearVelocity)
	if v.Magnitude>24 then v=v.Unit*24 end
	return target+v*seconds
end
-- Move during melee windup, with the same ground and obstacle checks as pursuit.
local function policeLunge(n,goal,dt,speed,ignore)
	local delta=flat(goal-n.pos); local d=delta.Magnitude
	if d<2.6 then return end
	local dir=delta.Unit; local step=math.min(speed*dt,d-2.6)
	local from=n.pos+Vector3.new(0,2.4*n.scale,0)
	if not lineClear(from,from+dir*(step+1),ignore) then return end
	local nextPos=n.pos+dir*step; local y=floorAt(nextPos)
	if y and math.abs(y-n.pos.Y)<=2.5 then n.pos=Vector3.new(nextPos.X,y,nextPos.Z); n.dir=dir end
end
-- Ground-level sweep points: choose open ground in rotating sectors instead
-- of repeatedly choosing random points inside solid buildings.
function Jobs.sweepGoal(n,intel,radius)
	local params=OverlapParams.new()
	params.FilterType=Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances={actors,lootRoot,stations}
	params.RespectCanCollide=true; params.MaxParts=16
	n.searchSector=(n.searchSector or rng:NextInteger(0,7))+1
	for attempt=1,16 do
		local angle=((n.searchSector+math.floor((attempt-1)/2))%8)*math.pi/4+rng:NextNumber(-.24,.24)
		local distance=attempt%2==1 and radius*.7 or radius*.35
		local sample=intel+Vector3.new(math.cos(angle)*distance,0,math.sin(angle)*distance)
		local y=floorAt(sample)
		if y then
			local goal=Vector3.new(sample.X,y,sample.Z)
			local free=true
			for _,obj in ipairs(W:GetPartBoundsInBox(CFrame.new(goal+Vector3.new(0,2.4,0)),Vector3.new(3,4,3),params)) do
				if obj.CanCollide and obj.Position.Y+obj.Size.Y/2>y+.35 then free=false; break end
			end
			if free then return goal end
		end
	end
	-- Real sidewalk routes are a reliable alternative when terrain samples fail.
	local best,score=nil,math.huge
	for _,route in ipairs(routes) do
		local d=flat(route.mid-intel).Magnitude
		if d>15 and d<radius and flat(route.mid-n.pos).Magnitude>8 then
			local v=math.abs(d-radius*.65)+rng:NextNumber(0,25)
			if v<score then best,score=route.mid,v end
		end
	end
	return best or intel
end
local function policeStep(n,dt)
	local owner=n.owner; local s=states[owner]; local char,h,r=rig(owner)
	if not s or s.wanted==0 or not r or s.closing then destroyNPC(n); return end
	local actual=posOf(owner); local now=clock()
	local role=n.role or PoliceRoles.Recruiter
	local from=n.pos+Vector3.new(0,2.4*n.scale,0)
	local actualDelta=flat(actual-n.pos); local actualDist=actualDelta.Magnitude
	local clear=actualDist<=math.max(55,role.range+12) and math.abs(actual.Y-n.pos.Y)<15 and (actualDist<12 or unit(actualDelta):Dot(unit(flat(n.dir)))>-.45) and lineClear(from,actual,excludes(nil,owner))
	if clear then Jobs.policeSight(owner,s,actual,now,actualDist<7) end
	if not clear then
		-- Search only the last reported position and local sweep points. The
		-- player's real position is used above only for the visibility test.
		n.windupAt=nil; n.windupTarget=nil; n.model:SetAttribute('Windup',false)
		local intel=s.policeIntel or Jobs.policeStation()
		local goal=intel
		local radius=100+s.wanted*15
		if s.policePhase=='search' and (flat(intel-n.pos)).Magnitude<radius then
			if not n.searchGoal or flat(n.searchGoal-n.pos).Magnitude<5 or not n.searchAnchor or flat(intel-n.searchAnchor).Magnitude>12 or now>=(n.searchGoalUntil or 0) then
				n.searchGoal=Jobs.sweepGoal(n,intel,radius)
				n.searchAnchor=intel; n.searchGoalUntil=now+24; n.waypoints=nil; n.pathAt=0
			end
			goal=n.searchGoal
		else n.searchGoal=nil end
		local floor=floorAt(goal)
		if floor then goal=Vector3.new(goal.X,floor,goal.Z) end
		local delta=flat(goal-n.pos); local distance=delta.Magnitude
		if distance<3 then n.dir=Vector3.new(math.cos(now),0,math.sin(now)); pose(n,0); return end
		local direction=unit(delta); local ignore=excludes(nil,owner)
		if not lineClear(from,goal+Vector3.new(0,2,0),ignore) then
			local wp=n.waypoints and n.waypoints[n.waypoint or 2]
			if wp and flat(wp.Position-n.pos).Magnitude<2 then n.waypoint=n.waypoint+1; wp=n.waypoints[n.waypoint] end
			if wp then direction=unit(flat(wp.Position-n.pos)) else pathTo(n,goal); pose(n,0); return end
		else n.waypoints=nil end
		local step=math.min(role.speed*dt*.95,distance)
		local proposed=n.pos+direction*step
		if lineClear(from,from+direction*(step+1),ignore) then
			local y=floorAt(proposed)
			if y and math.abs(y-n.pos.Y)<2.5 then n.pos=Vector3.new(proposed.X,y,proposed.Z); n.dir=direction; pose(n,now*role.speed*.5) end
		else
			-- Try a short lateral step rather than repeatedly throwing away a
			-- valid path on the corner of a building.
			local side=Vector3.new(-direction.Z,0,direction.X); local moved=false
			for _,v in ipairs({side,-side}) do
				local q=n.pos+v*step; local y=floorAt(q)
				if y and math.abs(y-n.pos.Y)<2.5 and lineClear(from,from+v*(step+1),ignore) then n.pos=Vector3.new(q.X,y,q.Z); n.dir=v; pose(n,now*role.speed*.5); moved=true; break end
			end
			if not moved then n.waypoints=nil; pathTo(n,goal); pose(n,0) end
		end
		return
	end
	n.searchGoal=nil
	local target=actual; local targetCenter=actual; local delta=actualDelta; local dist=actualDist
	local attackRange=role.range
	if now<(n.staggerUntil or 0) then pose(n,0); return end
	local ignore=excludes(nil,owner)
	local protected=now<math.max(s.spawnProtect or 0,s.vehicleExitGrace or 0)
	local inRange=clear and dist<attackRange and math.abs(target.Y-n.pos.Y)<12 and not protected
	if n.windupAt then
		local kind=n.windupKind or role.kind; local radius=n.windupRadius or role.radius
		local closeAttack=kind=='melee' or kind=='rush'
		local locked=n.windupTarget
		-- Pursue during the tell, then commit to the announced strike.
		if closeAttack and not protected then
			local goal=locked or policeLead(r,targetCenter,.15)
			policeLunge(n,goal,dt,role.speed+(kind=='rush' and 7 or 3),ignore)
		end
		if not locked then
			n.dir=unit(flat(targetCenter-n.pos)); pose(n,closeAttack and now*12 or 0)
			if now<n.windupAt then return end
			local delay=closeAttack and .25 or .34
			locked=carFor(h) and targetCenter or policeLead(r,targetCenter,delay)
			local lockOrigin=n.pos+Vector3.new(0,2.4*n.scale,0)
			-- A prediction must not extend through a wall.
			if not lineClear(lockOrigin,locked,ignore) then locked=targetCenter end
			n.windupTarget=locked; n.windupAt=now+delay
			s.nextPoliceWindup=math.max(s.nextPoliceWindup or 0,n.windupAt+.08)
			effect(kind=='laser' and 'PoliceAimLock' or kind=='disrupt' and 'PoliceDisruptLock' or 'PoliceAreaLock',lockOrigin,locked,radius)
			return
		end
		n.dir=unit(flat(locked-n.pos)); pose(n,closeAttack and now*12 or 0)
		if now<n.windupAt then return end
		n.windupAt=nil; n.windupTarget=nil; n.model:SetAttribute('Windup',false); n.attackAt=now+role.interval
		local strikeFrom=n.pos+Vector3.new(0,2.4*n.scale,0)
		local strikeDist=flat(targetCenter-n.pos).Magnitude
		local canStrike=not protected and strikeDist<=attackRange+2 and math.abs(targetCenter.Y-n.pos.Y)<10
			and lineClear(strikeFrom,targetCenter,ignore) and lineClear(strikeFrom,locked,ignore)
		if canStrike and now>=(s.nextPoliceStrike or 0) then
			local damage=role.damage+(n.level-1)*1.8
			local hit
			if kind=='laser' then
				hit=inWarningLine(strikeFrom,locked,targetCenter,radius)
			else
				hit=flat(targetCenter-locked).Magnitude<=radius and math.abs(targetCenter.Y-locked.Y)<7
				if closeAttack then hit=hit and strikeDist<=radius+2.5 end
			end
			if hit then
				s.nextPoliceStrike=now+math.max(.36,.68-s.wanted*.045)
				local applied=playerDamage(nil,owner,damage,delta,(kind=='area' and 17 or kind=='rush' and 10 or 0))
				if applied and kind=='disrupt' and not carFor(h) and h.Health>0 then
					s.energy=math.max(0,s.energy-22); s.disruptedUntil=now+1.8
					message(owner,'AURA DISRUPTED! Dodge and shield still work.'); send(owner,s)
				end
			end
			effect(kind=='laser' and 'PoliceLaser' or kind=='disrupt' and 'PoliceDisruptHit' or 'PoliceAreaHit',strikeFrom,locked,kind=='laser' and n.level or radius)
		end
		return
	end
	if inRange and now>=n.attackAt and now>=(s.nextPoliceWindup or 0) and now>=(s.nextPoliceStrike or 0) then
		local kind=role.kind; local radius=role.radius
		if kind=='commander' then
			n.attackCycle=(n.attackCycle or 0)+1
			kind=(n.attackCycle%2==1 or dist>21) and 'laser' or 'area'; radius=kind=='laser' and 5.2 or 11
		end
		local trackingTime=math.max(.25,role.windup-.30)
		s.nextPoliceWindup=now+role.windup+.18; n.windupAt=now+trackingTime; n.windupTarget=nil; n.windupKind=kind; n.windupRadius=radius; n.dir=unit(delta)
		n.model:SetAttribute('Windup',true); n.model:SetAttribute('AttackKind',kind)
		effect('PoliceWarn',from,targetCenter,n.level)
		pose(n,0); return
	end
	local wantedDistance=role.stand
	local direction=unit(delta)
	-- Cut off ordinary movement instead of following the player's previous position.
	if clear and not carFor(h) and dist>10 and (n.roleId=='Sprinter' or n.roleId=='Recruiter') then direction=unit(flat(policeLead(r,target,.35)-n.pos)) end
	-- Fast units circle; ranged units try to back away from close attackers.
	local strafing=false
	if clear and dist<wantedDistance then
		if n.roleId=='Sprinter' and dist>2.5 then direction=Vector3.new(-direction.Z,0,direction.X)*(n.strafeSide or 1); strafing=true
		elseif (n.roleId=='Hunter' or n.roleId=='Disruptor') and dist<wantedDistance*.55 then direction=-direction; strafing=true
		else pose(n,0); return end
	end
	if not clear then
		local wp=n.waypoints and n.waypoints[n.waypoint or 2]
		if wp and (flat(wp.Position-n.pos)).Magnitude<2 then n.waypoint=n.waypoint+1; wp=n.waypoints[n.waypoint] end
		if wp then direction=unit(flat(wp.Position-n.pos)) else pathTo(n,target) end
	else n.waypoints=nil end
	local speed=role.speed+(n.level-1)*.75; if now<(n.slowUntil or 0) then speed=speed*.45 end
	local separate=Vector3.zero
	for _,other in pairs(npcs) do if other~=n and other.police and other.owner==owner and not other.flight then local away=flat(n.pos-other.pos); local d=away.Magnitude; if d>.05 and d<4.5 then separate=separate+away.Unit*(1-d/4.5) end end end
	if separate.Magnitude>.01 then direction=unit(direction+separate*.65) end
	local step=strafing and speed*dt*.65 or math.min(speed*dt,math.max(0,dist-wantedDistance*.5)); local proposed=n.pos+direction*step
	if not lineClear(from,from+direction*(step+1),excludes(nil,owner)) then
		pathTo(n,target); local side=Vector3.new(-direction.Z,0,direction.X); local moved=false
		for _,v in ipairs({side,-side}) do if lineClear(from,from+v*(step+1),excludes(nil,owner)) then proposed=n.pos+v*step; direction=v; moved=true; break end end
		if not moved then pose(n,0); return end
	end
	local y=floorAt(proposed); if not y or math.abs(y-n.pos.Y)>2.5 then return end
	n.pos=Vector3.new(proposed.X,y,proposed.Z); n.dir=strafing and unit(delta) or direction; pose(n,now*speed*.6)
end
local function civilianStep(n,dt)
	if n.mogged and clock()-n.moggedAt>5 then destroyNPC(n); return end
	local r=n.route; if not r then destroyNPC(n); return end
	n.routeT=n.routeT+dt*n.speed*n.routeSign
	if n.routeT>=r.length then n.routeT=r.length; n.routeSign=-1 elseif n.routeT<=0 then n.routeT=0; n.routeSign=1 end
	n.pos=r.a:Lerp(r.b,n.routeT/r.length); n.dir=unit(flat(r.b-r.a))*n.routeSign; pose(n,clock()*n.speed*4)
end
local function nearestDistance(v,positions)
	local dist=math.huge; for _,pos in ipairs(positions) do dist=math.min(dist,(pos-v).Magnitude) end; return dist
end
local function spawnCivilians(positions)
	if #positions==0 or #routes==0 then return end
	local used={}; local civ=0
	for _,n in pairs(npcs) do if not n.police then
			if not n.flight and (nearestDistance(n.pos,positions)>175 or not n.route or not routeKeys[n.route.key]) then destroyNPC(n)
			else civ=civ+1; if n.route then used[n.route.key]=true end end
		end end
	local target=math.min(MAX_CIVILIANS,math.max(14,#positions*12))
	if civ>=target then return end
	local candidates={}
	for _,r in ipairs(routes) do local d=nearestDistance(r.mid,positions); if not used[r.key] and d<145 and d>9 then candidates[#candidates+1]={r=r,d=d+rng:NextNumber(0,26)} end end
	table.sort(candidates,function(a,b) return a.d<b.d end)
	local made=0
	for _,v in ipairs(candidates) do
		if civ>=target or made>=5 then break end
		local r=v.r; local pos=r.a:Lerp(r.b,rng:NextNumber(.15,.85)); local tooClose=false
		for _,n in pairs(npcs) do if not n.police and (n.pos-pos).Magnitude<7 then tooClose=true; break end end
		if not tooClose then local n=createNPC(pos,r,nil,1); n.routeT=(pos-r.a).Magnitude; n.routeSign=rng:NextNumber()<.5 and -1 or 1; civ=civ+1; made=made+1 end
	end
end
-- Each building has a fixed security roster based on its highest raid heat.
-- The same guards exist before activation; no new reinforcements on raid start.
function Jobs.guardProfile(kind)
	local heat=0
	for _,def in pairs(C.Jobs) do
		if def.crime and def.site==kind then heat=math.max(heat,def.heat or 0) end
	end
	return heat>=50 and 4 or heat>=30 and 3 or 2, heat>=50 and 95 or heat>=30 and 80 or 65
end
function Jobs.clearRoomNPCs(p,room)
	for _,n in pairs(npcs) do
		if n.owner==p and n.room==room then
			if n.roomPolice then destroyNPC(n)
			elseif n.security then
				n.owner=nil; n.callAt=nil; n.attacked=nil; n.radioInterruptAt=nil
				n.model:SetAttribute('MoggPoliceTarget',nil); n.label.Text='SECURITY '..math.ceil(n.hp)
				n.model:SetAttribute('RadioCalling',false)
			end
		end
	end
	room.restockAt=clock()+12
end
do
	local function makeGuard(room,i,owner)
		local side=i%2==0 and 1 or -1
		local z=i<=2 and -room.d*.15 or -room.d*.28
		local x=side*math.min(5,room.w*.16)
		local pos=room.cf:PointToWorldSpace(Vector3.new(x,0,z))
		local n=createNPC(pos,nil,owner,1,'Recruiter',true)
		n.security=true; n.room=room; n.guardSlot=i; n.model.Name='SECURITY'; n.model:SetAttribute('RaidSecurity',true)
		local _,hp=Jobs.guardProfile(room.kind)
		n.hp=hp; n.maxHp=hp; n.model:SetAttribute('Health',hp); n.model:SetAttribute('MaxHealth',hp)
		n.label.Text='SECURITY '..hp; n.model:SetAttribute('RadioCalling',false)
		n.patrol={Vector3.new(x,0,z),Vector3.new(x,0,-room.d*.27),Vector3.new(side*2,0,-room.d*.27),Vector3.new(side*2,0,room.d*.13),Vector3.new(x,0,room.d*.13)}; n.patrolIndex=i%#n.patrol+1
		for _,name in ipairs({'Torso','ArmL','ArmR','Hair'}) do if n.pieces[name] then n.pieces[name].p.Color=Color3.fromRGB(39,44,55) end end
		return n
	end
	local function roster(room)
		local guards={}
		for _,n in pairs(npcs) do if n.security and n.room==room then guards[n.guardSlot or 1]=n end end
		return guards
	end
	local function ensureRoster(room)
		local guards=roster(room)
		local total=Jobs.guardProfile(room.kind)
		for i=1,total do if not guards[i] then guards[i]=makeGuard(room,i,nil) end end
		return guards,total
	end
	function Jobs.spawnRoomGuards(p,s,j,room)
		local guards,total=ensureRoster(room)
		for _,n in pairs(guards) do
			n.owner=p; n.callAt=nil; n.attacked=nil; n.radioInterruptAt=nil
			n.model:SetAttribute('MoggPoliceTarget',p.UserId); n.model:SetAttribute('RadioCalling',false)
		end
		j.securityAlive=total; j.securityTotal=total; j.radioCaller=nil; j.callRemaining=nil; j.radioReady=clock()+2
	end
	function Jobs.idleSecurity(dt)
		local positions={}
		for _,p in ipairs(Players:GetPlayers()) do local pos=posOf(p); if pos then positions[#positions+1]=pos end end
		for _,shop in ipairs(shops) do
			local room=shop.room
			if room and not room.active then
				local near=false
				for _,pos in ipairs(positions) do if (pos-room.center).Magnitude<100 then near=true; break end end
				if near then
					local guards=roster(room)
					if clock()>=(room.restockAt or 0) then guards=ensureRoster(room) end
					for _,guard in pairs(guards) do
						local target=room.cf:PointToWorldSpace(guard.patrol[guard.patrolIndex]); local move=flat(target-guard.pos)
						if move.Magnitude<.8 then guard.patrolIndex=guard.patrolIndex%#guard.patrol+1
						else
							local dir=move.Unit; local nextPos=guard.pos+dir*math.min(move.Magnitude,dt*3.5)
							if lineClear(guard.pos+Vector3.new(0,2,0),nextPos+Vector3.new(0,2,0),{actors}) then guard.pos=nextPos; guard.dir=dir; pose(guard,clock()*6)
							else guard.patrolIndex=guard.patrolIndex%#guard.patrol+1 end
						end
					end
				else
					-- No one can inspect this room; release inactive NPCs to bound server load.
					for _,guard in pairs(roster(room)) do destroyNPC(guard) end
				end
			end
		end
	end
end
function Jobs.securityStep(p,s,now,dt)
	local j=s.job; local room=s.raidRoom
	if s.raidPoliceAt and now>=s.raidPoliceAt then
		local heat=s.raidPoliceHeat or 30; s.raidPoliceAt=nil; s.raidPoliceHeat=nil
		if j and C.Jobs[j.id].crime then j.alarmed=true; j.escaped=false end
		Jobs.alarm(p,s,math.max(20,heat))
		if j and C.Jobs[j.id].crime and not room then j.deadline=math.max(j.deadline,now+270+math.max(25,math.ceil(j.distance/28)+15)) end
		if j and j.lootTaken and not s.bounty then Bounty.begin(p,s,j,now) end
		if room then
			for i=1,2 do local n=createNPC(room.cf:PointToWorldSpace(Vector3.new(i==1 and -3 or 3,0,room.d/2-4)),nil,p,math.max(1,s.wanted),'Recruiter'); n.roomPolice=true; n.room=room; n.label.Text='POLICE RESPONSE' end
		end
		message(p,'POLICE HAVE ARRIVED - you can still complete the raid.'); send(p,s)
	end
	if not room or not j then return end
	local _,h,r=rig(p); if not r then return end
	local alive=0; local remaining=nil; local alerted=j.radioCalled==true
	-- Only one guard operates the radio at a time. Others guard the room.
	if j.radioCaller and not npcs[j.radioCaller.model] then j.radioCaller=nil; j.radioReady=now+4 end
	for _,n in pairs(npcs) do if n.owner==p and n.room==room and (n.security or n.roomPolice) then
		if n.security then alive+=1 end
		local delta=flat(r.Position-n.pos); local d=delta.Magnitude
		local inside=room.cf:PointToObjectSpace(r.Position); local restricted=math.abs(inside.X)<room.w/2 and inside.Z<0 and inside.Z>-room.d/2 and inside.Y<10
		local sees=d<22 and (d<7 or unit(delta):Dot(unit(flat(n.dir)))>-.35) and lineClear(n.pos+Vector3.new(0,3,0),r.Position,excludes(p,nil))
		if n.roomPolice and sees then Jobs.policeSight(p,s,r.Position,now,d<7) end
		if n.security and not alerted and not j.radioCaller and now>=(j.radioReady or 0) and ((restricted and sees) or n.attacked) then
			local duration=14+4*(j.securityTotal or 2)
			n.callAt=now+duration; j.radioCaller=n; j.callRemaining=duration
			n.model:SetAttribute('RadioCalling',true)
			message(p,'SECURITY CALLING - stop the caller in '..duration..'s!'); send(p,s)
		end
		if n.callAt and not alerted then
			remaining=math.min(remaining or math.huge,math.max(0,n.callAt-now))
			n.label.Text='CALLING '..string.format('%.1fs',math.max(0,n.callAt-now))
			if now>=n.callAt then
				j.radioCalled=true; alerted=true; j.callRemaining=nil; j.radioCaller=nil; n.callAt=nil; n.model:SetAttribute('RadioCalling',false); s.raidPoliceAt=now+20; s.raidPoliceHeat=C.Jobs[j.id].heat
				message(p,'RADIO CALL SENT - POLICE ETA 20s'); send(p,s)
			end
		else
			local chasing=n.roomPolice or (n.security and sees and (alerted or n.attacked or (restricted and j.radioCaller~=nil)))
			local target=chasing and r.Position or room.cf:PointToWorldSpace(n.patrol[n.patrolIndex])
			local move=flat(target-n.pos)
			if not chasing and move.Magnitude<1 then n.patrolIndex=n.patrolIndex%#n.patrol+1
			elseif move.Magnitude>.5 and (not chasing or d>4) then
				local dir=move.Unit; local nextPos=n.pos+dir*math.min(move.Magnitude,dt*(chasing and 15 or 5))
				local localPos=room.cf:PointToObjectSpace(nextPos)
				if math.abs(localPos.X)<room.w/2-1.5 and math.abs(localPos.Z)<room.d/2-1.5 and lineClear(n.pos+Vector3.new(0,2,0),nextPos+Vector3.new(0,2,0),{actors}) then n.pos=nextPos; n.dir=dir; pose(n,now*6) else if not chasing then n.patrolIndex=n.patrolIndex%#n.patrol+1 end end
			end
			if chasing and d<6 and sees and now>=(n.attackAt or 0) then
				n.attackAt=now+1.6; playerDamage(nil,p,n.roomPolice and 15 or 12,unit(delta),0,nil)
			end
			if n.security then n.label.Text='SECURITY '..math.ceil(n.hp); n.model:SetAttribute('RadioCalling',false) end
		end
	end end
	j.securityAlive=alive; j.callRemaining=not alerted and remaining or nil
end
local function spawnPolice(p,s)
	if s.raidRoom then return end
	local pos=s.policeIntel; if not pos or s.wanted==0 or clock()<(s.nextPolice or 0) then return end
	local policeCount=0; for _,n in pairs(npcs) do if n.police and not n.security and not n.roomPolice then policeCount=policeCount+1 end end
	local _,h=rig(p); local driving=carFor(h)~=nil
	local footPressure=not driving and clock()<(s.footPressureUntil or 0)
	local cap=driving and math.min(5,s.wanted+1) or math.min(7,s.wanted+1+(s.wanted>=3 and 1 or 0))
	if policeCount>=MAX_POLICE or policeFor(p)>=cap then return end
	s.nextPolice=clock()+(s.policePhase=='search' and 6 or footPressure and 1.15 or math.max(1.8,4.7-s.wanted*.5))
	local counts={}
	for _,n in pairs(npcs) do if n.police and n.owner==p and not n.flight then counts[n.roleId or 'Recruiter']=(counts[n.roleId or 'Recruiter'] or 0)+1 end end
	local pool=s.wanted==1 and {'Recruiter'} or s.wanted==2 and {'Recruiter','Hunter','Sprinter'} or s.wanted==3 and {'Recruiter','Hunter','Sprinter','Juggernaut'} or s.wanted==4 and {'Hunter','Sprinter','Juggernaut','Disruptor'} or {'Hunter','Sprinter','Juggernaut','Disruptor','Commander'}
	local roleId=nil; local best=math.huge
	for _,id in ipairs(pool) do
		if id~='Commander' or not counts.Commander then
			local score=(counts[id] or 0)*3+rng:NextNumber()
			if id=='Commander' and not driving then score-=1 end
			if footPressure and (id=='Juggernaut' or id=='Disruptor') then score-=.5 end
			if score<best then best=score; roleId=id end
		end
	end
	roleId=roleId or 'Hunter'
	-- Station dispatch is retained when the incident is nearby. Farther away,
	-- a district patrol responds from public sidewalks around the REPORTED area,
	-- never from the hidden player's current coordinates.
	local options={}; local station=Jobs.policeStation()
	local localResponse=flat(station-pos).Magnitude>110 or s.policePhase=='search' or policeFor(p)>0
	for _,route in ipairs(routes) do
		local at=route.mid; local d=flat(at-pos).Magnitude
		if localResponse then
			if d>=45 and d<=120 then options[#options+1]=at end
		else
			local ds=flat(at-station).Magnitude
			if ds<95 and d>=30 then options[#options+1]=at end
		end
	end
	if #options==0 then
		for _,route in ipairs(routes) do if flat(route.mid-pos).Magnitude>=35 then options[#options+1]=route.mid end end
	end
	if #options==0 then return end
	local actual=posOf(p) -- used ONLY to avoid visible close-range spawning
	local sector=rng:NextNumber(0,math.pi*2)
	local reference=localResponse and pos+Vector3.new(math.cos(sector)*75,0,math.sin(sector)*75) or station
	table.sort(options,function(a,b) return flat(a-reference).Magnitude<flat(b-reference).Magnitude end)
	local candidateCount=math.min(24,#options)
	for i=1,candidateCount do
		local at=options[i]; local free=true
		for _,n in pairs(npcs) do if (n.pos-at).Magnitude<8 then free=false; break end end
		if actual and flat(at-actual).Magnitude<24 then free=false end
		if actual and flat(at-actual).Magnitude<65 and lineClear(actual,at+Vector3.new(0,2.4,0),excludes(p,nil)) then free=false end
		if free then
			local n=createNPC(at,nil,p,s.wanted,roleId)
			n.strafeSide=rng:NextInteger(0,1)==0 and -1 or 1; n.dir=unit(flat(pos-at)); return
		end
	end
end
local policeCarAttack={}
local function updatePoliceCars(spawnPass)
	local bridge=SS:FindFirstChild('MoggPoliceTraffic'); local traffic=W:FindFirstChild('MoggTraffic'); if not bridge or not traffic then return end
	local now=clock(); local seen={}
	if spawnPass then for p,s in pairs(states) do
			local _,h=rig(p); local car=carFor(h)
			local driving=car~=nil and car:GetAttribute('VehicleMode')=='Player'
			local boxed=driving and car:GetAttribute('PoliceBoxed')==true
			if boxed and not s.policeBoxNotice then message(p,'VEHICLE BLOCKED! Press F to exit and fight or escape.'); s.policeBoxNotice=true
			elseif not boxed then s.policeBoxNotice=false end
			if s.wanted>0 and not s.raidRoom and not s.closing and h then
				-- Entering a car calls reinforcements on the next one-second update.
				-- TrafficController validates actual seat occupancy and enforces the fleet limits.
				if driving and not s.pursuitDriving then s.nextPoliceCar=now end
				if (driving or s.wanted>=2) and now>=(s.nextPoliceCar or 0) then
					s.nextPoliceCar=now+(s.policePhase=='search' and 8 or driving and 2 or 7); bridge:Fire('Spawn',p,s.wanted)
				end
				s.pursuitDriving=driving
			else s.pursuitDriving=false end
		end end
	for _,m in ipairs(traffic:GetChildren()) do
		if m:IsA('Model') and m.PrimaryPart and m:GetAttribute('MoggPoliceTarget') and (m:GetAttribute('MoggPoliceHealth') or 0)>0 then
			local target=Players:GetPlayerByUserId(m:GetAttribute('MoggPoliceTarget'))
			local s=target and states[target]; local pos=target and posOf(target); seen[m]=true
			if s and s.wanted>0 and pos then
				local from=m.PrimaryPart.Position+Vector3.new(0,2,0); local distance=(pos-from).Magnitude
				local attack=policeCarAttack[m] or {ready=0}; policeCarAttack[m]=attack
				local ignore=excludes(nil,target); ignore[#ignore+1]=m
				local _,targetHum,targetRoot=rig(target)
				local targetCar=carFor(targetHum)
				local delta=flat(pos-from)
				local visual=targetHum~=nil and distance<=85 and (distance<18 or unit(delta):Dot(unit(flat(m.PrimaryPart.CFrame.LookVector)))>-.45) and lineClear(from,pos,ignore)
				m:SetAttribute('MoggPoliceSight',visual)
				if visual then Jobs.policeSight(target,s,pos,now,false) end
				if not visual then attack.windup=nil; attack.target=nil; continue end
				if targetCar and not spawnPass then continue end
				local valid=distance<(targetCar and 42 or 34) and now>=math.max(s.spawnProtect or 0,s.vehicleExitGrace or 0)
				local level=m:GetAttribute('MoggPoliceLevel') or 2
				if attack.windup then
					if now>=attack.windup then
						local warned=attack.target or pos; attack.windup=nil; attack.target=nil; attack.ready=now+(targetCar and 1.35 or 2.25)
						if valid and now>=(s.nextPoliceStrike or 0) then
							s.nextPoliceStrike=now+.85
							if lineClear(from,warned,ignore) and inWarningLine(from,warned,pos,targetCar and 8 or 5.8) then playerDamage(nil,target,targetCar and (19+level*4) or (7+level*1.5)) end
							effect('PoliceLaser',from,warned,level)
						end
					end
				elseif valid and now>=attack.ready and now>=(s.nextPoliceWindup or 0) then
					local delay=targetCar and .8 or .46
					s.nextPoliceWindup=now+delay+.12; attack.windup=now+delay
					local predicted=not targetCar and targetRoot and policeLead(targetRoot,pos,delay) or pos
					attack.target=lineClear(from,predicted,ignore) and predicted or pos
					effect(targetCar and 'PoliceWarnRanged' or 'PoliceAimLock',from,attack.target,targetCar and level or 5.8)
				end
			end
		end
	end
	for m in pairs(policeCarAttack) do if not seen[m] then policeCarAttack[m]=nil end end
end
local previousCars={}
local function carSweeps(dt)
	local traffic=W:FindFirstChild('MoggTraffic'); local sweeps={}; local seen={}
	if traffic then for _,m in ipairs(traffic:GetChildren()) do
			if m:IsA('Model') and m:GetAttribute('MoggVehicle') and m:GetAttribute('VehicleMode')=='Player' then
				local b=m.PrimaryPart; local seat=m:FindFirstChild('DriverSeat'); local occupant=seat and seat.Occupant
				local driver=occupant and Players:GetPlayerFromCharacter(occupant.Parent)
				if b and driver and states[driver] then
					local current=b.Position; local old=previousCars[m] or current; previousCars[m]=current; seen[m]=true
					local speed=m:GetAttribute('Speed') or 0; local delta=flat(current-old)
					if speed>=7 and delta.Magnitude<math.max(18,dt*90) then sweeps[#sweeps+1]={driver=driver,old=old,pos=current,delta=delta,cf=b.CFrame,size=b.Size,speed=speed} end
				end
			end
		end end
	for m in pairs(previousCars) do if not seen[m] then previousCars[m]=nil end end
	return sweeps
end
local function vehicleImpact(n,sweeps)
	if n.flight then return end
	for _,c in ipairs(sweeps) do
		if math.abs(n.pos.Y-c.pos.Y)<5 then
			local d2=c.delta:Dot(c.delta); local u=d2>.0001 and math.clamp(flat(n.pos-c.old):Dot(c.delta)/d2,0,1) or 1
			local centre=c.old:Lerp(c.pos,u); local lp=c.cf:VectorToObjectSpace(n.pos-centre)
			if math.abs(lp.X)<c.size.X/2+.8 and math.abs(lp.Z)<c.size.Z/2+.8 then
				local dir=d2>.0025 and unit(c.delta) or c.cf.LookVector
				local s=states[c.driver]
				if n.police then
					if n.owner==c.driver and s and clock()>(n.carHitAt or 0) then
						n.carHitAt=clock()+1; hitPolice(c.driver,s,n,math.min(55,c.speed*.9),dir,35)
					end
				else
					knockNPC(n,dir,12+c.speed*.55,true)
					if s then aura(s,2) end
				end
				return
			end
		end
	end
end
-- Car theft is authoritative: a player actually seated in a traffic car for 25s can
-- acquire that vehicle model as a stolen garage license once, raising Status and Aura.
-- Auto-lock arcade weapons target only the driver's own active police pursuers.
local function vehicleWeapon(p,s,now)
	local _,h=rig(p); local car=carFor(h)
	if not car or car:GetAttribute('MoggGarageOwner')~=p.UserId or car:GetAttribute('VehicleMode')~='Player' or s.wanted<=0 or (s.captureUntil or 0)>now or now<(s.nextTurret or 0) then return end
	local seat=car:FindFirstChild('DriverSeat'); if not seat or seat.Occupant~=h then return end
	local weapon=car:GetAttribute('MoggTurret'); if weapon~='Laser' and weapon~='Pulse' then return end
	local emitter=car:FindFirstChild('AuraEmitter'); local origin=emitter and emitter.Position or car.PrimaryPart.Position+Vector3.new(0,3.4,0)
	local range=weapon=='Pulse' and 78 or 65; local damage=weapon=='Pulse' and 30 or 14
	s.nextTurret=now+(weapon=='Pulse' and 1.5 or .8)
	local best,dist,npc=nil,range,nil
	for _,n in pairs(npcs) do if n.police and n.owner==p and not n.flight and n.hp>0 then
			local at=n.pos+Vector3.new(0,2.4*n.scale,0); local d=(at-origin).Magnitude
			if d<dist and lineClear(origin,at,excludes(p,nil)) then best,dist,npc=at,d,n end
		end end
	local target=nil; local traffic=W:FindFirstChild('MoggTraffic')
	if traffic then for _,m in ipairs(traffic:GetChildren()) do if m:IsA('Model') and m.PrimaryPart and m:GetAttribute('MoggPoliceTarget')==p.UserId and (m:GetAttribute('MoggPoliceHealth') or 0)>0 then
				local at=m.PrimaryPart.Position+Vector3.new(0,1,0); local d=(at-origin).Magnitude; local ignore=excludes(p,nil); ignore[#ignore+1]=m
				if d<dist and lineClear(origin,at,ignore) then best,dist,target,npc=at,d,m,nil end
			end end end
	if not best then return end
	if target then
		local hp=target:GetAttribute('MoggPoliceHealth'); local left=math.max(0,hp-damage)
		target:SetAttribute('MoggPoliceHealth',left); target:SetAttribute('MoggVehicleHealth',left)
		update:FireClient(p,'Hit',best,math.min(hp,damage),left<=0)
		if left<=0 then local bridge=SS:FindFirstChild('MoggPoliceTraffic'); if bridge then bridge:Fire('Defeat',p,target) end; aura(s,2) end
	elseif npc then hitPolice(p,s,npc,damage,nil,0,nil) end
	effect(weapon=='Pulse' and 'TurretPulse' or 'TurretLaser',origin,best,1,p.UserId)
end
local function trackCars(p,s,now)
	local _,h=rig(p); local car=carFor(h)
	-- Require real driver occupancy, not a passenger sitting in a stolen car.
	local seat=car and car:FindFirstChild('DriverSeat')
	if not seat or not h or seat.Occupant~=h then car=nil end
	if car~=s.drivenCar then s.drivenCar=car; s.drivenSince=now end
	if car and C.Cars[car.Name] and not s.d.cars[car.Name] and not car:GetAttribute('MoggGarageOwner') and now-(s.drivenSince or now)>=25 then
		local carType=car.Name
		local wanted=(carType=='SportsCar' or carType=='SUV') and 3 or 2
		local threshold=10+wanted*10
		s.d.cars[carType]=true
		Jobs.progressEvent(p,s,'thefts',100)
		aura(s,math.max(0,threshold-s.aura))
		if s.wanted==0 then
			startPursuit(p,s,math.max(wanted,wantedFromAura(s.aura)))
		else
			s.wanted=math.max(s.wanted,wanted,wantedFromAura(s.aura)); s.policePeak=math.max(s.policePeak or 0,s.wanted)
			-- A reported vehicle theft is a new incident, including during search.
			s.policeIntel=posOf(p); s.policeCrimeAt=s.lastAuraGain
			s.policePhase='dispatch'; s.policeLastSeen=nil; s.policeSearchUntil=nil
			s.policeDispatchUntil=now+12; s.policeDispatchMax=now+50
			s.nextPolice=0; s.nextPoliceCar=0; Jobs.policePublish(p,s)
		end
		message(p,'STOLEN VEHICLE UNLOCKED: '..carType..' / '..s.wanted..' STARS'); changed(p,s)
	end
end
-- CityBuilder and the expansion generate asynchronously. Start on core sidewalks,
-- then rebuild when expansion and decor are ready; never replace usable routes with zero.
local errorsAt={}
local function stage(name,fn)
	local ok,result=xpcall(fn,debug.traceback)
	if not ok then
		local now=clock()
		if now-(errorsAt[name] or -1000)>10 then errorsAt[name]=now; warn('[Mogg 2.5] '..name..': '..tostring(result)) end
	end
	return ok,result
end
local function discover()
	map=W:FindFirstChild('Map')
	core=map and map:FindFirstChild('GeneratedCity')
	city=map and map:FindFirstChild('ExpandedCity')
	return core~=nil
end
task.spawn(function()
	local lastCount=-1; local attempts=0; local finalRefresh=false
	while true do
		if discover() then
			local detail=city and city:FindFirstChild('StreetDetails')
			local sidewalks=detail and detail:FindFirstChild('Sidewalks')
			local countNow=sidewalks and #sidewalks:GetChildren() or 0
			local fullyDecorated=city and city:FindFirstChild('Vegetation') and city:FindFirstChild('StreetFurniture') and city:FindFirstChild('LooksmaxSatireAds')
			if #routes==0 or countNow~=lastCount or (fullyDecorated and not finalRefresh) then
				local groundOK=stage('Ground discovery',groundRefresh)
				local ok,ready=stage('Route generation',rebuildRoutes)
				if groundOK and ok and ready then
					lastCount=countNow
					if fullyDecorated then finalRefresh=true end
					RS:SetAttribute('MoggGameplayBoot','Ready · '..#routes..' routes')
				end
			end
			if #routes>0 and finalRefresh then break end
		end
		attempts=attempts+1
		if attempts==5 and #routes==0 then warn('[Mogg 2.5] No sidewalks yet; continuing to retry') end
		task.wait(3)
	end
end)
-- Shop creation is independent of route discovery and profiles.
task.spawn(function()
	local start=clock()
	repeat task.wait(1); discover() until core and city and city:FindFirstChild('GeneratedBuildings') and city:FindFirstChild('LooksmaxSatireAds') or clock()-start>90
	task.wait(2)
	if not core then warn('[Mogg 2.5] No city available for shops'); return end
	stage('Shop ground discovery',groundRefresh)
	stage('Shop generation',setupShops)
	remotes:SetAttribute('ShopCount',#shops)
end)
local accumulator,slowTick,spawnTick,carAttackTick=0,0,0,0
Run.Heartbeat:Connect(function(dt)
	accumulator=math.min(.25,accumulator+dt); if accumulator<.10 then return end
	local step=accumulator; accumulator=0; slowTick=slowTick+step; spawnTick=spawnTick+step; carAttackTick=carAttackTick+step
	if #routes>0 then
		local sweeps=carSweeps(step)
		for _,n in pairs(npcs) do
			if n.security or n.roomPolice then continue end
			if n.flight then flightStep(n,step) else
				vehicleImpact(n,sweeps)
				if not n.flight and npcs[n.model] then if n.police then policeStep(n,step) else civilianStep(n,step) end end
			end
		end
	end
	for p,s in pairs(states) do if not s.closing then
			if s.raidRoom or s.raidPoliceAt then stage('Raid security',function() Jobs.securityStep(p,s,clock(),step) end) end
			if s.wanted>=2 or s.policeAir then stage('Police helicopter',function() Jobs.airStep(p,s,clock(),step) end) end
			if s.job then stage('Job step',function() Jobs.step(p,s,clock()) end) end
			if s.job or s.jobPoseCache or (s.jobPoseUntil or 0)>clock() then stage('Mission pose',function() Jobs.animate(p,s,clock()) end) end
			if s.wanted>0 and clock()>=(s.nextTurretCheck or 0) then s.nextTurretCheck=clock()+.2; stage('Vehicle turret',function() vehicleWeapon(p,s,clock()) end) end
			local perks=s.perks or C.Perks(s.d)
			s.energy=math.min(100,s.energy+step*perks.regen*(clock()<(s.disruptedUntil or 0) and .25 or 1))
			local _,h=rig(p); if h and h.Health<h.MaxHealth and clock()-(s.lastDamageAt or 0)>(s.wanted>0 and 10 or 6) then h.Health=math.min(h.MaxHealth,h.Health+step*(s.wanted>0 and 1 or 2.5)) end
			if s.wanted==0 then s.aura=math.max(0,s.aura-step*C.AuraDecay) end
		end end
	if carAttackTick>=.2 then stage('Shop doors',Jobs.updateDoors); stage('Public security patrol',function() Jobs.idleSecurity(.2) end) end
	if spawnTick>=1 then
		spawnTick=0; carAttackTick=0; local positions={}
		-- Civilians remain independent of profile load; police still require an authoritative profile.
		for _,p in ipairs(Players:GetPlayers()) do local pos=posOf(p); if pos then positions[#positions+1]=pos end end
		for p,s in pairs(states) do if not s.closing then stage('Police spawn',function() spawnPolice(p,s) end) end end
		stage('Civilian spawn',function() spawnCivilians(positions) end)
		stage('Police cars',function() updatePoliceCars(true) end)
		local n=0; for _,npc in pairs(npcs) do if not npc.police then n=n+1 end end
		remotes:SetAttribute('CivilianCount',n)
	elseif carAttackTick>=.2 then
		carAttackTick=0
		stage('Police car attacks',function() updatePoliceCars(false) end)
	end
	if slowTick>=1 then
		slowTick=0; local now=clock()
		for p,s in pairs(states) do if not s.closing then
				local char,h,r=rig(p)
				if h then
					if s.slowUntil and s.slowUntil>0 and now>=s.slowUntil then h.WalkSpeed=s.baseWalkSpeed or 16; s.slowUntil=0 end
					trackCars(p,s,now)
					Bounty.updatePosition(p,s,now)
					local recent=s.lastAuraGain and now-s.lastAuraGain<=5
					local desired=wantedFromAura(recent and math.max(s.aura,s.lastAuraPeak or 0) or s.aura)
					if s.wanted>0 then
						Jobs.policeTick(p,s,now)
					elseif not s.raidRoom and not s.raidPoliceAt and desired>0 and recent and now>=(s.spawnProtect or 0) and (s.captureUntil or 0)<=now then startPursuit(p,s,desired) end
				end
				send(p,s); setLeader(p,s)
				if s.persist and not s.saving and now>=(s.nextSaveAttempt or 0) and (now-s.lastSave>=60 or ((s.saveRevision or 0)~=(s.savedRevision or 0) and now-s.lastSave>=15)) then task.spawn(save,p,s,false) end
			end end
		for m,d in pairs(drops) do if now-d.created>75 then drops[m]=nil; m:Destroy() end end
		for k,untilTime in pairs(Bounty.pairCooldown) do if now>=untilTime then Bounty.pairCooldown[k]=nil end end
		for id,b in pairs(Bounty.hunterBudget) do if now>=b.reset then Bounty.hunterBudget[id]=nil end end
	end
end)
remotes:SetAttribute('ServerReady',true)
RS:SetAttribute('MoggGameplayBoot','2.5: Server ready')
print('[Mogg 2.5] Gameplay server ready. DataStore:',storeName)
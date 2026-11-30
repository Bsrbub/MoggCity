-- ReplicatedStorage / MoggConfig (ModuleScript)
-- All game values are also evaluated by the server, never trusted from a client.
local C = {}
C.Version = '2.5'
C.StartCash = 5000000 -- matches current published project setting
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
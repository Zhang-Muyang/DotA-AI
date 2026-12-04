function AiX9Outmatched takes unit heroUnit,real x,real y returns boolean
local player owner=GetOwningPlayer(heroUnit)
local unit u
local real enemyPower=0.
local real allyPower=1.
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,x,y,AiX9Radius,null)
loop
set u=FirstOfGroup(AiX9Group)
exitwhen u==null
call GroupRemoveUnit(AiX9Group,u)
if u!=heroUnit and IsUnitType(u,UNIT_TYPE_HERO)and not IsUnitIllusion(u)and GetWidgetLife(u)>.405 then
if IsUnitEnemy(u,owner)then
if IsUnitVisible(u,owner)then
set enemyPower=enemyPower+AiThreatWeight(u,heroUnit)
endif
else
set allyPower=allyPower+AiThreatWeight(u,heroUnit)
endif
endif
endloop
set owner=null
return enemyPower>=allyPower+1.5
endfunction
function AiX9Teleport takes unit heroUnit,unit targetUnit returns boolean
local integer playerId=GetPlayerId(GetOwningPlayer(heroUnit))
if AiExpOn(9,playerId)and targetUnit!=null and DistanceBetweenWidgets(targetUnit,GetSideBaseUnitG8(heroUnit))>3000. then
if AiX9Outmatched(heroUnit,GetUnitX(targetUnit),GetUnitY(targetUnit))then
call AiExpHit(9,playerId)
return false
endif
endif
return AttemptTeleportOrBlinkToTarget(heroUnit,targetUnit)
endfunction
function AiStackNeutralsNear takes integer camp,real radius returns integer
local unit u
local integer n=0
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,AiStackCampX[camp],AiStackCampY[camp],radius,null)
loop
set u=FirstOfGroup(AiX9Group)
exitwhen u==null
call GroupRemoveUnit(AiX9Group,u)
if GetOwningPlayer(u)==CreepControlPlayer and GetWidgetLife(u)>.405 and not IsUnitType(u,UNIT_TYPE_HERO)then
set n=n+1
endif
endloop
return n
endfunction
function AiStackNearestNeutral takes integer camp,unit heroUnit returns unit
local unit u
local unit best=null
local real bestDistance=99999.
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,AiStackCampX[camp],AiStackCampY[camp],800.,null)
loop
set u=FirstOfGroup(AiX9Group)
exitwhen u==null
call GroupRemoveUnit(AiX9Group,u)
if GetOwningPlayer(u)==CreepControlPlayer and GetWidgetLife(u)>.405 and not IsUnitType(u,UNIT_TYPE_HERO)and DistanceBetweenWidgets(u,heroUnit)<bestDistance then
set best=u
set bestDistance=DistanceBetweenWidgets(u,heroUnit)
endif
endloop
return best
endfunction
function AiStackEnemyHeroNear takes unit heroUnit,real x,real y,real radius returns boolean
local player owner=GetOwningPlayer(heroUnit)
local unit u
local boolean found=false
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,x,y,radius,null)
loop
set u=FirstOfGroup(AiX9Group)
exitwhen u==null
call GroupRemoveUnit(AiX9Group,u)
if IsUnitType(u,UNIT_TYPE_HERO)and IsUnitEnemy(u,owner)and IsUnitVisible(u,owner)and GetWidgetLife(u)>.405 then
set found=true
endif
endloop
set owner=null
return found
endfunction
function AiStackHeroOk takes unit heroUnit returns boolean
local integer playerId
if heroUnit==null then
return false
endif
set playerId=GetPlayerId(GetOwningPlayer(heroUnit))
return GetWidgetLife(heroUnit)>.405 and GetPlayerController(GetOwningPlayer(heroUnit))==MAP_CONTROL_COMPUTER and not IsHeroLowHealthOrMana(heroUnit)and GetUnitLifePercent(heroUnit)>50. and AiExpOn(10,playerId)
endfunction
function AiStackIsCandidate takes unit heroUnit returns boolean
local integer playerId
if not AiStackHeroOk(heroUnit)then
return false
endif
set playerId=GetPlayerId(GetOwningPlayer(heroUnit))
return PlayerLaneRole[playerId]==1 and GetHeroLevel(heroUnit)>=2 and GetHeroLevel(heroUnit)<=16 and AiPrimaryTargetUnit[playerId]==null
endfunction
function AiStackTopFarmer takes integer side returns integer
local integer playerId=side*6+1
local integer best=-1
loop
exitwhen playerId>side*6+5
if TrackedSideUnit[playerId]!=null and(best<0 or PlayerKillCount[playerId]>PlayerKillCount[best])then
set best=playerId
endif
set playerId=playerId+1
endloop
return best
endfunction
function AiStackLog takes integer side,string what returns nothing
local integer playerId=-1
if AiStackHero[side]!=null then
set playerId=GetPlayerId(GetOwningPlayer(AiStackHero[side]))
endif
call AiTelEvent("P"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" c="+I2S(AiStackCamp[side])+" n0="+I2S(AiStackBefore[side])+" r="+what)
endfunction
function AiStackRelease takes integer side,string what returns nothing
call AiStackLog(side,what)
set AiStackStage[side]=0
set AiStackHero[side]=null
endfunction
function AiStackChoose takes integer side returns nothing
local integer playerId=side*6+1
local integer carry=AiStackTopFarmer(side)
local integer camp
local integer bestCamp=-1
local unit heroUnit
local unit bestHero=null
local real d
local real bestD=2800.
loop
exitwhen playerId>side*6+5
set heroUnit=TrackedSideUnit[playerId]
if playerId!=carry and AiStackIsCandidate(heroUnit)then
set camp=side*6
loop
exitwhen camp>side*6+5
set d=SquareRoot((GetUnitX(heroUnit)-AiStackCampX[camp])*(GetUnitX(heroUnit)-AiStackCampX[camp])+(GetUnitY(heroUnit)-AiStackCampY[camp])*(GetUnitY(heroUnit)-AiStackCampY[camp]))
if d<bestD and(not AiStackAncient[camp]or GetHeroLevel(heroUnit)>=11)then
set bestD=d
set bestCamp=camp
set bestHero=heroUnit
endif
set camp=camp+1
endloop
endif
set playerId=playerId+1
endloop
if bestHero!=null then
set AiStackBefore[side]=AiStackNeutralsNear(bestCamp,800.)
if AiStackBefore[side]>0 and AiStackBefore[side]<12 and not AiStackEnemyHeroNear(bestHero,AiStackCampX[bestCamp],AiStackCampY[bestCamp],1300.)then
set AiStackHero[side]=bestHero
set AiStackCamp[side]=bestCamp
set d=SquareRoot((GetUnitX(bestHero)-AiStackCampX[bestCamp])*(GetUnitX(bestHero)-AiStackCampX[bestCamp])+(GetUnitY(bestHero)-AiStackCampY[bestCamp])*(GetUnitY(bestHero)-AiStackCampY[bestCamp]))
set AiStackDirX[side]=(GetUnitX(bestHero)-AiStackCampX[bestCamp])/RMaxBJ(d,1.)
set AiStackDirY[side]=(GetUnitY(bestHero)-AiStackCampY[bestCamp])/RMaxBJ(d,1.)
set AiStackStage[side]=1
call IssuePointOrderById(bestHero,851986,AiStackCampX[bestCamp]+AiStackDirX[side]*450.,AiStackCampY[bestCamp]+AiStackDirY[side]*450.)
call AiStackLog(side,"go")
endif
endif
set heroUnit=null
set bestHero=null
endfunction
function AiStackTickSide takes integer side,real now,real nextSpawn returns nothing
local unit heroUnit=AiStackHero[side]
local unit neutral
local integer playerId
local integer camp=AiStackCamp[side]
local real hitTime=nextSpawn-7.
if AiStackStage[side]==0 then
if now>=nextSpawn-25. and now<nextSpawn-23. and ElapsedGameSeconds>110. and ElapsedGameSeconds<1800. then
call AiStackChoose(side)
endif
elseif AiStackStage[side]==4 then
if now>=AiStackStageEnd[side]then
if AiStackNeutralsNear(camp,900.)>AiStackBefore[side]then
call AiExpHit(10,GetPlayerId(GetOwningPlayer(heroUnit)))
call AiStackRelease(side,"stacked")
else
call AiStackRelease(side,"nostack")
endif
endif
elseif not AiStackHeroOk(heroUnit)or AiStackEnemyHeroNear(heroUnit,GetUnitX(heroUnit),GetUnitY(heroUnit),800.)then
call AiStackRelease(side,"abort")
else
set playerId=GetPlayerId(GetOwningPlayer(heroUnit))
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+2.)
if IsUnitType(heroUnit,UNIT_TYPE_RANGED_ATTACKER)then
set hitTime=nextSpawn-8.
endif
if AiStackStage[side]==1 and now>=hitTime then
set neutral=AiStackNearestNeutral(camp,heroUnit)
if neutral==null then
call AiStackRelease(side,"empty")
else
call IssueTargetOrderById(heroUnit,851983,neutral)
set AiStackStage[side]=2
set AiStackStageEnd[side]=now+1.5
endif
elseif AiStackStage[side]==2 then
set neutral=AiStackNearestNeutral(camp,heroUnit)
if neutral==null or now>=AiStackStageEnd[side]or GetWidgetLife(neutral)<GetUnitState(neutral,UNIT_STATE_MAX_LIFE)then
call IssuePointOrderById(heroUnit,851986,AiStackCampX[camp]+AiStackDirX[side]*1400.,AiStackCampY[camp]+AiStackDirY[side]*1400.)
set AiStackStage[side]=3
endif
elseif AiStackStage[side]==3 and now>=nextSpawn+1. then
set AiPlayerTimeThreshold[832+playerId]=ElapsedGameSeconds
set AiStackStage[side]=4
set AiStackStageEnd[side]=now+6.
endif
endif
set heroUnit=null
set neutral=null
endfunction
function AiStackTick takes nothing returns nothing
local real now=TimerGetElapsed(AiStackWatch)
local real nextSpawn
if AiStackSpawnCount<2 then
return
endif
set nextSpawn=AiStackLastSpawn+60.
if now>nextSpawn+10. then
return
endif
call AiStackTickSide(0,now,nextSpawn)
call AiStackTickSide(1,now,nextSpawn)
endfunction
function AiStackOnSpawnCheck takes nothing returns nothing
local real now=TimerGetElapsed(AiStackWatch)
if AiStackWatch!=null and now-AiStackLastSpawn>5. then
set AiStackLastSpawn=now
set AiStackSpawnCount=AiStackSpawnCount+1
endif
endfunction
function AiStackSetCamp takes integer camp,real x,real y,boolean ancient returns nothing
set AiStackCampX[camp]=x
set AiStackCampY[camp]=y
set AiStackAncient[camp]=ancient
endfunction
function AiPullInit takes nothing returns nothing
call AiStackSetCamp(0,4640.,-976.,true)
call AiStackSetCamp(1,1584.,-3984.,false)
call AiStackSetCamp(2,2960.,-5008.,false)
call AiStackSetCamp(3,3072.,-3712.,false)
call AiStackSetCamp(4,-416.,-3584.,false)
call AiStackSetCamp(5,-1056.,-4592.,false)
call AiStackSetCamp(6,-3216.,-256.,true)
call AiStackSetCamp(7,-4512.,3408.,false)
call AiStackSetCamp(8,-3088.,4256.,false)
call AiStackSetCamp(9,-1648.,2352.,false)
call AiStackSetCamp(10,1232.,3040.,false)
call AiStackSetCamp(11,-288.,3456.,false)
set AiStackWatch=CreateTimer()
call TimerStart(AiStackWatch,1000000.,false,null)
call TimerStart(CreateTimer(),.25,true,function AiStackTick)
endfunction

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
function AiPullBasePlayer takes integer side returns player
if side==0 then
return SentinelPlayer[0]
endif
return ScourgePlayer[0]
endfunction
function AiPullCountOwnCreeps takes integer side,real x,real y,real radius returns integer
local player basePlayer=AiPullBasePlayer(side)
local unit u
local integer n=0
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,x,y,radius,null)
loop
set u=FirstOfGroup(AiX9Group)
exitwhen u==null
call GroupRemoveUnit(AiX9Group,u)
if GetOwningPlayer(u)==basePlayer and GetWidgetLife(u)>.405 and not IsUnitType(u,UNIT_TYPE_STRUCTURE)and not IsUnitType(u,UNIT_TYPE_HERO)then
set n=n+1
endif
endloop
set basePlayer=null
return n
endfunction
function AiPullNearestNeutral takes integer side,unit heroUnit returns unit
local unit u
local unit best=null
local real bestDistance=99999.
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,AiPullCampX[side],AiPullCampY[side],700.,null)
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
function AiPullEnemyHeroNear takes unit heroUnit,real radius returns boolean
local player owner=GetOwningPlayer(heroUnit)
local unit u
local boolean found=false
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,GetUnitX(heroUnit),GetUnitY(heroUnit),radius,null)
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
function AiPullHeroOk takes integer side,unit heroUnit returns boolean
local integer playerId
if heroUnit==null then
return false
endif
set playerId=GetPlayerId(GetOwningPlayer(heroUnit))
return GetWidgetLife(heroUnit)>.405 and GetPlayerController(GetOwningPlayer(heroUnit))==MAP_CONTROL_COMPUTER and PlayerLaneRole[playerId]==1 and GetHeroLevel(heroUnit)<=11 and not IsHeroLowHealthOrMana(heroUnit)and AiExpOn(10,playerId)
endfunction
function AiPullPickHero takes integer side returns unit
local integer playerId=side*6+1
local unit heroUnit
local unit best=null
local integer nearby=0
loop
exitwhen playerId>side*6+5
set heroUnit=TrackedSideUnit[playerId]
if AiPullHeroOk(side,heroUnit)and IsUnitInRangeXY(heroUnit,AiPullLaneX[side],AiPullLaneY[side],2500.)then
set nearby=nearby+1
if best==null or PlayerKillCount[playerId]<PlayerKillCount[GetPlayerId(GetOwningPlayer(best))]then
set best=heroUnit
endif
endif
set playerId=playerId+1
endloop
set heroUnit=null
if nearby<2 then
return null
endif
return best
endfunction
function AiPullLog takes integer side,string what returns nothing
local integer playerId=-1
if AiPullHero[side]!=null then
set playerId=GetPlayerId(GetOwningPlayer(AiPullHero[side]))
endif
call AiTelEvent("P"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" r="+what)
endfunction
function AiPullRelease takes integer side,string what returns nothing
call AiPullLog(side,what)
set AiPullStage[side]=0
set AiPullHero[side]=null
endfunction
function AiPullTickSide takes integer side returns nothing
local unit heroUnit=AiPullHero[side]
local unit neutral
local real nextPass=AiPullLastPass[side]+30.
local integer playerId
if AiPullCountOwnCreeps(side,AiPullLaneX[side],AiPullLaneY[side],700.)>=2 and AiPullClock-AiPullLastPass[side]>20. then
set AiPullLastPass[side]=AiPullClock
endif
if AiPullStage[side]==0 then
if AiPullLastPass[side]>0. and ElapsedGameSeconds>90. and ElapsedGameSeconds<900. and AiPullClock>=nextPass-16. and AiPullClock<nextPass-14. then
set heroUnit=AiPullPickHero(side)
if heroUnit!=null and not AiPullEnemyHeroNear(heroUnit,1000.)and AiPullNearestNeutral(side,heroUnit)!=null then
set AiPullHero[side]=heroUnit
set AiPullStage[side]=1
set AiPullStageEnd[side]=nextPass-7.
set AiPullCount[side]=AiPullCount[side]+1
call IssuePointOrderById(heroUnit,851986,AiPullCampX[side]+(AiPullLaneX[side]-AiPullCampX[side])*.25,AiPullCampY[side]+(AiPullLaneY[side]-AiPullCampY[side])*.25)
call AiPullLog(side,"go")
endif
endif
elseif not AiPullHeroOk(side,heroUnit)or AiPullEnemyHeroNear(heroUnit,800.)then
call AiPullRelease(side,"abort")
else
set playerId=GetPlayerId(GetOwningPlayer(heroUnit))
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+2.)
if AiPullStage[side]==1 and AiPullClock>=AiPullStageEnd[side]then
set neutral=AiPullNearestNeutral(side,heroUnit)
if neutral==null then
call AiPullRelease(side,"empty")
else
call IssueTargetOrderById(heroUnit,851983,neutral)
set AiPullStage[side]=2
set AiPullStageEnd[side]=AiPullClock+3.
endif
elseif AiPullStage[side]==2 then
set neutral=AiPullNearestNeutral(side,heroUnit)
if neutral==null or AiPullClock>=AiPullStageEnd[side]or GetWidgetLife(neutral)<GetUnitState(neutral,UNIT_STATE_MAX_LIFE)then
call IssuePointOrderById(heroUnit,851986,AiPullLaneX[side],AiPullLaneY[side])
set AiPullStage[side]=3
set AiPullStageEnd[side]=AiPullClock+8.
call AiExpHit(10,playerId)
endif
elseif AiPullStage[side]==3 and(AiPullClock>=AiPullStageEnd[side]or IsUnitInRangeXY(heroUnit,AiPullLaneX[side],AiPullLaneY[side],250.))then
call AiPullRelease(side,"done")
endif
endif
set heroUnit=null
set neutral=null
endfunction
function AiPullTick takes nothing returns nothing
set AiPullClock=AiPullClock+.25
if ElapsedGameSeconds>=900. and AiPullStage[0]==0 and AiPullStage[1]==0 then
return
endif
call AiPullTickSide(0)
call AiPullTickSide(1)
endfunction
function AiPullInit takes nothing returns nothing
set AiPullCampX[0]=2960.
set AiPullCampY[0]=-5008.
set AiPullLaneX[0]=2960.
set AiPullLaneY[0]=-6750.
set AiPullCampX[1]=-3088.
set AiPullCampY[1]=4256.
set AiPullLaneX[1]=-3088.
set AiPullLaneY[1]=5920.
call TimerStart(CreateTimer(),.25,true,function AiPullTick)
endfunction

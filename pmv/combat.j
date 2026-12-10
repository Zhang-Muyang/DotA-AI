function AiFightCounts takes integer playerId,integer side returns boolean
return AiPlanHeroAlive(playerId)and(AiExpTeam(playerId)==side or IsUnitVisible(TrackedSideUnit[playerId],AiPlanBasePlayer(side)))
endfunction
function AiFightHeroPower takes integer playerId,integer side returns real
return AiPlanPower(playerId,side)*(.25+.0075*GetUnitLifePercent(TrackedSideUnit[playerId]))
endfunction
function AiFightTowerPower takes integer owner,real x,real y returns real
local integer i=0
loop
exitwhen i>=AiTowerCount[owner]
if GetWidgetLife(AiTower[owner*24+i])>.405 and IsUnitInRangeXY(AiTower[owner*24+i],x,y,900.)then
return 15.
endif
set i=i+1
endloop
return 0.
endfunction
function AiFightSideDeaths takes integer side returns integer
local integer playerId=side*6+1
local integer total=0
loop
exitwhen playerId>side*6+5
set total=total+PlayerDeaths[playerId]
set playerId=playerId+1
endloop
return total
endfunction
function AiFightBalance takes integer playerId,integer balance returns integer
local integer side=AiExpTeam(playerId)
if not AiFightIn[playerId]or not AiExpOn(13,playerId)then
return balance
endif
if AiFightMode[side]==1 and balance<1 and not IsHeroLowHealthOrMana(TrackedSideUnit[playerId])then
call AiExpHit(13,playerId)
return 1
endif
return balance
endfunction
function AiFightFocusScore takes integer enemyId,integer side returns real
local unit u=TrackedSideUnit[enemyId]
local real worth=AiPlanPower(enemyId,side)
local real dx=GetUnitX(u)-AiFightX[side]
local real dy=GetUnitY(u)-AiFightY[side]
if AiExpOn(15,side*6+1)then
if AiPos[enemyId]==1 then
set worth=worth*1.5
elseif AiPos[enemyId]==2 then
set worth=worth*1.2
endif
endif
if GetUnitAbilityLevel(u,'B02F')>0 then
set worth=0.
elseif UnitHasStunOrDisableBuff(u)then
set worth=worth*1.5
endif
set worth=worth/RMaxBJ(GetWidgetLife(u)*RMaxBJ(AiPlayerTimeThreshold[752+enemyId],1.),1.)/(1.+SquareRoot(dx*dx+dy*dy)/1000.)
set u=null
return worth
endfunction
function AiHasDisable takes integer typeId returns boolean
return @@DISABLERS@@
endfunction
function AiSeenUpdate takes integer side returns nothing
local integer enemyId=(1-side)*6+1
loop
exitwhen enemyId>(1-side)*6+5
if AiPlanHeroAlive(enemyId)and IsUnitVisible(TrackedSideUnit[enemyId],AiPlanBasePlayer(side))then
set AiSeenX[side*16+enemyId]=GetUnitX(TrackedSideUnit[enemyId])
set AiSeenY[side*16+enemyId]=GetUnitY(TrackedSideUnit[enemyId])
set AiSeenT[side*16+enemyId]=ElapsedGameSeconds
endif
set enemyId=enemyId+1
endloop
endfunction
function AiMissingReach takes integer side,integer enemyId,real x,real y,real base,real maxAge returns boolean
local real age=ElapsedGameSeconds-AiSeenT[side*16+enemyId]
local real dx=AiSeenX[side*16+enemyId]-x
local real dy=AiSeenY[side*16+enemyId]-y
if not AiPlanHeroAlive(enemyId)or IsUnitVisible(TrackedSideUnit[enemyId],AiPlanBasePlayer(side))or AiSeenT[side*16+enemyId]<=0. or age<3. or age>maxAge then
return false
endif
return SquareRoot(dx*dx+dy*dy)<=base+age*300.
endfunction
function AiMissingCount takes integer side,real x,real y returns integer
local integer enemyId=(1-side)*6+1
local integer count=0
loop
exitwhen enemyId>(1-side)*6+5
if AiMissingReach(side,enemyId,x,y,900.,45.)then
set count=count+1
endif
set enemyId=enemyId+1
endloop
return count
endfunction
function AiMissingPower takes integer side,real x,real y returns real
local integer enemyId=(1-side)*6+1
local real power=0.
loop
exitwhen enemyId>(1-side)*6+5
if AiMissingReach(side,enemyId,x,y,1200.,30.)then
set power=power+AiFightHeroPower(enemyId,side)*.6
endif
set enemyId=enemyId+1
endloop
return power
endfunction
function AiThreatUpdate takes integer side returns nothing
local integer playerId=side*6+1
local integer e
local unit u
local unit v
local boolean safe
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
set safe=AiExpOn(23,playerId)and AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and GetUnitLifePercent(u)>=20. and GetWidgetLife(u)>=200. and not AiFightIn[playerId]
if safe then
set e=(1-side)*6+1
loop
exitwhen e>(1-side)*6+5 or not safe
if AiPlanHeroAlive(e)and IsUnitVisible(TrackedSideUnit[e],AiPlanBasePlayer(side))and IsUnitInRange(TrackedSideUnit[e],u,1600.)then
set safe=false
elseif AiMissingReach(side,e,GetUnitX(u),GetUnitY(u),1500.,15.)then
set safe=false
endif
set e=e+1
endloop
endif
if safe then
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,GetUnitX(u),GetUnitY(u),800.,null)
loop
set v=FirstOfGroup(AiX9Group)
exitwhen v==null
call GroupRemoveUnit(AiX9Group,v)
if IsUnitType(v,UNIT_TYPE_STRUCTURE)and IsUnitType(v,UNIT_TYPE_RANGED_ATTACKER)and IsUnitEnemy(v,Player(playerId))and GetWidgetLife(v)>.405 then
set safe=false
endif
endloop
endif
if safe and not AiPressSafe[playerId]and IsHeroLowHealthOrMana(u)then
call AiExpHit(23,playerId)
endif
set AiPressSafe[playerId]=safe
set playerId=playerId+1
endloop
set u=null
set v=null
endfunction
function AiDiveTarget takes integer playerId returns unit
local integer side=AiExpTeam(playerId)
local unit t=AiPrimaryTargetUnit[playerId]
if AiFightMode[side]==1 and AiFightIn[playerId]and AiFightFocus[side]!=null then
return AiFightFocus[side]
elseif AiGankActive[side]and(playerId==AiGankG1[side]or playerId==AiGankG2[side])and AiGankTgt[side]!=null then
return AiGankTgt[side]
elseif t!=null and IsUnitType(t,UNIT_TYPE_HERO)and IsUnitEnemy(t,Player(playerId))then
return t
endif
return null
endfunction
function AiDiveBurst takes integer side,unit target returns real
local integer p=side*6+1
local real burst=0.
local real hit
loop
exitwhen p>side*6+5
if AiPlanHeroAlive(p)and IsUnitInRange(TrackedSideUnit[p],target,900.)and not IsHeroLowHealthOrMana(TrackedSideUnit[p])then
if LoadInteger(AiLhTable,p,0)>0 then
set hit=LoadReal(AiLhTable,p,0)
else
set hit=AiEstimateLastHitHp(TrackedSideUnit[p])
endif
set burst=burst+hit*2.5+35.*GetHeroLevel(TrackedSideUnit[p])
endif
set p=p+1
endloop
return burst
endfunction
function AiDiveWorth takes integer playerId,unit tower returns boolean
local unit u=TrackedSideUnit[playerId]
local unit target=AiDiveTarget(playerId)
local real towerDps=170.
local boolean worth=false
if AiTowerTier(tower)==1 then
set towerDps=120.
endif
if target!=null and GetWidgetLife(target)>.405 and IsUnitVisible(target,Player(playerId))and IsUnitInRange(u,target,700.)then
set worth=GetWidgetLife(target)<=AiDiveBurst(AiExpTeam(playerId),target)and GetWidgetLife(u)>=towerDps*3.5 and GetUnitLifePercent(u)>=30.
endif
set u=null
set target=null
return worth
endfunction
function AiTowerEscape takes integer playerId,unit tower returns nothing
local unit u=TrackedSideUnit[playerId]
local integer side=AiExpTeam(playerId)
local unit base=AiPlanBaseUnit(side)
local unit focus=AiFightFocus[side]
local real angle
local real escX
local real escY
if AiDiveWorth(playerId,tower)then
if ElapsedGameSeconds>=AiTowerLogAt[playerId]then
set AiTowerLogAt[playerId]=ElapsedGameSeconds+10.
call AiTelEvent("Y"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" hp="+I2S(R2I(GetUnitLifePercent(u)))+" st="+I2S(PlayerLaneRole[playerId])+" d=1")
endif
set u=null
set base=null
set focus=null
return
endif
if GetUnitLifePercent(tower)<15. and GetUnitLifePercent(u)>=70. then
set u=null
set base=null
set focus=null
return
endif
set angle=Atan2(GetUnitY(u)-GetUnitY(tower),GetUnitX(u)-GetUnitX(tower))
set escX=Cos(angle)
set escY=Sin(angle)
set angle=Atan2(GetUnitY(base)-GetUnitY(tower),GetUnitX(base)-GetUnitX(tower))
set escX=escX+Cos(angle)
set escY=escY+Sin(angle)
if escX*escX+escY*escY<.04 then
set angle=Atan2(GetUnitY(u)-GetUnitY(tower),GetUnitX(u)-GetUnitX(tower))+bj_PI/2.
else
set angle=Atan2(escY,escX)
endif
set AiTowerAvoid[playerId]=ElapsedGameSeconds+5.
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+4.)
set AiPrimaryTargetUnit[playerId]=null
set AiLhTarget[playerId]=null
call IssuePointOrderById(u,851986,GetUnitX(tower)+1000.*Cos(angle),GetUnitY(tower)+1000.*Sin(angle))
call AiExpHit(24,playerId)
if ElapsedGameSeconds>=AiTowerLogAt[playerId]then
set AiTowerLogAt[playerId]=ElapsedGameSeconds+10.
call AiTelEvent("Y"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" hp="+I2S(R2I(GetUnitLifePercent(u)))+" st="+I2S(PlayerLaneRole[playerId]))
endif
set u=null
set base=null
set focus=null
endfunction
function AiTowerOnDamaged takes nothing returns boolean
local unit u=GetTriggerUnit()
local unit source=GetEventDamageSource()
local integer playerId=GetPlayerId(GetOwningPlayer(u))
if source!=null and GetEventDamage()>1. and u==TrackedSideUnit[playerId]and IsUnitType(source,UNIT_TYPE_STRUCTURE)and IsUnitEnemy(source,GetOwningPlayer(u))and GetPlayerController(GetOwningPlayer(u))==MAP_CONTROL_COMPUTER and AiExpOn(24,playerId)then
set AiTowerHitAt[playerId]=ElapsedGameSeconds
call AiTowerEscape(playerId,source)
endif
set u=null
set source=null
return false
endfunction
function AiWatchUpdate takes nothing returns nothing
local integer playerId=1
local unit u
local real dx
local real dy
loop
exitwhen playerId>11
set u=TrackedSideUnit[playerId]
if playerId!=6 and u!=null then
if AiTowerHitReg[playerId]!=u then
set AiTowerHitReg[playerId]=u
call TriggerRegisterUnitEvent(AiTowerTrig,u,EVENT_UNIT_DAMAGED)
endif
set dx=GetUnitX(u)-AiIdleX[playerId]
set dy=GetUnitY(u)-AiIdleY[playerId]
if not AiPlanHeroAlive(playerId)or dx*dx+dy*dy>300.*300. or AiFightIn[playerId]or GetUnitLifePercent(u)<70. or IsUnitInRange(u,AiPlanBaseUnit(AiExpTeam(playerId)),1500.)or AiEnemyHeroWithin(AiExpTeam(playerId),GetUnitX(u),GetUnitY(u),1200.)then
set AiIdleX[playerId]=GetUnitX(u)
set AiIdleY[playerId]=GetUnitY(u)
set AiIdleT[playerId]=ElapsedGameSeconds
elseif ElapsedGameSeconds>=AiIdleT[playerId]+15. and ElapsedGameSeconds>=AiIdleLogAt[playerId]and ElapsedGameSeconds>=120. and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER then
set AiIdleLogAt[playerId]=ElapsedGameSeconds+30.
call AiTelEvent("I"+AiTelTime()+" s="+I2S(AiExpTeam(playerId))+" p="+I2S(playerId)+" st="+I2S(PlayerLaneRole[playerId])+" dh="+AiTelBoolStr(AiDefHeld[playerId])+" o="+I2S(GetUnitCurrentOrder(u))+" x="+I2S(R2I(GetUnitX(u)))+" y="+I2S(R2I(GetUnitY(u))))
endif
endif
set playerId=playerId+1
endloop
set u=null
endfunction
function AiHomeOrder takes nothing returns boolean
local unit u=GetOrderedUnit()
local integer playerId=GetPlayerId(GetOwningPlayer(u))
local integer side
local unit base
local real x
local real y
if playerId<1 or playerId>11 or u!=TrackedSideUnit[playerId]or ElapsedGameSeconds<AiHomeLogAt[playerId]or GetPlayerController(GetOwningPlayer(u))!=MAP_CONTROL_COMPUTER or GetUnitLifePercent(u)<70. or GetUnitManaPercent(u)<40. then
set u=null
return false
endif
set side=AiExpTeam(playerId)
set base=AiPlanBaseUnit(side)
if GetOrderTargetUnit()!=null then
set x=GetUnitX(GetOrderTargetUnit())
set y=GetUnitY(GetOrderTargetUnit())
else
set x=GetOrderPointX()
set y=GetOrderPointY()
endif
if IsUnitInRangeXY(base,x,y,1500.)and not IsUnitInRange(u,base,4000.)then
set AiHomeLogAt[playerId]=ElapsedGameSeconds+20.
call AiTelEvent("W"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" st="+I2S(PlayerLaneRole[playerId])+" o="+I2S(GetIssuedOrderId())+" hp="+I2S(R2I(GetUnitLifePercent(u)))+" mp="+I2S(R2I(GetUnitManaPercent(u)))+" dh="+AiTelBoolStr(AiDefHeld[playerId])+" pm="+I2S(AiPlanMode[side]))
endif
set u=null
set base=null
return false
endfunction
function AiCtrlOpen takes integer side,unit targetUnit returns nothing
local integer playerId=side*6+1
local unit u
if not AiExpOn(17,side*6+1)or targetUnit==null or ElapsedGameSeconds<AiCtrlNext[side]or UnitHasStunOrDisableBuff(targetUnit)or GetUnitAbilityLevel(targetUnit,'B02F')>0 then
return
endif
set AiCtrlNext[side]=ElapsedGameSeconds+1.
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and  not AiFightHeld[playerId]and AiHasDisable(GetUnitTypeId(u))and GetUnitState(u,UNIT_STATE_MANA)>=75. and GetUnitCurrentOrder(u)<852000 and IsUnitInRange(u,targetUnit,800.)then
if AiCastOffensiveSpellByHeroType(u,targetUnit,false)then
set AiCtrlNext[side]=ElapsedGameSeconds+2.5
call AiExpHit(17,playerId)
set u=null
return
endif
endif
set playerId=playerId+1
endloop
set u=null
endfunction
function AiSmokeSlot takes unit u returns integer
local integer slot=0
loop
exitwhen slot>5
if GetItemTypeId(UnitItemInSlot(u,slot))==ItemTypeId[ItemIndexGold100B]then
return slot
endif
set slot=slot+1
endloop
return-1
endfunction
function AiSmokeBuy takes integer side returns nothing
local integer playerId=side*6+1
local integer slot
local integer free
local unit u
if not AiExpOn(14,side*6+1)or ElapsedGameSeconds<300. then
return
endif
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and(AiPos[playerId]>=4 or not AiExpOn(15,playerId))and ElapsedGameSeconds>=AiSmokeNext[playerId]and IsUnitInRange(u,AiPlanBaseUnit(side),1500.)and GetPlayerState(Player(playerId),PLAYER_STATE_RESOURCE_GOLD)>=ItemGoldCost[ItemIndexGold100B]+150 and AiSmokeSlot(u)<0 then
set free=-1
set slot=0
loop
exitwhen slot>5 or free>=0
if UnitItemInSlot(u,slot)==null then
set free=slot
endif
set slot=slot+1
endloop
if free>=0 then
set AiSmokeNext[playerId]=ElapsedGameSeconds+150.
call SetPlayerState(Player(playerId),PLAYER_STATE_RESOURCE_GOLD,GetPlayerState(Player(playerId),PLAYER_STATE_RESOURCE_GOLD)-ItemGoldCost[ItemIndexGold100B])
call UnitAddItem(u,CreateItem(ItemTypeId[ItemIndexGold100B],GetUnitX(u),GetUnitY(u)))
call AiTelEvent("K"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" r=buy")
endif
endif
set playerId=playerId+1
endloop
set u=null
endfunction
function AiSmokeUse takes integer playerId,unit targetUnit returns boolean
local unit u=TrackedSideUnit[playerId]
local integer slot=AiSmokeSlot(u)
local boolean used=false
if slot>=0 and GetUnitAbilityLevel(u,'A20L')==0 and DistanceBetweenWidgets(u,targetUnit)>2200. and not AiEnemyHeroNear(u,GetUnitX(u),GetUnitY(u),1100.)then
set used=UnitUseItem(u,UnitItemInSlot(u,slot))
if used then
call AiTelEvent("K"+AiTelTime()+" s="+I2S(AiExpTeam(playerId))+" p="+I2S(playerId)+" r=use")
endif
endif
set u=null
return used
endfunction
function AiUltOnLearn takes nothing returns boolean
local unit u=GetTriggerUnit()
local integer playerId=GetPlayerId(GetOwningPlayer(u))
local integer skill=GetLearnedSkill()
if playerId>0 and playerId<12 and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER then
if AiUltId[playerId]==skill and GetUnitAbilityLevel(u,skill)>=2 and GetHeroLevel(u)<11 then
set AiUltId[playerId]=0
set AiUltOrder[playerId]=0
elseif AiUltId[playerId]==0 and GetHeroLevel(u)>=6 and GetHeroLevel(u)<=10 and GetUnitAbilityLevel(u,skill)==1 then
set AiUltId[playerId]=skill
set AiUltOrder[playerId]=0
endif
endif
set u=null
return false
endfunction
function AiUltOnCastLearn takes nothing returns boolean
local integer playerId=GetPlayerId(GetOwningPlayer(GetTriggerUnit()))
if playerId>0 and playerId<12 and AiUltId[playerId]!=0 and GetSpellAbilityId()==AiUltId[playerId]and GetSpellTargetUnit()==null then
set AiUltOrder[playerId]=GetUnitCurrentOrder(GetTriggerUnit())
endif
return false
endfunction
function AiUltCountEnemies takes unit caster,real x,real y,real radius returns integer
local unit u
local integer count=0
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,x,y,radius,null)
loop
set u=FirstOfGroup(AiX9Group)
exitwhen u==null
call GroupRemoveUnit(AiX9Group,u)
if IsUnitType(u,UNIT_TYPE_HERO)and not IsUnitIllusion(u)and GetWidgetLife(u)>.405 and IsUnitEnemy(u,GetOwningPlayer(caster))and IsUnitVisible(u,GetOwningPlayer(caster))then
set count=count+1
endif
endloop
return count
endfunction
function AiUltOnOrder takes nothing returns boolean
local unit caster=GetTriggerUnit()
local integer playerId=GetPlayerId(GetOwningPlayer(caster))
local real x=0.
local real y=0.
local integer hits
local integer near
local integer allies=0
local integer other
if playerId<1 or playerId>11 or AiUltOrder[playerId]==0 or GetIssuedOrderId()!=AiUltOrder[playerId]or not AiExpOn(17,playerId)or GetPlayerController(Player(playerId))!=MAP_CONTROL_COMPUTER then
set caster=null
return false
endif
if GetTriggerEventId()==EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER then
set x=GetOrderPointX()
set y=GetOrderPointY()
endif
if(x==0. and y==0.)or not IsUnitInRangeXY(caster,x,y,2500.)then
set x=GetUnitX(caster)
set y=GetUnitY(caster)
endif
set hits=AiUltCountEnemies(caster,x,y,550.)
set near=AiUltCountEnemies(caster,GetUnitX(caster),GetUnitY(caster),1500.)
set other=AiExpTeam(playerId)*6+1
loop
exitwhen other>AiExpTeam(playerId)*6+5
if other!=playerId and AiPlanHeroAlive(other)and IsUnitInRangeXY(TrackedSideUnit[other],x,y,1200.)then
set allies=allies+1
endif
set other=other+1
endloop
if ElapsedGameSeconds>AiUltBlockLast[playerId]+15. then
set AiUltBlockStart[playerId]=ElapsedGameSeconds
endif
if near<=1 or GetUnitLifePercent(caster)<35. or(hits>=2 and(allies>=1 or near<=2 or hits>=3))or ElapsedGameSeconds>=AiUltBlockStart[playerId]+6. then
set caster=null
return false
endif
set AiUltBlockLast[playerId]=ElapsedGameSeconds
call PauseUnit(caster,true)
call IssueImmediateOrderById(caster,851972)
call PauseUnit(caster,false)
call AiExpHit(17,playerId)
if ElapsedGameSeconds>=AiUltLogAt[playerId]then
set AiUltLogAt[playerId]=ElapsedGameSeconds+10.
call AiTelEvent("U"+AiTelTime()+" p="+I2S(playerId)+" h="+I2S(hits)+" n="+I2S(near)+" al="+I2S(allies))
endif
set caster=null
return false
endfunction
function AiFightRelease takes integer playerId returns nothing
if AiFightHeld[playerId]then
set AiFightHeld[playerId]=false
if not AiDefHeld[playerId]then
set AiPlayerTimeThreshold[832+playerId]=ElapsedGameSeconds
endif
endif
endfunction
function AiFightEnd takes integer side returns nothing
local integer playerId=side*6+1
call AiTelEvent("F"+AiTelTime()+" s="+I2S(side)+" r=end od="+I2S(AiFightSideDeaths(side)-AiFightDeaths[side])+" ed="+I2S(AiFightSideDeaths(1-side)-AiFightEnemyDeaths[side]))
set AiFightSeen[side]=0.
set AiFightMode[side]=0
set AiFightFocus[side]=null
loop
exitwhen playerId>side*6+5
set AiFightIn[playerId]=false
call AiFightRelease(playerId)
set playerId=playerId+1
endloop
endfunction
function AiFightOrders takes integer side returns nothing
local integer playerId=side*6+1
local unit u
local unit retreatTo
if AiFightMode[side]==1 and AiFightFocus[side]!=null then
call AiCtrlOpen(side,AiFightFocus[side])
endif
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if AiFightHeld[playerId]and(AiFightMode[side]!=2 or not AiFightIn[playerId]or not AiPlanHeroAlive(playerId)or IsHeroLowHealthOrMana(u))then
call AiFightRelease(playerId)
endif
if AiFightMode[side]==2 and AiFightIn[playerId]and AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and not AiDefHeld[playerId]and not IsHeroLowHealthOrMana(u)and GetUnitCurrentOrder(u)<852000 and(AiPrimaryTargetUnit[playerId]==null or GetWidgetLife(AiPrimaryTargetUnit[playerId])<=.405 or GetUnitLifePercent(AiPrimaryTargetUnit[playerId])>=20. or not IsUnitInRange(u,AiPrimaryTargetUnit[playerId],600.))then
set AiPlayerTimeThreshold[624+playerId]=0.
if ElapsedGameSeconds>=AiFightOrderAt[playerId]then
set AiPrimaryTargetUnit[playerId]=null
if PlayerLaneRole[playerId]>=9 then
call AiAssignHeroLanePush(u,AiPlanLaneTarget(side,PlayerLaneRole[64+playerId]))
endif
set retreatTo=AiSurroundTargetUnit[playerId]
if retreatTo==null then
set retreatTo=AiPlanBaseUnit(side)
endif
set AiFightOrderAt[playerId]=ElapsedGameSeconds+1.
set AiFightHeld[playerId]=true
call IssuePointOrderById(u,851986,GetUnitX(retreatTo),GetUnitY(retreatTo))
call AiExpHit(13,playerId)
endif
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+1.5)
elseif AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and not AiDefHeld[playerId]and ElapsedGameSeconds>=AiFightOrderAt[playerId]and IsUnitOrderInterruptible(u)then
if AiFightMode[side]==1 and AiFightFocus[side]!=null then
if AiFightIn[playerId]then
if not IsHeroLowHealthOrMana(u)and ElapsedGameSeconds>=AiTowerAvoid[playerId]and(AiPrimaryTargetUnit[playerId]!=AiFightFocus[side]or GetUnitCurrentOrder(u)!=851983)then
set AiPrimaryTargetUnit[playerId]=AiFightFocus[side]
set AiFightOrderAt[playerId]=ElapsedGameSeconds+1.
call IssueTargetOrderById(u,851983,AiFightFocus[side])
call AiExpHit(13,playerId)
endif
elseif IsUnitInRangeXY(u,AiFightX[side],AiFightY[side],2600.)and(PlayerLaneRole[playerId]==1 or PlayerLaneRole[playerId]==9)and GetUnitLifePercent(u)>50. and not IsHeroLowHealthOrMana(u)then
set AiFightOrderAt[playerId]=ElapsedGameSeconds+2.
call IssuePointOrderById(u,851983,AiFightX[side],AiFightY[side])
call AiExpHit(13,playerId)
endif
endif
endif
set playerId=playerId+1
endloop
set u=null
set retreatTo=null
endfunction
function AiFightUpdate takes integer side returns nothing
local integer enemySide=1-side
local integer enemyId=enemySide*6+1
local integer playerId
local integer seed=-1
local integer bestCount=0
local integer count
local boolean touching
local unit seedUnit
local unit u
local real ourPower=0.
local real enemyPower=0.
local real sumX=0.
local real sumY=0.
local integer want=0
local integer bestFocus=-1
local real bestScore=0.
local real score
local real lowestLife=100.
if not AiExpOn(13,side*6+1)then
if AiFightSeen[side]>0. then
call AiFightEnd(side)
endif
return
endif
loop
exitwhen enemyId>enemySide*6+5
if AiFightCounts(enemyId,side)then
set seedUnit=TrackedSideUnit[enemyId]
set count=0
set touching=false
set playerId=1
loop
exitwhen playerId>11
if playerId!=6 and AiFightCounts(playerId,side)and IsUnitInRange(TrackedSideUnit[playerId],seedUnit,1500.)then
set count=count+1
if AiExpTeam(playerId)==side and IsUnitInRange(TrackedSideUnit[playerId],seedUnit,1200.)then
set touching=true
endif
endif
set playerId=playerId+1
endloop
if touching and count>bestCount then
set bestCount=count
set seed=enemyId
endif
endif
set enemyId=enemyId+1
endloop
if seed<0 or bestCount<3 then
if AiFightSeen[side]>0. and ElapsedGameSeconds>AiFightSeen[side]+3. then
call AiFightEnd(side)
endif
set seedUnit=null
return
endif
set seedUnit=TrackedSideUnit[seed]
set count=0
set playerId=1
loop
exitwhen playerId>11
if playerId!=6 and AiFightCounts(playerId,side)and IsUnitInRange(TrackedSideUnit[playerId],seedUnit,1500.)then
set count=count+1
set sumX=sumX+GetUnitX(TrackedSideUnit[playerId])
set sumY=sumY+GetUnitY(TrackedSideUnit[playerId])
endif
set playerId=playerId+1
endloop
set AiFightX[side]=sumX/count
set AiFightY[side]=sumY/count
set playerId=1
loop
exitwhen playerId>11
if playerId!=6 and AiFightCounts(playerId,side)and IsUnitInRangeXY(TrackedSideUnit[playerId],AiFightX[side],AiFightY[side],1500.)then
if AiExpTeam(playerId)==side then
set ourPower=ourPower+AiFightHeroPower(playerId,side)
set lowestLife=RMinBJ(lowestLife,GetUnitLifePercent(TrackedSideUnit[playerId]))
else
set enemyPower=enemyPower+AiFightHeroPower(playerId,side)
endif
endif
set playerId=playerId+1
endloop
set ourPower=ourPower+AiFightTowerPower(side,AiFightX[side],AiFightY[side])
set enemyPower=enemyPower+AiFightTowerPower(enemySide,AiFightX[side],AiFightY[side])
if AiFightSeen[side]<=0. then
set AiFightSince[side]=ElapsedGameSeconds
set AiFightMode[side]=0
set AiFightDeaths[side]=AiFightSideDeaths(side)
set AiFightEnemyDeaths[side]=AiFightSideDeaths(enemySide)
call AiTelEvent("F"+AiTelTime()+" s="+I2S(side)+" r=start n="+I2S(bestCount)+" op="+I2S(R2I(ourPower))+" ep="+I2S(R2I(enemyPower)))
endif
set AiFightSeen[side]=ElapsedGameSeconds
if ourPower>=enemyPower*1.25 or(AiFightMode[side]==1 and ourPower>=enemyPower*.95)then
set want=1
elseif ourPower<=enemyPower*.75 or(AiFightMode[side]==2 and ourPower<=enemyPower*1.1)then
set want=2
endif
if ElapsedGameSeconds<480. and bestCount<4 and((want==1 and ElapsedGameSeconds>=AiGankLaunchAt[side]+40.)or(want==2 and lowestLife>=60.))then
set want=0
endif
if want!=AiFightMode[side]and(AiFightMode[side]==0 or ElapsedGameSeconds>=AiFightSince[side]+4.)then
set AiFightMode[side]=want
set AiFightSince[side]=ElapsedGameSeconds
call AiTelEvent("F"+AiTelTime()+" s="+I2S(side)+" r="+I2S(want)+" op="+I2S(R2I(ourPower))+" ep="+I2S(R2I(enemyPower)))
endif
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
set AiFightIn[playerId]=AiPlanHeroAlive(playerId)and IsUnitInRangeXY(TrackedSideUnit[playerId],AiFightX[side],AiFightY[side],1500.)
set playerId=playerId+1
endloop
if AiFightMode[side]==1 then
set enemyId=enemySide*6+1
loop
exitwhen enemyId>enemySide*6+5
if AiFightCounts(enemyId,side)and IsUnitInRangeXY(TrackedSideUnit[enemyId],AiFightX[side],AiFightY[side],1500.)then
set score=AiFightFocusScore(enemyId,side)
if score>0. and(bestFocus<0 or score>bestScore)then
set bestFocus=enemyId
set bestScore=score
endif
endif
set enemyId=enemyId+1
endloop
set u=AiFightFocus[side]
if bestFocus>=0 and(u==null or GetWidgetLife(u)<=.405 or not IsUnitVisible(u,AiPlanBasePlayer(side))or not IsUnitInRangeXY(u,AiFightX[side],AiFightY[side],1700.)or GetUnitAbilityLevel(u,'B02F')>0 or bestScore>AiFightFocusScore(GetPlayerId(GetOwningPlayer(u)),side)*1.6)then
set AiFightFocus[side]=TrackedSideUnit[bestFocus]
endif
endif
call AiFightOrders(side)
set seedUnit=null
set u=null
endfunction
function AiGankAnnounce takes integer side,string text returns nothing
local integer playerId=side*6+1
loop
exitwhen playerId>side*6+5
if GetPlayerSlotState(Player(playerId))==PLAYER_SLOT_STATE_PLAYING and GetPlayerController(Player(playerId))==MAP_CONTROL_USER then
call DisplayTimedTextToPlayer(Player(playerId),0,0,8.,"|cff66ccffAI gank:|r "+text)
endif
set playerId=playerId+1
endloop
endfunction
function AiGankCandidate takes integer playerId,unit targetUnit returns boolean
local unit u=TrackedSideUnit[playerId]
local boolean ok2=AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and PlayerLaneRole[playerId]==1 and not AiDefHeld[playerId]and GetHeroLevel(u)>=2 and GetUnitLifePercent(u)>60. and GetUnitManaPercent(u)>30. and not IsUnitInRange(u,targetUnit,1300.)and AiPrimaryTargetUnit[playerId]==null
set u=null
return ok2
endfunction
function AiGankPlan takes integer side,integer target returns boolean
local integer enemySide=1-side
local integer playerId=side*6+1
local integer other
local integer attackers=0
local real firstCost=99999.
local real secondCost=99999.
local real cost
local real attack=0.
local real defense=0.
local unit u
local unit targetUnit=TrackedSideUnit[target]
set AiGankFirst=-1
set AiGankSecond=-1
loop
exitwhen playerId>side*6+5
if AiGankCandidate(playerId,targetUnit)then
set u=TrackedSideUnit[playerId]
set cost=DistanceBetweenWidgets(u,targetUnit)/RMaxBJ(GetUnitMoveSpeed(u),200.)
if cost<=22. then
if AiExpOn(15,playerId)and AiPos[playerId]==1 then
set cost=cost*3.
elseif AiExpOn(15,playerId)and AiPos[playerId]<=3 then
set cost=cost*1.4
endif
if cost<firstCost then
set AiGankSecond=AiGankFirst
set secondCost=firstCost
set AiGankFirst=playerId
set firstCost=cost
elseif cost<secondCost then
set AiGankSecond=playerId
set secondCost=cost
endif
endif
endif
set playerId=playerId+1
endloop
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPlanHeroAlive(playerId)and(playerId==AiGankFirst or playerId==AiGankSecond or IsUnitInRange(TrackedSideUnit[playerId],targetUnit,1300.))then
set attackers=attackers+1
set attack=attack+AiFightHeroPower(playerId,side)
endif
set playerId=playerId+1
endloop
set other=enemySide*6+1
loop
exitwhen other>enemySide*6+5
if AiPlanHeroAlive(other)and(other==target or(IsUnitVisible(TrackedSideUnit[other],AiPlanBasePlayer(side))and IsUnitInRange(TrackedSideUnit[other],targetUnit,1300.)))then
set defense=defense+AiFightHeroPower(other,side)
endif
set other=other+1
endloop
set defense=defense+AiMissingPower(side,GetUnitX(targetUnit),GetUnitY(targetUnit))
set AiGankCtrl=false
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if AiPlanHeroAlive(playerId)and(playerId==AiGankFirst or playerId==AiGankSecond or IsUnitInRange(u,targetUnit,1300.))and AiHasDisable(GetUnitTypeId(u))and GetUnitState(u,UNIT_STATE_MANA)>=75. then
set AiGankCtrl=true
endif
set playerId=playerId+1
endloop
set AiGankAttack=attack
set AiGankDefense=defense
set u=null
set targetUnit=null
return AiGankFirst>=0 and attackers>=2 and attack>=defense*1.6 and(AiGankCtrl or attack>=defense*2.4 or GetUnitLifePercent(TrackedSideUnit[target])<40.)
endfunction
function AiGankUpdate takes integer side returns nothing
local integer enemySide=1-side
local integer enemyId=enemySide*6+1
local integer playerId=side*6+1
local integer other
local integer target=-1
local integer helpers
local integer first=-1
local integer second=-1
local real worth
local real bestWorth=0.
local boolean ctrl=false
local real attack=0.
local real defense=0.
local unit u
local unit targetUnit
local string text
if not AiExpOn(14,side*6+1)or ElapsedGameSeconds<90. or ElapsedGameSeconds<AiGankNext[side]or AiFightMode[side]!=0 then
return
endif
if(AiExpOn(11,side*6+1)and AiPlanMode[side]!=0)or AiGankActive[side]then
return
endif
loop
exitwhen playerId>side*6+5
if PlayerLaneRole[playerId]==9 and PlayerLaneRole[272+playerId]!=0 then
return
endif
set playerId=playerId+1
endloop
loop
exitwhen enemyId>enemySide*6+5
set u=TrackedSideUnit[enemyId]
if AiPlanHeroAlive(enemyId)and IsUnitVisible(u,AiPlanBasePlayer(side))then
set helpers=0
set other=enemySide*6+1
loop
exitwhen other>enemySide*6+5
if other!=enemyId and AiPlanHeroAlive(other)and IsUnitInRange(TrackedSideUnit[other],u,1300.)then
set helpers=helpers+1
endif
set other=other+1
endloop
if helpers<=1 and(AiFightTowerPower(enemySide,GetUnitX(u),GetUnitY(u))==0. or GetUnitLifePercent(u)<35.)then
set worth=AiPlanPower(enemyId,side)*(1.4-GetUnitLifePercent(u)/100.)
if helpers==0 then
set worth=worth*1.3
endif
if AiExpOn(15,side*6+1)and AiPos[enemyId]==1 then
set worth=worth*1.4
elseif AiExpOn(15,side*6+1)and AiPos[enemyId]==2 then
set worth=worth*1.2
endif
if worth>bestWorth and AiGankPlan(side,enemyId)then
set bestWorth=worth
set target=enemyId
set first=AiGankFirst
set second=AiGankSecond
set attack=AiGankAttack
set defense=AiGankDefense
set ctrl=AiGankCtrl
endif
endif
endif
set enemyId=enemyId+1
endloop
if target<0 then
set u=null
return
endif
set targetUnit=TrackedSideUnit[target]
set AiGankNext[side]=ElapsedGameSeconds+25.+GetRandomReal(0.,10.)
set AiGankLaunchAt[side]=ElapsedGameSeconds
call AiAssignHeroCounterPush(TrackedSideUnit[first],targetUnit)
call AiExpHit(14,first)
set text=GetUnitName(TrackedSideUnit[first])
if second>=0 then
call AiAssignHeroCounterPush(TrackedSideUnit[second],targetUnit)
call AiExpHit(14,second)
set text=text+" + "+GetUnitName(TrackedSideUnit[second])
endif
set AiGankActive[side]=true
set AiGankTgt[side]=targetUnit
set AiGankG1[side]=first
set AiGankG2[side]=second
set AiGankEnd[side]=ElapsedGameSeconds+40.
if not AiSmokeUse(first,targetUnit)and second>=0 then
call AiSmokeUse(second,targetUnit)
endif
call AiTelEvent("G"+AiTelTime()+" s="+I2S(side)+" tg="+I2S(target)+" g1="+I2S(first)+" g2="+I2S(second)+" a="+I2S(R2I(attack))+" d="+I2S(R2I(defense))+" c="+AiTelBoolStr(ctrl))
call AiGankAnnounce(side,text+" -> "+GetUnitName(targetUnit))
set u=null
set targetUnit=null
endfunction
function AiGankRecall takes integer side,integer playerId returns nothing
if playerId>=0 and AiPlanHeroAlive(playerId)and PlayerLaneRole[playerId]==9 and PlayerLaneRole[272+playerId]!=0 then
call AiAssignHeroLanePush(TrackedSideUnit[playerId],AiPlanLaneTarget(side,PlayerLaneRole[64+playerId]))
endif
endfunction
function AiGankWatch takes integer side returns nothing
local unit targetUnit=AiGankTgt[side]
local integer enemySide=1-side
local integer other
local integer playerId
local real attack=0.
local real defense=0.
local boolean close=false
local string why=""
if not AiGankActive[side]then
return
endif
if ElapsedGameSeconds>AiGankEnd[side]or targetUnit==null or GetWidgetLife(targetUnit)<=.405 then
set why="end"
elseif IsUnitVisible(targetUnit,AiPlanBasePlayer(side))then
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPlanHeroAlive(playerId)and(IsUnitInRange(TrackedSideUnit[playerId],targetUnit,1300.)or((playerId==AiGankG1[side]or playerId==AiGankG2[side])and PlayerLaneRole[playerId]==9 and PlayerLaneRole[272+playerId]!=0))then
set attack=attack+AiFightHeroPower(playerId,side)
if IsUnitInRange(TrackedSideUnit[playerId],targetUnit,700.)then
set close=true
endif
endif
set playerId=playerId+1
endloop
set other=enemySide*6+1
loop
exitwhen other>enemySide*6+5
if AiPlanHeroAlive(other)and(TrackedSideUnit[other]==targetUnit or(IsUnitVisible(TrackedSideUnit[other],AiPlanBasePlayer(side))and IsUnitInRange(TrackedSideUnit[other],targetUnit,1300.)))then
set defense=defense+AiFightHeroPower(other,side)
endif
set other=other+1
endloop
set defense=defense+AiMissingPower(side,GetUnitX(targetUnit),GetUnitY(targetUnit))
if close then
call AiCtrlOpen(side,targetUnit)
endif
if not close and AiFightTowerPower(enemySide,GetUnitX(targetUnit),GetUnitY(targetUnit))>0. and GetUnitLifePercent(targetUnit)>=35. then
set why="tower"
elseif defense*1.3>attack then
set why="help"
endif
endif
if why!="" then
set AiGankActive[side]=false
call AiTelEvent("Z"+AiTelTime()+" s="+I2S(side)+" r="+why)
call AiGankRecall(side,AiGankG1[side])
call AiGankRecall(side,AiGankG2[side])
if why!="end" then
call AiGankAnnounce(side,"called off ("+why+")")
call AiExpHit(14,side*6+1)
endif
endif
set targetUnit=null
endfunction
function AiCombatTick takes nothing returns nothing
if ElapsedGameSeconds<5. or not AiPlanReady then
return
endif
call AiSeenUpdate(0)
call AiSeenUpdate(1)
call AiWatchUpdate()
call AiThreatUpdate(0)
call AiThreatUpdate(1)
call AiFightUpdate(0)
call AiFightUpdate(1)
call AiGankWatch(0)
call AiGankWatch(1)
set AiCombatCounter=AiCombatCounter+1
if AiCombatCounter==2 then
elseif AiCombatCounter>=4 then
set AiCombatCounter=0
call AiGankUpdate(0)
call AiGankUpdate(1)
endif
endfunction
function AiCombatInit takes nothing returns nothing
local trigger t=CreateTrigger()
local trigger t2=CreateTrigger()
local trigger t3=CreateTrigger()
local trigger t4=CreateTrigger()
local integer playerId=1
set AiTowerTrig=CreateTrigger()
call TriggerAddCondition(AiTowerTrig,Condition(function AiTowerOnDamaged))
loop
exitwhen playerId>11
call TriggerRegisterPlayerUnitEvent(t4,Player(playerId),EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER,null)
call TriggerRegisterPlayerUnitEvent(t4,Player(playerId),EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER,null)
call TriggerRegisterPlayerUnitEvent(t,Player(playerId),EVENT_PLAYER_HERO_SKILL,null)
call TriggerRegisterPlayerUnitEvent(t2,Player(playerId),EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER,null)
call TriggerRegisterPlayerUnitEvent(t2,Player(playerId),EVENT_PLAYER_UNIT_ISSUED_ORDER,null)
call TriggerRegisterPlayerUnitEvent(t3,Player(playerId),EVENT_PLAYER_UNIT_SPELL_CAST,null)
set playerId=playerId+1
endloop
call TriggerAddCondition(t,Condition(function AiUltOnLearn))
call TriggerAddCondition(t2,Condition(function AiUltOnOrder))
call TriggerAddCondition(t3,Condition(function AiUltOnCastLearn))
call TriggerAddCondition(t4,Condition(function AiHomeOrder))
set t4=null
set t=null
set t2=null
set t3=null
call TimerStart(CreateTimer(),.5,true,function AiCombatTick)
endfunction

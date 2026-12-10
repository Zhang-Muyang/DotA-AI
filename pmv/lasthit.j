function AiLhDamage takes unit heroUnit,unit targetUnit returns real
local integer playerId=GetPlayerId(GetOwningPlayer(heroUnit))
local integer typeId=GetUnitTypeId(targetUnit)
if LoadInteger(AiLhTable,playerId,typeId)>0 then
return LoadReal(AiLhTable,playerId,typeId)
elseif LoadInteger(AiLhTable,playerId,0)>0 then
return LoadReal(AiLhTable,playerId,0)
endif
return AiEstimateLastHitHp(heroUnit)
endfunction
function AiLhWindow takes unit heroUnit,unit targetUnit,integer playerId returns real
if AiExpOn(6,playerId)then
return AiLhDamage(heroUnit,targetUnit)*2.5+40.
endif
return 150.
endfunction
function AiLhArm takes integer playerId,unit targetUnit returns boolean
local unit heroUnit=TrackedSideUnit[playerId]
local real range
local real distance
local real angle
local integer order
if AiPosYield(playerId,targetUnit)or AiHumanYield(playerId,targetUnit)or ElapsedGameSeconds<AiTowerAvoid[playerId]then
set heroUnit=null
return false
endif
if AiLhTarget[playerId]!=targetUnit then
set AiLhTarget[playerId]=targetUnit
set AiLhPrevHp[playerId]=-1.
set AiLhDps[playerId]=0.
set AiLhArmedAt[playerId]=ElapsedGameSeconds
endif
set AiLhExpire[playerId]=ElapsedGameSeconds+2.
set range=GetHeroAttackRange(heroUnit)
set order=GetUnitCurrentOrder(heroUnit)
set distance=DistanceBetweenWidgets(heroUnit,targetUnit)
if order==851983 and AiPrimaryTargetUnit[96+playerId]==targetUnit then
elseif ElapsedGameSeconds>AiLhArmedAt[playerId]+6. or(ElapsedGameSeconds>AiLhArmedAt[playerId]+2.5 and AiLhDps[playerId]<8.)then
set AiLhTarget[playerId]=null
set AiPrimaryTargetUnit[96+playerId]=targetUnit
call DisableTrigger(PerPlayerAiControlTrigger[playerId])
call IssueTargetOrderById(heroUnit,851983,targetUnit)
call EnableTrigger(PerPlayerAiControlTrigger[playerId])
elseif distance>range+350. then
set angle=Atan2(GetUnitY(heroUnit)-GetUnitY(targetUnit),GetUnitX(heroUnit)-GetUnitX(targetUnit))
call IssuePointOrderById(heroUnit,851986,GetUnitX(targetUnit)+(range+80.)*Cos(angle),GetUnitY(targetUnit)+(range+80.)*Sin(angle))
elseif order!=851993 and order!=851986 then
call IssueImmediateOrderById(heroUnit,851993)
endif
set heroUnit=null
return true
endfunction
function AiLhLearn takes integer playerId,integer typeId,real damage returns nothing
local integer n=LoadInteger(AiLhTable,playerId,typeId)
local real avg=LoadReal(AiLhTable,playerId,typeId)
if n<3 then
set avg=(avg*n+damage)/(n+1)
elseif damage>avg*1.5 or damage<avg*.6 then
return
else
set avg=avg*.8+damage*.2
endif
call SaveReal(AiLhTable,playerId,typeId,avg)
call SaveInteger(AiLhTable,playerId,typeId,n+1)
endfunction
function AiLhOnDamaged takes nothing returns boolean
local unit source=GetEventDamageSource()
local real damage=GetEventDamage()
local integer order
local integer playerId
if damage>1. and source!=null and IsUnitType(source,UNIT_TYPE_HERO)and GetPlayerController(GetOwningPlayer(source))==MAP_CONTROL_COMPUTER then
set order=GetUnitCurrentOrder(source)
if order==851983 or order==851971 or order==0 then
set playerId=GetPlayerId(GetOwningPlayer(source))
call AiLhLearn(playerId,GetUnitTypeId(GetTriggerUnit()),damage)
call AiLhLearn(playerId,0,damage)
endif
endif
set source=null
return false
endfunction
function AiLhNewDamageTrigger takes nothing returns nothing
if AiLhDamageTrigger!=null then
call DestroyTrigger(AiLhDamageTrigger)
endif
set AiLhDamageTrigger=CreateTrigger()
call TriggerAddCondition(AiLhDamageTrigger,Condition(function AiLhOnDamaged))
set AiLhGeneration=AiLhGeneration+1
set AiLhNextRefresh=ElapsedGameSeconds+300.
endfunction
function AiLhOnAttacked takes nothing returns boolean
local unit attacker=GetAttacker()
local unit target=GetTriggerUnit()
local integer key=GetHandleId(target)
if IsUnitType(attacker,UNIT_TYPE_HERO)and GetPlayerController(GetOwningPlayer(attacker))==MAP_CONTROL_COMPUTER and not IsUnitType(target,UNIT_TYPE_HERO)and not IsUnitType(target,UNIT_TYPE_STRUCTURE)and LoadInteger(AiLhTable,key,0)!=AiLhGeneration then
call SaveInteger(AiLhTable,key,0,AiLhGeneration)
call TriggerRegisterUnitEvent(AiLhDamageTrigger,target,EVENT_UNIT_DAMAGED)
endif
set attacker=null
set target=null
return false
endfunction
function AiLhTickPlayer takes integer playerId returns nothing
local unit heroUnit=TrackedSideUnit[playerId]
local unit targetUnit=AiLhTarget[playerId]
local real life
local real drop
local real distance
local real lead
local real gap
if heroUnit==null or GetWidgetLife(heroUnit)<=.405 or GetWidgetLife(targetUnit)<=.405 or ElapsedGameSeconds>AiLhExpire[playerId] or ElapsedGameSeconds<AiTowerAvoid[playerId]or PlayerLaneRole[playerId]!=1 or not AiExpOn(6,playerId)or IsHeroLowHealthOrMana(heroUnit)or not IsUnitInRange(heroUnit,targetUnit,1000.)then
set AiLhTarget[playerId]=null
else
set life=GetWidgetLife(targetUnit)
if AiLhPrevHp[playerId]>=0. then
set drop=RMaxBJ((AiLhPrevHp[playerId]-life)/AiLhTickInterval,0.)
set AiLhDps[playerId]=AiLhDps[playerId]*.6+drop*.4
endif
set AiLhPrevHp[playerId]=life
set distance=DistanceBetweenWidgets(heroUnit,targetUnit)
set gap=RMaxBJ(distance-GetHeroAttackRange(heroUnit)-50.,0.)
set lead=AiLhAttackPoint+gap/RMaxBJ(GetUnitMoveSpeed(heroUnit),100.)
if IsUnitType(heroUnit,UNIT_TYPE_RANGED_ATTACKER)then
set lead=lead+RMinBJ(distance,GetHeroAttackRange(heroUnit))/AiLhProjectileSpeed
endif
if life-AiLhDps[playerId]*lead<=AiLhDamage(heroUnit,targetUnit)and(AiPosYield(playerId,targetUnit)or AiHumanYield(playerId,targetUnit))then
set AiLhTarget[playerId]=null
elseif life-AiLhDps[playerId]*lead<=AiLhDamage(heroUnit,targetUnit)then
set AiLhTarget[playerId]=null
set AiPrimaryTargetUnit[96+playerId]=targetUnit
call DisableTrigger(PerPlayerAiControlTrigger[playerId])
call IssueTargetOrderById(heroUnit,851983,targetUnit)
call EnableTrigger(PerPlayerAiControlTrigger[playerId])
call AiExpHit(6,playerId)
endif
endif
set heroUnit=null
set targetUnit=null
endfunction
function AiLhTick takes nothing returns nothing
local integer playerId=1
if ElapsedGameSeconds>=AiLhNextRefresh then
call AiLhNewDamageTrigger()
endif
loop
exitwhen playerId>11
if AiLhTarget[playerId]!=null then
call AiLhTickPlayer(playerId)
endif
set playerId=playerId+1
endloop
endfunction
function AiLhInit takes nothing returns nothing
local trigger t=CreateTrigger()
local integer playerId=0
set AiLhTable=InitHashtable()
call AiLhNewDamageTrigger()
loop
exitwhen playerId>15
call TriggerRegisterPlayerUnitEvent(t,Player(playerId),EVENT_PLAYER_UNIT_ATTACKED,null)
set playerId=playerId+1
endloop
call TriggerAddCondition(t,Condition(function AiLhOnAttacked))
call TimerStart(CreateTimer(),AiLhTickInterval,true,function AiLhTick)
set t=null
endfunction

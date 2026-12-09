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
if not IsHeroLowHealthOrMana(u)and(AiPrimaryTargetUnit[playerId]!=AiFightFocus[side]or GetUnitCurrentOrder(u)!=851983)then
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
if ourPower>=enemyPower*1.25 then
set want=1
elseif ourPower<=enemyPower*.75 then
set want=2
endif
if ElapsedGameSeconds<480. and bestCount<4 and((want==1 and ElapsedGameSeconds>=AiGankLaunchAt[side]+40.)or(want==2 and lowestLife>=60.))then
set want=0
endif
if want!=AiFightMode[side]and(AiFightMode[side]==0 or ElapsedGameSeconds>=AiFightSince[side]+2.5)then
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
if bestFocus>=0 and(u==null or GetWidgetLife(u)<=.405 or not IsUnitVisible(u,AiPlanBasePlayer(side))or not IsUnitInRangeXY(u,AiFightX[side],AiFightY[side],1700.)or GetUnitAbilityLevel(u,'B02F')>0 or bestScore>AiFightFocusScore(GetPlayerId(GetOwningPlayer(u)),side)*1.3)then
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
if AiPlanHeroAlive(other)and(other==target or IsUnitInRange(TrackedSideUnit[other],targetUnit,1300.))then
set defense=defense+AiFightHeroPower(other,side)
endif
set other=other+1
endloop
set AiGankAttack=attack
set AiGankDefense=defense
set u=null
set targetUnit=null
return AiGankFirst>=0 and attackers>=2 and attack>=defense*1.6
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
local real attack=0.
local real defense=0.
local unit u
local unit targetUnit
local string text
if not AiExpOn(14,side*6+1)or ElapsedGameSeconds<90. or ElapsedGameSeconds<AiGankNext[side]or AiFightMode[side]!=0 then
return
endif
if AiExpOn(11,side*6+1)and AiPlanMode[side]!=0 then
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
call AiTelEvent("G"+AiTelTime()+" s="+I2S(side)+" tg="+I2S(target)+" g1="+I2S(first)+" g2="+I2S(second)+" a="+I2S(R2I(attack))+" d="+I2S(R2I(defense)))
call AiGankAnnounce(side,text+" -> "+GetUnitName(targetUnit))
set u=null
set targetUnit=null
endfunction
function AiCombatTick takes nothing returns nothing
if ElapsedGameSeconds<5. or not AiPlanReady then
return
endif
call AiFightUpdate(0)
call AiFightUpdate(1)
set AiCombatCounter=AiCombatCounter+1
if AiCombatCounter>=4 then
set AiCombatCounter=0
call AiGankUpdate(0)
call AiGankUpdate(1)
endif
endfunction
function AiCombatInit takes nothing returns nothing
call TimerStart(CreateTimer(),.5,true,function AiCombatTick)
endfunction

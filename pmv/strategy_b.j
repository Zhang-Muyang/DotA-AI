function AiPlanBaseUnit takes integer side returns unit
if side==0 then
return SentinelBaseStructure
endif
return ScourgeFountain
endfunction
function AiPlanBasePlayer takes integer side returns player
if side==0 then
return SentinelPlayer[0]
endif
return ScourgePlayer[0]
endfunction
function AiPlanGroupLane takes integer side returns integer
local integer lane=Team1PrimaryLaneChoice
if side==0 then
set lane=Team2PrimaryLaneChoice
endif
if lane<0 or lane>2 then
return 0
endif
return lane
endfunction
function AiPlanLaneTarget takes integer side,integer lane returns unit
if side==0 then
if lane==1 then
return CandidateUnitByIndex[29+SideShopSelectionA]
elseif lane==2 then
return CandidateUnitByIndex[49+SideShopSelectionB]
endif
return CandidateUnitByIndex[9+MenuSelectionIndexA]
endif
if lane==1 then
return CandidateUnitByIndex[139-SideShopSelectionA]
elseif lane==2 then
return CandidateUnitByIndex[159-SideShopSelectionB]
endif
return CandidateUnitByIndex['u'-MenuSelectionIndexA]
endfunction
function AiTpRun takes nothing returns nothing
local unit u=AiTpHero
local unit dest=AiTpDest
local integer playerId=GetPlayerId(GetOwningPlayer(u))
set AiTpBusyUntil[playerId]=ElapsedGameSeconds+5.
if AiX9Teleport(u,dest)then
call AiExpHit(21,playerId)
call AiTelEvent("P"+AiTelTime()+" s="+I2S(AiExpTeam(playerId))+" p="+I2S(playerId)+" st="+I2S(PlayerLaneRole[playerId]))
else
set AiTpBusyUntil[playerId]=0.
endif
set u=null
set dest=null
endfunction
function AiTpStart takes unit u,unit dest returns nothing
set AiTpHero=u
set AiTpDest=dest
call ExecuteFunc("AiTpRun")
set AiTpHero=null
set AiTpDest=null
endfunction
function AiTpBusy takes integer playerId returns boolean
return ElapsedGameSeconds<AiTpBusyUntil[playerId]and GetUnitCurrentOrder(TrackedSideUnit[playerId])>=852000
endfunction
function AiTpToward takes integer playerId,real x,real y returns boolean
local unit u=TrackedSideUnit[playerId]
local integer side=AiExpTeam(playerId)
local unit best=null
local real bestDistance=99999.
local real d
local integer i=0
local boolean done=false
if AiExpOn(21,playerId)and ElapsedGameSeconds>=AiTpNext[playerId]and AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and not IsHeroLowHealthOrMana(u)then
loop
exitwhen i>=AiTowerCount[side]
if GetWidgetLife(AiTower[side*24+i])>.405 then
set d=SquareRoot((GetUnitX(AiTower[side*24+i])-x)*(GetUnitX(AiTower[side*24+i])-x)+(GetUnitY(AiTower[side*24+i])-y)*(GetUnitY(AiTower[side*24+i])-y))
if d<bestDistance then
set best=AiTower[side*24+i]
set bestDistance=d
endif
endif
set i=i+1
endloop
if best!=null and SquareRoot((GetUnitX(u)-x)*(GetUnitX(u)-x)+(GetUnitY(u)-y)*(GetUnitY(u)-y))-bestDistance>4000. then
set AiTpNext[playerId]=ElapsedGameSeconds+15.
call AiTpStart(u,best)
set done=ElapsedGameSeconds<AiTpBusyUntil[playerId]
endif
endif
set u=null
set best=null
return done
endfunction
function AiPlanMoveHero takes integer playerId,integer side,integer lane returns nothing
local integer countBase='p'+side*6
local integer oldLane=PlayerLaneRole[64+playerId]
if AiPlanMode[side]==0 then
set lane=AiLaneAvoid(playerId,lane)
endif
if oldLane==lane or AiTpBusy(playerId)then
return
endif
if oldLane>=0 and oldLane<=2 then
set AiSelectionCountData[countBase+oldLane]=AiSelectionCountData[countBase+oldLane]-1
endif
set AiSelectionCountData[countBase+lane]=AiSelectionCountData[countBase+lane]+1
set PlayerLaneRole[64+playerId]=lane
call AiTpToward(playerId,GetUnitX(AiPlanLaneTarget(side,lane)),GetUnitY(AiPlanLaneTarget(side,lane)))
if PlayerLaneRole[playerId]==1 then
call DirectHeroToLaneNearUnit(TrackedSideUnit[playerId],AiPlanLaneTarget(side,lane))
if not IsHeroLowHealthOrMana(TrackedSideUnit[playerId])and AiAssignedUnit[playerId]!=null and not AiTpBusy(playerId)then
call IssuePointOrderById(TrackedSideUnit[playerId],851983,GetUnitX(AiAssignedUnit[playerId]),GetUnitY(AiAssignedUnit[playerId]))
endif
else
call AiAssignHeroLanePush(TrackedSideUnit[playerId],AiPlanLaneTarget(side,lane))
endif
endfunction
function AiPlanMovable takes integer playerId returns boolean
local unit u=TrackedSideUnit[playerId]
local boolean movable=AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and AiExpOn(8,playerId)and(PlayerLaneRole[playerId]==1 or PlayerLaneRole[playerId]==9)and AiPrimaryTargetUnit[playerId]==null and GetUnitLifePercent(u)>50. and not AiDefHeld[playerId]
set u=null
return movable
endfunction
function AiPlanGather takes integer side returns nothing
local integer lane=AiPlanGroupLane(side)
local integer playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPlanMovable(playerId)and AiPlanCarryJoins(side,playerId)and not(AiSiegeOn[playerId]and AiSiegeTarget[playerId]!=null)then
call AiPlanMoveHero(playerId,side,lane)
elseif PlayerLaneRole[playerId]==10 and AiExpOn(11,playerId)and AiPlanCarryJoins(side,playerId)then
set AiPlayerTimeThreshold[432+playerId]=0.
endif
set playerId=playerId+1
endloop
endfunction
function AiPlanSpread takes integer side returns nothing
local integer lane=AiPlanGroupLane(side)
local integer countBase='p'+side*6
local integer playerId=side*6+1
local integer kept=0
local integer laneA=1
local integer laneB=2
if lane==1 then
set laneA=0
elseif lane==2 then
set laneB=0
endif
loop
exitwhen playerId>side*6+5
if AiPlanMovable(playerId)and PlayerLaneRole[64+playerId]==lane then
if kept<2 then
set kept=kept+1
elseif AiSelectionCountData[countBase+laneA]<=AiSelectionCountData[countBase+laneB]then
call AiPlanMoveHero(playerId,side,laneA)
else
call AiPlanMoveHero(playerId,side,laneB)
endif
endif
set playerId=playerId+1
endloop
endfunction
function AiPlanLaneName takes integer lane returns string
if lane==1 then
return "top"
elseif lane==2 then
return "bottom"
endif
return "middle"
endfunction
function AiPlanAnnounce takes integer side,integer mode,integer reason returns nothing
local string text="farm the lanes"
local integer playerId=side*6+1
if not AiExpOn(11,side*6+1)then
return
endif
if mode==1 then
set text="group up and push "+AiPlanLaneName(AiPlanGroupLane(side))
elseif mode==2 then
set text="enemy push: defending the tower with the heroes that can get there"
endif
loop
exitwhen playerId>side*6+5
if GetPlayerSlotState(Player(playerId))==PLAYER_SLOT_STATE_PLAYING and GetPlayerController(Player(playerId))==MAP_CONTROL_USER then
call DisplayTimedTextToPlayer(Player(playerId),0,0,8.,"|cff66ccffAI team plan:|r "+text)
endif
set playerId=playerId+1
endloop
endfunction
function AiPlanSetMode takes integer side,integer mode,integer reason,string detail returns nothing
local integer oldMode=AiPlanMode[side]
set AiPlanMode[side]=mode
set AiPlanReason[side]=reason
set AiPlanSince[side]=ElapsedGameSeconds
call AiTelEvent("M"+AiTelTime()+" s="+I2S(side)+" m="+I2S(mode)+" why="+I2S(reason)+detail)
call AiPlanAnnounce(side,mode,reason)
if mode==0 and oldMode>=1 then
call AiPlanSpread(side)
endif
endfunction
function AiPlanGroupLevel takes integer side returns integer
if side==0 then
return IMaxBJ(AiHeroLevelThresholdA,6)
endif
return IMaxBJ(AiHeroLevelThresholdB,6)
endfunction
function AiPlanUpdate takes integer side returns nothing
local integer playerId=1
local integer ourAlive=0
local integer enemyAlive=0
local integer ourCount=0
local integer enemyCount=0
local real ourPower=0.
local real enemyPower=0.
local integer ourLevels=0
local integer enemyLevels=0
local integer want=0
local integer reason=0
local real ourWorth=0.
local real pushRatio=1.2
local real enemyWorth=0.
local real ourLevelPower=0.
local real enemyLevelPower=0.
local integer enemyDeadLong=0
loop
exitwhen playerId>11
if playerId!=6 and TrackedSideUnit[playerId]!=null then
if AiExpTeam(playerId)==side then
set ourCount=ourCount+1
set ourLevels=ourLevels+GetHeroLevel(TrackedSideUnit[playerId])
set ourWorth=ourWorth+AiNetWorth[playerId]
if AiPlanHeroAlive(playerId)then
set ourAlive=ourAlive+1
set ourPower=ourPower+AiPlanPower(playerId,side)
set ourLevelPower=ourLevelPower+GetHeroLevel(TrackedSideUnit[playerId])+3.
endif
else
set enemyCount=enemyCount+1
set enemyLevels=enemyLevels+GetHeroLevel(TrackedSideUnit[playerId])
set enemyWorth=enemyWorth+AiNetWorth[playerId]
if AiPlanHeroAlive(playerId)then
set enemyAlive=enemyAlive+1
set enemyPower=enemyPower+AiPlanPower(playerId,side)
set enemyLevelPower=enemyLevelPower+GetHeroLevel(TrackedSideUnit[playerId])+3.
elseif TimerGetRemaining(PlayerRespawnTimer[playerId])>=20. then
set enemyDeadLong=enemyDeadLong+1
endif
endif
endif
set playerId=playerId+1
endloop
if ourCount==0 then
return
endif
call AiPosUpdate(side)
if AiExpOn(15,side*6+1)and AiPosEarlyLineup[side]and not AiPosEarlyLineup[1-side]and ElapsedGameSeconds>=900. then
set pushRatio=1.
endif
set AiPlanEnemyAvgLevel[side]=enemyLevels/IMaxBJ(enemyCount,1)
if AiExpOn(12,side*6+1)and(ourPower>=enemyPower*1.2)!=(ourLevelPower>=enemyLevelPower*1.2)then
call AiExpHit(12,side*6+1)
endif
if ElapsedGameSeconds>=480. or ourLevels>=8*ourCount then
if ourAlive>=3 and enemyAlive<=ourAlive-2 then
set want=1
set reason=2
elseif ourAlive>=enemyAlive and ourPower>=enemyPower*pushRatio then
set want=1
set reason=1
elseif ElapsedGameSeconds>=2100. and ourAlive>=enemyAlive and ourPower>=enemyPower*.9 then
set want=1
set reason=3
endif
endif
if want==0 and AiExpOn(8,side*6+1)and AiPlanMode[side]==1 and AiPlanReason[side]==6 and ourAlive>=2 and ourAlive>=enemyAlive-1 and ourPower>=enemyPower*.6 then
set want=1
set reason=6
endif
if want==0 and AiExpOn(8,side*6+1)and ourAlive>=2 and ourAlive>=enemyAlive and ourPower>=enemyPower*.85 and ourLevels>=AiPlanGroupLevel(side)*ourCount then
set want=1
set reason=6
endif
if want==0 and AiExpOn(20,side*6+1)and ElapsedGameSeconds>=600. then
if enemyDeadLong>=1 and ourAlive>=2 and ourAlive>=enemyAlive+1 then
set want=1
set reason=4
elseif ElapsedGameSeconds>=720. and ourAlive>=enemyAlive and ourWorth>=enemyWorth*1.15 and ourWorth>=enemyWorth+1500. then
set want=1
set reason=5
endif
if want==1 then
call AiExpHit(20,side*6+1)
endif
endif
if want==0 and AiPlanMode[side]==1 and ElapsedGameSeconds<AiPlanSince[side]+40. and ourAlive>=enemyAlive and ourPower>=enemyPower*.95 then
set want=1
set reason=AiPlanReason[side]
endif
if want!=AiPlanMode[side]and AiPlanMode[side]!=2 and AiExpOn(8,side*6+1)and ElapsedGameSeconds<AiPlanSince[side]+30. and not(want==0 and ourAlive<enemyAlive-1)then
set want=AiPlanMode[side]
set reason=AiPlanReason[side]
endif
if AiDefActive[side]and not(AiExpOn(9,side*6+1)and AiDefConcede[side])then
set want=2
set reason=7
endif
if want!=AiPlanMode[side]then
call AiPlanSetMode(side,want,reason," oa="+I2S(ourAlive)+" ea="+I2S(enemyAlive)+" op="+I2S(R2I(ourPower))+" ep="+I2S(R2I(enemyPower))+" onw="+I2S(R2I(ourWorth))+" enw="+I2S(R2I(enemyWorth)))
else
set AiPlanReason[side]=reason
endif
if AiPlanMode[side]==1 then
call AiPlanGather(side)
endif
endfunction
function AiDefFindRally takes integer side returns unit
local unit baseUnit=AiPlanBaseUnit(side)
local unit best=AiDefTarget[side]
local unit tower
local real bestDistance=99999.
local real d
local real centerToBase=SquareRoot((AiDefX[side]-GetUnitX(baseUnit))*(AiDefX[side]-GetUnitX(baseUnit))+(AiDefY[side]-GetUnitY(baseUnit))*(AiDefY[side]-GetUnitY(baseUnit)))
local integer i=0
loop
exitwhen i>=AiTowerCount[side]
set tower=AiTower[side*24+i]
if GetWidgetLife(tower)>.405 then
set d=SquareRoot((AiDefX[side]-GetUnitX(tower))*(AiDefX[side]-GetUnitX(tower))+(AiDefY[side]-GetUnitY(tower))*(AiDefY[side]-GetUnitY(tower)))
if d>=1600. and d<bestDistance and DistanceBetweenWidgets(tower,baseUnit)<centerToBase-500. then
set best=tower
set bestDistance=d
endif
endif
set i=i+1
endloop
set baseUnit=null
set tower=null
return best
endfunction
function AiDefNearOwnStructure takes integer side returns boolean
local integer i=0
local unit baseUnit=AiPlanBaseUnit(side)
local boolean found=IsUnitInRangeXY(baseUnit,AiDefX[side],AiDefY[side],4500.)
loop
exitwhen found or i>=AiTowerCount[side]
if GetWidgetLife(AiTower[side*24+i])>.405 and IsUnitInRangeXY(AiTower[side*24+i],AiDefX[side],AiDefY[side],2500.)then
set found=true
endif
set i=i+1
endloop
set baseUnit=null
return found
endfunction
function AiDefRelease takes integer playerId,boolean charge,integer side returns nothing
if AiDefHeld[playerId]then
set AiDefHeld[playerId]=false
set AiPlayerTimeThreshold[832+playerId]=ElapsedGameSeconds
if charge and AiPlanHeroAlive(playerId)then
call IssuePointOrderById(TrackedSideUnit[playerId],851983,AiDefX[side],AiDefY[side])
endif
endif
endfunction
function AiTowerTier takes unit u returns integer
local integer typeId=GetUnitTypeId(u)
if typeId=='e00R' or typeId=='u00M' then
return 1
elseif typeId=='e011' or typeId=='u00D' then
return 2
endif
return 3
endfunction
function AiDefTowerPower takes integer side,real x,real y returns real
local integer i=0
loop
exitwhen i>=AiTowerCount[side]
if GetWidgetLife(AiTower[side*24+i])>.405 and IsUnitInRangeXY(AiTower[side*24+i],x,y,900.)then
return 15.
endif
set i=i+1
endloop
return 0.
endfunction
function AiDefFindTarget takes integer side returns unit
local unit best=null
local real bestDistance=2600.
local real d
local integer i=0
local unit tower
loop
exitwhen i>=AiTowerCount[side]
set tower=AiTower[side*24+i]
if GetWidgetLife(tower)>.405 then
set d=SquareRoot((AiDefX[side]-GetUnitX(tower))*(AiDefX[side]-GetUnitX(tower))+(AiDefY[side]-GetUnitY(tower))*(AiDefY[side]-GetUnitY(tower)))
if d<bestDistance and(d<1900. or AiTowerTier(tower)>=3)and(d<1100. or AiTowerTier(tower)>1 or ElapsedGameSeconds>=420.)then
set best=tower
set bestDistance=d
endif
endif
set i=i+1
endloop
if best==null then
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,AiDefX[side],AiDefY[side],2000.,null)
loop
set tower=FirstOfGroup(AiX9Group)
exitwhen tower==null
call GroupRemoveUnit(AiX9Group,tower)
if IsUnitType(tower,UNIT_TYPE_STRUCTURE)and GetOwningPlayer(tower)==AiPlanBasePlayer(side)and GetWidgetLife(tower)>.405 and GetUnitAbilityLevel(tower,'Avul')==0 then
set d=SquareRoot((AiDefX[side]-GetUnitX(tower))*(AiDefX[side]-GetUnitX(tower))+(AiDefY[side]-GetUnitY(tower))*(AiDefY[side]-GetUnitY(tower)))
if d<bestDistance then
set best=tower
set bestDistance=d
endif
endif
endloop
endif
if best==null and IsUnitInRangeXY(AiPlanBaseUnit(side),AiDefX[side],AiDefY[side],2500.)then
set best=AiPlanBaseUnit(side)
endif
set tower=null
return best
endfunction
function AiDefCandidate takes integer playerId returns boolean
return AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and AiExpOn(9,playerId)and not IsHeroLowHealthOrMana(TrackedSideUnit[playerId])
endfunction
function AiDefEta takes integer playerId,unit rally returns real
local unit u=TrackedSideUnit[playerId]
local real eta=DistanceBetweenWidgets(u,rally)/RMaxBJ(GetUnitMoveSpeed(u),200.)
if AiExpOn(21,playerId)and ElapsedGameSeconds>=AiTpNext[playerId]and eta>12. then
set eta=12.
endif
set u=null
return eta
endfunction
function AiDefPoke takes integer playerId,integer side returns nothing
local unit u=TrackedSideUnit[playerId]
local unit best=null
local real bestDistance=600.
local integer e=7-side*6
loop
exitwhen e>11-side*6
if AiPlanHeroAlive(e)and IsUnitVisible(TrackedSideUnit[e],AiPlanBasePlayer(side))and DistanceBetweenWidgets(u,TrackedSideUnit[e])<bestDistance and IsUnitInRange(TrackedSideUnit[e],AiDefTarget[side],1200.)then
set best=TrackedSideUnit[e]
set bestDistance=DistanceBetweenWidgets(u,best)
endif
set e=e+1
endloop
if best!=null then
set AiDefPokeAt[playerId]=ElapsedGameSeconds+3.
set AiPokeCaster=u
set AiPokeTarget=best
call ExecuteFunc("AiPokeRun")
set AiPokeCaster=null
set AiPokeTarget=null
endif
set u=null
set best=null
endfunction
function AiDefUpdate takes integer side returns nothing
local player basePlayer=AiPlanBasePlayer(side)
local integer e=7-side*6
local integer f
local unit u
local unit v
local unit rally
local unit building=null
local integer count
local real power
local real sx
local real sy
local integer bestCount=0
local real bestPower=0.
local integer playerId
local real gatheredPower=0.
local real towerPower
local real availablePower=0.
local real committed=0.
local boolean engage
local boolean seenNow=false
local integer pick
local real pickEta
local integer round=0
loop
exitwhen e>11-side*6
set u=TrackedSideUnit[e]
if AiPlanHeroAlive(e)and IsUnitVisible(u,basePlayer)then
set count=0
set power=0.
set sx=0.
set sy=0.
set f=7-side*6
loop
exitwhen f>11-side*6
set v=TrackedSideUnit[f]
if AiPlanHeroAlive(f)and IsUnitVisible(v,basePlayer)and IsUnitInRange(u,v,1500.)then
set count=count+1
set power=power+AiPlanPower(f,side)
set sx=sx+GetUnitX(v)
set sy=sy+GetUnitY(v)
endif
set f=f+1
endloop
if count>bestCount or(count==bestCount and power>bestPower)then
set bestCount=count
set bestPower=power
set AiDefX[side]=sx/count
set AiDefY[side]=sy/count
endif
endif
set e=e+1
endloop
if bestCount>=2 then
set building=AiDefFindTarget(side)
endif
if building!=null and(bestCount>=3 or AiTowerTier(building)>=3)then
if not AiDefActive[side]or AiDefTarget[side]!=building then
set AiDefEngaged[side]=false
call AiTelEvent("R"+AiTelTime()+" s="+I2S(side)+" r=start n="+I2S(bestCount)+" tier="+I2S(AiTowerTier(building))+" x="+I2S(R2I(AiDefX[side]))+" y="+I2S(R2I(AiDefY[side])))
endif
set AiDefActive[side]=true
set AiDefTarget[side]=building
set AiDefTier[side]=AiTowerTier(building)
set AiDefSeen[side]=ElapsedGameSeconds
set seenNow=true
set AiDefEnemyPower[side]=bestPower
elseif AiDefActive[side]and ElapsedGameSeconds-AiDefSeen[side]>6. then
set AiDefActive[side]=false
set AiDefConcede[side]=false
set AiDefEngaged[side]=false
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
set AiDefResp[playerId]=false
call AiDefRelease(playerId,false,side)
set playerId=playerId+1
endloop
call AiTelEvent("R"+AiTelTime()+" s="+I2S(side)+" r=end")
endif
if AiDefActive[side]and seenNow then
set building=AiDefTarget[side]
if AiDefTier[side]>=3 or GetUnitLifePercent(building)>=30. then
set rally=building
else
set rally=AiDefFindRally(side)
endif
set towerPower=AiDefTowerPower(side,GetUnitX(rally),GetUnitY(rally))
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
set AiDefResp[playerId]=false
if AiDefCandidate(playerId)then
set availablePower=availablePower+AiPlanPower(playerId,side)
endif
if AiPlanHeroAlive(playerId)and IsUnitInRange(TrackedSideUnit[playerId],rally,1300.)then
set gatheredPower=gatheredPower+AiPlanPower(playerId,side)
endif
set playerId=playerId+1
endloop
if AiDefTier[side]<3 and availablePower+towerPower<AiDefEnemyPower[side]*.6 then
if not AiDefConcede[side]then
set AiDefConcede[side]=true
call AiTelEvent("R"+AiTelTime()+" s="+I2S(side)+" r=concede")
endif
else
set AiDefConcede[side]=false
loop
exitwhen round>=5 or(AiDefTier[side]<3 and committed+towerPower>=AiDefEnemyPower[side])
set pick=-1
set pickEta=99999.
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiDefCandidate(playerId)and not AiDefResp[playerId]and AiDefEta(playerId,rally)<pickEta then
set pick=playerId
set pickEta=AiDefEta(playerId,rally)
endif
set playerId=playerId+1
endloop
exitwhen pick<0
set AiDefResp[pick]=true
set committed=committed+AiPlanPower(pick,side)
set round=round+1
endloop
endif
set engage=(AiDefEngaged[side]and gatheredPower+towerPower>=AiDefEnemyPower[side]*.4)or gatheredPower+towerPower>=AiDefEnemyPower[side]*.9 or(IsUnitInRangeXY(rally,AiDefX[side],AiDefY[side],1100.)and gatheredPower+towerPower>=AiDefEnemyPower[side]*.6)or(AiDefTier[side]>=3 and IsUnitInRangeXY(rally,AiDefX[side],AiDefY[side],1300.))or rally==AiPlanBaseUnit(side)
set AiDefEngaged[side]=engage
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if not AiDefCandidate(playerId)or not AiDefResp[playerId]then
call AiDefRelease(playerId,false,side)
elseif AiTpBusy(playerId)then
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+1.5)
elseif engage or IsUnitInRangeXY(u,AiDefX[side],AiDefY[side],900.)then
if AiDefHeld[playerId]then
call AiDefRelease(playerId,engage,side)
elseif engage and GetUnitCurrentOrder(u)!=851983 and ElapsedGameSeconds>=AiDefPokeAt[playerId]and ElapsedGameSeconds>=AiTowerAvoid[playerId]and not AiTpBusy(playerId)then
set AiDefPokeAt[playerId]=ElapsedGameSeconds+2.
if IsUnitInRangeXY(u,AiDefX[side],AiDefY[side],2000.)or not AiTpToward(playerId,AiDefX[side],AiDefY[side])then
call IssuePointOrderById(u,851983,AiDefX[side],AiDefY[side])
endif
endif
else
if not AiDefHeld[playerId]then
set AiDefHeld[playerId]=true
call AiTelEvent("R"+AiTelTime()+" s="+I2S(side)+" r=hold p="+I2S(playerId))
endif
call AiExpHit(9,playerId)
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+1.5)
if not IsUnitInRange(u,rally,700.)then
if AiTpToward(playerId,GetUnitX(rally),GetUnitY(rally))then
elseif not IsUnitInRange(u,rally,5000.)and rally!=AiPlanBaseUnit(side)and ElapsedGameSeconds>=AiDefTpNext[playerId]and not AiExpOn(21,playerId)then
set AiDefTpNext[playerId]=ElapsedGameSeconds+8.
call AiTpStart(u,rally)
else
call IssuePointOrderById(u,851986,GetUnitX(rally),GetUnitY(rally))
endif
elseif GetUnitManaPercent(u)>=50. and ElapsedGameSeconds>=AiDefPokeAt[playerId]then
call AiDefPoke(playerId,side)
endif
endif
set playerId=playerId+1
endloop
endif
set basePlayer=null
set u=null
set v=null
set rally=null
set building=null
endfunction
function AiPlanAllowGank takes integer side returns boolean
if AiExpOn(14,side*6+1)then
return false
endif
if AiExpOn(11,side*6+1)and AiPlanMode[side]!=0 then
call AiExpHit(11,side*6+1)
return false
endif
return true
endfunction
function AiPlanJungleOk takes integer playerId returns boolean
local integer side=AiExpTeam(playerId)
if AiExpOn(15,playerId)and AiPos[playerId]>=4 and ElapsedGameSeconds<1500. then
return false
endif
if not AiExpOn(11,playerId)or AiPlanMode[side]==0 then
return true
endif
return AiPlanMode[side]==1 and not AiPlanCarryJoins(side,playerId)
endfunction
function AiPlanAllowJungle takes integer playerId returns boolean
if AiPlanJungleOk(playerId)then
return true
endif
call AiExpHit(11,playerId)
return false
endfunction
function AiPlanRevoke takes integer side returns nothing
local integer playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and AiExpOn(11,playerId)then
if PlayerLaneRole[playerId]==10 and not AiPlanJungleOk(playerId)and AiPlayerTimeThreshold[432+playerId]>ElapsedGameSeconds then
set AiPlayerTimeThreshold[432+playerId]=0.
call AiExpHit(11,playerId)
elseif PlayerLaneRole[playerId]==11 and AiPlanMode[side]!=1 then
call AiAssignHeroLanePush(TrackedSideUnit[playerId],AiPlanLaneTarget(side,PlayerLaneRole[64+playerId]))
call AiExpHit(11,playerId)
endif
endif
set playerId=playerId+1
endloop
endfunction
function AiPlanBlockRoshan takes boolean isTeamOne returns boolean
local integer side=1
if isTeamOne then
set side=0
endif
if AiExpOn(11,side*6+1)and AiPlanMode[side]!=1 then
call AiExpHit(11,side*6+1)
return true
endif
return false
endfunction
function AiHumanLaneOf takes unit u returns integer
local integer i=11
local integer lane=-1
local real best=1400.
loop
exitwhen i>58
if CandidateUnitByIndex[i]!=null and DistanceBetweenWidgets(u,CandidateUnitByIndex[i])<best then
set best=DistanceBetweenWidgets(u,CandidateUnitByIndex[i])
set lane=i/20
endif
set i=i+1
if i==18 then
set i=31
elseif i==39 then
set i=51
endif
endloop
return lane
endfunction
function AiHumanLaneUpdate takes integer side returns nothing
local integer playerId=side*6+1
local integer lane
local integer other
local unit u
if not AiExpOn(16,side*6+1)then
return
endif
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if u!=null and GetPlayerController(Player(playerId))==MAP_CONTROL_USER and GetWidgetLife(u)>.405 and not IsUnitInRange(u,AiPlanBaseUnit(side),4000.)then
set lane=AiHumanLaneOf(u)
if lane!=AiHumanCand[playerId]then
set AiHumanCand[playerId]=lane
set AiHumanCandSince[playerId]=ElapsedGameSeconds
elseif lane>=0 and ElapsedGameSeconds>=AiHumanCandSince[playerId]+8. then
if AiHumanLane[playerId]!=lane or AiHumanLaneSeen[playerId]<=0. then
set AiHumanLane[playerId]=lane
call AiTelEvent("L"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" l="+I2S(lane))
endif
set AiHumanLaneSeen[playerId]=ElapsedGameSeconds
if AiHumanShown[playerId]!=lane+1 and AiPosOverride[playerId]>=0 then
set AiHumanShown[playerId]=lane+1
call DisplayTimedTextToPlayer(Player(playerId),0,0,8.,"|cff66ccffAI team:|r we leave the "+AiPlanLaneName(lane)+" lane to you while farming (-support to share it)")
endif
endif
endif
set playerId=playerId+1
endloop
if AiPlanMode[side]!=0 then
set u=null
return
endif
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and(PlayerLaneRole[playerId]==1 or(PlayerLaneRole[playerId]==9 and PlayerLaneRole[272+playerId]==0))and AiPrimaryTargetUnit[playerId]==null and not AiDefHeld[playerId]and not AiFightIn[playerId]and AiLaneReserved(side,PlayerLaneRole[64+playerId])then
set other=AiLaneAvoid(playerId,PlayerLaneRole[64+playerId])
if other!=PlayerLaneRole[64+playerId]then
call AiTelEvent("L"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" mv="+I2S(other))
call AiPlanMoveHero(playerId,side,other)
endif
endif
set playerId=playerId+1
endloop
set u=null
endfunction
function AiTpUpdate takes integer side returns nothing
local integer playerId=side*6+1
local unit u
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if AiExpOn(21,playerId)and ElapsedGameSeconds>=240. and AiPlanHeroAlive(playerId)and PlayerLaneRole[playerId]==1 and AiPrimaryTargetUnit[playerId]==null and not AiDefHeld[playerId]and AiAssignedUnit[playerId]!=null and IsUnitInRange(u,AiPlanBaseUnit(side),1800.)and GetUnitLifePercent(u)>=80. then
call AiTpToward(playerId,GetUnitX(AiAssignedUnit[playerId]),GetUnitY(AiAssignedUnit[playerId]))
endif
set playerId=playerId+1
endloop
set u=null
endfunction
function AiEnemyHeroWithin takes integer side,real x,real y,real radius returns boolean
local integer e=7-side*6
loop
exitwhen e>11-side*6
if AiPlanHeroAlive(e)and IsUnitVisible(TrackedSideUnit[e],AiPlanBasePlayer(side))and IsUnitInRangeXY(TrackedSideUnit[e],x,y,radius)then
return true
endif
set e=e+1
endloop
return false
endfunction
function AiAlliesNear takes integer side,unit u,real radius returns integer
local integer p=side*6+1
local integer count=0
loop
exitwhen p>side*6+5
if TrackedSideUnit[p]!=u and AiPlanHeroAlive(p)and IsUnitInRange(TrackedSideUnit[p],u,radius)then
set count=count+1
endif
set p=p+1
endloop
return count
endfunction
function AiSiegeCreeps takes unit building,integer side returns integer
local unit v
local integer count=0
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,GetUnitX(building),GetUnitY(building),650.,null)
loop
set v=FirstOfGroup(AiX9Group)
exitwhen v==null
call GroupRemoveUnit(AiX9Group,v)
if GetOwningPlayer(v)==AiPlanBasePlayer(side)and GetWidgetLife(v)>.405 and not IsUnitType(v,UNIT_TYPE_STRUCTURE)and not IsUnitType(v,UNIT_TYPE_HERO)then
set count=count+1
endif
endloop
return count
endfunction
function AiSiegeBuilding takes unit u,integer side returns unit
local unit v
local unit best=null
local real bestDistance=1000.
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,GetUnitX(u),GetUnitY(u),1000.,null)
loop
set v=FirstOfGroup(AiX9Group)
exitwhen v==null
call GroupRemoveUnit(AiX9Group,v)
if IsUnitType(v,UNIT_TYPE_STRUCTURE)and GetOwningPlayer(v)==AiPlanBasePlayer(1-side)and GetWidgetLife(v)>.405 and GetUnitAbilityLevel(v,'Avul')==0 and DistanceBetweenWidgets(u,v)<bestDistance then
set best=v
set bestDistance=DistanceBetweenWidgets(u,v)
endif
endloop
return best
endfunction
function AiSiegeTowerOk takes unit u,real x,real y,integer side returns boolean
local unit v
local boolean ok2=true
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,x,y,800.,null)
loop
set v=FirstOfGroup(AiX9Group)
exitwhen v==null
call GroupRemoveUnit(AiX9Group,v)
if ok2 and IsUnitType(v,UNIT_TYPE_STRUCTURE)and IsUnitType(v,UNIT_TYPE_RANGED_ATTACKER)and GetOwningPlayer(v)==AiPlanBasePlayer(1-side)and GetWidgetLife(v)>.405 then
set ok2=false
set u=v
endif
endloop
if not ok2 then
set ok2=AiSiegeCreeps(u,side)>=2
endif
set v=null
return ok2
endfunction
function AiSiegeWave takes unit u,integer side returns unit
local unit v
local unit best=null
local real bestDistance=900.
call GroupClear(AiX9Group)
call GroupEnumUnitsInRange(AiX9Group,GetUnitX(u),GetUnitY(u),900.,null)
loop
set v=FirstOfGroup(AiX9Group)
exitwhen v==null
call GroupRemoveUnit(AiX9Group,v)
if IsUnitEnemy(v,GetOwningPlayer(u))and GetWidgetLife(v)>.405 and not IsUnitType(v,UNIT_TYPE_STRUCTURE)and not IsUnitType(v,UNIT_TYPE_HERO)and GetOwningPlayer(v)==AiPlanBasePlayer(1-side)and IsUnitVisible(v,GetOwningPlayer(u))and DistanceBetweenWidgets(u,v)<bestDistance then
set best=v
set bestDistance=DistanceBetweenWidgets(u,v)
endif
endloop
return best
endfunction
function AiSiegeUpdate takes integer side returns nothing
local integer playerId=side*6+1
local integer enemyAlive=0
local integer e=7-side*6
local unit u
local unit building
local unit creep
local boolean tanky
loop
exitwhen e>11-side*6
if AiPlanHeroAlive(e)then
set enemyAlive=enemyAlive+1
endif
set e=e+1
endloop
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
set AiSiegeOn[playerId]=false
set building=null
set creep=null
if AiExpOn(22,playerId)and ElapsedGameSeconds>=AiTowerAvoid[playerId]and AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and(AiPlanMode[side]==1 or enemyAlive==0)and AiAlliesNear(side,u,1200.)>=2 and(ElapsedGameSeconds>=900. or GetHeroLevel(u)>=11)and not AiFightIn[playerId]and not AiDefHeld[playerId]and(PlayerLaneRole[playerId]==1 or PlayerLaneRole[playerId]==9)and not AiEnemyHeroWithin(side,GetUnitX(u),GetUnitY(u),1600.)then
set AiSiegeOn[playerId]=true
set tanky=false
set building=AiSiegeBuilding(u,side)
if building!=null and not(GetUnitLifePercent(u)>=40. and GetWidgetLife(u)>=300. and(not IsUnitType(building,UNIT_TYPE_RANGED_ATTACKER)or AiSiegeCreeps(building,side)>=2 or(GetUnitLifePercent(building)<15. and GetUnitLifePercent(u)>=70.)))then
set building=null
endif
set creep=AiSiegeWave(u,side)
if creep!=null and not tanky and not AiSiegeTowerOk(u,GetUnitX(creep),GetUnitY(creep),side)then
set creep=null
endif
if creep!=null and(building==null or not IsUnitType(building,UNIT_TYPE_RANGED_ATTACKER)or DistanceBetweenWidgets(u,creep)<DistanceBetweenWidgets(u,building))then
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+1.2)
if GetUnitCurrentOrder(u)<852000 and GetUnitCurrentOrder(u)!=851983 and ElapsedGameSeconds>=AiSiegeOrderAt[playerId]then
set AiSiegeOrderAt[playerId]=ElapsedGameSeconds+1.
call IssuePointOrderById(u,851983,GetUnitX(creep),GetUnitY(creep))
call AiExpHit(22,playerId)
endif
elseif building!=null then
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+1.2)
if GetUnitCurrentOrder(u)<852000 and(GetUnitCurrentOrder(u)!=851983 or AiSiegeTarget[playerId]!=building)and ElapsedGameSeconds>=AiSiegeOrderAt[playerId]then
set AiSiegeOrderAt[playerId]=ElapsedGameSeconds+1.
set AiSiegeTarget[playerId]=building
call IssueTargetOrderById(u,851983,building)
call AiExpHit(22,playerId)
endif
endif
endif
if building==null then
set AiSiegeTarget[playerId]=null
endif
set playerId=playerId+1
endloop
set u=null
set building=null
set creep=null
endfunction
function AiPlanCollectTowers takes integer side returns nothing
local unit u
call GroupClear(AiX9Group)
call GroupEnumUnitsOfPlayer(AiX9Group,AiPlanBasePlayer(side),null)
loop
set u=FirstOfGroup(AiX9Group)
exitwhen u==null
call GroupRemoveUnit(AiX9Group,u)
if IsUnitType(u,UNIT_TYPE_STRUCTURE)and IsUnitType(u,UNIT_TYPE_RANGED_ATTACKER)and GetWidgetLife(u)>.405 and AiTowerCount[side]<24 then
set AiTower[side*24+AiTowerCount[side]]=u
set AiTowerCount[side]=AiTowerCount[side]+1
endif
endloop
endfunction
function AiPlanTick takes nothing returns nothing
if ElapsedGameSeconds<5. then
return
endif
if not AiPlanReady then
set AiPlanReady=true
call AiPlanCollectTowers(0)
call AiPlanCollectTowers(1)
endif
call AiNwUpdate()
call AiDefUpdate(0)
call AiDefUpdate(1)
call AiPlanRevoke(0)
call AiPlanRevoke(1)
call AiHumanLaneUpdate(0)
call AiHumanLaneUpdate(1)
call AiTpUpdate(0)
call AiTpUpdate(1)
call AiSiegeUpdate(0)
call AiSiegeUpdate(1)
set AiPlanCounter=AiPlanCounter+1
if AiPlanCounter>=3 then
set AiPlanCounter=0
call AiPlanUpdate(0)
call AiPlanUpdate(1)
endif
endfunction
function AiPlanInit takes nothing returns nothing
call TimerStart(CreateTimer(),1.,true,function AiPlanTick)
endfunction

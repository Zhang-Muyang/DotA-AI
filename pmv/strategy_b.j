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
function AiPlanMoveHero takes integer playerId,integer side,integer lane returns nothing
local integer countBase='p'+side*6
local integer oldLane=PlayerLaneRole[64+playerId]
if oldLane==lane then
return
endif
if oldLane>=0 and oldLane<=2 then
set AiSelectionCountData[countBase+oldLane]=AiSelectionCountData[countBase+oldLane]-1
endif
set AiSelectionCountData[countBase+lane]=AiSelectionCountData[countBase+lane]+1
set PlayerLaneRole[64+playerId]=lane
call AiAssignHeroLanePush(TrackedSideUnit[playerId],AiPlanLaneTarget(side,lane))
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
if AiPlanMovable(playerId)and AiPlanCarryJoins(side,playerId)then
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
set text="enemy group at our towers: gather, then fight together"
elseif mode==3 and reason==4 then
set text="enemy group too strong here: fall back to our tower"
elseif mode==3 then
set text="outnumbered: hold at our towers until respawns"
elseif mode==4 then
set text="behind: "+GetUnitName(TrackedSideUnit[AiPlanCarry[side]])+" farms, the others hold our towers"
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
if(mode==0 or mode==4)and oldMode>=1 and oldMode<=3 then
call AiPlanSpread(side)
endif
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
local integer carry=AiPlanTopFarmer(side)
local real levelGap
loop
exitwhen playerId>11
if playerId!=6 and TrackedSideUnit[playerId]!=null then
if AiExpTeam(playerId)==side then
set ourCount=ourCount+1
set ourLevels=ourLevels+GetHeroLevel(TrackedSideUnit[playerId])
if AiPlanHeroAlive(playerId)then
set ourAlive=ourAlive+1
set ourPower=ourPower+AiPlanPower(playerId)
endif
else
set enemyCount=enemyCount+1
set enemyLevels=enemyLevels+GetHeroLevel(TrackedSideUnit[playerId])
if AiPlanHeroAlive(playerId)then
set enemyAlive=enemyAlive+1
set enemyPower=enemyPower+AiPlanPower(playerId)
endif
endif
endif
set playerId=playerId+1
endloop
if ourCount==0 then
return
endif
set AiPlanEnemyAvgLevel[side]=enemyLevels/IMaxBJ(enemyCount,1)
set AiPlanCarry[side]=carry
set levelGap=I2R(enemyLevels)/IMaxBJ(enemyCount,1)-I2R(ourLevels)/ourCount
if ElapsedGameSeconds>=480. or ourLevels>=8*ourCount then
if ourAlive>=3 and enemyAlive<=ourAlive-2 then
set want=1
set reason=2
elseif ourAlive>=enemyAlive and ourPower>=enemyPower*1.2 then
set want=1
set reason=1
elseif ElapsedGameSeconds>=2100. and ourAlive>=enemyAlive and ourPower>=enemyPower*.9 then
set want=1
set reason=3
endif
endif
if want==0 and AiPlanMode[side]==1 and ElapsedGameSeconds<AiPlanSince[side]+40. and ourAlive>=enemyAlive and ourPower>=enemyPower*.95 then
set want=1
set reason=AiPlanReason[side]
endif
if want==1 and ElapsedGameSeconds<AiPlanNoPushUntil[side]then
set want=0
set reason=0
endif
if AiExpOn(11,side*6+1)then
if ElapsedGameSeconds<AiPlanBackoffUntil[side]then
set want=3
set reason=4
elseif ElapsedGameSeconds>=480. and(enemyAlive>=ourAlive+2 or(AiPlanMode[side]==3 and AiPlanReason[side]==5 and(enemyAlive>ourAlive or ElapsedGameSeconds<AiPlanSince[side]+10.)))then
set want=3
set reason=5
elseif want==0 and carry>=0 and ElapsedGameSeconds>=600. and ElapsedGameSeconds<2400. and GetHeroLevel(TrackedSideUnit[carry])<=18 and(levelGap>=1.5 or(AiPlanMode[side]==4 and(levelGap>=.75 or ElapsedGameSeconds<AiPlanSince[side]+30.)))then
set want=4
set reason=6
endif
endif
if AiDefActive[side]then
set want=2
set reason=7
endif
if want!=AiPlanMode[side]then
call AiPlanSetMode(side,want,reason," oa="+I2S(ourAlive)+" ea="+I2S(enemyAlive)+" op="+I2S(R2I(ourPower))+" ep="+I2S(R2I(enemyPower))+" lg="+I2S(R2I(levelGap*10.)))
else
set AiPlanReason[side]=reason
endif
if AiPlanMode[side]==1 then
call AiPlanGather(side)
endif
endfunction
function AiDefFindRally takes integer side returns unit
local unit baseUnit=AiPlanBaseUnit(side)
local unit best=baseUnit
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
function AiDefUpdate takes integer side returns nothing
local player basePlayer=AiPlanBasePlayer(side)
local integer e=7-side*6
local integer f
local unit u
local unit v
local unit rally
local integer count
local real power
local real sx
local real sy
local integer bestCount=0
local real bestPower=0.
local integer playerId
local real gatheredPower
local boolean engage
local boolean seenNow=false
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
set power=power+AiPlanPower(f)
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
if bestCount>=3 and AiDefNearOwnStructure(side)then
if not AiDefActive[side]then
set AiDefActive[side]=true
call AiTelEvent("R"+AiTelTime()+" s="+I2S(side)+" r=start n="+I2S(bestCount)+" x="+I2S(R2I(AiDefX[side]))+" y="+I2S(R2I(AiDefY[side])))
endif
set AiDefSeen[side]=ElapsedGameSeconds
set seenNow=true
set AiDefEnemyPower[side]=bestPower
elseif AiDefActive[side]and ElapsedGameSeconds-AiDefSeen[side]>6. then
set AiDefActive[side]=false
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
call AiDefRelease(playerId,false,side)
set playerId=playerId+1
endloop
call AiTelEvent("R"+AiTelTime()+" s="+I2S(side)+" r=end")
endif
if AiDefActive[side]and seenNow then
set rally=AiDefFindRally(side)
set gatheredPower=0.
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPlanHeroAlive(playerId)and IsUnitInRange(TrackedSideUnit[playerId],rally,1300.)then
set gatheredPower=gatheredPower+AiPlanPower(playerId)
endif
set playerId=playerId+1
endloop
set engage=gatheredPower>=AiDefEnemyPower[side]*.85 or IsUnitInRangeXY(rally,AiDefX[side],AiDefY[side],1100.)or rally==AiPlanBaseUnit(side)
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
if not AiPlanHeroAlive(playerId)or GetPlayerController(Player(playerId))!=MAP_CONTROL_COMPUTER or not AiExpOn(9,playerId)or IsHeroLowHealthOrMana(u)then
call AiDefRelease(playerId,false,side)
elseif IsUnitInRangeXY(u,AiDefX[side],AiDefY[side],900.)or engage then
call AiDefRelease(playerId,engage,side)
else
if not AiDefHeld[playerId]then
set AiDefHeld[playerId]=true
call AiTelEvent("R"+AiTelTime()+" s="+I2S(side)+" r=hold p="+I2S(playerId))
endif
call AiExpHit(9,playerId)
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+1.5)
if not IsUnitInRange(u,rally,700.)then
if not IsUnitInRange(u,rally,5000.)and rally!=AiPlanBaseUnit(side)and ElapsedGameSeconds>=AiDefTpNext[playerId]and not IsUnitInRangeXY(rally,AiDefX[side],AiDefY[side],2000.)then
set AiDefTpNext[playerId]=ElapsedGameSeconds+8.
call AttemptTeleportOrBlinkToTarget(u,rally)
else
call IssuePointOrderById(u,851986,GetUnitX(rally),GetUnitY(rally))
endif
endif
endif
set playerId=playerId+1
endloop
endif
set basePlayer=null
set u=null
set v=null
set rally=null
endfunction
function AiPlanAllowGank takes integer side returns boolean
if AiExpOn(11,side*6+1)and AiPlanMode[side]!=0 then
call AiExpHit(11,side*6+1)
return false
endif
return true
endfunction
function AiPlanJungleOk takes integer playerId returns boolean
local integer side=AiExpTeam(playerId)
if not AiExpOn(11,playerId)or AiPlanMode[side]==0 then
return true
elseif AiPlanMode[side]==4 and playerId==AiPlanCarry[side]then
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
function AiHoldRally takes unit heroUnit,integer side returns unit
local unit baseUnit=AiPlanBaseUnit(side)
local real heroToBase=DistanceBetweenWidgets(heroUnit,baseUnit)
local unit best=null
local unit tower
local real bestDistance=99999.
local integer i=0
loop
exitwhen i>=AiTowerCount[side]
set tower=AiTower[side*24+i]
if GetWidgetLife(tower)>.405 and DistanceBetweenWidgets(tower,baseUnit)<=heroToBase+300. and DistanceBetweenWidgets(tower,heroUnit)<bestDistance then
set best=tower
set bestDistance=DistanceBetweenWidgets(tower,heroUnit)
endif
set i=i+1
endloop
set baseUnit=null
set tower=null
return best
endfunction
function AiHoldRelease takes integer playerId returns nothing
if AiHoldOn[playerId]then
set AiHoldOn[playerId]=false
if not AiDefHeld[playerId]then
set AiPlayerTimeThreshold[832+playerId]=ElapsedGameSeconds
endif
endif
endfunction
function AiHoldUpdate takes integer side returns nothing
local integer playerId=side*6+1
local integer mode=AiPlanMode[side]
local unit u
local unit rally
local boolean hold
loop
exitwhen playerId>side*6+5
set u=TrackedSideUnit[playerId]
set rally=null
set hold=(mode==3 or(mode==4 and playerId!=AiPlanCarry[side]))and AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and AiExpOn(11,playerId)and not AiDefHeld[playerId]and not IsHeroLowHealthOrMana(u)
if hold then
set hold=(PlayerLaneRole[playerId]==1 or PlayerLaneRole[playerId]==9 or PlayerLaneRole[playerId]==10)and not IsUnitInRange(u,AiPlanBaseUnit(side),3000.)and not AiEnemyHeroNear(u,GetUnitX(u),GetUnitY(u),1000.)
endif
if hold then
set rally=AiHoldRally(u,side)
set hold=rally!=null
endif
if hold then
if not AiHoldOn[playerId]then
set AiHoldOn[playerId]=true
if ElapsedGameSeconds>=AiHoldLogAt[playerId]then
set AiHoldLogAt[playerId]=ElapsedGameSeconds+20.
call AiTelEvent("W"+AiTelTime()+" s="+I2S(side)+" p="+I2S(playerId)+" m="+I2S(mode))
endif
endif
call AiExpHit(11,playerId)
if GetHeroSkillPoints(u)>0 then
set AiPlayerTimeThreshold[832+playerId]=ElapsedGameSeconds
else
set AiPlayerTimeThreshold[832+playerId]=RMaxBJ(AiPlayerTimeThreshold[832+playerId],ElapsedGameSeconds+1.5)
endif
if not IsUnitInRange(u,rally,900.)and GetUnitCurrentOrder(u)<852000 and(GetUnitCurrentOrder(u)!=851986 or ElapsedGameSeconds>=AiHoldOrderAt[playerId])then
set AiHoldOrderAt[playerId]=ElapsedGameSeconds+3.
call IssuePointOrderById(u,851986,GetUnitX(rally),GetUnitY(rally))
endif
else
call AiHoldRelease(playerId)
endif
set playerId=playerId+1
endloop
set u=null
set rally=null
endfunction
function AiPlanPusher takes integer playerId,integer side,integer lane returns boolean
return AiPlanHeroAlive(playerId)and GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER and PlayerLaneRole[64+playerId]==lane and not IsUnitInRange(TrackedSideUnit[playerId],AiPlanBaseUnit(side),3000.)
endfunction
function AiPlanBackoffCheck takes integer side returns nothing
local integer lane=AiPlanGroupLane(side)
local integer playerId=side*6+1
local integer other
local integer near
local integer bestNear=0
local integer core=-1
local integer enemyNear=0
local real ourNearPower=0.
local real enemyNearPower=0.
local unit u
if AiPlanMode[side]!=1 or not AiExpOn(11,side*6+1)then
return
endif
loop
exitwhen playerId>side*6+5
if AiPlanPusher(playerId,side,lane)then
set near=0
set other=side*6+1
loop
exitwhen other>side*6+5
if other!=playerId and AiPlanPusher(other,side,lane)and IsUnitInRange(TrackedSideUnit[playerId],TrackedSideUnit[other],1200.)then
set near=near+1
endif
set other=other+1
endloop
if near>bestNear then
set bestNear=near
set core=playerId
endif
endif
set playerId=playerId+1
endloop
if core<0 then
return
endif
set playerId=1
loop
exitwhen playerId>11
set u=TrackedSideUnit[playerId]
if playerId!=6 and AiPlanHeroAlive(playerId)and IsUnitInRange(u,TrackedSideUnit[core],1600.)then
if AiExpTeam(playerId)==side then
set ourNearPower=ourNearPower+AiPlanPower(playerId)
elseif IsUnitVisible(u,AiPlanBasePlayer(side))then
set enemyNear=enemyNear+1
set enemyNearPower=enemyNearPower+AiPlanPower(playerId)
endif
endif
set playerId=playerId+1
endloop
if enemyNear>=2 and enemyNearPower>ourNearPower*1.2 then
call AiExpHit(11,side*6+1)
set AiPlanBackoffUntil[side]=ElapsedGameSeconds+15.
set AiPlanNoPushUntil[side]=ElapsedGameSeconds+45.
call AiPlanSetMode(side,3,4," on="+I2S(R2I(ourNearPower))+" en="+I2S(R2I(enemyNearPower))+" ec="+I2S(enemyNear))
endif
set u=null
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
call AiDefUpdate(0)
call AiDefUpdate(1)
call AiPlanBackoffCheck(0)
call AiPlanBackoffCheck(1)
call AiHoldUpdate(0)
call AiHoldUpdate(1)
call AiPlanRevoke(0)
call AiPlanRevoke(1)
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

function AiPlanHeroAlive takes integer playerId returns boolean
local unit u=TrackedSideUnit[playerId]
local boolean alive=u!=null and GetWidgetLife(u)>.405 and not PlayerHeroDead[playerId]
set u=null
return alive
endfunction
function AiNwBuildTable takes nothing returns nothing
local integer i=1
set AiNwTable=InitHashtable()
loop
exitwhen i>ItemTypeIndexCounter
if ItemGoldCost[i]>0 then
if ItemTypeIdTableA[i]!=0 and not HaveSavedInteger(AiNwTable,ItemTypeIdTableA[i],0)then
call SaveInteger(AiNwTable,ItemTypeIdTableA[i],0,ItemGoldCost[i])
endif
if ItemTypeId[i]!=0 and not HaveSavedInteger(AiNwTable,ItemTypeId[i],0)then
call SaveInteger(AiNwTable,ItemTypeId[i],0,ItemGoldCost[i])
endif
if ItemTypeIdTableC[i]!=0 and not HaveSavedInteger(AiNwTable,ItemTypeIdTableC[i],0)then
call SaveInteger(AiNwTable,ItemTypeIdTableC[i],0,ItemGoldCost[i])
endif
endif
set i=i+1
endloop
endfunction
function AiNwUpdate takes nothing returns nothing
local integer playerId=1
local integer slot
local integer worth
local unit u
if AiNwTable==null then
call AiNwBuildTable()
endif
loop
exitwhen playerId>11
set u=TrackedSideUnit[playerId]
if playerId!=6 and u!=null then
set worth=GetPlayerState(Player(playerId),PLAYER_STATE_RESOURCE_GOLD)
set slot=0
loop
exitwhen slot>5
set worth=worth+LoadInteger(AiNwTable,GetItemTypeId(UnitItemInSlot(u,slot)),0)
set slot=slot+1
endloop
set AiNetWorth[playerId]=worth
if AiNwPrev[playerId]>0. and worth>AiNwPrev[playerId]then
set AiEarned[playerId]=AiEarned[playerId]+worth-AiNwPrev[playerId]
endif
set AiNwPrev[playerId]=RMaxBJ(worth,1.)
endif
set playerId=playerId+1
endloop
set u=null
endfunction
function AiPosPrior takes unit heroUnit returns real
local integer typeId=GetUnitTypeId(heroUnit)
if HeroMatchesRoleCategory(typeId,HeroRoleCategoryOne)then
return 1.
elseif HeroMatchesRoleCategory(typeId,HeroRoleCategoryTwo)then
return .8
elseif HeroMatchesRoleCategory(typeId,HeroRoleCategoryThree)then
return .45
elseif HeroMatchesRoleCategory(typeId,HeroRoleCategorySix)then
return .4
elseif HeroMatchesRoleCategory(typeId,HeroRoleCategoryFour)or HeroMatchesRoleCategory(typeId,HeroRoleCategoryFive)then
return .15
endif
return .4
endfunction
function AiPosValid takes integer playerId returns boolean
return playerId>0 and playerId<12 and playerId!=6 and TrackedSideUnit[playerId]!=null
endfunction
function AiPosAnnounce takes integer side returns nothing
local string text=""
local integer rank=1
local integer playerId
loop
exitwhen rank>5
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPosValid(playerId)and AiPos[playerId]==rank then
set text=text+"  "+I2S(rank)+" "+GetUnitName(TrackedSideUnit[playerId])
endif
set playerId=playerId+1
endloop
set rank=rank+1
endloop
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if GetPlayerSlotState(Player(playerId))==PLAYER_SLOT_STATE_PLAYING and GetPlayerController(Player(playerId))==MAP_CONTROL_USER then
call DisplayTimedTextToPlayer(Player(playerId),0,0,10.,"|cff66ccffAI team roles:|r"+text+"   (-core / -support / -flex to set yours)")
endif
set playerId=playerId+1
endloop
endfunction
function AiPosUpdate takes integer side returns nothing
local integer playerId=side*6+1
local integer other
local integer rank
local integer leader=-1
local integer carry=AiPosCarry[side]
local integer oldCarry=AiPosCarry[side]
local real topWorth=1.
local real topPrior=0.
local real prior
local real w=RMaxBJ(.3,1.-.7*ElapsedGameSeconds/1200.)
loop
exitwhen playerId>side*6+5
if AiPosValid(playerId)then
set topWorth=RMaxBJ(topWorth,AiNetWorth[playerId])
set topPrior=RMaxBJ(topPrior,AiPosPrior(TrackedSideUnit[playerId]))
endif
set playerId=playerId+1
endloop
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPosValid(playerId)then
set prior=AiPosPrior(TrackedSideUnit[playerId])
set AiPosScore[playerId]=prior*w+AiNetWorth[playerId]/topWorth*(1.-w)+2.*AiPosOverride[playerId]
if leader<0 or AiPosScore[playerId]>AiPosScore[leader]then
set leader=playerId
endif
endif
set playerId=playerId+1
endloop
if leader<0 then
return
endif
if not AiPosValid(carry)or AiExpTeam(carry)!=side or AiPosOverride[carry]<0 or AiPosOverride[leader]>0 then
set carry=leader
elseif leader!=carry and AiPosScore[leader]>AiPosScore[carry]*1.2 then
if AiPosChallenger[side]!=leader then
set AiPosChallenger[side]=leader
set AiPosChallengeSince[side]=ElapsedGameSeconds
elseif ElapsedGameSeconds>=AiPosChallengeSince[side]+60. then
set carry=leader
endif
else
set AiPosChallenger[side]=-1
endif
if carry!=oldCarry then
set AiPosChallenger[side]=-1
endif
set AiPosCarry[side]=carry
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if AiPosValid(playerId)then
if playerId==carry then
set AiPos[playerId]=1
else
set rank=2
set other=side*6+1
loop
exitwhen other>side*6+5
if other!=playerId and other!=carry and AiPosValid(other)and(AiPosScore[other]>AiPosScore[playerId]or(AiPosScore[other]==AiPosScore[playerId]and other<playerId))then
set rank=rank+1
endif
set other=other+1
endloop
set AiPos[playerId]=rank
endif
endif
set playerId=playerId+1
endloop
set AiPosEarlyLineup[side]=topPrior<=.45
if carry!=oldCarry then
call AiTelEvent("C"+AiTelTime()+" s="+I2S(side)+" p="+I2S(carry)+" sc="+I2S(R2I(AiPosScore[carry]*100.)))
endif
if AiExpOn(15,side*6+1)and ElapsedGameSeconds>=120. and(not AiPosAnnounced[side]or carry!=oldCarry)then
set AiPosAnnounced[side]=true
call AiPosAnnounce(side)
endif
endfunction
function AiLaneReserved takes integer side,integer lane returns boolean
local integer playerId=side*6+1
if not AiExpOn(16,side*6+1)or AiPlanMode[side]!=0 then
return false
endif
loop
exitwhen playerId>side*6+5
if AiHumanLaneSeen[playerId]>0. and AiHumanLane[playerId]==lane and(ElapsedGameSeconds<AiHumanLaneSeen[playerId]+90. or GetWidgetLife(TrackedSideUnit[playerId])<=.405)and AiPosOverride[playerId]>=0 and GetPlayerController(Player(playerId))==MAP_CONTROL_USER then
return true
endif
set playerId=playerId+1
endloop
return false
endfunction
function AiLaneOpen takes integer lane returns boolean
return(lane==0 and not LaneSpawnDisabledLane0)or(lane==1 and not LaneSpawnDisabledLane1)or(lane==2 and not LaneSpawnDisabledLane2)
endfunction
function AiLaneAvoid takes integer playerId,integer lane returns integer
local integer side=AiExpTeam(playerId)
local integer other=0
local integer best=-1
local integer score
local integer bestScore=0
if lane<0 or lane>2 or GetPlayerController(Player(playerId))!=MAP_CONTROL_COMPUTER or not AiLaneReserved(side,lane)then
return lane
endif
loop
exitwhen other>2
if other!=lane and AiLaneOpen(other)and not AiLaneReserved(side,other)then
set score=AiSelectionCountData['p'+side*6+other]
if other==0 then
set score=score+1
endif
if best<0 or score<bestScore then
set best=other
set bestScore=score
endif
endif
set other=other+1
endloop
if best<0 then
return lane
endif
call AiExpHit(16,playerId)
return best
endfunction
function AiHumanYield takes integer playerId,unit targetUnit returns boolean
local integer side=AiExpTeam(playerId)
local integer other=side*6+1
local unit u
if not AiExpOn(16,playerId)or AiPlanMode[side]!=0 or not IsUnitEnemy(targetUnit,Player(playerId))then
return false
endif
loop
exitwhen other>side*6+5
set u=TrackedSideUnit[other]
if u!=null and GetPlayerController(Player(other))==MAP_CONTROL_USER and AiPosOverride[other]>=0 and GetWidgetLife(u)>.405 and not IsHeroLowHealthOrMana(u)and IsUnitInRange(u,targetUnit,GetHeroAttackRange(u)+350.)then
set u=null
call AiExpHit(16,playerId)
return true
endif
set other=other+1
endloop
set u=null
return false
endfunction
function AiPosYield takes integer playerId,unit targetUnit returns boolean
local integer other=AiExpTeam(playerId)*6+1
if not AiExpOn(15,playerId)or AiPos[playerId]<4 or ElapsedGameSeconds>=1800. or not IsUnitEnemy(targetUnit,Player(playerId))then
return false
endif
loop
exitwhen other>AiExpTeam(playerId)*6+5
if other!=playerId and AiPosValid(other)and AiPos[other]<=2 and GetWidgetLife(TrackedSideUnit[other])>.405 and not IsHeroLowHealthOrMana(TrackedSideUnit[other])and IsUnitInRange(TrackedSideUnit[other],targetUnit,GetHeroAttackRange(TrackedSideUnit[other])+350.)then
call AiExpHit(15,playerId)
return true
endif
set other=other+1
endloop
return false
endfunction
function AiBaseDefOk takes integer playerId returns boolean
local integer side=AiExpTeam(playerId)
local integer other=side*6+1
local integer best=-1
local real bestDistance=99999.
local real d
if not AiExpOn(9,playerId)then
return true
endif
loop
exitwhen other>side*6+5
if other!=playerId and(PlayerLaneRole[other]==3 or PlayerLaneRole[other]==4)and GetPlayerController(Player(other))==MAP_CONTROL_COMPUTER and AiPlanHeroAlive(other)and not AiDefHeld[other]and not IsHeroLowHealthOrMana(TrackedSideUnit[other])then
return false
endif
if AiSelectionCountData[96+other]!=0 and GetPlayerController(Player(other))==MAP_CONTROL_COMPUTER and AiPlanHeroAlive(other)and not AiDefHeld[other]then
set d=DistanceBetweenWidgets(TrackedSideUnit[other],GetSideBaseUnitG8(TrackedSideUnit[other]))
if d<bestDistance then
set best=other
set bestDistance=d
endif
endif
set other=other+1
endloop
if best!=playerId then
call AiExpHit(9,playerId)
return false
endif
return true
endfunction
function AiPlanPower takes integer playerId,integer side returns real
if AiExpOn(12,side*6+1)then
return AiHeroStrength(TrackedSideUnit[playerId],side)
endif
return(GetHeroLevel(TrackedSideUnit[playerId])+3.)*RMinBJ(RMaxBJ(AiPlayerTimeThreshold[752+playerId],1.),3.)
endfunction
function AiPlanTopFarmer takes integer side returns integer
local integer playerId=side*6+1
local integer best=-1
if AiExpOn(15,side*6+1)and AiPosValid(AiPosCarry[side])then
return AiPosCarry[side]
endif
loop
exitwhen playerId>side*6+5
if TrackedSideUnit[playerId]!=null and(best<0 or(AiExpOn(12,playerId)and AiNetWorth[playerId]>AiNetWorth[best])or(not AiExpOn(12,playerId)and PlayerKillCount[playerId]>PlayerKillCount[best]))then
set best=playerId
endif
set playerId=playerId+1
endloop
return best
endfunction
function AiPlanCarryJoins takes integer side,integer playerId returns boolean
if playerId!=AiPlanTopFarmer(side)or AiPlanReason[side]!=1 then
return true
endif
return GetHeroLevel(TrackedSideUnit[playerId])>=AiPlanEnemyAvgLevel[side]
endfunction
function AiPlanAllowGroup takes integer playerId returns boolean
local integer side=AiExpTeam(playerId)
if not AiExpOn(8,playerId)then
return true
endif
if AiPlanMode[side]==1 and AiPlanCarryJoins(side,playerId)then
return true
endif
call AiExpHit(8,playerId)
return false
endfunction

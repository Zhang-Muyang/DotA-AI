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
endif
set playerId=playerId+1
endloop
set u=null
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

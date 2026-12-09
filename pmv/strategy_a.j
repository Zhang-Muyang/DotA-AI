function AiPlanHeroAlive takes integer playerId returns boolean
local unit u=TrackedSideUnit[playerId]
local boolean alive=u!=null and GetWidgetLife(u)>.405 and not PlayerHeroDead[playerId]
set u=null
return alive
endfunction
function AiPlanPower takes integer playerId returns real
return(GetHeroLevel(TrackedSideUnit[playerId])+3.)*RMinBJ(RMaxBJ(AiPlayerTimeThreshold[752+playerId],1.),3.)
endfunction
function AiPlanTopFarmer takes integer side returns integer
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

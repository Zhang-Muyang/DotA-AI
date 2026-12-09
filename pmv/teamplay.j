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
function AiEnemyHeroNear takes unit heroUnit,real x,real y,real radius returns boolean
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

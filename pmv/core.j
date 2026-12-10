function AiExpTeam takes integer playerId returns integer
if playerId>=6 then
return 1
endif
return 0
endfunction
function AiExpIsKnown takes integer expId returns boolean
return expId==1 or expId==2 or expId==4 or expId==6 or expId==7 or expId==8 or expId==9 or expId==11 or expId==12 or expId==13 or expId==14 or expId==15 or expId==16 or expId==17 or expId==19 or expId==20 or expId==21 or expId==22 or expId==23 or expId==24
endfunction
function AiExpName takes integer expId returns string
if expId==1 then
return "X1 no stacked disables"
elseif expId==2 then
return "X2 keep low-HP retreat"
elseif expId==4 then
return "X4 weighted threat count"
elseif expId==6 then
return "X6 timed last-hit"
elseif expId==7 then
return "X7 harass mana floor"
elseif expId==8 then
return "X8 team plan: farm or group"
elseif expId==9 then
return "X9 regroup before defending"
elseif expId==11 then
return "X11 one team plan for all"
elseif expId==12 then
return "X12 strength counts net worth"
elseif expId==13 then
return "X13 team fight: commit or disengage, focus"
elseif expId==14 then
return "X14 gank planner: control, smoke, call-off"
elseif expId==15 then
return "X15 positions 1-5 (carry first)"
elseif expId==16 then
return "X16 leave a human's lane alone"
elseif expId==17 then
return "X17 disable first, hold AoE ults"
elseif expId==19 then
return "X19 no idle pacing in lane"
elseif expId==20 then
return "X20 press an advantage: push"
elseif expId==21 then
return "X21 teleport instead of long walks"
elseif expId==22 then
return "X22 siege: clear the wave, hit the building"
elseif expId==23 then
return "X23 heal only when threatened"
elseif expId==24 then
return "X24 step out when a tower hits"
endif
return "?"
endfunction
function AiExpOn takes integer expId,integer playerId returns boolean
return AiExpEnabled[expId*2+AiExpTeam(playerId)]
endfunction
function AiExpHit takes integer expId,integer playerId returns nothing
set AiExpHits[expId*16+playerId]=AiExpHits[expId*16+playerId]+1
endfunction
function AiExpTeamHits takes integer expId,integer team returns integer
local integer playerId=team*6+1
local integer hits=0
loop
exitwhen playerId>team*6+5
set hits=hits+AiExpHits[expId*16+playerId]
set playerId=playerId+1
endloop
return hits
endfunction
function AiEstimateLastHitHp takes unit heroUnit returns real
local integer primaryStat=IMaxBJ(GetHeroStr(heroUnit,true),IMaxBJ(GetHeroAgi(heroUnit,true),GetHeroInt(heroUnit,true)))
return RMinBJ(RMaxBJ((45.+primaryStat)*1.1+10.,70.),300.)
endfunction
function AiHeroStrength takes unit heroUnit,integer side returns real
if AiExpOn(12,side*6+1)then
return(GetHeroLevel(heroUnit)+3.)*(1.+AiNetWorth[GetPlayerId(GetOwningPlayer(heroUnit))]/8000.)
endif
return GetHeroLevel(heroUnit)+3.
endfunction
function AiThreatWeight takes unit otherHero,unit selfHero returns real
local integer side=AiExpTeam(GetPlayerId(GetOwningPlayer(selfHero)))
local real levelFactor=AiHeroStrength(otherHero,side)/AiHeroStrength(selfHero,side)
local real lifeFactor=.5+.005*GetUnitLifePercent(otherHero)
return RMinBJ(RMaxBJ(levelFactor*lifeFactor,.5),2.)
endfunction
function AiTelTime takes nothing returns string
return " t="+I2S(R2I(ElapsedGameSeconds))
endfunction
function AiTelAdd takes string line returns nothing
if AiTelEnabled and AiTelLineCount<AiTelLineCap then
set AiTelLine[AiTelLineCount]=line
set AiTelLineCount=AiTelLineCount+1
endif
endfunction
function AiTelEvent takes string line returns nothing
if AiTelEventCount<AiTelEventCap then
set AiTelEventCount=AiTelEventCount+1
call AiTelAdd(line)
endif
endfunction
function AiTelFlush takes nothing returns nothing
local integer i=0
if not AiTelEnabled then
return
endif
call PreloadGenClear()
call PreloadGenStart()
loop
exitwhen i>=AiTelLineCount
call Preload(AiTelLine[i])
set i=i+1
endloop
call PreloadGenEnd(AiTelFile)
endfunction
function AiTelBoolStr takes boolean flag returns string
if flag then
return "1"
endif
return "0"
endfunction
function AiTelSnapshotPlayer takes integer playerId returns nothing
local unit heroUnit=TrackedSideUnit[playerId]
local player whichPlayer=Player(playerId)
if GetPlayerSlotState(whichPlayer)==PLAYER_SLOT_STATE_PLAYING and heroUnit!=null then
call AiTelAdd("S"+AiTelTime()+" p="+I2S(playerId)+" c="+AiTelBoolStr(GetPlayerController(whichPlayer)==MAP_CONTROL_COMPUTER)+" lv="+I2S(GetHeroLevel(heroUnit))+" k="+I2S(PlayerMultiboardStat[playerId])+" d="+I2S(PlayerDeaths[playerId])+" a="+I2S(PlayerAssistCount[playerId])+" cs="+I2S(PlayerKillCount[playerId])+" dn="+I2S(PlayerDenyCount[playerId])+" nk="+I2S(PlayerNeutralKillCount[playerId])+" g="+I2S(GetPlayerState(whichPlayer,PLAYER_STATE_RESOURCE_GOLD))+" nw="+I2S(R2I(AiNetWorth[playerId]))+" ea="+I2S(R2I(AiEarned[playerId]))+" st="+I2S(PlayerLaneRole[playerId])+" ps="+I2S(AiPos[playerId])+" al="+AiTelBoolStr(GetWidgetLife(heroUnit)>.405)+" hp="+I2S(R2I(GetUnitLifePercent(heroUnit)))+" mp="+I2S(R2I(GetUnitManaPercent(heroUnit)))+" x="+I2S(R2I(GetUnitX(heroUnit)))+" y="+I2S(R2I(GetUnitY(heroUnit)))+" sc="+I2S(AiTelStateChanges[playerId])+" te="+I2S(AiTelThreadEnter[playerId])+" td="+I2S(AiTelThreadDone[playerId])+" n="+GetUnitName(heroUnit))
endif
set heroUnit=null
set whichPlayer=null
endfunction
function AiTelDetailPlayer takes integer playerId returns nothing
local unit heroUnit=TrackedSideUnit[playerId]
local string line
local integer i=0
if GetPlayerSlotState(Player(playerId))==PLAYER_SLOT_STATE_PLAYING and heroUnit!=null then
set line="Q"+AiTelTime()+" p="+I2S(playerId)+" sh="
loop
exitwhen i>11
if AiTelStateTime[playerId*12+i]>0 then
set line=line+I2S(i)+":"+I2S(AiTelStateTime[playerId*12+i])+","
endif
set i=i+1
endloop
set line=line+" it="
set i=0
loop
exitwhen i>5
set line=line+I2S(GetItemTypeId(UnitItemInSlot(heroUnit,i)))+","
set i=i+1
endloop
if AiLhTable!=null then
set line=line+" ld="+I2S(R2I(LoadReal(AiLhTable,playerId,0)))
endif
call AiTelAdd(line)
endif
set heroUnit=null
endfunction
function AiTelExpLine takes integer team returns string
local string line="X"+AiTelTime()+" s="+I2S(team)+" pm="+I2S(AiPlanMode[team])
local integer expId=1
loop
exitwhen expId>AiExpMaxId
if AiExpIsKnown(expId)then
set line=line+" x"+I2S(expId)+"="+AiTelBoolStr(AiExpEnabled[expId*2+team])+":"+I2S(AiExpTeamHits(expId,team))
endif
set expId=expId+1
endloop
return line
endfunction
function AiTelThreadField takes string label,integer threadId returns string
return " "+label+"="+I2S(AiTelThreadEnter[threadId*16])+"/"+I2S(AiTelThreadDone[threadId*16])
endfunction
function AiTelSnapshotAll takes nothing returns nothing
local integer playerId=1
loop
exitwhen playerId>11
if playerId!=6 then
call AiTelSnapshotPlayer(playerId)
call AiTelDetailPlayer(playerId)
endif
set playerId=playerId+1
endloop
call AiTelAdd("T"+AiTelTime()+AiTelThreadField("main5s",1)+AiTelThreadField("shop",2)+AiTelThreadField("gank",3)+AiTelThreadField("tick",4))
call AiTelAdd(AiTelExpLine(0))
call AiTelAdd(AiTelExpLine(1))
endfunction
function AiTelGameEnd takes integer winningTeam returns nothing
if not AiTelEnabled or AiTelGameOver then
return
endif
call AiTelSnapshotAll()
set AiTelGameOver=true
call AiTelAdd("END"+AiTelTime()+" w="+I2S(winningTeam))
call AiTelFlush()
endfunction
function AiTelOnTimer takes nothing returns boolean
if not AiTelEnabled or AiTelGameOver then
return false
endif
call AiTelSnapshotAll()
if ElapsedGameSeconds>=AiTelMaxGameSeconds then
call AiTelGameEnd(0)
elseif ElapsedGameSeconds>=AiTelNextFlush then
set AiTelNextFlush=ElapsedGameSeconds+AiTelFlushInterval
call AiTelFlush()
endif
return false
endfunction
function AiTelOnHeroDeath takes unit victimUnit,player victimOwner,player killerOwner returns nothing
local integer victimId=GetPlayerId(victimOwner)
local string sinceRetreat="-1"
if not AiTelEnabled or AiTelGameOver then
return
endif
if AiTelRetreatTime[victimId]>0. then
set sinceRetreat=I2S(R2I(ElapsedGameSeconds-AiTelRetreatTime[victimId]))
endif
call AiTelEvent("D"+AiTelTime()+" v="+I2S(victimId)+" k="+I2S(GetPlayerId(killerOwner))+" lv="+I2S(GetHeroLevel(victimUnit))+" st="+I2S(PlayerLaneRole[victimId])+" rt="+sinceRetreat)
endfunction
function AiTelOnUnitDeath takes nothing returns boolean
local unit dyingUnit=GetTriggerUnit()
local integer ownerId=GetPlayerId(GetOwningPlayer(dyingUnit))
local boolean isBaseStructure=IsUnitType(dyingUnit,UNIT_TYPE_STRUCTURE)and(ownerId==0 or ownerId==6 or ownerId>=12)
local boolean isBoss=ownerId==PLAYER_NEUTRAL_AGGRESSIVE and GetUnitState(dyingUnit,UNIT_STATE_MAX_LIFE)>=4000.
if AiTelEnabled and not AiTelGameOver and(isBaseStructure or isBoss)then
call AiTelEvent("B"+AiTelTime()+" o="+I2S(ownerId)+" k="+I2S(GetPlayerId(GetOwningPlayer(GetKillingUnit())))+" u="+I2S(GetUnitTypeId(dyingUnit))+" n="+GetUnitName(dyingUnit))
endif
set dyingUnit=null
return false
endfunction
function AiTelABMode takes nothing returns string
if not AutoTestEnabled then
return "both"
elseif AutoTestMatch then
return "match new="+I2S(AiMatchNewSide)+" lu="+I2S(AiMatchSet)
elseif AutoTestAllOff then
return "off"
endif
return "split"
endfunction
function AiTelStart takes nothing returns nothing
local integer playerId=0
if AiTelEnabled then
return
endif
set AiTelEnabled=true
set AiTelNextFlush=ElapsedGameSeconds+AiTelFlushInterval
call AiTelAdd("H"+AiTelTime()+" base=pmv v="+AiTelBuild+" at="+AiTelBoolStr(AutoTestEnabled)+" ab="+AiTelABMode()+" mode="+PendingGameModeCommand)
set AiTelTimerTrigger=CreateTrigger()
call TriggerRegisterTimerEvent(AiTelTimerTrigger,AiTelSnapshotInterval,true)
call TriggerAddCondition(AiTelTimerTrigger,Condition(function AiTelOnTimer))
set AiTelDeathTrigger=CreateTrigger()
loop
exitwhen playerId>15
call TriggerRegisterPlayerUnitEvent(AiTelDeathTrigger,Player(playerId),EVENT_PLAYER_UNIT_DEATH,null)
set playerId=playerId+1
endloop
call TriggerAddCondition(AiTelDeathTrigger,Condition(function AiTelOnUnitDeath))
endfunction
function AiTelToken takes string text,integer index returns string
local integer i=0
local integer textLength=StringLength(text)
local integer tokenIndex=0
local integer tokenStart=-1
local string ch
loop
exitwhen i>textLength
if i==textLength then
set ch=" "
else
set ch=SubString(text,i,i+1)
endif
if ch==" " then
if tokenStart>=0 then
if tokenIndex==index then
return SubString(text,tokenStart,i)
endif
set tokenIndex=tokenIndex+1
set tokenStart=-1
endif
elseif tokenStart<0 then
set tokenStart=i
endif
set i=i+1
endloop
return ""
endfunction
function AiExpShow takes player whichPlayer returns nothing
local integer expId=1
loop
exitwhen expId>AiExpMaxId
if AiExpIsKnown(expId)then
call DisplayTimedTextToPlayer(whichPlayer,0,0,20.,"|cffffcc00"+AiExpName(expId)+"|r  Sentinel "+AiTelBoolStr(AiExpEnabled[expId*2])+" ("+I2S(AiExpTeamHits(expId,0))+")  Scourge "+AiTelBoolStr(AiExpEnabled[expId*2+1])+" ("+I2S(AiExpTeamHits(expId,1))+")")
endif
set expId=expId+1
endloop
call DisplayTimedTextToPlayer(whichPlayer,0,0,20.,"-aix <1|2|4|6|7|8|9|11-17|19-24|all> <on|off> [s|c]   telemetry: "+AiTelBoolStr(AiTelEnabled))
endfunction
function AiExpCommand takes nothing returns boolean
local string text=StringCase(GetEventPlayerChatString(),false)
local string target=AiTelToken(text,1)
local string mode=AiTelToken(text,2)
local string side=AiTelToken(text,3)
local integer firstId=1
local integer lastId=AiExpMaxId
local integer expId
if AiTelToken(text,0)!="-aix" then
return false
endif
if target!="" then
if SubString(target,0,1)=="x" then
set target=SubString(target,1,StringLength(target))
endif
if target!="all" then
set firstId=S2I(target)
set lastId=firstId
endif
if(mode!="on" and mode!="off")or(target!="all" and not AiExpIsKnown(firstId))then
call DisplayTimedTextToPlayer(GetTriggerPlayer(),0,0,20.,"usage: -aix <1|2|4|6|7|8|9|11-17|19-24|all> <on|off> [s|c]")
return false
endif
set expId=firstId
loop
exitwhen expId>lastId
if AiExpIsKnown(expId)then
if side=="" or side=="s" then
set AiExpEnabled[expId*2]=(mode=="on")
endif
if side=="" or side=="c" then
set AiExpEnabled[expId*2+1]=(mode=="on")
endif
endif
set expId=expId+1
endloop
call AiTelEvent("A"+AiTelTime()+" p="+I2S(GetPlayerId(GetTriggerPlayer()))+" cmd="+target+"_"+mode+"_"+side)
endif
call AiExpShow(GetTriggerPlayer())
return false
endfunction
function AiTelCommand takes nothing returns boolean
if AiTelEnabled then
call AiTelFlush()
call DisplayTimedTextToPlayer(GetTriggerPlayer(),0,0,15.,"AI telemetry saved: <Warcraft III folder>\\"+AiTelFile)
else
call AiTelStart()
call AiTelFlush()
call DisplayTimedTextToPlayer(GetTriggerPlayer(),0,0,15.,"AI telemetry on, saved every minute to <Warcraft III folder>\\"+AiTelFile)
endif
return false
endfunction
function AiPosCommand takes nothing returns boolean
local string text=StringCase(GetEventPlayerChatString(),false)
local integer playerId=GetPlayerId(GetTriggerPlayer())
local string what="decided by hero and farm"
if text=="-core" then
set AiPosOverride[playerId]=1
set what="core: AI supports give you farm"
elseif text=="-support" then
set AiPosOverride[playerId]=-1
set what="support"
else
set AiPosOverride[playerId]=0
endif
call DisplayTimedTextToPlayer(GetTriggerPlayer(),0,0,10.,"|cff66ccffAI team roles:|r you are "+what)
call AiTelEvent("A"+AiTelTime()+" p="+I2S(playerId)+" cmd=pos_"+I2S(AiPosOverride[playerId]))
return false
endfunction
function AiPosRegisterCommands takes player whichPlayer returns nothing
local trigger t=CreateTrigger()
call TriggerRegisterPlayerChatEvent(t,whichPlayer,"-core",true)
call TriggerRegisterPlayerChatEvent(t,whichPlayer,"-support",true)
call TriggerRegisterPlayerChatEvent(t,whichPlayer,"-flex",true)
call TriggerAddCondition(t,Condition(function AiPosCommand))
set t=null
endfunction
function AiMatchSideName takes integer side returns string
if side==0 then
return "Sentinel"
endif
return "Scourge"
endfunction
function AiNwLine takes integer playerId returns string
local string line="  "+GetUnitName(TrackedSideUnit[playerId])+"  earned "+I2S(R2I(AiEarned[playerId]))+"  net worth "+I2S(R2I(AiNetWorth[playerId]))
if GetPlayerController(Player(playerId))==MAP_CONTROL_COMPUTER then
set line=line+"  (pos "+I2S(AiPos[playerId])+")"
endif
return line
endfunction
function AiNwCommand takes nothing returns boolean
local player viewer=GetTriggerPlayer()
local integer side=0
local integer playerId
local real earned
local real worth
loop
exitwhen side>1
set earned=0.
set worth=0.
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if TrackedSideUnit[playerId]!=null then
set earned=earned+AiEarned[playerId]
set worth=worth+AiNetWorth[playerId]
endif
set playerId=playerId+1
endloop
call DisplayTimedTextToPlayer(viewer,0,0,20.,"|cffffcc00"+AiMatchSideName(side)+"|r  gold earned "+I2S(R2I(earned))+"  net worth "+I2S(R2I(worth)))
set playerId=side*6+1
loop
exitwhen playerId>side*6+5
if TrackedSideUnit[playerId]!=null then
call DisplayTimedTextToPlayer(viewer,0,0,20.,AiNwLine(playerId))
endif
set playerId=playerId+1
endloop
set side=side+1
endloop
set viewer=null
return false
endfunction
function AiExpRegisterCommands takes player whichPlayer returns nothing
local trigger t=CreateTrigger()
call TriggerRegisterPlayerChatEvent(t,whichPlayer,"-aix",false)
call TriggerAddCondition(t,Condition(function AiExpCommand))
set t=CreateTrigger()
call TriggerRegisterPlayerChatEvent(t,whichPlayer,"-ailog",true)
call TriggerAddCondition(t,Condition(function AiTelCommand))
set t=null
endfunction
function AiMatchHero takes integer playerId returns integer
local integer matchSlot=AiExpTeam(playerId)*6+1
local integer matchCount=0
if not AutoTestMatch then
return 0
endif
loop
exitwhen matchSlot>=playerId
if GetPlayerController(Player(matchSlot))==MAP_CONTROL_COMPUTER and GetPlayerSlotState(Player(matchSlot))==PLAYER_SLOT_STATE_PLAYING then
set matchCount=matchCount+1
endif
set matchSlot=matchSlot+1
endloop
if matchCount>4 then
return 0
endif
return AiMatchLineup[AiMatchSet*5+matchCount]
endfunction
function AiMatchAnnounce takes nothing returns boolean
local string heroes=""
local integer i=0
loop
exitwhen i>4
if AiMatchLineup[AiMatchSet*5+i]!=0 then
set heroes=heroes+GetObjectName(AiMatchLineup[AiMatchSet*5+i])+" "
endif
set i=i+1
endloop
call DisplayTimedTextToPlayer(GetLocalPlayer(),0,0,30.,"|cffffcc00AI match lineup "+I2S(AiMatchSet+1)+"/"+I2S(AiMatchSets)+":|r "+heroes)
call DisplayTimedTextToPlayer(GetLocalPlayer(),0,0,30.,"|cffffcc00AI match:|r new AI (all experiments) = "+AiMatchSideName(AiMatchNewSide)+", original PMV AI = "+AiMatchSideName(1-AiMatchNewSide)+". Both teams get the same heroes. -nw shows gold.")
call DestroyTrigger(GetTriggeringTrigger())
return false
endfunction
function AiMatchInit takes nothing returns nothing
local trigger t=CreateTrigger()
set AiMatchNewSide=0
@@LINEUP@@
set AiMatchSet=GetRandomInt(0,AiMatchSets-1)
call TriggerRegisterTimerEvent(t,5.,false)
call TriggerAddCondition(t,Condition(function AiMatchAnnounce))
set t=null
endfunction
function AiNwRegisterCommand takes player whichPlayer returns nothing
local trigger t=CreateTrigger()
call TriggerRegisterPlayerChatEvent(t,whichPlayer,"-nw",true)
call TriggerAddCondition(t,Condition(function AiNwCommand))
set t=null
endfunction
function AiExpInit takes nothing returns nothing
local integer expId=1
local integer playerId=0
loop
exitwhen expId>AiExpMaxId
set AiExpEnabled[expId*2]=true
set AiExpEnabled[expId*2+1]=true
set expId=expId+1
endloop
call ExecuteFunc("AiLhInit")
call ExecuteFunc("AiPlanInit")
call ExecuteFunc("AiCombatInit")
if FirstPlayingUser!=null then
call AiExpRegisterCommands(FirstPlayingUser)
endif
loop
exitwhen playerId>11
if Player(playerId)!=FirstPlayingUser and(playerId==0 or playerId==6 or IsPlayerObserver(Player(playerId)))then
call AiExpRegisterCommands(Player(playerId))
endif
if GetPlayerController(Player(playerId))==MAP_CONTROL_USER and GetPlayerSlotState(Player(playerId))==PLAYER_SLOT_STATE_PLAYING then
call AiPosRegisterCommands(Player(playerId))
call AiNwRegisterCommand(Player(playerId))
endif
set playerId=playerId+1
endloop
if AutoTestEnabled then
if AutoTestMatch then
call AiMatchInit()
endif
set expId=1
loop
exitwhen expId>AiExpMaxId
if AutoTestMatch then
set AiExpEnabled[expId*2+1-AiMatchNewSide]=false
elseif AutoTestAllOff then
set AiExpEnabled[expId*2]=false
set AiExpEnabled[expId*2+1]=false
else
set AiExpEnabled[expId*2+GetRandomInt(0,1)]=false
endif
set expId=expId+1
endloop
set PendingGameModeCommand=AutoTestModeCommand
set playerId=0
loop
exitwhen playerId>11
if GetPlayerController(Player(playerId))==MAP_CONTROL_USER then
call FogModifierStart(CreateFogModifierRect(Player(playerId),FOG_OF_WAR_VISIBLE,GetWorldBounds(),false,false))
endif
set playerId=playerId+1
endloop
call AiTelStart()
endif
endfunction

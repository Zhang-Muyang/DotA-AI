#!/usr/bin/env python3
"""Build the AI test maps on top of DotA v6.83d AI PMV 1.42 EN, a map known to run on Warcraft III 1.26.

Usage:
  python3 tools/pmv_build.py [--base MAP.w3x] [--label L]
      -> build/pmv/<base name>-<label>.w3x            experiments on for both sides, `-ailog` for telemetry
         build/pmv/<base name>-<label>-autotest.w3x   unattended A/B game (see README)
         build/pmv/<base name>-<label>-safe.w3x       like autotest, but every experiment off (baseline)
         build/pmv/<base name>-<label>-match.w3x      unattended match: new AI (Sentinel) vs original PMV AI (Scourge),
                                                      both teams with the same heroes, one of 5 lineups at random (--lineup)
  python3 tools/pmv_build.py --label L --publish -m "notes"   also publish the built maps as a GitHub prerelease
  python3 tools/pmv_build.py --remap READABLE.j     regenerate pmv/names.json (readable -> PMV names)

  python3 tools/pmv_build.py --label L --upload      also push the built maps to the `test-builds` branch (git only, no gh)

Publishing runs gh only with an explicit GH_CONFIG_DIR (a personal gh profile), never the default one.
--upload only uses git with this repository's own config: it writes one commit (latest maps only) with
plumbing commands and force-pushes it to origin/test-builds; the working tree and branch are untouched.

The base map is not in the repository; the default path is ../maps-base/<BASE_FILE> next to the repo
(override with --base or $PMV_BASE). Only the base map's war3map.j is replaced (tools/mpq_patch.py);
every other file stays byte-identical.

The edits below and pmv/*.j are written with the readable names of this repository's script. They are
translated to the PMV script's obfuscated names with pmv/names.json: global and function names map
directly; locals of each edited function were aligned token-by-token with the readable version.
"""
import argparse, collections, datetime, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import mpq_patch

BASE_FILE = "DotA v6.83dAI PMV 1.42 EN.w3x"
BASE_SHA256 = "55d87bfddc8814ad52373a52a24a3edaead4dbf10a2d67f06be664df10cb5c45"
PMV_DIR = os.path.join(ROOT, "pmv")
NAMES = os.path.join(PMV_DIR, "names.json")
OUT_DIR = os.path.join(ROOT, "build", "pmv")
JASS_DIR = os.environ.get("JASS_DIR", os.path.join(ROOT, "..", ".tools"))

# Readable -> PMV names that the structural matcher cannot derive (checked by hand in the PMV script).
MANUAL_NAMES = {
    "functions": {"HeroAiMainDecisionRoutine": "GZG", "EvaluateAndIssueHeroRetreat": "DQG",
                  "RunAiMainPeriodicLoop": "L3F", "AiRunShoppingChecksForAllPlayers": "B4F",
                  "AiTryOrganizeGank": "PTG", "OnUnitDeathHandler": "R49",
                  "HandleTeamOneVictory": "T19", "HandleTeamTwoVictory": "T69", "main": "main",
                  "IsUnitOrderInterruptible": "is", "EvaluateHeroSurroundingThreat": "DIG", "LogDebugMessageToChannel": "XM7",
                  "AttemptTeleportOrBlinkToTarget": "FZ8", "SpawnCreepWavesForClearedLanes": "ZE9",
                  "AiSendTeamHeroesToRoshan": "PPG", "AiAssignHeroCounterPush": "LXF",
                  "AiRandomPickHeroByRole": "W3F", "AiHeroExecuteBaseDefense": "CVF",
                  "AiEvaluateBaseDefenseThreat": "CYF"},
    "globals": {"ItemTypeIndexCounter": "JV", "PlayerAssistCount": "IU", "WinningTeamId": "O44", "Team2PrimaryLaneChoice": "G2"},
}
EDITED_FUNCTIONS = ["HeroAiMainDecisionRoutine", "EnumRunHeroAiThread", "AiEngageTargetWithAllies",
                    "AiLastHitOrDenyLowHealthTarget", "AiHarassCastByHeroType", "OnUnitDeathHandler",
                    "HandleTeamOneVictory", "HandleTeamTwoVictory", "EvaluateHeroSurroundingThreat",
                    "SelectLaneForScourgeHero", "SelectLaneForSentinelHero", "SpawnCreepWavesForClearedLanes",
                    "AiTryOrganizeGank", "AiEvaluateHeroAbilityCast", "AiSendTeamHeroesToRoshan"]
TRACED = [  # (wrapper, wrapped function, enter/finish counter slot)
    ("AiTelTracedMainLoop", "RunAiMainPeriodicLoop", 16), ("AiTelTracedShopping", "AiRunShoppingChecksForAllPlayers", 32),
    ("AiTelTracedGank", "AiTryOrganizeGank", 48), ("AiTelTracedHeroTick", "TickHeroAiAndVisibility", 64)]
TRIGGERS = {"RunAiMainPeriodicLoop": "AiMainLoopTimerTrigger", "AiRunShoppingChecksForAllPlayers": "ShoppingCheckTimerTrigger",
            "AiTryOrganizeGank": "AiGankOrganizeTrigger", "TickHeroAiAndVisibility": "HeroAiVisibilityTimerTrigger"}

HERO_TRACED = """function HeroAiMainDecisionTraced takes nothing returns nothing
local integer playerId=GetPlayerId(GetOwningPlayer(GetEnumUnit()))
set AiTelThreadEnter[playerId]=AiTelThreadEnter[playerId]+1
call HeroAiMainDecisionRoutine()
set AiTelThreadDone[playerId]=AiTelThreadDone[playerId]+1
if PlayerLaneRole[playerId]!=AiTelLastState[playerId]then
set AiTelStateChanges[playerId]=AiTelStateChanges[playerId]+1
set AiTelLastState[playerId]=PlayerLaneRole[playerId]
endif
if PlayerLaneRole[playerId]>=0 and PlayerLaneRole[playerId]<12 then
set AiTelStateTime[playerId*12+PlayerLaneRole[playerId]]=AiTelStateTime[playerId*12+PlayerLaneRole[playerId]]+1
endif
endfunction
"""

# (function, old, new[, count]) edits inside one function; names are readable.
EDITS = [
    # heartbeat: run the per-hero decision through the counting wrapper
    ("EnumRunHeroAiThread", 'call ExecuteFunc("HeroAiMainDecisionRoutine")', 'call ExecuteFunc("HeroAiMainDecisionTraced")'),
    # game end + hero deaths
    ("HandleTeamOneVictory", "set WinningTeamId=1\n", "set WinningTeamId=1\ncall AiTelGameEnd(1)\n"),
    ("HandleTeamTwoVictory", "set WinningTeamId=2\n", "set WinningTeamId=2\ncall AiTelGameEnd(2)\n"),
    ("OnUnitDeathHandler", "set PlayerDeaths[GetPlayerId(victimOwner)]=PlayerDeaths[GetPlayerId(victimOwner)]+1\n",
     "set PlayerDeaths[GetPlayerId(victimOwner)]=PlayerDeaths[GetPlayerId(victimOwner)]+1\n"
     "call AiTelOnHeroDeath(dyingUnit,victimOwner,killerOwner)\n"),
    # X1: no stacked disables in a team engage
    ("AiEngageTargetWithAllies", "local boolean spellCast=false\n", "local boolean spellCast=false\nlocal boolean targetDisabled=false\n"),
    ("AiEngageTargetWithAllies",
     "set spellCast=(PlayerHeroControlEnabled[playerId]and AiCastOffensiveSpellByHeroType(TrackedSideUnit[playerId],targetUnit,false))\n",
     "set targetDisabled=UnitHasStunOrDisableBuff(targetUnit)\n"
     "if PlayerHeroControlEnabled[playerId]and AiExpOn(1,playerId)and targetDisabled then\n"
     "call AiExpHit(1,playerId)\n"
     "else\n"
     "set spellCast=(PlayerHeroControlEnabled[playerId]and AiCastOffensiveSpellByHeroType(TrackedSideUnit[playerId],targetUnit,false))\n"
     "endif\n"),
    ("AiEngageTargetWithAllies",
     "set spellCast=(spellCast or(AiCastOffensiveSpellByHeroType(allyUnit,targetUnit,false)))\n",
     "if AiExpOn(1,allyPlayerId)and(spellCast or targetDisabled)then\n"
     "call AiExpHit(1,allyPlayerId)\n"
     "else\n"
     "set spellCast=(spellCast or(AiCastOffensiveSpellByHeroType(allyUnit,targetUnit,false)))\n"
     "endif\n"),
    # X2: a low-HP retreat is not overridden later in the same tick (consumables stay allowed)
    ("HeroAiMainDecisionRoutine", "local real enemyHeroCount=.0\n",
     "local real enemyHeroCount=.0\nlocal boolean lowHpRetreat=false\nlocal boolean retreatLock=false\n"),
    ("HeroAiMainDecisionRoutine",
     "if(not AiRetreatAlongAllyCreepLine(heroUnit,playerId,targetLoc))then\nif(distanceToBase<1000)or(not AiHeroCastEscapeAbility(heroUnit))then\n"
     "if((distanceToBase+100.)<DistanceBetweenWidgets(AiSurroundTargetUnit[playerId],GetSideBaseUnitG8(heroUnit)))then\n"
     "call IssueSurroundPointOrder(heroUnit,851986,AiSurroundTargetUnit[16+playerId])\nelse\n"
     "call IssueSurroundPointOrder(heroUnit,851986,AiSurroundTargetUnit[playerId])\nendif\nendif\nendif\nelseif GetUnitAbilityLevel(heroUnit,'A0IH')>0 then\n",
     "set lowHpRetreat=true\nset AiTelRetreatTime[playerId]=ElapsedGameSeconds\n"
     "if(not AiRetreatAlongAllyCreepLine(heroUnit,playerId,targetLoc))then\nif(distanceToBase<1000)or(not AiHeroCastEscapeAbility(heroUnit))then\n"
     "if((distanceToBase+100.)<DistanceBetweenWidgets(AiSurroundTargetUnit[playerId],GetSideBaseUnitG8(heroUnit)))then\n"
     "call IssueSurroundPointOrder(heroUnit,851986,AiSurroundTargetUnit[16+playerId])\nelse\n"
     "call IssueSurroundPointOrder(heroUnit,851986,AiSurroundTargetUnit[playerId])\nendif\nendif\nendif\nelseif GetUnitAbilityLevel(heroUnit,'A0IH')>0 then\n"),
    ("HeroAiMainDecisionRoutine", "set actionTaken=EvaluateAndIssueHeroRetreat(heroUnit)\n",
     "set actionTaken=EvaluateAndIssueHeroRetreat(heroUnit)\n"
     "if lowHpRetreat and(not actionTaken)and AiExpOn(2,playerId)then\n"
     "set retreatLock=true\nset actionTaken=true\ncall AiExpHit(2,playerId)\nendif\n"),
    ("HeroAiMainDecisionRoutine", "if((not actionTaken)and(distanceToBase>4500.)and(IsUnitOrderInterruptible(heroUnit)))then\n",
     "if retreatLock then\nset actionTaken=false\nendif\n"
     "if((not actionTaken)and(distanceToBase>4500.)and(IsUnitOrderInterruptible(heroUnit)))then\n"),
    ("HeroAiMainDecisionRoutine", "if((not actionTaken)and(distanceToBase>6000.)and(not AiSlotBoolFlagG0[playerId]))then\n",
     "if retreatLock then\nset actionTaken=true\nendif\n"
     "if((not actionTaken)and(distanceToBase>6000.)and(not AiSlotBoolFlagG0[playerId]))then\n"),
    # X6: timed last-hit/deny (pmv/lasthit.j): candidates within 2.5x the learned damage are handed to a 0.1 s
    # timer that attacks when the creep's predicted HP at impact drops to the hero's damage; off = original rule
    ("AiLastHitOrDenyLowHealthTarget", "local unit heroUnit=null\n", "local unit heroUnit=null\nlocal real lastHitPct=25.\n"),
    ("AiLastHitOrDenyLowHealthTarget", "set heroUnit=GetEnumUnit()\n",
     "set heroUnit=GetEnumUnit()\nif AiSiegeOn[playerId]then\nset heroUnit=null\nreturn false\nendif\n"
     "if AiExpOn(6,playerId)then\nset lastHitPct=50.\nendif\n"),
    ("AiLastHitOrDenyLowHealthTarget", "GetUnitState(enumUnit,UNIT_STATE_LIFE)<150.",
     "GetUnitState(enumUnit,UNIT_STATE_LIFE)<AiLhWindow(heroUnit,enumUnit,playerId)", 2),
    ("AiLastHitOrDenyLowHealthTarget", "GetUnitLifePercent(enumUnit)<25.", "GetUnitLifePercent(enumUnit)<lastHitPct", 2),
    ("AiLastHitOrDenyLowHealthTarget", "set enumUnit=null\nif((lastHitTarget!=null)and(",
     "set enumUnit=null\nif AiExpOn(6,playerId)then\n"
     "if lastHitTarget!=null and not IsUnitType(lastHitTarget,UNIT_TYPE_STRUCTURE)and(GetHeroLevel(heroUnit)<=20 or GetUnitAbilityLevel(heroUnit,'A0S0')>0)then\n"
     "set orderIssued=AiLhArm(playerId,lastHitTarget)\nset lastHitTarget=null\nset denyTarget=null\n"
     "elseif(lastHitTarget==null or IsUnitType(lastHitTarget,UNIT_TYPE_STRUCTURE)==false)and denyTarget!=null then\n"
     "set lastHitTarget=null\nset orderIssued=AiLhArm(playerId,denyTarget)\nset denyTarget=null\nendif\n"
     "elseif lastHitTarget!=null or denyTarget!=null then\ncall AiExpHit(6,playerId)\nendif\n"
     "if((lastHitTarget!=null)and("),
    # X4: nearby heroes count by level and HP instead of one each (same-level, full-HP heroes still count 1)
    ("EvaluateHeroSurroundingThreat", "local boolean isTauntHero=false\n",
     "local boolean isTauntHero=false\nlocal real x4Threat=0.\nlocal real x4Ally=0.\nlocal integer x4Enemies=0\nlocal integer x4Weighted\n"),
    ("EvaluateHeroSurroundingThreat", "set threatScore=threatScore-1\nset hasEnemyTarget=true\n",
     "set threatScore=threatScore-1\nset hasEnemyTarget=true\nset x4Enemies=x4Enemies+1\n"
     "set x4Threat=x4Threat+AiThreatWeight(enumUnit,heroUnit)\n"),
    ("EvaluateHeroSurroundingThreat", "set alliedHeroCount=alliedHeroCount+1\n",
     "set alliedHeroCount=alliedHeroCount+1\nset x4Ally=x4Ally+AiThreatWeight(enumUnit,heroUnit)\n"),
    ("EvaluateHeroSurroundingThreat", "if(enemyInRangeFlag)then\nset threatScore=threatScore-1\n",
     "if AiExpOn(4,playerId)then\nset x4Weighted=R2I(x4Ally+.5)\n"
     "if x4Weighted!=alliedHeroCount or R2I(x4Threat+.5)!=x4Enemies then\ncall AiExpHit(4,playerId)\nendif\n"
     "set alliedHeroCount=x4Weighted\nset threatScore=threatScore+x4Enemies-R2I(x4Threat+.5)\nendif\n"
     "if(enemyInRangeFlag)then\nset threatScore=threatScore-1\n"),
    # X8: team plan. Heroes past the grouping level only join the group-push lane while AiPlanAllowGroup says so
    # (pmv/strategy_*.j decides farm vs group from alive heroes, levels and game time).
    # (PMV's Sentinel version tests Team1PrimaryLaneChoice but assigns Team2PrimaryLaneChoice; the anchor follows PMV.)
    ("SelectLaneForScourgeHero", "elseif(Team1PrimaryLaneChoice>=0)then\nset laneChoice=Team1PrimaryLaneChoice\n",
     "elseif(Team1PrimaryLaneChoice>=0)and AiPlanAllowGroup(playerId)then\nset laneChoice=Team1PrimaryLaneChoice\n"),
    ("SelectLaneForSentinelHero", "elseif(Team1PrimaryLaneChoice>=0)then\nset laneChoice=Team2PrimaryLaneChoice\n",
     "elseif(Team1PrimaryLaneChoice>=0)and AiPlanAllowGroup(playerId)then\nset laneChoice=Team2PrimaryLaneChoice\n"),
    # X9: do not teleport or walk alone into a stronger group (regrouping itself is in pmv/strategy_b.j)
    ("HeroAiMainDecisionRoutine", "AttemptTeleportOrBlinkToTarget(heroUnit,", "AiX9Teleport(heroUnit,", 45),
    ("EvaluateHeroSurroundingThreat", "local integer x4Weighted\n", "local integer x4Weighted\nlocal integer x9Far=0\nlocal real x9FarW=0.\n"),
    ("EvaluateHeroSurroundingThreat",
     "if((not IsUnitInRange(heroUnit,enumUnit,600.))or(UnitHasAnyPursuitBuff(enumUnit)))and(PlayerLaneRole[32+GetPlayerId(GetOwningPlayer(enumUnit))]==0)then\n",
     "if((not IsUnitInRange(heroUnit,enumUnit,600.))or(UnitHasAnyPursuitBuff(enumUnit)))and(PlayerLaneRole[32+GetPlayerId(GetOwningPlayer(enumUnit))]==0)then\n"
     "if IsUnitInRange(heroUnit,enumUnit,1400.)and IsUnitVisible(enumUnit,owningPlayer)then\n"
     "set x9Far=x9Far+1\nset x9FarW=x9FarW+AiThreatWeight(enumUnit,heroUnit)\nendif\n"),
    ("EvaluateHeroSurroundingThreat", "if(enemyInRangeFlag)then\nset threatScore=threatScore-1\n",
     "if AiExpOn(9,playerId)and x9Far>0 and x4Enemies+x9Far>=3 and alliedHeroCount+1<x4Enemies+x9Far then\n"
     "set threatScore=threatScore-R2I(x9FarW+.5)\ncall AiExpHit(9,playerId)\nendif\n"
     "if(enemyInRangeFlag)then\nset threatScore=threatScore-1\n"),
    # X11: one team plan (pmv/strategy_b.j) decides for every team-level system. Ganks are organised only while the
    # side farms, jungling only while farming (or by the carry when the plan gives it space), Roshan only in a group push.
    # The base organiser sent the Scourge to Roshan on the Sentinel's score (when the Scourge was behind); X11 uses the
    # Scourge's own score.
    ("AiTryOrganizeGank", "if(sentinelScore>=3 and(MenuSelectionIndexA<4 and",
     "if(((sentinelScore>=3 and not AiExpOn(11,7))or(scourgeScore>=3 and AiExpOn(11,7)))and(MenuSelectionIndexA<4 and"),
    # The organiser picks at most one gank per run from both sides' candidates. A side whose organiser is blocked still
    # takes part in the random pick and only drops its own gank afterwards, so the other side ganks exactly as often
    # as in the base map (blocking a side's readiness instead gave every pick to the other side).
    ("AiTryOrganizeGank", "endloop\nif gankTargetId!=-1 then\n",
     "endloop\nif gankTargetId!=-1 and not AiPlanAllowGank(1-AiExpTeam(gankTargetId))then\nreturn\nendif\n"
     "if gankTargetId!=-1 then\n"),
    ("AiEvaluateHeroAbilityCast", "return false\nendif\ncall MoveLocation(TempScanLocation,GetUnitX(heroUnit),GetUnitY(heroUnit))\n",
     "return false\nendif\nif not AiPlanAllowJungle(playerId)then\nreturn false\nendif\n"
     "call MoveLocation(TempScanLocation,GetUnitX(heroUnit),GetUnitY(heroUnit))\n"),
    ("AiSendTeamHeroesToRoshan", "if isTeamOne then\nset SinglePlayerForce=TeamOneForce\n",
     "if AiPlanBlockRoshan(isTeamOne)then\nreturn\nendif\nif isTeamOne then\nset SinglePlayerForce=TeamOneForce\n"),
    # X13: during a team fight the coordinator (pmv/combat.j) overrides each participant's local balance: commit keeps
    # healthy heroes in (no threat-count retreat, aggressive spell branches open), disengage makes all of them retreat.
    ("EvaluateHeroSurroundingThreat", "endif\nreturn threatDetected\n",
     "endif\nset PlayerLaneRole[320+playerId]=AiFightBalance(playerId,PlayerLaneRole[320+playerId])\nreturn threatDetected\n"),
    # X16: while the team farms, the base lane choice never sends an AI hero into a lane a human ally farms
    ("SelectLaneForScourgeHero", "if(laneChoice>=3)then\nset laneChoice=PlayerLaneRole[64+playerId]\nif(laneChoice>=3)then\nset laneChoice=GetRandomInt(0,2)\nendif\nendif\nreturn laneChoice\n",
     "if(laneChoice>=3)then\nset laneChoice=PlayerLaneRole[64+playerId]\nif(laneChoice>=3)then\nset laneChoice=GetRandomInt(0,2)\nendif\nendif\nset laneChoice=AiLaneAvoid(playerId,laneChoice)\nreturn laneChoice\n"),
    ("SelectLaneForSentinelHero", "if(laneChoice>=3)then\nset laneChoice=PlayerLaneRole[64+playerId]\nif(laneChoice>=3)then\nset laneChoice=GetRandomInt(0,2)\nendif\nendif\nreturn laneChoice\n",
     "if(laneChoice>=3)then\nset laneChoice=PlayerLaneRole[64+playerId]\nif(laneChoice>=3)then\nset laneChoice=GetRandomInt(0,2)\nendif\nendif\nset laneChoice=AiLaneAvoid(playerId,laneChoice)\nreturn laneChoice\n"),
    # Match maps: a computer's hero comes from the fixed lineup (AiMatchHero in pmv/core.j: the k-th computer of each side
    # gets lineup hero k, so both teams play the same heroes, as the map's own -mm mode does); 0 = the base random pick.
    # The base function is not in the readable script, so its locals keep their PMV names.
    ("AiRandomPickHeroByRole", "set PlayerLaneRole[GetPlayerId(pl)]=0\nloop\nset W6F=GetRandomInt(WLF,W1F)\n",
     "set PlayerLaneRole[GetPlayerId(pl)]=0\nif AiMatchHero(O5)!=0 then\n"
     "set TrackedSideUnit[GetPlayerId(pl)]=CreateUnit(pl,AiMatchHero(O5),x,y,bj_UNIT_FACING)\nendif\n"
     "loop\nexitwhen TrackedSideUnit[GetPlayerId(pl)]!=null\nset W6F=GetRandomInt(WLF,W1F)\n"),
    # X19: the base laning code makes a hero that is attacking a creep before level 7 step 50-90 in a random direction
    # every tick (the visible pacing). With X19 it holds its spot and waits 2 s before walking up the lane again.
    # The base function is not in the readable script, so its locals keep their PMV names (GSG hero, O5 player, kl angle).
    ("EnumAiHeroLaneKiteOrEngage",
     "set kl=GetRandomReal(.0,360.)*bj_DEGTORAD\ncall IssuePointOrderById(GSG,851986,GetUnitX(GSG)+GetRandomReal(50.,90.)*Cos(kl),GetUnitY(GSG)+GetRandomReal(50.,90.)*Sin(kl))\n",
     "if AiExpOn(19,O5)and not AiSiegeOn[O5]then\ncall IssueImmediateOrderById(GSG,851993)\n"
     "set AiPlayerTimeThreshold[496+O5]=RMaxBJ(AiPlayerTimeThreshold[496+O5],ElapsedGameSeconds+2.)\ncall AiExpHit(19,O5)\nelse\n"
     "set kl=GetRandomReal(.0,360.)*bj_DEGTORAD\ncall IssuePointOrderById(GSG,851986,GetUnitX(GSG)+GetRandomReal(50.,90.)*Cos(kl),GetUnitY(GSG)+GetRandomReal(50.,90.)*Sin(kl))\nendif\n"),
    # X23: a hero with no threat around it (pmv/combat.j AiThreatUpdate: no visible enemy hero within 1600, no unseen one
    # that could have reached it, no enemy tower within 800) and above 20% / 200 HP is not "low HP or mana". The base check
    # sends heroes home below 8% mana or 35% HP even with every enemy dead (e.g. Sven with lifesteal mid-push).
    # The base function's parameter keeps its PMV name `it`.
    ("IsHeroLowHealthOrMana", "return((IsUnitType(it,UNIT_TYPE_HERO))",
     "if AiPressSafe[GetPlayerId(GetOwningPlayer(it))]and it==TrackedSideUnit[GetPlayerId(GetOwningPlayer(it))]then\nreturn false\nendif\n"
     "return((IsUnitType(it,UNIT_TYPE_HERO))"),
    # X9: the base AI's own base defence (enemy creeps near our base once a tier-2 tower is down) flags every eligible
    # AI hero and pulls it to a waypoint by the base, where it idles; a defender below 70% HP or 50% mana is sent to
    # the fountain, and the retreat point of every defender is reset to the fountain. With X9: one defender at a time
    # (the flagged hero nearest our base, see AiBaseDefOk), the trip home only when IsHeroLowHealthOrMana says so (X23
    # applies), and the retreat point is left alone. These two base functions keep their PMV local names (O5 = player).
    ("AiEvaluateBaseDefenseThreat", "if IsPlayerPlayingComputer(Player(O5))and AiSelectionCountData[96+O5]!=0 then\n",
     "if IsPlayerPlayingComputer(Player(O5))and AiSelectionCountData[96+O5]!=0 and AiBaseDefOk(O5)then\n"),
    ("AiHeroExecuteBaseDefense", "if GetUnitLifePercent(TrackedSideUnit[O5])<70. or GetUnitManaPercent(TrackedSideUnit[O5])<50. then\n",
     "if(not AiExpOn(9,O5)and(GetUnitLifePercent(TrackedSideUnit[O5])<70. or GetUnitManaPercent(TrackedSideUnit[O5])<50.))"
     "or(AiExpOn(9,O5)and IsHeroLowHealthOrMana(TrackedSideUnit[O5]))then\n"),
    ("AiHeroExecuteBaseDefense", "set AiSurroundTargetUnit[16+O5]=GetSideBaseUnitG8(TrackedSideUnit[O5])\nset AiSurroundTargetUnit[O5]=GetSideBaseUnitG8(TrackedSideUnit[O5])\n",
     "if not AiExpOn(9,O5)then\nset AiSurroundTargetUnit[16+O5]=GetSideBaseUnitG8(TrackedSideUnit[O5])\nset AiSurroundTargetUnit[O5]=GetSideBaseUnitG8(TrackedSideUnit[O5])\nendif\n"),
    # X7: harass mana floor
    ("AiHarassCastByHeroType", 'call DebugPrintGlobal("AI_Harass "+I2S(playerId))\n',
     'call DebugPrintGlobal("AI_Harass "+I2S(playerId))\n'
     "if AiExpOn(7,playerId)and GetUnitManaPercent(casterUnit)<AiHarassManaFloor and(not IsHeroFinishableTarget(targetUnit,casterUnit))then\n"
     "call AiExpHit(7,playerId)\nreturn false\nendif\n"),
]

IDENT = re.compile(r"'[^']*'|\"(?:[^\"\\]|\\.)*\"|[A-Za-z_]\w*|\s+|.", re.S)


class Translator:
    def __init__(self, names):
        self.functions, self.globals, self.locals = names["functions"], names["globals"], names["locals"]

    def __call__(self, text, function=None):
        local = self.locals.get(function, {}) if function else {}
        out = []
        for tok in IDENT.findall(text):
            if tok.startswith('"') and tok[1:-1] in self.functions:      # ExecuteFunc("Name")
                tok = '"' + self.functions[tok[1:-1]] + '"'
            elif re.match(r"[A-Za-z_]\w*$", tok):
                tok = local.get(tok) or self.functions.get(tok) or self.globals.get(tok) or tok
            out.append(tok)
        return "".join(out)


def func_span(text, name):
    m = re.search(r"^function %s takes " % re.escape(name), text, re.M)
    if not m:
        raise ValueError(f"function {name} not found")
    end = text.index("\nendfunction\n", m.start()) + len("\nendfunction\n")
    return m.start(), end


def replace_once(text, old, new, count=1, where="script"):
    n = text.count(old)
    if n != count:
        raise ValueError(f"{where}: anchor found {n}x (want {count}):\n{old[:300]}")
    return text.replace(old, new)


VARIANTS = {"": "normal", "-autotest": "autotest", "-safe": "safe", "-match": "match"}
# Match lineups (positions 1-5; a 4v4 game uses the first four). Each game picks one at random and both teams play it.
# Every hero has a disable the base AI casts. 1 Sven, Lina, Sand King, Crystal Maiden, Shadow Shaman;
# 2 Luna, Dragon Knight, Earthshaker, Vengeful Spirit, Witch Doctor; 3 Skeleton King, Mirana, Tidehunter, Jakiro, Bane;
# 4 Phantom Lancer, Storm Spirit, Axe, Ogre Magi, Centaur Warchief; 5 Drow Ranger, Doom, Pudge, Windrunner, Necrolyte.
MATCH_LINEUPS = (("H001", "H004", "U00K", "Hjai", "Orkn"), ("E005", "Hlgr", "Otch", "Hvwd", "E01A"),
                 ("NC00", "N01V", "Ofar", "E00P", "Oshd"), ("Ogrh", "H00S", "Opgh", "Hmkg", "H000"),
                 ("Nbrn", "UC42", "U00F", "N0EG", "U00E"))
BLOCKS = [("lasthit.j", "AiLastHitOrDenyLowHealthTarget"), ("teamplay.j", "SpawnCreepWavesForClearedLanes"),
          ("strategy_a.j", "SelectLaneForScourgeHero"), ("strategy_b.j", "RunAiMainPeriodicLoop"),
          ("combat.j", "RunAiMainPeriodicLoop"), ("poke.j", "main")]   # (pmv/ file, insert before this function)


def disabler_types(text, tr):
    """Hero types the base AI's disable caster has a branch for (X14 / X17 count them as heroes with a disable)."""
    s, e = func_span(text, tr.functions["AiCastOffensiveSpellByHeroType"])
    body = text[s:e]
    var = re.search(r"local integer (\w+)=GetUnitTypeId", body).group(1)
    types = sorted(set(re.findall(r"\b%s=='(\w{4})'" % re.escape(var), body)))
    if len(types) < 30:
        raise ValueError(f"disable caster: only {len(types)} hero types found")
    return types


def lineup_code(text, tr, lineups):
    """JASS that fills AiMatchLineup (5 slots per lineup); every hero must be one of the base map's heroes."""
    heroes = set(re.findall(r"^set %s\[\d+\]='(\w{4})'" % re.escape(tr.globals["RestrictedTechId"]), text, re.M))
    code = [f"set AiMatchSets={len(lineups)}\n"]
    for n, lineup in enumerate(lineups):
        unknown = [h for h in lineup if h not in heroes]
        if unknown or not 1 <= len(lineup) <= 5:
            raise ValueError(f"match lineup {n + 1} must be 1-5 hero ids of the base map; unknown: {unknown}")
        code += [f"set AiMatchLineup[{n * 5 + i}]='{h}'\n" for i, h in enumerate(lineup)]
    return "".join(code)


def patch(script, names, build_label, variant, lineups=MATCH_LINEUPS):
    tr = Translator(names)
    text = script.decode("latin-1").replace("\r", "\n")
    globals_block = open(os.path.join(PMV_DIR, "globals.j")).read().replace("@@BUILD@@", build_label)
    if variant in ("autotest", "safe", "match"):
        globals_block = replace_once(globals_block, "constant boolean AutoTestEnabled=false", "constant boolean AutoTestEnabled=true")
    if variant == "safe":
        globals_block = replace_once(globals_block, "constant boolean AutoTestAllOff=false", "constant boolean AutoTestAllOff=true")
    if variant == "match":
        globals_block = replace_once(globals_block, "constant boolean AutoTestMatch=false", "constant boolean AutoTestMatch=true")
    core = open(os.path.join(PMV_DIR, "core.j")).read().replace("@@LINEUP@@\n", lineup_code(text, tr, lineups))
    text = replace_once(text, "\nendglobals\n", "\n" + tr(globals_block) + "endglobals\n")
    text = text.replace("\nendglobals\n", "\nendglobals\n" + tr(core), 1)
    disablers = " or ".join(f"typeId=='{t}'" for t in disabler_types(text, tr))
    for block, before in BLOCKS:
        start, _ = func_span(text, tr.functions[before])
        code = open(os.path.join(PMV_DIR, block)).read().replace("@@DISABLERS@@", disablers)
        text = text[:start] + tr(code) + text[start:]
    for item in EDITS:
        function, old, new = item[:3]
        s, e = func_span(text, tr.functions[function])
        body = replace_once(text[s:e], tr(old, function), tr(new, function), item[3] if len(item) > 3 else 1, function)
        text = text[:s] + body + text[e:]
    for wrapper, target, slot in TRACED:
        _, e = func_span(text, tr.functions[target])
        code = (f"function {wrapper} takes nothing returns nothing\nset AiTelThreadEnter[{slot}]=AiTelThreadEnter[{slot}]+1\n"
                f"call {target}()\nset AiTelThreadDone[{slot}]=AiTelThreadDone[{slot}]+1\nendfunction\n")
        text = text[:e] + tr(code) + text[e:]
        text = replace_once(text, tr(f"call TriggerAddAction({TRIGGERS[target]},function {target})\n"),
                            tr(f"call TriggerAddAction({TRIGGERS[target]},function {wrapper})\n"))
    _, e = func_span(text, tr.functions["HeroAiMainDecisionRoutine"])
    text = text[:e] + tr(HERO_TRACED) + text[e:]
    s, e = func_span(text, "main")
    text = text[:e - len("endfunction\n")] + "call AiExpInit()\n" + text[e - len("endfunction\n"):]
    text = drop_dead_functions(drop_debug_logs(text, tr))
    text, _ = shrink_names(text, script.decode("latin-1").replace("\r", "\n"))
    new_shadows = shadowed_globals(text) - shadowed_globals(script.decode("latin-1").replace("\r", "\n"))
    if new_shadows:
        raise ValueError(f"locals/parameters shadow globals (1.26 rejects the script): {sorted(new_shadows)}")
    data = text.replace("\n", "\r").encode("latin-1")
    if len(data) > MAX_SCRIPT_BYTES - SCRIPT_MARGIN:
        raise ValueError(f"war3map.j is {len(data):,} bytes; Warcraft III 1.26 refuses scripts over {MAX_SCRIPT_BYTES:,} "
                         f"(build limit {MAX_SCRIPT_BYTES - SCRIPT_MARGIN:,} with margin)")
    return data


# Precautionary script size gate. A 4 MiB limit was suspected for r6/r7 but the real cause was a shadowed global
# (see shadowed_globals); r3 at 4,179,874 bytes is the largest script known to start.
MAX_SCRIPT_BYTES = 4 * 1024 * 1024
SCRIPT_MARGIN = 4096
NAME_CHARS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
TOKEN_ALL = re.compile(r"'[^']*'|\"(?:[^\"\\]|\\.)*\"|[A-Za-z_]\w*|\s+|.", re.S)


def shrink_names(text, base_text):
    """Give every identifier the patch introduced (not present in the base script) a short unused name.

    The base script's own names are untouched; string literals are renamed only when the whole literal is
    one of the new function names (ExecuteFunc("Name"))."""
    import jassmap
    reserved = jassmap.KEYWORDS | jassmap.builtin_names(JASS_DIR)
    base_names = set(re.findall(r"[A-Za-z_]\w*", base_text))
    new_functions = set(re.findall(r"^function (\w+) takes", text, re.M)) - base_names
    mapping, counter = {}, [0]

    def fresh():
        while True:
            n, name = counter[0], ""
            counter[0] += 1
            name = "z" + NAME_CHARS[n % 52]
            n //= 52
            while n:
                name += NAME_CHARS[n % 52]
                n //= 52
            if name not in base_names and name not in reserved:
                return name

    out = []
    for tok in TOKEN_ALL.findall(text):
        if re.match(r"[A-Za-z_]\w*$", tok) and tok not in base_names and tok not in reserved:
            if tok not in mapping:
                mapping[tok] = fresh()
            tok = mapping[tok]
        elif tok.startswith('"') and tok[1:-1] in new_functions:
            if tok[1:-1] not in mapping:
                mapping[tok[1:-1]] = fresh()
            tok = '"' + mapping[tok[1:-1]] + '"'
        out.append(tok)
    return "".join(out), mapping


# Debug-log calls only show text in -dbgmode. Removing them frees ~10 KB of the 4 MiB budget. Calls whose
# arguments run a function with side effects (Kz / AN7 refill a shared unit group) are kept.
DEBUG_LOG_FUNCTIONS = ("LogDebugMessageToChannel", "DebugPrintGlobal")
DEBUG_ARG_SIDE_EFFECTS = ("Kz(", "AN7(")


def drop_debug_logs(text, tr):
    names = "|".join(re.escape(tr.functions[f]) for f in DEBUG_LOG_FUNCTIONS)
    pattern = re.compile(r"^call (?:%s)\(.*\)\n" % names, re.M)
    return pattern.sub(lambda m: m.group(0) if any(x in m.group(0) for x in DEBUG_ARG_SIDE_EFFECTS) else "", text)


# The base script carries ~65 KB of functions nothing calls (old versions, unused helpers). A function counts
# as used when its name appears anywhere else, string literals included, which covers ExecuteFunc("Name").
# The only ExecuteFunc calls with computed names read strings that were passed in as literals (checked by
# hand, PMV 1.42); a new kind of computed call stops the build because dead-code removal could break it.
DYNAMIC_EXECUTE_FUNC = {"H4", "j3[i]", 'EQ8(W57,"Callback"', "(LoadStr(R8,(AS5I"}
ENTRY_POINTS = {"main", "config"}


def drop_dead_functions(text):
    dynamic = {a for a in re.findall(r"ExecuteFunc\(([^)]*)\)", text) if not a.startswith('"')}
    if dynamic - DYNAMIC_EXECUTE_FUNC:
        raise SystemExit(f"unknown computed ExecuteFunc {sorted(dynamic - DYNAMIC_EXECUTE_FUNC)}; "
                         "check it before removing unreferenced functions")
    block = re.compile(r"^function (\w+) takes.*?^endfunction\n", re.S | re.M)
    while True:
        heads = re.sub(r"^function \w+ takes", "", text, flags=re.M)
        used = collections.Counter(re.findall(r"[A-Za-z_]\w*", heads))
        dead = {name for name in re.findall(r"^function (\w+) takes", text, re.M)
                if not used[name] and name not in ENTRY_POINTS}
        if not dead:
            return text
        text = block.sub(lambda m: "" if m.group(1) in dead else m.group(0), text)


# Warcraft III 1.26 does not compile a script in which a local shadows a global of another type and the global
# is used further down (r6/r7: `local boolean ok` vs PMV's global `unit ok`, assigned later in main). The whole
# script is then rejected: the lobby shows no player slots and Start returns to the lobby. The base map has a
# few such shadows that happen to be harmless, so the build only refuses new ones.
def shadowed_globals(text):
    block = re.search(r"^globals\n(.*?)^endglobals", text, re.S | re.M).group(1)
    global_names = set(re.findall(r"^(?:constant\s+)?\w+\s+(?:array\s+)?(\w+)", block, re.M))
    found = set()
    for m in re.finditer(r"^function (\w+) takes (.*?) returns \w+\n(.*?)^endfunction", text, re.S | re.M):
        names = re.findall(r"^local \w+ (?:array )?(\w+)", m.group(3), re.M)
        if m.group(2) != "nothing":
            names += [p.split()[1] for p in m.group(2).split(",")]
        found |= {(m.group(1), n) for n in names if n in global_names}
    return found


def pjass_errors(script):
    """pjass error messages without line numbers, or None when pjass is not available."""
    pjass = os.path.join(JASS_DIR, "pjass", "pjass")
    if not os.path.exists(pjass):
        return None
    tmp = os.path.join(OUT_DIR, ".check.j")
    open(tmp, "wb").write(script)
    out = subprocess.run([pjass, "+shadow", os.path.join(JASS_DIR, "common.j"), os.path.join(JASS_DIR, "Blizzard.j"), tmp],
                         capture_output=True, text=True).stdout
    os.remove(tmp)
    return sorted(re.sub(r"^.*?:\d+: ", "", l) for l in out.splitlines() if re.match(r".*\.j:\d+: ", l))


EXPERIMENT_NOTES = """| id | change |
|---|---|
| X1 | allies joining an attack do not stack stuns/disables on one target |
| X2 | a low-HP retreat is not overridden later in the same AI tick |
| X4 | nearby heroes are weighted by level and HP in the retreat threat count |
| X6 | timed last-hit/deny: learned damage per creep type, attack timed with lead time and incoming damage; v3 holds in range while waiting |
| X7 | below 35% mana, no harass spells unless the target can be killed |
| X8 | team plan: farm early; group to push from the base AI's grouping level (10-15) unless clearly weaker, or on a numbers or level/item advantage (or late game); spread again when it is gone |
| X9 | v3: defend the threatened building with just the heroes needed (nearest first, teleport), poke while gathering, all-in on high ground, concede a hopeless outer tower; no lone teleports into a stronger group |
| X11 | one team plan for ganks, jungling and Roshan (running trips are called off when the plan changes); Scourge Roshan uses its own score |
| X12 | team strength, top farmer and threat weights count net worth (gold + item cost), not only levels |
| X13 | team fight coordinator: one call per fight (commit on one focus target / disengage together) |
| X14 | gank planner: best target, nearest cheap gankers, needs a disable or big burst, counts unseen enemies, smoke, calls off failed ganks (no smoke purchases) |
| X15 | positions 1-5 from hero role + net worth; supports give farm to cores; `-core` / `-support` / `-flex` |
| X16 | while farming, AI leave a human ally's lane (and its last hits) to the human; pushes and fights unchanged |
| X17 | disable first on the focus / gank target; AoE ultimates held until they can catch 2+ heroes |
| X19 | no idle pacing: hold position instead of the base AI's random steps while laning |
| X20 | press an advantage: group push when an enemy hero is dead for 20+ s more, or on a 15% net worth lead |
| X21 | teleport instead of long walks (lane changes, defence, fountain to lane) |
| X22 | siege: in a group push no last hits; clear the wave fast, then hit the nearest building (towers with creep cover) |
| X23 | heal only when threatened: no trip home for low HP/mana while no enemy hero or tower can reach the hero (above 20% HP) |
| X24 | step out of an enemy tower's range as soon as it hits the hero (unless finishing a kill or the tower) |"""


def git(*args):
    return subprocess.run(["git", "-C", ROOT, *args], check=True, capture_output=True, text=True).stdout.strip()


def publish(paths, label, message):
    if not os.environ.get("GH_CONFIG_DIR"):
        sys.exit("refusing to publish: set GH_CONFIG_DIR to the personal gh profile (the default gh profile is not used here)")
    if git("status", "--porcelain"):
        sys.exit("refusing to publish: commit your changes first")
    sha = git("rev-parse", "HEAD")
    if not git("branch", "-r", "--contains", sha):
        sys.exit(f"refusing to publish: HEAD {sha[:7]} is not pushed")
    repo = re.search(r"github\.com[:/]([^/]+/[^/]+?)(?:\.git)?$", git("remote", "get-url", "origin")).group(1)
    tag = f"test/pmv-{label}"
    names = [os.path.basename(p) for p in paths]
    notes = "\n".join([
        f"PMV 1.42 AI test build **{label}** (commit `{sha[:7]}`). {message}".strip(), "",
        "| file | use |", "|---|---|",
        f"| `{names[0]}` | play normally; experiments on for both sides; type `-ailog` to record telemetry |",
        f"| `{names[1]}` | unattended A/B game: sit in a Sentinel slot, 4 computers per side, do not pick a hero |",
        f"| `{names[2]}` | same as autotest with every experiment off (baseline / fallback if the others misbehave) |",
        *([f"| `{names[3]}` | unattended match: new AI (Sentinel) vs original PMV AI (Scourge), both teams with the same heroes |"]
          if len(names) > 3 else []),
        "", "Telemetry: `<Warcraft III folder>\\DotA-AI\\telemetry.txt`. In game: `-aix` shows and toggles experiments.", "",
        EXPERIMENT_NOTES])
    subprocess.run(["gh", "release", "create", tag, *paths, "-R", repo, "--target", sha, "--prerelease",
                    "--title", f"PMV AI test {label}", "--notes", notes], check=True)
    print(f"https://github.com/{repo}/releases/tag/{tag}")


UPLOAD_BRANCH = "test-builds"


def upload(paths, label, message):
    """Replace origin/test-builds with a single commit holding just these maps and an index page."""
    repo = re.search(r"github\.com[:/]([^/]+/[^/]+?)(?:\.git)?$", git("remote", "get-url", "origin")).group(1)
    sha = git("rev-parse", "--short", "HEAD")
    entries, rows = [], []
    for path in paths:
        name = "pmv-" + os.path.basename(path).rsplit(" EN-", 1)[-1]
        blob = git("hash-object", "-w", path)
        entries.append(f"100644 blob {blob}\t{name}")
        rows.append(f"- [{name}](https://github.com/{repo}/raw/{UPLOAD_BRANCH}/{name})")
    index = "\n".join([f"# PMV AI test build {label}", "", f"Built from `{sha}`. {message}".strip(), "",
                        "Click a link to download:", "", *rows, "", EXPERIMENT_NOTES, ""])
    blob = subprocess.run(["git", "-C", ROOT, "hash-object", "-w", "--stdin"], input=index, capture_output=True,
                          text=True, check=True).stdout.strip()
    entries.append(f"100644 blob {blob}\tREADME.md")
    tree = subprocess.run(["git", "-C", ROOT, "mktree"], input="\n".join(entries) + "\n", capture_output=True,
                          text=True, check=True).stdout.strip()
    commit = git("commit-tree", tree, "-m", f"PMV AI test build {label} (from {sha})")
    git("push", "--force", "origin", f"{commit}:refs/heads/{UPLOAD_BRANCH}")
    print(f"https://github.com/{repo}/tree/{UPLOAD_BRANCH}")
    for row in rows:
        print(row)


def remap(readable):
    import jassmap
    names = jassmap.build_map(readable, BASE_SCRIPT_CACHE, JASS_DIR)
    names = {"functions": names["functions"], "globals": names["globals"]}
    for kind, extra in MANUAL_NAMES.items():
        names[kind].update(extra)
    builtins = jassmap.builtin_names(JASS_DIR)
    _, fa = jassmap.load(readable)
    _, fb = jassmap.load(BASE_SCRIPT_CACHE)
    known = set(names["functions"]) | set(names["globals"])
    names["locals"] = {f: jassmap.local_map(fa[f], fb[names["functions"][f]], builtins, known) for f in EDITED_FUNCTIONS}
    json.dump(names, open(NAMES, "w"), indent=0, sort_keys=True)
    print(f"wrote {NAMES}: {len(names['functions'])} functions, {len(names['globals'])} globals")


BASE_SCRIPT_CACHE = os.path.join(OUT_DIR, "base.j")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--base", default=os.environ.get("PMV_BASE", os.path.join(ROOT, "..", "maps-base", BASE_FILE)))
    p.add_argument("--label", default=datetime.datetime.now().strftime("t%m%d-%H%M"))
    p.add_argument("--remap", metavar="READABLE.j", help="regenerate pmv/names.json from a readable script")
    p.add_argument("--publish", action="store_true", help="publish the built maps as a GitHub prerelease")
    p.add_argument("--upload", action="store_true", help="push the built maps to the test-builds branch (git only)")
    p.add_argument("-m", "--message", default="", help="notes for --publish / --upload")
    p.add_argument("--lineup", default=";".join(",".join(l) for l in MATCH_LINEUPS),
                   help="match map lineups: ';' between lineups, ',' between unit ids, positions 1-5 (default: %(default)s)")
    a = p.parse_args()
    import hashlib
    base = open(a.base, "rb").read()
    if hashlib.sha256(base).hexdigest() != BASE_SHA256:
        sys.exit(f"{a.base} is not the expected PMV 1.42 EN map (sha256 mismatch)")
    os.makedirs(OUT_DIR, exist_ok=True)
    mpq = mpq_patch.Mpq(base)
    script = mpq.read(mpq.script_name())
    if a.remap:
        open(BASE_SCRIPT_CACHE, "wb").write(script)
        remap(a.remap)
        return
    names = json.load(open(NAMES))
    base_errors = pjass_errors(script)
    stem = os.path.splitext(os.path.basename(a.base))[0]
    built = []
    for suffix, variant in VARIANTS.items():
        label = a.label + suffix
        new_script = patch(script, names, f"pmv1.42-{label}", variant, [tuple(l.split(",")) for l in a.lineup.split(";")])
        errors = pjass_errors(new_script)
        if errors is not None and errors != base_errors:
            sys.exit(f"pjass: new errors compared with the base script:\n" + "\n".join(sorted(set(errors) - set(base_errors))))
        out = os.path.join(OUT_DIR, f"{stem}-{label}.w3x")
        patched = mpq_patch.replace_script(base, new_script)
        problems = mpq_patch.verify(base, patched)
        if problems:
            sys.exit("not written: " + "; ".join(problems))
        open(out, "wb").write(patched)
        built.append(out)
        print(f"built {out} ({len(patched):,} bytes; script {len(new_script):,} bytes, "
              f"{MAX_SCRIPT_BYTES - len(new_script):,} below the 4 MiB limit)"
              + ("" if errors is not None else "  [pjass not found: syntax not checked]"))
    if a.publish:
        publish(built, a.label, a.message)
    if a.upload:
        upload(built, a.label, a.message)


if __name__ == "__main__":
    main()

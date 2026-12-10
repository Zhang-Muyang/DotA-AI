constant boolean AutoTestEnabled=false
constant boolean AutoTestAllOff=false
constant boolean AutoTestMatch=false
integer AiMatchNewSide=-1
integer array AiMatchLineup
integer AiMatchSet=0
integer AiMatchSets=1
constant string AutoTestModeCommand="ap"
constant string AiTelFile="DotA-AI\\telemetry.txt"
constant string AiTelBuild="@@BUILD@@"
constant integer AiTelLineCap=6000
constant integer AiTelEventCap=2500
constant real AiTelSnapshotInterval=30.
constant real AiTelFlushInterval=60.
constant real AiTelMaxGameSeconds=3600.
constant integer AiExpMaxId=24
constant real AiHarassManaFloor=35.
boolean AiTelEnabled=false
boolean AiTelGameOver=false
integer AiTelLineCount=0
integer AiTelEventCount=0
real AiTelNextFlush=0.
trigger AiTelTimerTrigger=null
string array AiTelLine
boolean array AiExpEnabled
integer array AiExpHits
integer array AiTelThreadEnter
integer array AiTelThreadDone
integer array AiTelStateChanges
integer array AiTelLastState
real array AiTelRetreatTime
integer array AiTelStateTime
trigger AiTelDeathTrigger=null
constant real AiLhTickInterval=.1
constant real AiLhAttackPoint=.35
constant real AiLhProjectileSpeed=1000.
hashtable AiLhTable=null
trigger AiLhDamageTrigger=null
integer AiLhGeneration=0
real AiLhNextRefresh=0.
unit array AiLhTarget
real array AiLhPrevHp
real array AiLhDps
real array AiLhExpire
constant real AiX9Radius=1500.
group AiX9Group=CreateGroup()
integer array AiPlanMode
real array AiNetWorth
hashtable AiNwTable=null
integer array AiPlanReason
real array AiPlanSince
integer array AiPlanEnemyAvgLevel
integer AiPlanCounter=0
boolean AiPlanReady=false
unit array AiTower
integer array AiTowerCount
boolean array AiDefActive
real array AiDefSeen
real array AiDefX
real array AiDefY
real array AiDefEnemyPower
boolean array AiDefHeld
real array AiDefTpNext
integer array AiPos
real array AiPosScore
integer array AiPosOverride
integer array AiPosCarry
integer array AiPosChallenger
real array AiPosChallengeSince
boolean array AiPosAnnounced
boolean array AiPosEarlyLineup
integer array AiFightMode
real array AiFightSince
real array AiFightSeen
real array AiFightX
real array AiFightY
unit array AiFightFocus
boolean array AiFightIn
boolean array AiFightHeld
real array AiFightOrderAt
integer array AiFightDeaths
integer array AiFightEnemyDeaths
integer AiCombatCounter=0
real array AiGankNext
real array AiGankLaunchAt
integer AiGankFirst=-1
integer AiGankSecond=-1
real AiGankAttack=0.
real AiGankDefense=0.
integer array AiHumanLane
integer array AiHumanCand
real array AiHumanCandSince
real array AiHumanLaneSeen
integer array AiHumanShown
real array AiSeenX
real array AiSeenY
real array AiSeenT
boolean array AiGankActive
unit array AiGankTgt
integer array AiGankG1
integer array AiGankG2
real array AiGankEnd
boolean AiGankCtrl=false
real array AiCtrlNext
integer array AiUltId
integer array AiUltOrder
real array AiUltBlockStart
real array AiUltBlockLast
real array AiUltLogAt
real array AiSmokeNext
real array AiEarned
real array AiNwPrev
unit array AiDefTarget
integer array AiDefTier
boolean array AiDefResp
boolean array AiDefConcede
real array AiDefPokeAt
unit AiPokeCaster=null
unit AiPokeTarget=null
real array AiTpNext
real array AiTpBusyUntil
unit AiTpHero=null
unit AiTpDest=null
real array AiLhArmedAt
boolean array AiPressSafe
boolean array AiSiegeOn
unit array AiSiegeTarget
real array AiSiegeOrderAt
real array AiTowerHitAt
real array AiTowerAvoid
real array AiTowerLogAt
unit array AiTowerHitReg
trigger AiTowerTrig=null
boolean array AiDefEngaged
real array AiIdleX
real array AiIdleY
real array AiIdleT
real array AiIdleLogAt
real array AiHomeLogAt

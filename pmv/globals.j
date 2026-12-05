constant boolean AutoTestEnabled=false
constant boolean AutoTestAllOff=false
constant string AutoTestModeCommand="ap"
constant string AiTelFile="DotA-AI\\telemetry.txt"
constant string AiTelBuild="@@BUILD@@"
constant integer AiTelLineCap=6000
constant integer AiTelEventCap=1500
constant real AiTelSnapshotInterval=30.
constant real AiTelFlushInterval=60.
constant real AiTelMaxGameSeconds=3600.
constant integer AiExpMaxId=10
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
timer AiStackWatch=null
real AiStackLastSpawn=-100.
integer AiStackSpawnCount=0
unit array AiStackHero
integer array AiStackStage
integer array AiStackCamp
integer array AiStackBefore
real array AiStackStageEnd
real array AiStackDirX
real array AiStackDirY
real array AiStackCampX
real array AiStackCampY
boolean array AiStackAncient
integer array AiPlanMode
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

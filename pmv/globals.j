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
constant integer AiExpMaxId=7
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

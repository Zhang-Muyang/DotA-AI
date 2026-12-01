#!/usr/bin/env python3
"""Build the AI test maps on top of DotA v6.83d AI PMV 1.42 EN, a map known to run on Warcraft III 1.26.

Usage:
  python3 tools/pmv_build.py [--base MAP.w3x] [--label L]
      -> build/pmv/<base name>-<label>.w3x            experiments on for both sides, `-ailog` for telemetry
         build/pmv/<base name>-<label>-autotest.w3x   unattended A/B game (see README)
  python3 tools/pmv_build.py --remap READABLE.j     regenerate pmv/names.json (readable -> PMV names)

The base map is not in the repository; the default path is ../maps-base/<BASE_FILE> next to the repo
(override with --base or $PMV_BASE). Only the base map's war3map.j is replaced (tools/mpq_patch.py);
every other file stays byte-identical.

The edits below and pmv/*.j are written with the readable names of this repository's script. They are
translated to the PMV script's obfuscated names with pmv/names.json: global and function names map
directly; locals of each edited function were aligned token-by-token with the readable version.
"""
import argparse, datetime, json, os, re, subprocess, sys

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
                  "IsUnitOrderInterruptible": "is"},
    "globals": {"PlayerAssistCount": "IU", "WinningTeamId": "O44"},
}
EDITED_FUNCTIONS = ["HeroAiMainDecisionRoutine", "EnumRunHeroAiThread", "AiEngageTargetWithAllies",
                    "AiLastHitOrDenyLowHealthTarget", "AiHarassCastByHeroType", "OnUnitDeathHandler",
                    "HandleTeamOneVictory", "HandleTeamTwoVictory"]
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
    # X6: last-hit / deny HP threshold follows the hero's damage (x6 counts attack decisions on both sides)
    ("AiLastHitOrDenyLowHealthTarget", "local unit heroUnit=null\n", "local unit heroUnit=null\nlocal real lastHitHp=150.\n"),
    ("AiLastHitOrDenyLowHealthTarget", "set heroUnit=GetEnumUnit()\n",
     "set heroUnit=GetEnumUnit()\nif AiExpOn(6,playerId)then\nset lastHitHp=AiEstimateLastHitHp(heroUnit)\nendif\n"),
    ("AiLastHitOrDenyLowHealthTarget", "GetUnitState(enumUnit,UNIT_STATE_LIFE)<150.", "GetUnitState(enumUnit,UNIT_STATE_LIFE)<lastHitHp", 2),
    ("AiLastHitOrDenyLowHealthTarget", "set enumUnit=null\nif((lastHitTarget!=null)and(",
     "set enumUnit=null\nif lastHitTarget!=null or denyTarget!=null then\ncall AiExpHit(6,playerId)\nendif\nif((lastHitTarget!=null)and("),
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


def patch(script, names, build_label, autotest):
    tr = Translator(names)
    text = script.decode("latin-1").replace("\r", "\n")
    globals_block = open(os.path.join(PMV_DIR, "globals.j")).read().replace("@@BUILD@@", build_label)
    if autotest:
        globals_block = replace_once(globals_block, "constant boolean AutoTestEnabled=false", "constant boolean AutoTestEnabled=true")
    text = replace_once(text, "\nendglobals\n", "\n" + tr(globals_block) + "endglobals\n")
    text = text.replace("\nendglobals\n", "\nendglobals\n" + tr(open(os.path.join(PMV_DIR, "core.j")).read()), 1)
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
    return text.replace("\n", "\r").encode("latin-1")


def pjass_errors(script):
    """pjass error messages without line numbers, or None when pjass is not available."""
    pjass = os.path.join(JASS_DIR, "pjass", "pjass")
    if not os.path.exists(pjass):
        return None
    tmp = os.path.join(OUT_DIR, ".check.j")
    open(tmp, "wb").write(script)
    out = subprocess.run([pjass, os.path.join(JASS_DIR, "common.j"), os.path.join(JASS_DIR, "Blizzard.j"), tmp],
                         capture_output=True, text=True).stdout
    os.remove(tmp)
    return sorted(re.sub(r"^.*?:\d+: ", "", l) for l in out.splitlines() if re.match(r".*\.j:\d+: ", l))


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
    for autotest in (False, True):
        label = f"{a.label}-autotest" if autotest else a.label
        new_script = patch(script, names, f"pmv1.42-{label}", autotest)
        errors = pjass_errors(new_script)
        if errors is not None and errors != base_errors:
            sys.exit(f"pjass: new errors compared with the base script:\n" + "\n".join(sorted(set(errors) - set(base_errors))))
        out = os.path.join(OUT_DIR, f"{stem}-{label}.w3x")
        patched = mpq_patch.replace_script(base, new_script)
        problems = mpq_patch.verify(base, patched)
        if problems:
            sys.exit("not written: " + "; ".join(problems))
        open(out, "wb").write(patched)
        print(f"built {out} ({len(patched):,} bytes)" + ("" if errors is not None else "  [pjass not found: syntax not checked]"))


if __name__ == "__main__":
    main()

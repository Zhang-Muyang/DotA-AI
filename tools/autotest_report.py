#!/usr/bin/env python3
"""Collect and summarise the AI telemetry written by the map (autotest build, or `-ailog` in a normal game).

Usage:
  python3 tools/autotest_report.py collect --wc3 "<Warcraft III folder>"   # copy telemetry + LastReplay, then report
  python3 tools/autotest_report.py report [telemetry.txt] [--prev other.txt]
      (no file: the newest run under build/autotest/, compared with the run before it)
  python3 tools/autotest_report.py match [telemetry.txt ...]
      new AI vs original AI record over every collected `-match` game (or the given files)

The Warcraft III folder can also be given with the WC3_DIR environment variable.
Collected runs go to build/autotest/<YYYYmmdd-HHMMSS>/ (git-ignored): telemetry.txt, LastReplay.w3g, report.md.
"""
import argparse, datetime, math, os, re, shutil, sys
from collections import Counter, defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RUNS_DIR = os.path.join(ROOT, "build", "autotest")
TELEMETRY_REL = os.path.join("DotA-AI", "telemetry.txt")
REPLAY_REL = os.path.join("replay", "LastReplay.w3g")

TEAMS = {0: "Sentinel", 1: "Scourge"}
EXPERIMENTS = {1: "X1 no stacked disables", 2: "X2 keep low-HP retreat", 4: "X4 weighted threat count",
               6: "X6 timed last-hit", 7: "X7 harass mana floor", 8: "X8 team plan: farm or group",
               9: "X9 regroup before defending", 11: "X11 one team plan for all",
               12: "X12 strength counts net worth", 13: "X13 team fight: commit or disengage, focus",
               14: "X14 gank planner: control, smoke, call-off", 15: "X15 positions 1-5 (carry first)",
               16: "X16 leave a human's lane alone", 17: "X17 disable first, hold AoE ults",
               19: "X19 no idle pacing in lane",
               20: "X20 press an advantage: push", 21: "X21 teleport instead of long walks",
               22: "X22 siege: clear the wave, hit the building",
               23: "X23 heal only when threatened", 24: "X24 step out when a tower hits"}
PLAN_MODES = {0: "farm", 1: "group push", 2: "defend"}
PLAN_WHY = {1: "strength lead", 2: "numbers lead", 3: "late game", 4: "enemy dead", 5: "gold lead", 6: "grouping level", 7: "enemy push"}
AI_STATES = {0: "init", 1: "lane/push", 2: "to fountain", 3: "defend", 4: "hold defense", 9: "gank", 10: "jungle", 11: "roshan"}
STUCK_SNAPSHOTS = 4          # same spot for this many consecutive 30 s snapshots (= 90 s+)
STUCK_RADIUS = 150
STUCK_IGNORE_BEFORE = 180    # heroes legitimately wait for the first creep wave
FLAP_PER_SNAPSHOT = 10       # AI state changes within one 30 s window
RETREAT_DEATH_WINDOW = 5     # died within N s of the low-HP retreat branch firing
LINE_CAP = 6000              # AiTelLineCap in pmv/globals.j

_PRELOAD = re.compile(r'call Preload\( "(.*)" \)')


def team_of(pid):
    return 1 if pid >= 6 else 0


def parse(path):
    """Telemetry records as dicts: {'kind': 'S', 't': 30, 'p': 1, ..., 'n': 'Lion'}."""
    records = []
    with open(path, encoding="utf-8", errors="replace") as fh:
        lines = fh.readlines()
    for raw in lines:
        m = _PRELOAD.search(raw)
        line = m.group(1) if m else raw.strip()
        if not line or line.startswith(("function", "call Preload", "endfunction")):
            continue
        kind, _, rest = line.partition(" ")
        rec = {"kind": kind}
        name = None
        if " n=" in " " + rest:
            rest, _, name = (" " + rest).partition(" n=")
        for tok in rest.split():
            k, _, v = tok.partition("=")
            rec[k] = int(v) if re.fullmatch(r"-?\d+", v) else v
        if name is not None:
            rec["n"] = name
        records.append(rec)
    return records


def _exp_field(v):
    on, _, hits = str(v).partition(":")
    return on == "1", int(hits or 0)


class Run:
    def __init__(self, path):
        self.path = path
        self.records = parse(path)
        self.header = next((r for r in self.records if r["kind"] == "H"), {})
        self.end = next((r for r in self.records if r["kind"] == "END"), None)
        self.snaps = [r for r in self.records if r["kind"] == "S"]
        self.deaths = [r for r in self.records if r["kind"] == "D"]
        self.threads = [r for r in self.records if r["kind"] == "T"]
        self.exps = [r for r in self.records if r["kind"] == "X"]
        self.details = {r["p"]: r for r in self.records if r["kind"] == "Q"}      # last one per player
        self.buildings = [r for r in self.records if r["kind"] == "B"]
        self.plans = [r for r in self.records if r["kind"] == "M"]
        self.defenses = [r for r in self.records if r["kind"] == "R"]
        self.fights = [r for r in self.records if r["kind"] == "F"]
        self.ganks = [r for r in self.records if r["kind"] == "G"]
        self.gank_ends = [r for r in self.records if r["kind"] == "Z"]
        self.smokes = [r for r in self.records if r["kind"] == "K"]
        self.ult_holds = [r for r in self.records if r["kind"] == "U"]
        self.fallbacks = [r for r in self.records if r["kind"] == "V"]
        self.teleports = [r for r in self.records if r["kind"] == "P"]
        self.tower_escapes = [r for r in self.records if r["kind"] == "Y"]
        self.home_orders = [r for r in self.records if r["kind"] == "W"]
        self.idles = [r for r in self.records if r["kind"] == "I"]
        self.by_player = defaultdict(list)
        for s in self.snaps:
            self.by_player[s["p"]].append(s)
        self.duration = max((r.get("t", 0) for r in self.records), default=0)

    # ---- team stats
    def team_stats(self, at=None):
        """Per-team totals from each player's last snapshot at or before `at` seconds."""
        out = {0: defaultdict(float), 1: defaultdict(float)}
        for pid, snaps in self.by_player.items():
            upto = [s for s in snaps if at is None or s["t"] <= at]
            if not upto:
                continue
            s, team = upto[-1], out[team_of(pid)]
            for k in ("k", "d", "a", "cs", "dn", "nk", "nw", "ea"):
                team[k] += s.get(k, 0)
            team["lv"] += s.get("lv", 0)
            team["n"] += 1
        return out

    def exp_state(self):
        """{team: {exp_id: (on, hits)}} from the last X line of each team."""
        state = {}
        for x in self.exps:
            state[x["s"]] = {int(k[1:]): _exp_field(v) for k, v in x.items() if re.fullmatch(r"x\d+", k)}
        return state

    # ---- health checks
    def thread_aborts(self):
        """{player: aborted hero-AI ticks} (a tick that entered but never finished = op-limit/crash)."""
        out = {}
        for pid, snaps in self.by_player.items():
            last = snaps[-1]
            gap = last.get("te", 0) - last.get("td", 0)
            if gap > 0:
                out[pid] = gap
        return out

    def global_thread_aborts(self):
        if not self.threads:
            return {}
        out = {}
        for k, v in self.threads[-1].items():
            if "/" in str(v):
                entered, done = (int(x) for x in str(v).split("/"))
                allowed = 1 if k == "main5s" else 0     # main5s sleeps 0.4 s, so it may be mid-run
                if entered - done > allowed:
                    out[k] = entered - done
        return out

    def stuck(self):
        """[(player, name, t_from, t_to, x, y)] for computer heroes standing still while alive."""
        found = []
        for pid, snaps in self.by_player.items():
            run = []
            for s in snaps + [None]:
                if s is not None and s["t"] < STUCK_IGNORE_BEFORE:
                    continue
                still = (s is not None and s.get("c") == 1 and s.get("al") == 1 and run and
                         math.hypot(s["x"] - run[0]["x"], s["y"] - run[0]["y"]) <= STUCK_RADIUS)
                if still:
                    run.append(s)
                    continue
                if len(run) >= STUCK_SNAPSHOTS:
                    found.append((pid, run[0].get("n", "?"), run[0]["t"], run[-1]["t"], run[0]["x"], run[0]["y"]))
                run = [s] if s is not None and s.get("c") == 1 and s.get("al") == 1 else []
        return found

    def flapping(self):
        """[(player, name, t, changes in that 30 s window)]."""
        found = []
        for pid, snaps in self.by_player.items():
            for prev, cur in zip(snaps, snaps[1:]):
                delta = cur.get("sc", 0) - prev.get("sc", 0)
                if delta >= FLAP_PER_SNAPSHOT:
                    found.append((pid, cur.get("n", "?"), cur["t"], delta))
        return found

    def retreat_deaths(self):
        """{team: deaths within RETREAT_DEATH_WINDOW s of a low-HP retreat}."""
        out = {0: 0, 1: 0}
        for d in self.deaths:
            if 0 <= d.get("rt", -1) <= RETREAT_DEATH_WINDOW:
                out[team_of(d["v"])] += 1
        return out

    def ai_counts(self):
        """{team: number of computer players with a hero}."""
        out = {0: 0, 1: 0}
        for pid, snaps in self.by_player.items():
            if snaps[-1].get("c") == 1:
                out[team_of(pid)] += 1
        return out

    def state_share(self):
        """{team: {state: share of AI decision ticks}} from the last Q line of each computer player."""
        out = {0: Counter(), 1: Counter()}
        for pid, q in self.details.items():
            snaps = self.by_player.get(pid)
            if not snaps or snaps[-1].get("c") != 1:
                continue
            for part in str(q.get("sh", "")).split(","):
                if ":" in part:
                    state, ticks = part.split(":")
                    out[team_of(pid)][int(state)] += int(ticks)
        return {t: {k: v / sum(c.values()) for k, v in c.items()} if c else {} for t, c in out.items()}

    def human_heroes(self):
        """[(player, name, first t)] human slots that got a hero (the autotest host slot must stay hero-less)."""
        found = []
        for pid, snaps in self.by_player.items():
            first = next((s for s in snaps if s.get("c") == 0 and s.get("lv", 0) > 0), None)
            if first:
                found.append((pid, first.get("n", "?"), first["t"]))
        return found

    def match(self):
        """New-vs-original summary of a `-match` game, or None for other builds."""
        new = self.header.get("new")
        if self.header.get("ab") != "match" or new not in (0, 1):
            return None
        old = 1 - new
        winner = {1: 0, 2: 1}.get(self.end.get("w")) if self.end else None
        stats = self.team_stats()
        lost = {t: sum(1 for b in self.buildings if b.get("o") == (0 if t == 0 else 6)) for t in (0, 1)}
        heroes = {t: sorted(s[-1].get("n", "?") for p, s in self.by_player.items() if team_of(p) == t and s[-1].get("c") == 1)
                  for t in (0, 1)}
        result = "no result" if not self.end else "draw" if winner is None else "new" if winner == new else "old"
        return {"new_side": new, "result": result, "time": self.duration, "lineup": self.header.get("lu"),
                "kills": (int(stats[new]["k"]), int(stats[old]["k"])),
                "earned": (int(stats[new]["ea"]), int(stats[old]["ea"])),
                "last_hits": (int(stats[new]["cs"]), int(stats[old]["cs"])),
                "buildings_lost": (lost[new], lost[old]),
                "shutout": result == "new" and lost[new] == 0,
                "mirrored": heroes[0] == heroes[1] and bool(heroes[0]), "heroes": heroes}

    def problems(self):
        n = (len(self.thread_aborts()) + (len(self.human_heroes()) if self.header.get("at") == 1 else 0) + len(self.global_thread_aborts()) + len(self.stuck())
             + len(self.flapping()) + (0 if self.end else 1))
        return n


def _side_label(team, new_side):
    if new_side in (0, 1):
        return f"{TEAMS[team]} ({'new' if team == new_side else 'old'})"
    return TEAMS[team]


def _fmt(v):
    return f"{v:.1f}" if isinstance(v, float) and not v.is_integer() else f"{int(v)}"


def report(run, prev=None):
    h, new_side = run.header, run.header.get("new", -1)
    out = [f"# AI telemetry report: {os.path.basename(os.path.dirname(run.path)) or run.path}", ""]
    if run.end:
        result = {1: "Sentinel won", 2: "Scourge won", 0: "time limit reached"}.get(run.end.get("w"), "?")
    else:
        result = "**no END record**: the game crashed, was left early, or is still running"
    ab = h.get("ab")
    if ab == "match" and new_side in (0, 1):
        new_logic = (f"match: every experiment on for {TEAMS[new_side]}, original PMV AI for {TEAMS[1 - new_side]}, "
                     "both teams with the same heroes")
    elif ab is not None:
        new_logic = {"split": "each experiment on for one random side (see the experiments table)",
                     "off": "every experiment off (safe baseline build)", "both": "every experiment on for both sides"}.get(ab, ab)
    else:
        new_logic = TEAMS.get(new_side, "both teams (normal build)")
    out += [f"- build: `{h.get('v', '?')}`  autotest: {h.get('at', '?')}  mode: `{h.get('mode', '') or '-'}`",
            f"- new logic: {new_logic}",
            f"- game time: {run.duration // 60}:{run.duration % 60:02d}  result: {result}",
            f"- records: {len(run.records)}" + ("  **(line cap reached, log truncated)**" if len(run.records) >= LINE_CAP else ""),
            ""]

    ai = run.ai_counts()
    if h.get("at") == 1 and ai[0] != ai[1]:
        out += [f"**Uneven teams: {ai[0]} Sentinel AI vs {ai[1]} Scourge AI. The A/B comparison is unfair for this game.**", ""]
    m = run.match()
    if m:
        verdict = {"new": "**new AI won**" + (" without losing a building (shutout)" if m["shutout"] else ""),
                   "old": "**original AI won**", "draw": "draw (time limit)", "no result": "no result"}[m["result"]]
        out += ["## Match: new AI vs original AI", "",
                f"- result: {verdict}",
                f"- hero kills new : original = {m['kills'][0]} : {m['kills'][1]}",
                f"- buildings lost new : original = {m['buildings_lost'][0]} : {m['buildings_lost'][1]}",
                f"- gold earned new : original = {m['earned'][0]} : {m['earned'][1]}; "
                f"last hits {m['last_hits'][0]} : {m['last_hits'][1]}",
                f"- heroes" + (f" (lineup {m['lineup'] + 1})" if isinstance(m["lineup"], int) else "")
                + f": {', '.join(m['heroes'][new_side])}"
                + ("" if m["mirrored"] else f"  **(not mirrored: {TEAMS[1 - new_side]} had {', '.join(m['heroes'][1 - new_side])})**"),
                ""]
    out += ["## Teams", "", "| at | side | K | D | A | CS | deny | neutrals | avg lvl | net worth |", "|---|---|---|---|---|---|---|---|---|---|"]
    for label, at in (("10:00", 600), ("20:00", 1200), ("30:00", 1800), ("end", None)):
        if at is not None and run.duration < at:
            continue
        stats = run.team_stats(at)
        for team in (0, 1):
            s = stats[team]
            lv = s["lv"] / s["n"] if s["n"] else 0
            out.append(f"| {label} | {_side_label(team, new_side)} | {_fmt(s['k'])} | {_fmt(s['d'])} | {_fmt(s['a'])} | "
                       f"{_fmt(s['cs'])} | {_fmt(s['dn'])} | {_fmt(s['nk'])} | {lv:.1f} | {_fmt(s['nw']) if s['nw'] else '-'} |")
    out.append("")

    exp = run.exp_state()
    if exp:
        out += ["## Experiments (on / trigger count)", "", "| experiment | Sentinel | Scourge |", "|---|---|---|"]
        for eid, name in EXPERIMENTS.items():
            cells = []
            for team in (0, 1):
                on, hits = exp.get(team, {}).get(eid, (False, 0))
                cells.append(f"{'on' if on else 'off'} / {hits}")
            out.append(f"| {name} | {cells[0]} | {cells[1]} |")
        end = run.team_stats()
        x6 = [exp.get(t, {}).get(6, (False, 0))[1] for t in (0, 1)]
        if any(x6):
            eff = [f"{(end[t]['cs'] + end[t]['dn']) / x6[t]:.2f}" if x6[t] else "-" for t in (0, 1)]
            out.append(f"\nX6 counts last-hit/deny attack decisions on both sides. (CS+deny) per decision: "
                       f"Sentinel {eff[0]}, Scourge {eff[1]}.")
        never = [EXPERIMENTS[e] for e in EXPERIMENTS
                 if any(exp.get(t, {}).get(e, (False, 0))[0] for t in (0, 1))
                 and not any(exp.get(t, {}).get(e, (False, 0))[1] for t in (0, 1))]
        if never and run.duration >= 600:
            out.append(f"\n**Enabled but never triggered:** {', '.join(never)}")
        out.append("")

    share = run.state_share()
    if any(share.values()):
        states = sorted({k for t in share.values() for k in t})
        out += ["## AI state time (share of decision ticks, computer heroes)", "",
                "| side | " + " | ".join(AI_STATES.get(k, str(k)) for k in states) + " |",
                "|---|" + "---|" * len(states)]
        for team in (0, 1):
            out.append(f"| {TEAMS[team]} | " + " | ".join(f"{share[team].get(k, 0):.0%}" for k in states) + " |")
        out.append("")
    learned = [(pid, q.get("ld")) for pid, q in sorted(run.details.items()) if isinstance(q.get("ld"), int) and q.get("ld") > 0]
    if learned:
        names = {pid: snaps[-1].get("n", "?") for pid, snaps in run.by_player.items()}
        out += ["## Learned last-hit damage (X6)", "",
                ", ".join(f"p{pid} {names.get(pid, '?')} {d}" for pid, d in learned), ""]
    if run.plans or run.defenses:
        out += ["## Team plan (X8/X11) and regrouping (X9)", ""]
        for team in (0, 1):
            plans = sorted((p for p in run.plans if p.get("s") == team), key=lambda p: p["t"])
            spent, mode, since = Counter(), 0, 0
            for p in plans:
                spent[mode] += p["t"] - since
                mode, since = p.get("m", 0), p["t"]
            spent[mode] += max(run.duration - since, 0)
            starts = Counter((p.get("m", 0), PLAN_WHY.get(p.get("why"), "?")) for p in plans)
            parts = []
            for m in sorted(spent):
                why = ", ".join(f"{w} {n}" for (mm, w), n in sorted(starts.items()) if mm == m and m != 0)
                parts.append(f"{PLAN_MODES.get(m, m)} {spent[m] // 60}:{spent[m] % 60:02d}" + (f" ({why})" if why else ""))
            defs = [d for d in run.defenses if d.get("s") == team]
            out.append(f"- {TEAMS[team]}: " + ", ".join(parts)
                       + f"; enemy group pushes {sum(1 for d in defs if d.get('r') == 'start')}, defenders sent "
                       f"{sum(1 for d in defs if d.get('r') == 'hold')}, conceded {sum(1 for d in defs if d.get('r') == 'concede')}")
        out.append("")
    if run.fights:
        out += ["## Team fights (X13: commit = all in on one focus target, disengage = all retreat)", ""]
        for team in (0, 1):
            f = [r for r in run.fights if r.get("s") == team]
            ends = [r for r in f if r.get("r") == "end"]
            out.append(f"- {TEAMS[team]}: {sum(1 for r in f if r.get('r') == 'start')} fights, "
                       f"commit {sum(1 for r in f if r.get('r') == 1)}, disengage {sum(1 for r in f if r.get('r') == 2)}; "
                       f"deaths in fights: own {sum(r.get('od', 0) for r in ends)}, enemy {sum(r.get('ed', 0) for r in ends)}")
        out.append("")
    if run.ganks:
        out += ["## Ganks (X14: kill = target died within 40 s, lost = a ganker died within 40 s)", ""]
        for team in (0, 1):
            g = [r for r in run.ganks if r.get("s") == team]
            kills = lost = 0
            for r in g:
                window = [d for d in run.deaths if r["t"] <= d.get("t", -1) <= r["t"] + 40]
                kills += any(d.get("v") == r.get("tg") and team_of(d.get("k", -1)) == team for d in window)
                lost += any(d.get("v") in (r.get("g1"), r.get("g2")) for d in window)
            if g:
                off = Counter(r.get("r") for r in run.gank_ends if r.get("s") == team and r.get("r") != "end")
                smoke = Counter(r.get("r") for r in run.smokes if r.get("s") == team)
                out.append(f"- {TEAMS[team]}: {len(g)} ganks ({sum(1 for r in g if r.get('c') == 1)} with a disable), "
                           f"kill {kills}, lost a ganker {lost}, called off {sum(off.values())}"
                           + (f" ({', '.join(f'{k} {v}' for k, v in sorted(off.items()))})" if off else "")
                           + f"; smoke bought {smoke.get('buy', 0)}, used {smoke.get('use', 0)}")
        out.append("")
    if run.home_orders or run.idles or run.tower_escapes:
        out += ["## Wasted time (computer heroes; state = AI state, see the state table)", "",
                "- healthy heroes (70%+ HP, 40%+ mana) ordered to the fountain from 4000+ away (`W`, max one per hero per 20 s); "
                "idle 15 s+ in one spot at 70%+ HP, no enemy hero within 1200, not at the fountain (`I`); "
                "tower escapes (X24, `Y`):", ""]
        for team in (0, 1):
            w = Counter(AI_STATES.get(r.get("st"), str(r.get("st"))) for r in run.home_orders if r.get("s") == team)
            i = Counter(AI_STATES.get(r.get("st"), str(r.get("st"))) for r in run.idles if r.get("s") == team)
            y = sum(1 for r in run.tower_escapes if r.get("s") == team)
            out.append(f"- {TEAMS[team]}: home trips {sum(w.values())}"
                       + (f" ({', '.join(f'{k} {v}' for k, v in w.most_common())})" if w else "")
                       + f"; idle {sum(i.values())}" + (f" ({', '.join(f'{k} {v}' for k, v in i.most_common())})" if i else "")
                       + f"; tower escapes {y}")
        out.append("")
    if run.teleports:
        out += ["## Teleports (X21)", ""]
        for team in (0, 1):
            out.append(f"- {TEAMS[team]}: {sum(1 for r in run.teleports if r.get('s') == team)}")
        out.append("")
    if run.ult_holds or run.fallbacks:
        out += ["## Spells and safety (X17 AoE ultimates held for a better moment, X18 fall-backs from unseen enemies, r14 and older)", ""]
        for team in (0, 1):
            holds = sum(1 for r in run.ult_holds if team_of(r.get("p", 0)) == team)
            falls = sum(1 for r in run.fallbacks if r.get("s") == team)
            out.append(f"- {TEAMS[team]}: ults held {holds}x, fall-backs {falls}")
        out.append("")
    roles = {pid: snaps[-1] for pid, snaps in run.by_player.items() if snaps[-1].get("ps", 0) > 0}
    if roles:
        out += ["## Positions at the end (X15)", ""]
        for team in (0, 1):
            ranked = sorted((s.get("ps"), s.get("n", "?"), s.get("nw", 0)) for pid, s in roles.items() if team_of(pid) == team)
            if ranked:
                out.append(f"- {TEAMS[team]}: " + ", ".join(f"{ps} {n} ({nw})" for ps, n, nw in ranked))
        out.append("")
    if run.buildings:
        out += ["## Buildings and bosses", ""]
        for b in run.buildings:
            o = b.get("o", -1)
            side = "Sentinel" if o == 0 else "Scourge" if o == 6 else "neutral"
            out.append(f"- {b['t'] // 60}:{b['t'] % 60:02d} {side} {b.get('n', '?')} killed by p{b.get('k', '?')}")
        out.append("")
    out += ["## Health checks", ""]
    aborts, gaborts = run.thread_aborts(), run.global_thread_aborts()
    out.append(f"- hero AI ticks aborted (op limit / crash): "
               + (", ".join(f"p{p} x{n}" for p, n in sorted(aborts.items())) if aborts else "none"))
    out.append(f"- periodic AI threads aborted: " + (", ".join(f"{k} x{n}" for k, n in gaborts.items()) if gaborts else "none"))
    stuck = run.stuck()
    out.append(f"- heroes standing still ≥{(STUCK_SNAPSHOTS - 1) * 30}s while alive: " + ("none" if not stuck else ""))
    for pid, name, t0, t1, x, y in stuck:
        out.append(f"  - p{pid} {name}: {t0 // 60}:{t0 % 60:02d}–{t1 // 60}:{t1 % 60:02d} at ({x}, {y})  → check the replay")
    flap = run.flapping()
    out.append(f"- AI state flapping (≥{FLAP_PER_SNAPSHOT} changes / 30s): " + ("none" if not flap else ""))
    for pid, name, t, n in flap:
        out.append(f"  - p{pid} {name}: {n} changes before {t // 60}:{t % 60:02d}")
    if h.get("at") == 1:
        humans = run.human_heroes()
        out.append("- autotest host slot without a hero: " + ("yes" if not humans else
                   "**no**: " + ", ".join(f"p{p} {n} from {t // 60}:{t % 60:02d}" for p, n, t in humans)
                   + " (the A/B comparison is unfair for this game)"))
    rd = run.retreat_deaths()
    out.append(f"- deaths within {RETREAT_DEATH_WINDOW}s of a low-HP retreat: "
               f"{_side_label(0, new_side)} {rd[0]}, {_side_label(1, new_side)} {rd[1]}")
    out.append("")

    if prev:
        out += ["## Compared with previous run", "", f"previous: `{prev.path}`", "",
                "| metric | previous | this run |", "|---|---|---|"]
        rows = [("game time (s)", prev.duration, run.duration),
                ("hero AI ticks aborted", sum(prev.thread_aborts().values()), sum(run.thread_aborts().values())),
                ("stuck episodes", len(prev.stuck()), len(run.stuck())),
                ("flapping windows", len(prev.flapping()), len(run.flapping())),
                ("health problems", prev.problems(), run.problems())]
        for label, a, b in rows:
            out.append(f"| {label} | {a} | {b} |")
        out.append("")
    return "\n".join(out)


def match_record(paths):
    """Markdown table of every `-match` game among `paths` and the new AI's overall record."""
    rows, games = [], []
    for path in paths:
        m = Run(path).match()
        if m:
            games.append(m)
            lineup = m["lineup"] + 1 if isinstance(m["lineup"], int) else "-"
            rows.append(f"| {os.path.basename(os.path.dirname(path)) or path} | {lineup} | {m['result']} | "
                        f"{m['time'] // 60}:{m['time'] % 60:02d} | {m['kills'][0]} : {m['kills'][1]} | "
                        f"{m['buildings_lost'][0]} : {m['buildings_lost'][1]} | {'yes' if m['shutout'] else 'no'} |"
                        + ("" if m["mirrored"] else " heroes not mirrored |"))
    if not games:
        return "no `-match` games found"
    decided = [g for g in games if g["result"] in ("new", "old")]
    won = sum(1 for g in decided if g["result"] == "new")
    shutouts = sum(1 for g in games if g["shutout"])
    out = ["# New AI vs original AI", "",
           "| run | lineup | winner | time | kills new : old | buildings lost new : old | shutout |",
           "|---|---|---|---|---|---|---|", *rows, "",
           f"New AI record: {won}-{len(decided) - won} ({len(games) - len(decided)} without a result), "
           f"{shutouts} shutout{'s' if shutouts != 1 else ''} (won without losing a building)."]
    if decided and won == len(decided) and len(decided) == len(games):
        out.append(f"\nThe new AI won every game ({won}/{len(games)}).")
    return "\n".join(out)


def run_dirs():
    if not os.path.isdir(RUNS_DIR):
        return []
    return sorted(d for d in (os.path.join(RUNS_DIR, x) for x in os.listdir(RUNS_DIR))
                  if os.path.isfile(os.path.join(d, "telemetry.txt")))


def collect(wc3_dir):
    src = os.path.join(wc3_dir, TELEMETRY_REL)
    if not os.path.isfile(src):
        sys.exit(f"no telemetry at {src} (did the game run the autotest map, or `-ailog`?)")
    dest = os.path.join(RUNS_DIR, datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
    os.makedirs(dest)
    shutil.copy2(src, os.path.join(dest, "telemetry.txt"))
    replay = os.path.join(wc3_dir, REPLAY_REL)
    if os.path.isfile(replay):
        shutil.copy2(replay, os.path.join(dest, "LastReplay.w3g"))
    return dest


def write_report(run_dir_or_file, prev_file=None):
    path = run_dir_or_file if os.path.isfile(run_dir_or_file) else os.path.join(run_dir_or_file, "telemetry.txt")
    run = Run(path)
    prev = Run(prev_file) if prev_file else None
    text = report(run, prev)
    if os.path.dirname(path).startswith(RUNS_DIR):
        open(os.path.join(os.path.dirname(path), "report.md"), "w", encoding="utf-8").write(text + "\n")
    print(text)
    return run


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("collect", help="copy telemetry (+replay) from the Warcraft III folder, then report")
    c.add_argument("--wc3", default=os.environ.get("WC3_DIR"), help="Warcraft III folder (default: $WC3_DIR)")
    r = sub.add_parser("report", help="summarise a telemetry file")
    r.add_argument("file", nargs="?", help="telemetry.txt (default: newest collected run)")
    r.add_argument("--prev", help="telemetry.txt to compare with (default: the run before the newest)")
    mt = sub.add_parser("match", help="new AI vs original AI record over all collected -match games")
    mt.add_argument("files", nargs="*", help="telemetry.txt files (default: every collected run)")
    a = p.parse_args()

    runs = run_dirs()
    if a.cmd == "match":
        print(match_record(a.files or [os.path.join(r, "telemetry.txt") for r in runs]))
    elif a.cmd == "collect":
        if not a.wc3:
            sys.exit("pass --wc3 <Warcraft III folder> or set WC3_DIR")
        dest = collect(a.wc3)
        prev = os.path.join(runs[-1], "telemetry.txt") if runs else None
        run = write_report(dest, prev)
        print(f"\nsaved to {dest}")
        if run.match():
            print("\n" + match_record([os.path.join(r, "telemetry.txt") for r in run_dirs()]))
    else:
        if a.file:
            write_report(a.file, a.prev)
        elif runs:
            write_report(runs[-1], a.prev or (os.path.join(runs[-2], "telemetry.txt") if len(runs) > 1 else None))
        else:
            sys.exit(f"no collected runs under {RUNS_DIR}; use `collect` first or pass a file")


if __name__ == "__main__":
    main()

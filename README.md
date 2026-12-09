# DotA v6.83d AI

An enhanced, English AI edition of **Defense of the Ancients (DotA) v6.83d Allstars** for *Warcraft III: The Frozen Throne*. Play the 6.83d patch against computer-controlled opponents on **Easy**, **Normal**, or **Insane** difficulty — solo, co-op, or any mix of human and AI players across both teams.

The map is kept as a **fully version-controlled source tree** (`src/`) and packed into a playable `.w3x` with a small, self-contained build script — no proprietary editor required.

---

## Highlights

**AI opponents**
- Computer players for every lane and role, at three difficulty tiers (Easy / Normal / Insane), scaling last-hitting, ganking, item builds, rune control, and skill usage.
- AI players are shown with their proper lore hero names.

**Balance-neutral fixes** (gameplay numbers unchanged from 6.83d)
- **Item interactions corrected** — Maelstrom / Mjollnir and Diffusal Blade now stack correctly with other attack-modifier effects instead of overriding them; the effects are re-delivered so they layer with orbs, lifesteal, and each other.
- **Skill fixes** — corrected the Spin Web aura so it no longer buffs unintended allies, and restored Liquid Fire's autocast toggle.
- **Stability** — engine-crash and long-match hardening for smoother, longer games.

**Text & interface**
- Full **English** localization of menus, messages, and hero / skill / item text.
- Tooltip and hover-text corrections across abilities and items.

**Presentation**
- Original 6.83d loading screen and a sharper map preview.
- Model, portrait, and icon fixes — including Roshan / Siege Golem, the Monkey King, the Skeleton King portrait crown, the Broodmother web model, and the Crimson Guard icon.

---

## Requirements

- **Warcraft III: The Frozen Throne**, patch **1.26a** recommended (works on the 1.2x line).
- To build the map from source: **Python 3.8+** on Linux x86-64 or macOS arm64 (StormLib builds for both are bundled in `tools/`; set `STORMLIB_PATH` to use another build).

---

## Building from source

```bash
python3 build.py            # builds build/"DotA v6.83d AI <version>.w3x" (build/ is git-ignored)
python3 build.py --verify   # builds twice and checks integrity (faithful/complete/deterministic/named)
python3 build.py --autotest # builds build/"DotA v6.83d AI <version>-autotest.w3x" (4v4 computer test map, see below)
python3 build.py src OUT.w3x   # build a source tree to a specific output path
DOTA_AI_BUILD_LABEL=t1 python3 build.py   # test build named "DotA v6.83d AI <version>-t1"
```

The build is deterministic and self-contained: it archives everything in `src/` (ordered by `src/_filelist.txt`) into a fresh map archive and applies the map header from `src/_hm3w.bin`.

### Publishing test builds

```bash
python3 tools/publish_test.py -m "what changed / what to test"   # verify, build, publish
python3 tools/publish_test.py --dry-run                          # build only, print the gh commands
python3 tools/publish_test.py --prune 10                         # also keep only the newest 10 test releases
```

Both the normal map and its autotest variant are attached to the release. Each test build gets a label (default `t<MMDD>-<HHMM>`) appended to the version, so its lobby name and file name differ from other builds. It is published as a GitHub **prerelease** tagged `test/v<version>-<label>` at the current HEAD, which must be committed and pushed. Requires the GitHub CLI (`gh`) with push access to the repository.

---

## Installing & playing

1. Build the map (above), or grab a prebuilt `.w3x` from the releases.
2. Copy `DotA v6.83d AI <version>.w3x` into your Warcraft III `Maps\` folder (e.g. `Maps\Download\`).
3. Host a **Custom Game**, select the map, add computer players to either team, and start.
4. Pick a game mode at the start (e.g. `-ap`, `-ar`, `-rd`, …) exactly as in standard DotA.

---

## AI testing

> **Known issue:** the map built from `src/` does not start on Warcraft III 1.26 (Start returns to the lobby, for every build tested so far): its `war3map.j` is 6.4 MB, which may be the reason (unconfirmed). AI work currently happens on top of a map that does run: see *PMV test maps* below. The rest of this section describes the shared tooling (telemetry, report, `-aix`) and the `src/` autotest build.

### PMV test maps (current)

`tools/pmv_build.py` applies the AI experiments and telemetry to **DotA v6.83dAI PMV 1.42 EN** (`pmv/` holds the code and the name mapping). Only the base map's `war3map.j` is replaced (`tools/mpq_patch.py`); every other file stays byte-identical, so if the base map runs, the result runs too.

```bash
# base map (not in the repo): ../maps-base/DotA v6.83dAI PMV 1.42 EN.w3x, or --base / $PMV_BASE
python3 tools/pmv_build.py --label r3
#  -> build/pmv/DotA v6.83dAI PMV 1.42 EN-r3.w3x            experiments on for both sides; type -ailog for telemetry
#  -> build/pmv/DotA v6.83dAI PMV 1.42 EN-r3-autotest.w3x   unattended A/B game, each experiment on one random side
#  -> build/pmv/DotA v6.83dAI PMV 1.42 EN-r3-safe.w3x       like autotest with every experiment off (baseline / fallback)

# publish the three maps as a GitHub prerelease (commit and push first; needs the personal gh profile)
GH_CONFIG_DIR=~/.config/gh-personal python3 tools/pmv_build.py --label r3 --publish -m "what to test"
```

Publishing refuses to run without an explicit `GH_CONFIG_DIR`, so the default gh profile is never used.

Without gh: `python3 tools/pmv_build.py --label r3 --upload -m "what to test"` force-pushes a single commit with just the three maps (named `pmv-<label>*.w3x`) and a download page to the `test-builds` branch, using git only. Download them from `https://github.com/<owner>/<repo>/tree/test-builds`.

The PMV script is obfuscated. The changes are written with this repository's readable names (`pmv/core.j`, `pmv/globals.j`, and the edit list in `tools/pmv_build.py`) and translated with `pmv/names.json`. `tools/pmv_build.py --remap <readable war3map.j>` regenerates that file with `tools/jassmap.py`. The build fails if pjass reports any error the base script does not already have.

**Shadowed globals.** Warcraft III 1.26 rejects the whole script when a local shadows a global of another type and that global is used further down. The lobby then shows no player slots and Start returns to the lobby. This is why r6 and r7 failed: a new `local boolean ok` shadowed PMV's global `unit ok`, which `main` assigns later. The bisect maps found it (only the maps containing that function failed). The build refuses any local or parameter that shadows a global when the base script has no such shadow (Python check plus `pjass +shadow`).

**Script size.** A 4 MiB (4,194,304-byte) script limit was suspected at first and is unconfirmed. The build keeps the script small as a precaution. The base script is 4,164,351 bytes; the build makes room before it checks the size:
- it drops the debug-log calls (their text only shows in `-dbgmode`);
- it drops functions nothing references (by name, `function X`, or `ExecuteFunc("X")`). The build stops if it finds a computed `ExecuteFunc` name it has not been checked against;
- it gives every identifier the patch adds a short unused name.

A build whose script is within 4 KB of the limit fails. The build prints the remaining budget.

To run the autotest map: **Single Player → Custom Game**, pick the `-autotest` map, sit in a **Sentinel** slot, set the other 4 Sentinel slots and 4 Scourge slots to **Computer** (leave one Scourge slot open, so it is 4 vs 4), and start. Do not pick a hero. The mode (`-ap`) is applied automatically and you get full map vision. The report warns if the teams are uneven or if your slot got a hero.

### Autotest map: let the computers play a game on their own

`python3 build.py --autotest` builds a variant of the map from the same source, differing in only two files (`war3map.w3i` and `war3map.j`):

- **4 computers vs 4 computers**: slot 1 (Sentinel, blue) is the only human slot and is where you sit, without a hero and with full map vision; the last Scourge slot is removed; all other slots are fixed computers;
- the script runs in autotest mode: the `-ap` mode is applied automatically, AI telemetry is on, and the AI experiments below are enabled for **one random side only** (the other side runs the old logic), so each game is an A/B comparison.

To run it: **Single Player → Custom Game**, pick the `-autotest` map, and start. Then leave it alone: do not pick a hero (the report warns if the host slot gets one). No chat commands are needed.

Warcraft III 1.26 refuses maps over 8 MB (single-player just returns to the lobby when Start is pressed), so `build.py` fails a build that exceeds 8 MiB. The map is packed with one MPQ sector per file, as the original DotA AI maps are, which keeps it around 7.5 MB.

### Telemetry

The map writes a small log (well under 1 MB per game) to `<Warcraft III folder>\DotA-AI\telemetry.txt`, rewritten every minute so a crashed game still leaves its last minute:

- every 30 s, one line per hero: level, K/D/A, last hits/denies, gold, AI state, HP/mana %, position, AI state changes, and AI tick counters;
- trigger counts per experiment and side, and enter/finish counters for the periodic AI threads (a tick that enters but never finishes was aborted by the op limit or a crash);
- hero deaths (with time since the low-HP retreat branch last fired), `-aix` changes, and the result;
- PMV maps also record each hero's time per AI state and items, and the deaths of towers, barracks, the Ancients and bosses.

Logging stops at 60 minutes game time. After a game, collect and summarise it on the machine that sees the Warcraft III folder:

```bash
python3 tools/autotest_report.py collect --wc3 "/path/to/Warcraft III"   # or set WC3_DIR
python3 tools/autotest_report.py report                                  # re-print the newest run (vs the one before)
```

`collect` copies `telemetry.txt` and `replay/LastReplay.w3g` to `build/autotest/<timestamp>/` and writes `report.md` next to them. The report flags aborted AI ticks, heroes standing still for 90 s or more, AI state flapping, experiments that never triggered, and a missing result. Use the game time it gives to jump to that point in the replay.

### Chat commands (first human player, observers, or the red/green slots)

| command | effect |
|---|---|
| `-aix` | show each experiment's state and trigger count for both sides |
| `-aix <1\|2\|4\|6\|7\|8\|9\|11\|all> <on\|off> [s\|c]` | switch an experiment on or off, for both sides or only Sentinel (`s`) or Scourge (`c`) |
| `-ailog` | start telemetry in a normal game, or save it immediately if it is already running |

### Current AI experiments

All experiments are on for both sides in the normal map.

| id | change |
|---|---|
| X1 | When allies join an attack on one target, only one of them uses a stun/disable, and nobody does while the target is already stunned. The others attack. |
| X2 | A low-HP retreat is no longer overridden by later decisions in the same AI tick (consumables are still used). |
| X4 | In the retreat threat count, nearby heroes are weighted by level and HP (0.5–2) instead of counting one each (PMV maps only). |
| X8 | Team plan (PMV maps), re-evaluated every 3 s per side. Heroes farm their lanes by default. The team groups on its push lane when it has 2+ more heroes alive, a 20% level-power lead with no fewer heroes alive, or (after 35:00) roughly even power (level-power = (level + 3) × the base AI's item/EHP factor, capped at 3); the top farmer joins a level-lead push only if it is at least the enemy's average level. A push window lasts at least 40 s unless the advantage is lost; afterwards at most 2 heroes stay on the push lane and the rest spread to the emptier side lanes. While regrouping (X9) the team does not start a push. The plan is one of: farm, group push, defend (X9), regroup, carry space (the last two need X11). |
| X9 | Regrouping (PMV maps): when 3+ visible enemy heroes are together near our towers or base, our AI heroes do not go in one by one. They gather at our next tower behind the push (or the base), teleporting there if far away, and attack together once the gathered heroes have 85% of the enemy group's level-power, or as soon as the enemy reaches that tower; heroes already in the fight, low on HP, or at the base fight normally. Also: no teleport into a lane whose nearby enemies outweigh our heroes there, and visible enemies up to 1400 away count in the retreat decision when 3+ outnumber us. |
| X11 | One team plan for all team-level decisions (PMV maps). The base AI's gank organiser, jungling and Roshan run independently of the X8 plan; with X11 they obey it: ganks only while farming; jungling only while farming, by a top farmer who is not joining a push, or by the carry in carry-space mode; Roshan only during a group push (and the Scourge now decides Roshan on its own score; the base map used the Sentinel's). Two plan modes are added. **Regroup**: after 8:00, when 2+ more enemy heroes are alive (until we have at least as many alive, at least 10 s), or for 15 s when the pushing group meets a visible enemy group with 20% more level-power within 1600 (no new push for 45 s): AI heroes hold at the nearest own tower that is not further out than they are (they farm the waves that reach it). **Carry space**: 10:00–40:00, when the enemy's average level is 1.5+ higher (until under 0.75, at least 30 s) and our top farmer is level ≤ 18: the top farmer farms freely, the other AI heroes hold at our towers. Holding stops for a hero that is low on HP/mana, near the base, within 1000 of a visible enemy hero (it fights or retreats on its own), or regrouping under X9. Allied human players see each plan change in chat. |
| X6 | Timed last-hit/deny (PMV maps): each AI hero learns its real damage per creep type (after armor; crits and spells filtered out). Creeps within reach become candidates, and a 0.1 s timer attacks when the creep's predicted HP at impact (attack point + walk + projectile time, minus the damage it is currently taking) drops to the hero's damage. Off = the original fixed 150 HP rule. The trigger count is the number of last-hit/deny attacks on both sides. |
| X7 | Below 35% mana, heroes stop casting harass spells unless the target can be killed. |

---

## Versioning

The single source of truth for the release version is the top-level **`VERSION`** file. The in-game name, loading title, and map-selection header are all generated from it at build time. To cut a new release, edit `VERSION` and rebuild — nothing else.

---

## Repository layout

| path | contents |
|------|----------|
| `src/` | the complete map as an extracted source tree (every file version-controlled). |
| `src/_filelist.txt` | archive file order used when packing. |
| `src/_hm3w.bin` | the 512-byte map (lobby) header. |
| `build.py` | packs `src/` into a playable `.w3x`. |
| `tools/` | build helpers: `w3x.py` (MPQ read/write), `release.py` (version/name), `publish_test.py` (test prereleases), `autotest.py` (autotest map variant), `autotest_report.py` (telemetry reports), bundled StormLib (`libstorm.so` Linux x86-64, `libstorm.dylib` macOS arm64, MIT-licensed [StormLib](https://github.com/ladislav-zezula/StormLib) `d60b7e6`). |
| `tools/tga2blp.py` | converts images to the game's BLP1 JPEG format, used for the loading screen (needs Pillow: `python3 -m venv .venv && .venv/bin/pip install pillow`). |
| `tests/` | unit tests for the tools (`python3 -m unittest discover -s tests`). |
| `build/` | build output and collected autotest runs (git-ignored). |
| `VERSION` | the release version string. |

---

## Credits & disclaimer

Defense of the Ancients, its heroes, items, and map design are the work of **IceFrog** and the **DotA Allstars** team; the AI foundation derives from the community DotA AI map line. This is a non-commercial, fan-made edition provided for offline play against computer opponents. Warcraft III is a trademark of Blizzard Entertainment. All original assets and trademarks belong to their respective owners.

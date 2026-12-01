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
- hero deaths (with time since the low-HP retreat branch last fired), `-aix` changes, and the result.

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
| `-aix <1\|2\|6\|7\|all> <on\|off> [s\|c]` | switch an experiment on or off, for both sides or only Sentinel (`s`) or Scourge (`c`) |
| `-ailog` | start telemetry in a normal game, or save it immediately if it is already running |

### Current AI experiments

All experiments are on for both sides in the normal map.

| id | change |
|---|---|
| X1 | When allies join an attack on one target, only one of them uses a stun/disable, and nobody does while the target is already stunned. The others attack. |
| X2 | A low-HP retreat is no longer overridden by later decisions in the same AI tick (consumables are still used). |
| X6 | The last-hit/deny HP threshold follows the hero's estimated attack damage instead of a fixed 150 HP. The trigger count is the number of last-hit/deny attack decisions on both sides. |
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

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
#  -> build/pmv/DotA v6.83dAI PMV 1.42 EN-r3-match.w3x      unattended match: new AI vs original PMV AI, same heroes on both teams
#     (--lineup 'H001,H004,U00K,Hjai,Orkn;E005,...' changes the lineups: unit ids, positions 1-5)

# publish the maps as a GitHub prerelease (commit and push first; needs the personal gh profile)
GH_CONFIG_DIR=~/.config/gh-personal python3 tools/pmv_build.py --label r3 --publish -m "what to test"
```

Publishing refuses to run without an explicit `GH_CONFIG_DIR`, so the default gh profile is never used.

Without gh: `python3 tools/pmv_build.py --label r3 --upload -m "what to test"` force-pushes a single commit with just the built maps (named `pmv-<label>*.w3x`) and a download page to the `test-builds` branch, using git only. Download them from `https://github.com/<owner>/<repo>/tree/test-builds`.

The PMV script is obfuscated. The changes are written with this repository's readable names (`pmv/core.j`, `pmv/globals.j`, and the edit list in `tools/pmv_build.py`) and translated with `pmv/names.json`. `tools/pmv_build.py --remap <readable war3map.j>` regenerates that file with `tools/jassmap.py`. The build fails if pjass reports any error the base script does not already have.

**Shadowed globals.** Warcraft III 1.26 rejects the whole script when a local shadows a global of another type and that global is used further down. The lobby then shows no player slots and Start returns to the lobby. This is why r6 and r7 failed: a new `local boolean ok` shadowed PMV's global `unit ok`, which `main` assigns later. The bisect maps found it (only the maps containing that function failed). The build refuses any local or parameter that shadows a global when the base script has no such shadow (Python check plus `pjass +shadow`).

**Script size.** A 4 MiB (4,194,304-byte) script limit was suspected at first and is unconfirmed. The build keeps the script small as a precaution. The base script is 4,164,351 bytes; the build makes room before it checks the size:
- it drops the debug-log calls (their text only shows in `-dbgmode`);
- it drops functions nothing references (by name, `function X`, or `ExecuteFunc("X")`). The build stops if it finds a computed `ExecuteFunc` name it has not been checked against;
- it gives every identifier the patch adds a short unused name.

A build whose script is within 4 KB of the limit fails. The build prints the remaining budget.

To run the autotest map: **Single Player → Custom Game**, pick the `-autotest` map, sit in a **Sentinel** slot, set the other 4 Sentinel slots and 4 Scourge slots to **Computer** (leave one Scourge slot open, so it is 4 vs 4), and start. Do not pick a hero. The mode (`-ap`) is applied automatically and you get full map vision. The report warns if the teams are uneven or if your slot got a hero.

**Match map (new AI vs original AI).** The `-match` map is set up and run exactly like the autotest map. The Sentinel (your side, so you can watch its decisions) always gets the new AI: every experiment on. The Scourge runs the original PMV AI (every experiment off). Chat confirms the sides after 5 s and the telemetry records them. Both teams get the same heroes: each game picks one of five lineups at random (shown in chat), and the k-th computer of each side gets lineup hero k; a 4 vs 4 game uses the first four. The lineups (positions 1-5) are: 1 Sven, Lina, Sand King, Crystal Maiden, Shadow Shaman; 2 Luna, Dragon Knight, Earthshaker, Vengeful Spirit, Witch Doctor; 3 Skeleton King, Mirana, Tidehunter, Jakiro, Bane; 4 Phantom Lancer, Storm Spirit, Axe, Ogre Magi, Centaur Warchief; 5 Drow Ranger, Doom, Pudge, Windrunner, Necrolyte. `--lineup` replaces them (`;` between lineups, `,` between unit ids). This uses the same duplicate-hero creation as the map's own `-mm` mode. After each game, run `collect`: the report gets a *Match* section with the winner, hero kills, buildings lost, gold earned and last hits on each side. It also prints the new AI's record over every collected match game. A shutout is a win without losing a building. `python3 tools/autotest_report.py match` prints that record again at any time.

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
- wasted time (all computer heroes): healthy heroes ordered to the fountain from far away (`W`, with AI state and order), heroes idle 15 s+ in one spot with nothing near (`I`), and X24 tower escapes (`Y`). The report counts them per side and AI state, so the original AI is the baseline.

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
| `-aix <1\|2\|4\|6\|7\|8\|9\|11-17\|19-24\|all> <on\|off> [s\|c]` | switch an experiment on or off, for both sides or only Sentinel (`s`) or Scourge (`c`) |
| `-ailog` | start telemetry in a normal game, or save it immediately if it is already running |
| `-core` / `-support` / `-flex` | (any human player, PMV maps) tell the AI teammates that you play core (they give you farm), support, or let them decide from your hero and net worth (X15); `-support` also lets AI share your lane (X16) |
| `-nw` | (any human player, PMV maps) gold each hero has earned so far (approximate: the sum of its net worth gains, so gold spent on consumables in the same second is not counted) and its current net worth (gold + items), with team totals |

### Current AI experiments

All experiments are on for both sides in the normal map.

| id | change |
|---|---|
| X1 | When allies join an attack on one target, only one of them uses a stun/disable, and nobody does while the target is already stunned. The others attack. |
| X2 | A low-HP retreat is no longer overridden by later decisions in the same AI tick (consumables are still used). |
| X4 | In the retreat threat count, nearby heroes are weighted by level and HP (0.5–2) instead of counting one each (PMV maps only). |
| X8 | Team plan (PMV maps), re-evaluated every 3 s per side. Heroes farm their lanes by default. The team groups on its push lane when it has 2+ more heroes alive, a 20% level-power lead with no fewer heroes alive, or (after 35:00) roughly even power (level-power = (level + 3) × the base AI's item/EHP factor, capped at 3; with X12, (level + 3) × (1 + net worth / 8000)); the top farmer joins a level-lead push only if it is at least the enemy's average level. A push window lasts at least 40 s unless the advantage is lost; afterwards at most 2 heroes stay on the push lane and the rest spread to the emptier side lanes. While regrouping (X9) the team does not start a push. The plan is one of: farm, group push, defend (X9). **v3:** the original AI sends every hero to one push lane from hero level 10-15 (a random level per game) and keeps pushing. X8 used to block that unless clearly ahead, so our heroes farmed three lanes while their group took towers. Now the team also groups (reason "grouping level") once its average level reaches that same level, with at least 2 heroes alive, no fewer than the enemy, and 85%+ of the enemy's strength. Below that it farms. A push started at the grouping level is kept like the original's (until we have 2+ fewer heroes alive or under 60% of the enemy's strength). Heroes switch lanes directly (the base map's `DirectHeroToLaneNearUnit`). Before, the base lane-push routine walked them back to their retreat waypoint first, which right after a fountain visit is the fountain. The plan does not switch between farm and push more often than every 30 s (except to defend, or when we are 2+ heroes down). |
| X9 | Defending pushes (PMV maps, v3), every 1 s. A push is 3+ visible enemy heroes within 1900 of one of our living towers (from 7:00; before that only within 1100 of a tier-1 tower), or 2+ within 2600 of a tier-3/4 tower or 4500 of our base (high ground, barracks). Only as many AI heroes as are needed respond: the ones that can get there first (walk time, or about 12 s when they can teleport) until their strength plus the tower (15) matches the enemy group; for high ground everyone responds. The others keep farming. Responders gather at the threatened building (the next tower back if it is below 30% HP) and teleport when far (X21). While waiting they poke with a harass spell when above 50% mana. They fight once the gathered strength plus the tower reaches 90% of the enemy's, or 60% once the enemy is at the building, or immediately on high ground. If an outer tower cannot be held (all our available strength plus the tower is below 60% of the enemy's), nobody is sent and the team plan is not switched to defending, so the team can take a tower elsewhere. Also: no teleport into a lane whose nearby enemies outweigh our heroes there, and visible enemies up to 1400 away count in the retreat decision when 3+ outnumber us. (v2 pulled every AI hero to a tower behind the push and waited there, giving up the tower.) **r16:** once the defenders go in they stay in for that defence (no walking back and forth between the rally point and the fight). The rally point is never the fountain unless the enemy is within 2500 of it; with no tower, the nearest own building (barracks) is used. The original's own base defence, which runs when enemy creeps approach our base once a tier-2 tower is down, is limited for X9 sides. It used to pull every eligible AI hero to a waypoint by the base to idle, sent any of them below 70% HP or 50% mana to the fountain, and reset their retreat point to the fountain. Now only the one flagged hero nearest our base goes; a defender goes home only when the (X23-aware) low HP/mana check says so; and the retreat point is left alone. |
| X11 | One team plan for all team-level decisions (PMV maps). The base AI's gank organiser, jungling and Roshan run independently of the X8 plan; with X11 they obey it: ganks only while farming; jungling only while farming or by a top farmer who is not joining a push; Roshan only during a group push (and the Scourge now decides Roshan on its own score; the base map used the Sentinel's). Jungling or Roshan trips already under way are called off when the plan no longer allows them. Allied human players see each plan change in chat. |
| X12 | Strength counts net worth (PMV maps): every second each hero's net worth (gold + total cost of the items in its 6 slots, from the map's own item cost table) is tracked. Team strength for the X8 push decision and the X9 engage check becomes (level + 3) × (1 + net worth / 8000), the top farmer is the richest hero instead of the one with most last hits, and the X4/X9 threat weight of a nearby hero uses the same strength ratio instead of the level ratio. The trigger count is the number of X8 checks where the strength lead decision differs from the level-only one. Net worth is also logged (`nw=` per hero, team totals in plan changes) and shown in the report. |
| X13 | Team fight coordinator (PMV maps), every 0.5 s per side. A fight is the visible enemy hero with the most heroes within 1500 that has one of ours within 1200 (3+ heroes in total). Both sides' strength there is summed (X12 strength × (0.25 + 0.75 × HP%), plus 15 for a tower within 900). At 1.25× or more the team commits: every AI hero in the fight attacks one focus target (highest value / effective HP, ×1.5 if disabled, enemy position 1 ×1.5 with X15, never a target the base AI refuses to attack; switched only for a 30% better target), its local threat balance is raised so it does not back off on its own (low-HP retreat still applies), and AI heroes within 2600 join. At 0.75× or less the team disengages: every healthy AI hero in the fight drops its target, cancels a gank / jungle / Roshan trip, and walks to its retreat point together (held from re-engaging until it is 1500 away from the fight or the call changes); a hero about to finish its target stays, low-HP heroes retreat as before. Decisions hold for at least 2.5 s. Before 8:00, fights with fewer than 4 heroes only commit for our own gank and only disengage once one of ours is under 60% HP, so laning is unaffected. **r16:** a call sticks: committed stays committed down to 0.95×, disengaged stays down up to 1.1×, at least 4 s per call; the focus target changes only for a 60% better one. |
| X14 | Gank planner (PMV maps), every 2 s per side while the team plan allows ganks; replaces the base organiser's choices (its walk / wait / smoke / engage execution is kept). From 1:30: target = the visible enemy hero with the best value (strength × missing HP, ×1.3 alone, enemy position 1/2 ×1.4/1.2) that has at most one ally within 1300 and is not under its tower (unless below 35% HP). Gankers = up to 2 healthy AI heroes (level 2+, HP > 60%, mana > 30%, in lane) that can walk there within 22 s, cheapest first (position 1 costs ×3, positions 2–3 ×1.4 with X15). Each candidate target is checked for gankers and strength, and the most valuable feasible one is chosen. It goes only if gankers plus our heroes already near the target are 2+ and have 1.6× the strength of the target and its nearby ally. 25–35 s between ganks. Allied human players see each gank in chat. **v2 (same switch):** a gank also needs a disable among the gankers or our heroes near the target (any hero type the base AI's disable caster handles, 61 types, with 75+ mana) unless the strength ratio is 2.4× or the target is below 40% HP; enemies out of sight that could reach the target (last seen within 1200 + 300/s, up to 30 s ago) count as defenders at 60%. A ganker carrying Smoke of Deceit uses it when the walk is over 2200 and no enemy hero is within 1100; supports (positions 4–5) buy one at the fountain from 5:00 (100 gold, if they keep 150 spare, every 150 s). The gank is called off (gankers back to their lanes) when the target reaches its tower above 35% HP before a ganker is close, or the defence grows past attack / 1.3 (gankers still on their way count; only visible enemies plus remembered unseen ones count as defenders); after 40 s it ends and the gankers go back to their lanes. **Smoke purchases removed** (the AI did not use smoke well); a smoke a hero already carries can still be used. |
| X15 | Positions 1–5 (PMV maps), every 3 s per side. Score = carry potential × w + net worth / team's highest × (1 − w), w going from 1 at 0:00 to 0.3 at 20:00; carry potential from the map's own hero role table (hard carry 1.0, agility core 0.8, strength 0.45, int nuker 0.4, support 0.15). Position 1 changes only when another hero scores 20% higher for 60 s; `-core` / `-support` add or subtract 2. Used for: the X8/X11 top farmer, supports (positions 4–5) not taking last hits when a position 1–2 ally is within 900 (before 30:00, needs X6) and not jungling before 25:00, X13 focus and X14 gank choices, and a lineup without a carry (no hero above 0.45) pushing at a 1.0× strength lead after 15:00 instead of 1.2×. Allied humans see the roles at 2:00 and when position 1 changes. |
| X16 | Leave a human's lane alone (PMV maps), every 1 s. A human ally's lane is the lane whose waypoints are within 1400 of the hero for 8 s, outside our base; it stays reserved until the hero has been away from it for 90 s (dead time does not count) (or types `-support`). While the team plan is farm: AI heroes laning there (or on the way) are moved to the other lane with fewer heroes (mid counts as one more, so it stays solo when possible), the base AI's lane choice never picks it, and AI heroes do not take last hits on creeps the human can reach (needs X6; denies still happen). Ganks, fights, defending and group pushes are not affected. The human sees which lane is left to them. |
| X17 | Spell timing (PMV maps). Disable first: in a committed fight (X13) and when a ganker reaches the target, one AI hero with a disable within 800 of the focus target is told to use it (the base AI's own disable caster) unless the target is already disabled; at most one every 2.5 s per side. AoE ultimates: an AI hero's ultimate is the first skill it learns at hero level 6–10 (dropped again if it reaches skill level 2 before hero level 11); its order is learned from its first cast at a point or with no target, and from then on that order is cancelled when it is issued (before any cast handler, mana or cooldown) unless it reaches 2+ visible enemy heroes within 550 (with an ally within 1200 of the spot, or 3+ heroes, or only 2 enemies around), or at most one enemy hero is within 1500, or the caster is below 35% HP, or it has been held for 6 s. Unit-target ultimates and each hero's first ultimate cast are never held; no-target self-buff ultimates can be delayed by up to 6 s. One AI disabler is tried after another until one casts; heroes disengaging (X13) are skipped. |
| X6 | Timed last-hit/deny (PMV maps): each AI hero learns its real damage per creep type (after armor; crits and spells filtered out). Creeps within reach become candidates, and a 0.1 s timer attacks when the creep's predicted HP at impact (attack point + walk + projectile time, minus the damage it is currently taking) drops to the hero's damage. Off = the original fixed 150 HP rule. The trigger count is the number of last-hit/deny attacks on both sides. **v3:** while a creep is a candidate, the hero waits on hold position near the creep (it only walks up when more than 350 beyond its attack range, so it does not dance as the creeps move) (hold position would auto-attack the creep early) and keeps that decision tick, instead of the base laning code walking it up and down the lane. If the creep is not losing HP after 2.5 s, or after 6 s in any case, the hero simply attacks it as the original AI does. |
| X19 | No idle pacing (PMV maps). Before level 7, the base laning code made a hero that is attacking a creep step 50–90 in a random direction every decision tick. With X19 it holds its position instead and waits 2 s before advancing up the lane again. The trigger count is the number of steps replaced. |
| X20 | Press an advantage (PMV maps), checked with the X8 plan every 3 s from 10:00. The team group-pushes (X8) when an enemy hero has 20+ s left on the map's own respawn timer and we have 2+ heroes alive and at least one more than the enemy. From 12:00 it also pushes on a net worth lead of 15% and at least 1500 gold, with no fewer heroes alive. Defending (X9) still takes priority. |
| X21 | Teleport instead of long walks (PMV maps). When an AI hero is sent to another lane (X8 group push or spread) or to a defence (X9), or leaves the fountain healed for its lane (from 4:00), it teleports to our living tower nearest the destination. This happens if that saves 4000+ walking distance, at most once per 15 s, and not into a lane where the enemy outweighs us (X9 check). The base AI's own teleport supplies the scroll. Each teleport is logged (`P`). |
| X22 | Siege (PMV maps), every 1 s. Only in a real group push: during a team push (X8/X20) or with every enemy hero dead, from 15:00 or hero level 11, with 2+ allied heroes within 1200 and no visible enemy hero within 1600. Early game and lone heroes last-hit normally. It takes no last hits or denies. It clears the wave fast by attack-moving onto the nearest enemy creep within 900, unless that creep is under an enemy tower without 2+ of our creeps there and the hero is not tanky (level 11+, 60%+ HP). It attacks the nearest attackable enemy building within 1000 once the creeps around it are gone or the building is closer: barracks and other non-attacking buildings at once, towers with creep cover or when tanky. Heroes already sieging are not pulled to the group lane. **r16:** no dives without creep cover (the "tanky" exception is gone): a hero needs 40% and 300 HP to hit a tower, and towers need 2+ of our creeps near them, or below 15% HP while the hero has 70%+. |
| X23 | Heal only when threatened (PMV maps), every 0.5 s. The base AI sends a hero home when it is below 35% HP (and 300 + 25 × level HP) or below 8% mana, even when no enemy can reach it (e.g. Sven with lifesteal pushing while every enemy is dead). With X23 that check is skipped while the hero is above 20% and 200 HP and nothing threatens it: no visible enemy hero within 1600, no enemy out of sight that could have reached it (last seen within 1500 + 300/s, up to 15 s ago), no enemy tower within 800, and not in a team fight. The trigger count is the number of times a hero kept going instead of heading home. |
| X24 | Tower dives (PMV maps). When an enemy tower damages an AI hero, it decides whether the dive is worth it. It stays only if its target can be killed before the tower kills it. The target is the X13 focus, the gank target for a ganker, or its own hero target. The kill is likely if the target's HP is at most our burst there: each healthy ally within 900 adds 2.5 attacks (learned X6 damage) + 35 × level. It survives if it has 3.5 s of tower damage in HP (120/s tier 1, 170/s higher) and 30%+ HP. This is re-checked on every tower hit. Otherwise it walks out of range: to a point 1000 from the tower, between straight away and toward our base, never through the tower. For 5 s the base AI (4 s), timed last hits, X13 focus orders, X9 and X22 leave it alone, so it does not bounce in and out. Each escape or accepted dive (`d=1`) is logged (`Y`). |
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

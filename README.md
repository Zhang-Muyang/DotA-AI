# PMV AI test build r16

Built from `9d5e00c`. r16: no healthy fountain trips (direct lane switch, base defence limited), defenders commit, X24 dive only for a likely kill, decisions stick, X22 only in group pushes, wasted-time telemetry. Match: new AI = Sentinel, 5 random lineups.

Click a link to download:

- [pmv-r16.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r16.w3x)
- [pmv-r16-autotest.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r16-autotest.w3x)
- [pmv-r16-safe.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r16-safe.w3x)
- [pmv-r16-match.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r16-match.w3x)

| id | change |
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
| X24 | step out of an enemy tower's range as soon as it hits the hero (unless finishing a kill or the tower) |

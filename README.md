# PMV AI test build r8

Built from `c8fc31f`. r8: fixes r6/r7 not loading (a local 'ok' shadowed PMV's global unit 'ok'). Same AI as r6/r7: X8 v2 team plan, X9 v2 regroup, X10 camp stacking, X6 v2 timed last-hit. pmv-r3.w3x is the previous known-good map.

Click a link to download:

- [pmv-r8.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r8.w3x)
- [pmv-r8-autotest.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r8-autotest.w3x)
- [pmv-r8-safe.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r8-safe.w3x)
- [pmv-r3.w3x](https://github.com/Zhang-Muyang/DotA-AI/raw/test-builds/pmv-r3.w3x)

| id | change |
|---|---|
| X1 | allies joining an attack do not stack stuns/disables on one target |
| X2 | a low-HP retreat is not overridden later in the same AI tick |
| X4 | nearby heroes are weighted by level and HP in the retreat threat count |
| X6 | timed last-hit/deny: learned damage per creep type, attack timed with lead time and incoming damage |
| X7 | below 35% mana, no harass spells unless the target can be killed |
| X8 | team plan: farm in lanes by default; group to push when the team has a numbers or level advantage (or late game), spread again when it is gone |
| X9 | a grouped enemy push (3+ heroes) near our towers: gather at the next tower back, engage together once gathered or at the tower; no lone teleports into a stronger group |
| X10 | a support (not the top farmer) stacks the nearest own-jungle camp: hits it at :52-:53, walks out so the camp respawns at :00 |

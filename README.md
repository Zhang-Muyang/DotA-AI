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

Each test build gets a label (default `t<MMDD>-<HHMM>`) appended to the version, so its lobby name and file name differ from other builds. It is published as a GitHub **prerelease** tagged `test/v<version>-<label>` at the current HEAD, which must be committed and pushed. Requires the GitHub CLI (`gh`) with push access to the repository.

---

## Installing & playing

1. Build the map (above), or grab a prebuilt `.w3x` from the releases.
2. Copy `DotA v6.83d AI <version>.w3x` into your Warcraft III `Maps\` folder (e.g. `Maps\Download\`).
3. Host a **Custom Game**, select the map, add computer players to either team, and start.
4. Pick a game mode at the start (e.g. `-ap`, `-ar`, `-rd`, …) exactly as in standard DotA.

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
| `tools/` | build helpers: `w3x.py` (MPQ read/write), `release.py` (version/name), `publish_test.py` (test prereleases), bundled StormLib (`libstorm.so` Linux x86-64, `libstorm.dylib` macOS arm64, MIT-licensed [StormLib](https://github.com/ladislav-zezula/StormLib) `d60b7e6`). |
| `build/` | build output (git-ignored). |
| `VERSION` | the release version string. |

---

## Credits & disclaimer

Defense of the Ancients, its heroes, items, and map design are the work of **IceFrog** and the **DotA Allstars** team; the AI foundation derives from the community DotA AI map line. This is a non-commercial, fan-made edition provided for offline play against computer opponents. Warcraft III is a trademark of Blizzard Entertainment. All original assets and trademarks belong to their respective owners.

# pfExtend (Patched for WoW 1.12 / Turtle WoW)

English | [简体中文](README-zhCN.md)

> Extension addon for [pfQuest](https://github.com/shagu/pfQuest) providing monster loot display, interactive quest chain visualization, quest reward tooltips, and a quest detail viewer for **Vanilla WoW 1.12** and **Turtle WoW**.

## Client Mods Used

| Mod | Purpose in this addon | Required? |
|---|---|---|
| **Nampower** | Exact NPC entry ID lookup via `GetUnitGUID` (enables dungeon/raid boss loot and duplicate-name accuracy), instant item quality/name/icon resolution via `GetItemStatsField` & `GetItemIconTexture`, and exact quest log ID resolution via `GetQuestLogQuestIds` | Optional |
| **SuperWoW** | Exact NPC entry ID lookup via `UnitExists` GUID return and exact quest log ID resolution via `GetQuestIDForLogIndex` | Optional |
| **ClassicAPI** | Non-blocking background item cache warm-up via `C_Item.RequestLoadItemDataByID` with automatic UI refresh on `ITEM_DATA_LOAD_RESULT` / `GET_ITEM_INFO_RECEIVED`, and `UnitGUID` fallback | Optional |

All client mods are automatically feature-detected at `PLAYER_LOGIN`. The addon remains strictly Lua 5.0 compatible and runs cleanly with stock fallbacks when no DLL mods are installed.

## Dependencies

- **[pfQuest](https://github.com/shagu/pfQuest)** — Required database provider
- **[pfQuest-turtle](https://github.com/shagu/pfQuest-turtle)** / **[pfQuest-octo](https://github.com/paokkerkir/pfQuest-octo)** — Optional Turtle WoW database pack
- **[pfUI](https://github.com/shagu/pfUI)** — Optional UI framework (built-in fallback styling included)

## Features

### ShowLoots — Monster Loot Display
![ShowLoots Browser](img/Snipaste_2026-02-10_17-51-52.jpg)
- **Tooltip Loot Preview**: Hover over any NPC to preview its loot table directly in `GameTooltip` with drop-rate color gradients and quality filtering.
- **Dungeon & Raid Boss Support**: Uses exact NPC entry IDs (via Nampower/SuperWoW/ClassicAPI GUIDs) with a no-coords/instance fallback so dungeon and raid bosses display their full loot tables.
- **Detailed Loot Browser (`Ctrl+Alt` or `/pfex loot`)**:
  - Item icons, quality-colored clickable hyperlinks, exact drop percentages, and favorites pinning.
  - Built-in **Search box** (by name or item ID) and **Quick Quality Filter** buttons (`All`, `2+`, `3+`, `4+`).
  - Sort by **Chance**, **ID**, or **Quality** (ascending/descending).
  - Source tooltips & map pinning for **NPCs**, **Objects**, **Vendors**, and **Reference Loot (`R`)** tables.
  - Draggable and closes with `Esc`.

### QuestHelper — Quest Chain Browser, Chain Viewer & Detail Window
![QuestHelper Browser](img/Snipaste_2026-02-10_17-50-45.jpg)
- **Interactive World Map Panel (`QH` button)**: Expandable tree of zone quests with status tags (`Active`, `Available`, `Prereq`, `High-Level`, `Finished`, `Race`, `Class`, `Skill`, `Event`, `Hidden`).
- **Quick Toolbar**: Built-in **Search box**, **Hide Done** toggle, **Available Only** filter, and **Expand All (`+`) / Collapse All (`-`)** buttons.
- **Map Integration**: Click to pin quest givers/turn-ins on the World Map; `Ctrl+Click` to jump to missing prerequisites in other zones — without resetting `pfQuest`'s active tracker or route.
- **Full Quest Log Chain Viewer**: Quests in the quest log that belong to a chain display a chain button showing the **complete chain** (both prerequisites and follow-ups) with your current step highlighted as `(Current)`.
- **Quest Rewards in Tooltips**: Displays XP, max-level money, guaranteed rewards, and choice rewards across 5,890+ quests.
- **Quest Detail Window**: Right-click any quest in the browser or chain viewer to view difficulty-colored title, objectives, live quest log progress, description, and reward item icons (with `Shift+Click` chat hyperlinks).

## What Was Added / Improved

- **Added:**
  - `compat/mods.lua`: Centralized `PLAYER_LOGIN` feature detection for `ClassicAPI`, `Nampower`, and `SuperWoW`, exact NPC entry ID extraction from GUIDs, Nampower item metadata/icon fast-path, ClassicAPI `ITEM_DATA_LOAD_RESULT` auto-refresh, and exact Quest Log ID resolution.
  - Search box, Quick Quality Filters (`All` / `2+` / `3+` / `4+`), and item icons in `ShowLoots` Browser.
  - Search box, `Hide Done`, `Available Only`, and `Expand All / Collapse All` buttons in `QuestHelper` Browser.
  - Full upstream + downstream chain display with `(Current)` highlight in Quest Log `ChainViewer`.
  - Expanded `/pfex` commands: `/pfex loot` (inspect target/mouseover loot), `/pfex status`, `/pfex update`, and `/pfex trace`.
  - Live config synchronization (`OnConfigChanged`) and `Esc` closing (`UISpecialFrames`) for `pfExtendConfig` and `showLootsBrowser`.
- **Improved:**
  - Idle-detached `Ctrl+Alt` watcher in `ShowLoots` (0% CPU when not hovering an NPC with loot).
  - Composite DB version key tracking `pfExtend`, `pfQuest`, `pfQuest-turtle`, and `pfQuest-octo` so pack updates automatically rebuild cached indexes.
  - Cross-faction safe `WRONGFACTION` detection in `QuestFilter` (only flags when all starters mismatch player faction).
  - Pooled fallback `C_Timer` frames in `compat/client.lua` to prevent frame leaks when `ClassicAPI` is absent.
- **Fixed:**
  - Replaced non-vanilla `wipe()` calls with pure Lua 5.0 `pfExtendMods.Wipe()` across `QuestHelper`.
  - Fixed nil crashes on `ZoneQuestData[zone]`, `FindPreUndo()` (`~= {}` always-true comparison), units missing `coords` in `ModifyTooltip`, missing `pfDB.items.loc[id]` / `pfDB.units.loc[id]` / `ITEM_QUALITY_COLORS[q]`, and unknown `refloot` types in `ReadCoords`.
  - Fixed `ReadSetting()` returning the template table instead of its `select` default on first access.
  - Fixed `PFEXQuestHelper.UpdateNodes()` wiping `pfQuest`'s active tracker and route arrow.
  - Fixed `ShowLoots` stamping `"No loots"` onto player/pet tooltips, scrambling tooltip loot order (`pairs` -> `ipairs`), flickering `GameTooltip` during item cache refresh, overlapping sort buttons with the scroll frame, and hiding pure-refloot (`R`) source icons/tooltips.
  - Fixed `PFEXQuestHelper.UpdateDatabase()` retaining stale entries across rebuilds and assigning undefined global `db`.
  - Fixed `WORLD_MAP_UPDATE` ignoring continent switches to the same zone index.
  - Fixed `detailviewer.lua` `Shift+Click` inserting raw `item:id:0:0:0` text and losing Vanilla `GetDifficultyColor` title coloring.
  - Fixed `compat/client.lua` overwriting `StaticPopupDialogs["MEMORY_EXHAUSTED"]` with hardcoded Chinese text and clobbering `pfQuest`'s `ChatFrame.AddMessage` hook.
  - Fixed `compat/pfUI.lua` `CreateBackdrop` mutating shared alpha `ba`, global `class`/`xmax`/`ItemQuality`/`ShowTooltip`/`EnableTooltips` leaks, and `AddNode` `sindex` dropping `item`.

## Usage

| Command | Description |
|---|---|
| `/pfex` | Open pfExtend configuration window |
| `/pfex loot` | Open ShowLoots Browser for your current NPC target (or mouseover) |
| `/pfex status` | Show detected client mods and indexed database counts |
| `/pfex update` | Rebuild ShowLoots and QuestHelper databases from `pfQuest` |
| `/pfex trace` | Toggle debug trace output in chat |

## Credits & License

- **Original Author**: Cliencer
- **Base Framework**: pfQuest & pfUI by Shagu
- **Other Contributors**: roby-brok
- **License**: Same as original addon (see [LICENSE](LICENSE))

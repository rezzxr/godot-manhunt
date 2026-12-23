# File Manifest

Counts are for this revision. Generated files are marked `(generated)` — regenerate them with the
tools; do not hand-edit.

## Project root

| File | Purpose |
| --- | --- |
| `project.godot` | Main scene, 18 autoloads, 22 input actions, bus layout, renderer, layer names |
| `AGENTS.md` | Authoring rules (no CSG, procedural props, triplanar, tabs, typed GDScript) |
| `README.md` | Player/developer entry point |
| `gdlintrc` | gdtoolkit lint/format configuration |
| `.gitignore` | Excludes Godot import cache, exports, venvs |
| `CHANGELOG.md` | Revision notes |
| `FILE_MANIFEST.md` | This file |
| `ASSET_MANIFEST.md` | Generated-asset provenance and counts |
| `docs/GDD.md` | Game design document |
| `docs/LEVELS.md` | Per-level table |

## Scenes (21)

| Path | Purpose |
| --- | --- |
| `scenes/menus/main_menu.tscn` | Main menu (project main scene) |
| `scenes/menus/chapter_select.tscn` | Chapter replay/select screen |
| `scenes/menus/credits.tscn` | Credits and provenance screen |
| `scenes/ui/game_hud.tscn` | HUD autoload scene |
| `scenes/characters/lenny.tscn` | Player: rig, camera, condition, stealth, combat, animator |
| `scenes/npc/guard.tscn` | Patrolling guard |
| `scenes/npc/story_npc.tscn` | Dialogue actor with talk zone |
| `scenes/hospital/ch01_yard.tscn`, `ch01_intake.tscn`, `ch01_escape.tscn` | Chapter 1 levels |
| `scenes/mercer_city/ch02_industrial.tscn`, `ch02_dispatch.tscn`, `ch05_quarantine.tscn` | Chapter 2/5 levels |
| `scenes/ost_arcues/ch03_arcues.tscn`, `ch04_vijuda.tscn`, `ch06_trial_ward.tscn`, `ch07_rizor.tscn`, `ch08_mercer.tscn` | Chapters 3–8 levels |
| `scenes/endings/ending_lenny.tscn`, `ending_pitty.tscn`, `ending_mercer.tscn` | Three endings |

## Scripts (92 files, ~21,400 lines)

| Directory | Files | Responsibility |
| --- | --- | --- |
| `scripts/core/` | 7 | EventBus, GameState, SettingsManager, SceneRouter, ChapterDirector, InputActions |
| `scripts/player/` | 5 | Controller, camera, condition, stealth, combat, interactor |
| `scripts/ai/` | 5 | Guard, perception, patrol, state machine, story NPC |
| `scripts/world/` | 9 | Level builder/base/blueprint, props, materials, lighting, weather, environment |
| `scripts/interaction/` | 14 | Doors, pickups, switches, exits, triggers, hide spots, breakers, terminals |
| `scripts/ui/` | 8 | Theme, HUD, dialogue box, reader, inventory, settings, save slots, pause |
| `scripts/audio/` | 4 | Procedural synth, director, music, ambience |
| `scripts/pitty/` | 1 | Personality tracks, commentary selection, effects |
| `scripts/documents/` | 1 | Document database and evidence scoring |
| `scripts/dialogue/` | 2 | Dialogue database + runner |
| `scripts/inventory/` | 2 | Item database + inventory system |
| `scripts/story/` | 2 | Level registry, objective tracker |
| `scripts/save/` | 1 | Save version 3, autosave + 5 slots |
| `scripts/endings/` | 2 | Ending scoring + shared ending scene |
| `scripts/stealth/` | 2 | Threat director, visibility evaluator |
| `scripts/characters/` | 2 | Profile table, procedural humanoid rig |
| `scripts/animation/` | 1 | Locomotion/action animator |
| `scripts/menus/` | 3 | Main menu, chapter select, credits |
| `scripts/navigation/` | 1 | Navigation mesh baking |
| `scripts/optimization/` | 2 | Adaptive performance governor |
| `scripts/lighting/` | 2 | Light flicker |
| `scripts/utilities/` | 4 | JSON IO, logging, maths |
| `scripts/environment/` | 2 | Environment profile + controller |
| `scripts/hospital/`, `mercer_city/`, `ost_arcues/` | 11 | Level scripts (thin subclasses of `BlueprintLevel`) |

## Data (40 JSON files)

| Path | Contents |
| --- | --- |
| `data/documents/*.json` + `index.json` | 33 documents (id, chapter, type, location, evidence weight, body, flags) |
| `data/dialogue/dialogues.json` | 13 dialogue trees, 104 nodes, 17 choices |
| `data/dialogue/pitty_lines.json` | 51 Pitty lines across 46 context tags |
| `data/items/items.json` | 18 items |
| `data/story/chapters.json` | 8 chapters, dates, summaries, level lists |
| `data/story/endings.json` | 3 endings with epilogue paragraphs |
| `data/chapters/level_blueprints.json` | 11 maps + all runtime wiring (generated) |

## Resources

| Path | Purpose |
| --- | --- |
| `resources/audio/default_bus_layout.tres` | Master / Music / Ambience / SFX / Voice buses |
| `resources/shaders/vhs_atmosphere.gdshader` | Grain, scanlines, chromatic aberration, vignette |
| `assets/icons/icon.svg` | Project icon |

Runtime settings are written to `user://settings.cfg` by `SettingsManager`; there is no
`resources/settings/` table in this build.

## Tools and tests

| Path | Purpose |
| --- | --- |
| `tools/project_validator/validate_project.py` | Full static validation (project, resources, data, maps, API, parse) |
| `tools/self_check.py` | Hygiene + validator entry point |
| `tools/scene_generator/build_level_blueprints.py` | 11 level builders and validation |
| `tools/asset_generator/build_story_data.py` | Document data generator |
| `tools/asset_generator/build_dialogue_data.py` | Dialogue/Pitty/chapter/ending generator |
| `tests/test_runner.gd` + `tests/cases/` | Headless data tests |
| `tests/smoke/level_smoke.tscn` + `level_smoke.gd` | In-engine build test for every level |

# Changelog

All notable changes to Mercer Syndrome. The project is pre-1.0; content data and scripts move
together.

## [0.8.0] — 2026-12-21

### Added
- Main menu (new game with three difficulties, continue, load, chapter select, settings, credits,
  quit) and three ending scenes with a slow reveal and full epilogue text.
- Chapter replay screen unlocked by save progress/completed chapters; credits and provenance screen.
- Game HUD: objectives headline/list, exposure and threat meter, Pitty tier, condition bars,
  flashlight battery, interaction prompt, subtitles, toast queue, chapter banner, death overlay,
  VHS post-process, document archive (`J`), objectives log (`Tab`).
- Overlay host with pause reasons: pause menu, save/load slots, settings, inventory, document reader
  and dialogue all pause the world and restore mouse capture correctly.
- Headless test runner (`tests/test_runner.gd`) covering data, blueprints, maths, profiles, input map
  and UI palette; in-engine level smoke test (`tests/smoke/level_smoke.tscn`).
- Project validator (`tools/project_validator/validate_project.py`) and rewritten
  `tools/self_check.py`.
- `scenes/ui/game_hud.tscn`; `GameHUD` autoload now points at the scene.

### Changed
- Dialogue node-level effects are now applied (previously only choice effects were).
- Ending scoring counts Pitty/decision **flags** as well as decisions.
- Level gate evaluation runs once at level configure so pre-satisfied gates open correctly.
- Removed duplicate `chapter_start` Pitty comment (chapter director owns it).
- Guards emit surface footsteps; NPC consumption of hide spots and takedown flow verified against
  combat interfaces.

### Fixed
- Document commentary tags remapped to real `pitty_lines` tags after the generator's spaced dict
  literals defeated a naive string replace.
- `DocumentDB.document_opened` is a database signal, not an `EventBus` signal; HUD now connects the
  right one.
- Missing `GameLog.debug` added.
- Player interactor resolves the player lazily and is wired explicitly by the controller.
- `LevelRegistry` scene paths and blueprint levels validated end to end.

## [0.7.0] — 2026-12-20

### Added
- 11 ASCII level blueprints and generator with BFS reachability validation.
- `LevelBuilder`, `NavBuilder`, prop and material libraries, lighting rig, weather system.
- Runtime systems: player controller/camera/condition/stealth/combat, guard AI, Pitty core,
  documents, dialogue runner, inventory, saves (v3), chapter director, ending manager, audio synth.
- Data generators for story documents and dialogue trees.

### Removed
- The single-level prototype (`scenes/level_01_asylum.tscn` and its builder/materials/player).

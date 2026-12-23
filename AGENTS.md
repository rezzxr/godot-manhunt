# Contributor notes — Mercer Syndrome

Self-contained Godot 4.7.2 Forward+ project, GDScript only, Windows x64 target. Architecture, props,
materials, characters and audio are generated from code; level **layout** is authored as ASCII maps in
Python tools and consumed through generated JSON. There is no CSG, no imported art and no sample audio.

## Authoring pipeline

- `tools/scene_generator/build_level_blueprints.py` owns the 11 ASCII maps and all runtime wiring
  (guards, routes, documents, items, switches, triggers, checkpoints, gates, exits).
  Run it, never hand-edit `data/chapters/level_blueprints.json`.
- `tools/asset_generator/build_story_data.py` owns the 33 documents and the index.
- `tools/asset_generator/build_dialogue_data.py` owns `dialogues.json`, `pitty_lines.json`,
  `chapters.json` and `endings.json`. Dialogue graphs and Pitty tags are validated by the generator.
- Level scenes are thin: root `Node3D` + a script extending `BlueprintLevel` that returns a `LEVEL_ID`.
  Put level-specific logic in `on_blueprint_trigger`, `on_blueprint_switch`, `on_blueprint_document`,
  `on_dialogue_finished`, not in the data.
- Cells are 2.5 × 2.5 m, storeys 3.6 m, ceiling fixtures at `floor_y + 3.55`. World conversion is
  `LevelBuilder.cell_center` / `LevelBase.world_point`; never freehand a cell position.

## Map grammar

Symbols: `# W . , D T R B S M K C A G H X V L P O E I N ~ =` (`KNOWN_SYMBOLS` in `level_builder.gd`).
`#` and `W` are solid; `T R B S M K C A G H X I E V N` are blocking props and **cannot** host a
document, item, guard, trigger or spawn. `P` (exactly one per map), `L`, `O`, `E`, `~`, `=` and `D`
are walkable. The blueprint generator's BFS and `tools/project_validator` both reject walled-off
content.

## Geometry and materials

- Never add `CSGCombiner3D` or boolean subtraction. Build from `BoxMesh`, capsules, cylinders and the
  procedural props in `scripts/world/prop_factory.gd`.
- Use `Mesh.PRIMITIVE_TRIANGLES` for custom `SurfaceTool` meshes. Orient pipes/cylinders with the
  two-argument `Basis.looking_at(direction.normalized(), Vector3.UP)`.
- Materials come from `material_library.gd` and must stay triplanar (`uv1_triplanar = true`) and matte
  (roughness ≈ 0.88 for architecture). Cache materials; do not instantiate per mesh.
- `Props.box_piece(...)` returns a `MeshInstance3D`, not a body. Add collision explicitly when needed
  (`LevelBase.add_prop_box`).
- Graffiti quads face adjacent walkable cells around `floor_y + 1.6`; do not place them inside walls.

## Runtime rules

- Autoloads are the only cross-cutting API surface. Do not add a `class_name` to an autoload script
  (name collision). `SceneRouter`, `ChapterDirector`, `SaveManager`, `EndingManager`,
  `ObjectiveTracker`, `StealthDirector` and `GameHUD` are plain `extends Node`/`CanvasLayer` scripts.
- Signals live on `EventBus` except database-local signals (`DocumentDB.document_opened`,
  `DialogueRunner.line_shown`, etc.). Check before connecting.
- UI pauses the tree through `GameHUD` pause reasons. Panels must set `PROCESS_MODE_ALWAYS`, emit a
  `closed` signal and never mutate `get_tree().paused` directly.
- Every modal overlay must release mouse capture on close via the HUD; gameplay input is unhandled
  and checks `DialogueRunner.is_active()`.
- Use typed GDScript (tabs, `absf`/`absi`, `is_equal_approx`). GDScript has no `_ = expr`; use
  `_name` parameters or `pass`.
- `AudioDirector.play_3d` ignores stream ids absent from `ProceduralAudio.KNOWN_STREAMS`; add the id
  and its `_build()` branch together.
- Pitty tags must exist in `data/dialogue/pitty_lines.json`; never invent ad-hoc context strings.
- Blueprint guards use `CharacterProfiles` ids (`lenny, guard, guard_senior, rizor, chen, patient,
  orderly`); document ids must match filenames in `data/documents/`.

## Verification

```bash
python3 tools/self_check.py
python3 tools/project_validator/validate_project.py
gdformat --check scripts tests
gdlint scripts
godot --headless --path . --script tests/test_runner.gd
godot --headless --path . res://tests/smoke/level_smoke.tscn
```

Static checks cannot replace an engine parse/run. When Godot is available also run
`godot --headless --editor --path . --quit` and a two-second scene boot. Do not claim runtime testing
that was not performed.

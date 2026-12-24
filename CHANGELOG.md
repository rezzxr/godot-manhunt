# Changelog

## 2026-12-21 — `/CLEAN_BUILD`: location-only rebuild

**Scope replaced.** The previous gameplay build (stealth systems, AI, inventory, dialogue, objectives,
menus, UI, data resources and tests) was removed. This branch now ships one location scene and one
walk/look script.

### Added

- `scenes/st_jude_location.tscn` — 225-node night scene: wet courtyard, ER canopy and entrance, 28 m
  corridor, guard post, curator's office, triage tent, six static character placements, 23 lights,
  volumetric fog, rain particles, audio and collision.
- `scripts/viewer_controller.gd` — the only script: WASD walk, Shift sprint, mouse look, Esc cursor
  toggle, ambience loop enable. No gameplay systems.
- `project.godot` — Godot 4.7.2 / Forward+ / 1920 × 1080 project targeting Windows x64.
- `tools/blender/build_all.py` — builds all 29 assets in one Blender session.
- `tools/validate_assets.py` — offline GLB/material/source/scene/project validator.
- `tools/generate_ambience.py` and `assets/audio/night_ambience.wav` — 60 s rain/thunder bed.
- `ASSET_MANIFEST.md`, `FILE_MANIFEST.md`, `README.md`, `docs/LOCATION.md`, `docs/BUILD_NOTES.md`.

### Asset set (29 model/source pairs)

- 9 architecture pieces: asphalt slab, floor, wall, doorway wall, ceiling, door set, window, pipe run,
  ER canopy.
- 16 props: hospital bed, metal desk, office chair, CRT, PC tower, keyboard, landline phone, archive
  cabinet, paper folders, breaker panel, cable bundle, fluorescent fixture, puddle, two signs, triage tent.
- 4 static characters: Lenny (dust mask), Pitty (balaclava + respirator), Dr Rizor (surgical mask and
  glasses), Guard (uniform, duty belt and face gaiter). Masks are separate meshes.

### Fixed during this build

- **Packed metallic/roughness maps:** `common.get_material()` was unlinking the baked roughness/metallic
  textures, which stripped `metallicRoughnessTexture` from five materials. The helper now keeps the
  baked links; all 29 assets were rebuilt and the validator confirms the slot on every material.
- **Wall bay width:** wall fixing bolts were placed at x ±3.0 on a 4 m panel, making the module 6.07 m
  wide and overlapping its neighbours. Bolts moved to ±1.85/±0.60; the wall asset is now exactly 4.00 m.
- **Office dressing:** Rizor moved clear of the office chair and turned toward the door; chair returned
  to face the desk; desk items dropped to the measured desk height (0.77 m); folders set on the cabinet
  top at 1.88 m.
- **Tent dressing:** courtyard cot moved to x 6.3 so it no longer blocks the tent entrance; its collision
  box follows.
- **Lighting budget:** shadow casting reduced to six lights (moon, canopy, one corridor fixture, guard
  desk, office desk, tent lamp); three low corridor fill lights added so corners do not go black.
- **Weather:** rain emitter moved to z 11 with a 20 m box so precipitation stays in the courtyard and
  does not fall through the corridor ceiling.
- **ER sign:** moved from z 2.35 to z 1.42 so it hangs under the canopy edge instead of floating in air.
- **Blender backups:** `.blend1` auto-backups (86 MB) removed and added to `.gitignore`.

### Validation at this revision

- `python3 tools/validate_assets.py` → **VALIDATION OK**.
- 29/29 GLBs have valid headers, meshes, materials and matching `.blend` sources.
- Every material has albedo, metallic/roughness, normal and AO textures.
- Character soles at Y ≈ 0; heights 1.78–1.91 m.
- Scene references resolve; 31 external resources, 39 sub-resources, 225 nodes, `load_steps = 71`.
- `gdlint` / `gdformat` / `gdparse` clean; `godot_parser` parses the scene.
- **Not run in Godot:** no engine binary or GPU was available in the build sandbox. See
  `docs/BUILD_NOTES.md`.

## Earlier history

The branch previously contained a full gameplay prototype (core loop, stealth, AI, inventory, dialogue,
UI, save data, tests and a validator). PR #7 carried that build at commit `9cfcd04`. It is superseded by
this clean build and its files are no longer part of the tree.

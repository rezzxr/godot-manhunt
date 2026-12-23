# File manifest — clean build

Branch `arena/541dfe43-godot-manhunt`, clean-build state, 2026-12-21. Sizes are bytes on disk.

## Totals

| Area | Files | Size |
|---|---:|---:|
| Runtime GLB models (`assets/models/{architecture,props,characters}`) | 29 | 47,281,880 B (45.1 MiB) |
| Editable Blender sources (`source_blend/`) | 29 | 24,960,659 B (23.8 MiB) |
| Generated texture maps (`assets/models/textures/`) | 150 PNG | 5,308,131 B (5.1 MiB) |
| Audio (`assets/audio/`) | 1 WAV | 2,646,044 B (2.5 MiB) |
| Scene + script | 2 | 53,756 B |
| Documentation | 7 Markdown files | ≈ 39,809 B |
| Tooling | 8 Python files + 2 config files | 143,923 B (ignored `__pycache__` excluded) |

## Root

```
.gitignore                         344 B    Godot, Python and Blender-backup ignores
gdlintrc                          1,306 B   gdtoolkit config for the single script
project.godot                   1,010 B   Godot 4.7 project, main scene, Forward+
README.md                         5,585 B   overview, run instructions, controls
ASSET_MANIFEST.md                 7,460 B   per-model table with sizes and bounds
FILE_MANIFEST.md                  this file  repository tree and totals
CHANGELOG.md                      4,031 B   clean-build history
AGENTS.md                         2,863 B   durable project rules for future work
```

## `assets/`

```
assets/icons/icon.svg           project icon (pre-existing)
assets/audio/night_ambience.wav 2,646,044 B   60 s rain/thunder bed, 44.1 kHz stereo
assets/models/architecture/     9 .glb, 6,603,612 B total
assets/models/props/           16 .glb, 11,593,736 B total
assets/models/characters/       4 .glb, 29,092,852 B total
assets/models/textures/       150 .png, 5,308,131 B total
                              .gdignore keeps the source PNGs out of Godot's import pipeline
```

### Architecture (9)

```
asphalt_section.glb             630.5 KiB
ceiling_section.glb           1,107.8 KiB
door_frame.glb                  745.3 KiB
er_canopy.glb                   550.6 KiB
floor_section.glb               290.3 KiB
pipe_run.glb                    864.1 KiB
wall_section.glb                867.2 KiB
wall_section_doorway.glb        790.8 KiB
window_frame.glb                598.2 KiB
```

### Props (16)

```
archive_cabinet.glb             843.9 KiB
breaker_panel.glb             1,062.2 KiB
cable_bundle.glb                369.4 KiB
crt_monitor.glb                 479.5 KiB
fluorescent_fixture.glb         224.4 KiB
hospital_bed.glb              1,744.9 KiB
keyboard.glb                    667.5 KiB
landline_phone.glb              764.2 KiB
metal_desk.glb                1,010.4 KiB
office_chair.glb                788.8 KiB
paper_folders.glb               456.4 KiB
pc_tower.glb                    385.9 KiB
puddle.glb                      108.0 KiB
sign_emergency.glb              270.9 KiB
sign_st_jude.glb                573.6 KiB
triage_tent.glb               1,567.8 KiB
```

### Characters (4)

```
DrRizor.glb                   8,157.9 KiB
Guard.glb                     5,948.8 KiB
Lenny.glb                     7,932.7 KiB
Pitty.glb                     6,371.5 KiB
```

## `source_blend/`

The same relative tree, one `.blend` per `.glb`, saved with a single named collection and named objects:

```
source_blend/architecture/    9 .blend, 6,644,974 B
  asphalt_section.blend  ceiling_section.blend  door_frame.blend  er_canopy.blend
  floor_section.blend    pipe_run.blend         wall_section.blend  wall_section_doorway.blend
  window_frame.blend
source_blend/props/          16 .blend, 9,402,010 B
  archive_cabinet.blend  breaker_panel.blend  cable_bundle.blend  crt_monitor.blend
  fluorescent_fixture.blend  hospital_bed.blend  keyboard.blend  landline_phone.blend
  metal_desk.blend  office_chair.blend  paper_folders.blend  pc_tower.blend
  puddle.blend  sign_emergency.blend  sign_st_jude.blend  triage_tent.blend
source_blend/characters/      4 .blend, 8,913,675 B
  DrRizor.blend  Guard.blend  Lenny.blend  Pitty.blend
source_blend/.gdignore        keeps Blender sources out of Godot's import scanner
```

Collections: `ARCH_*`, `PROP_*`, `CHAR_*` (e.g. `ARCH_WallSection`, `PROP_HospitalBed`, `CHAR_Lenny`).
No `Object###` names and no unlinked leftovers were found by the `.blend` audit.

## `scenes/` and `scripts/`

```
scenes/st_jude_location.tscn   50,929 B   main scene, 225 nodes, 31 ext resources, 39 sub-resources, load_steps 71
scripts/viewer_controller.gd    2,827 B   the only script: walk, look, sprint, cursor capture, ambience loop
```

## `tools/`

```
tools/blender/common.py                30,307 B   shared helpers, material and texture generator
tools/blender/build_architecture.py    14,211 B   9 architecture builders
tools/blender/build_props.py           31,858 B   16 prop builders
tools/blender/build_characters.py      33,069 B   4 static character builders
tools/blender/build_all.py                687 B   builds all 29 assets in one session
tools/build_location_scene.py          20,534 B   regenerates scenes/st_jude_location.tscn
tools/validate_assets.py                9,546 B   offline integrity checks
tools/generate_ambience.py              2,061 B   60 s rain/thunder WAV generator
tools/.gdignore                           0 B     keeps Python tooling out of Godot
```

`__pycache__/` is generated locally and ignored.

## `docs/`

```
docs/LOCATION.md    7,477 B   layout, lighting, materials, budget, walkthrough map
docs/BUILD_NOTES.md 6,568 B   toolchain, verification performed, limitations
```

## Deliberately absent

No gameplay scripts, no `data/`, `resources/`, `tests/`, no UI scenes, no menus, no save system, no
downloaded assets, no Godot `.import` cache, no `.godot/` directory and no `.blend1` backups. The scene
and models are delivered as source assets and are imported on first editor launch.

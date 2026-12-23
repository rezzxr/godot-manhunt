# Mercer Syndrome: St. Jude Asylum — location build

A single, walkable environment for **Godot 4.7.2 Stable, Forward+, Windows x64**. This repository is the
`/CLEAN_BUILD` deliverable: one location scene plus static, Blender-authored architecture, props and
character models. There is no stealth, AI, inventory, dialogue, combat, interaction or mission logic.

![Runtime target](https://img.shields.io/badge/Godot-4.7.2%20Stable-478cbf) ![Renderer](https://img.shields.io/badge/Forward%2B-1920%C3%971080-2f6f4e)

## Run it

1. Install **Godot 4.7.2 Stable** (Forward+).
2. Import this folder as a project and open `scenes/st_jude_location.tscn`.
3. Press **F6** (current scene) or **F5** (main scene).

The first editor launch imports the 29 GLB files. The main scene is already configured in `project.godot`.
Target resolution is 1920 × 1080; the window opens at 1600 × 900 so it fits on a 1080p desktop.

### Controls

| Input | Action |
|---|---|
| Mouse | Look |
| W A S D | Walk |
| Shift | Move faster |
| Esc | Release / recapture the mouse |
| Left click | Recapture the mouse after Esc |

`scripts/viewer_controller.gd` is the **only** script in the project. It is a free-look walker attached to
the player `CharacterBody3D`; it does not know about any gameplay system.

## The location

The player starts in the enclosed ambulance yard, facing the St. Jude façade in the rain. The route is:

1. **Wet courtyard** — 20 × 20 m of cracked asphalt slabs, eight puddles, perimeter walls, a parked
   field cot and a canvas **triage tent** with its entrance banner.
2. **Emergency entrance** — a steel canopy, the hanging `EMERGENCY` sign, a half-open wired-glass door and
   a warm threshold light against the blue night.
3. **Main corridor** — 4 m wide × 28 m long, with modular wall bays, bump rails, skirting, exposed pipe
   runs, ceiling cable trays, vent grilles, fluorescent fixtures and a breaker panel.
4. **Guard post** (right, at z −6) — two CRTs, desktop PC, keyboard, corded phone, steel desk, chair and a
   guard with a duty belt and radio.
5. **Curator's office** (left, at z −18) — archive cabinet, steel desk, CRT, folders, phone, chair and the
   curator standing beside the desk. Lenny waits in the corridor outside.

All people are static set dressing. Masks are separate meshes, not painted-on faces.

## Project layout

```
assets/models/            29 independent glTF assets (9 architecture, 16 props, 4 characters; 45.1 MiB total)
  architecture/           9 modular building pieces
  props/                  16 furniture / dressing pieces
  characters/             4 static characters
  textures/               150 generated PBR maps (embedded in the GLBs)
assets/audio/             one 60 s rain/thunder ambience loop
source_blend/             29 editable .blend sources, same relative names
scenes/st_jude_location.tscn   the only scene
scripts/viewer_controller.gd   the only script
tools/blender/            the scripts that generated every mesh
tools/build_location_scene.py   regenerates the .tscn from the asset list
tools/validate_assets.py  offline integrity checks
```

`source_blend/` and `assets/models/textures/` contain `.gdignore` markers: the sources stay in the
repository, but Godot does not try to import `.blend` files or double-import the texture maps. The GLBs
embed their own textures.

## Asset pipeline

Every mesh in the scene — including every bolt, crack, cable tray, key and shoe sole — was created by
Python running inside Blender, then exported to GLB. No downloaded models, no Godot primitives, and no
third-party asset packs are present.

```bash
# All 29 assets (Blender or the bpy module)
blender --background --python tools/blender/build_all.py

# Offline checks: GLB headers, five texture slots per material, sources, scene paths, project settings
python3 tools/validate_assets.py

# Rebuild the location scene from the asset manifest in the script
python3 tools/build_location_scene.py
```

Material generation is shared in `tools/blender/common.py`: procedural albedo, roughness, metallic,
normal and ambient-occlusion maps are baked at 256 px and linked into each glTF material. The exported
GLBs therefore carry all five PBR slots rather than flat base colours.

## Validation status

`python3 tools/validate_assets.py` currently prints **VALIDATION OK**: 29 model/source pairs, every GLB
has a valid glTF 2.0 header and at least one mesh, every material has albedo + metallic/roughness + normal
+ AO textures, every GLB has a matching `.blend`, character soles are at Y ≈ 0, every scene resource path
exists, node paths are unique, and `project.godot` points at this scene with Forward+ enabled.

**Sandbox limitation:** the build machine had no Godot editor or engine binary and no GPU/EGL, so the
scene has *not* been launched in Godot here and there are no in-engine screenshots. Geometry, materials,
GLB structure, scene text and GDScript were validated offline. See `docs/BUILD_NOTES.md` for exactly what
was and was not checked. Open the project in Godot 4.7.2 for the final in-engine pass.

## Documentation

- [`ASSET_MANIFEST.md`](ASSET_MANIFEST.md) — all 29 models with byte sizes, mesh/material counts, bounds and collection names.
- [`FILE_MANIFEST.md`](FILE_MANIFEST.md) — repository tree, counts and sizes.
- [`docs/LOCATION.md`](docs/LOCATION.md) — level layout, lighting design and walkthrough map.
- [`docs/BUILD_NOTES.md`](docs/BUILD_NOTES.md) — toolchain, validation method and honest limitations.
- [`CHANGELOG.md`](CHANGELOG.md) — clean-build history.

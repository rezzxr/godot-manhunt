# Project architecture — Saint Aurelia, Ward 6

This repository is a self-contained Godot 4.7.2 Forward Plus first-person environment. It has no imported art or audio dependencies: PBR inputs, architectural details, set dressing, footsteps, and most surface geometry are created procedurally. The player starts in the west entrance of the first-floor ward and can walk east through the main corridor into the rain court.

## Scene and coordinate layout

- Main entry point: `scenes/level_01_asylum.tscn`.
- The long axis is **X** (`-20` to `+20`); the player starts at `(-17, 0, 0)` and faces `+X`. The corridor is centered on **Z = 0**, with rooms on both sides. Floor level is `Y = 0`, and the ceiling is about `Y = 4.45`.
- Five door bays are centered at X `-16, -8, 0, 8, 16`. The north/south room zones are centered near Z `-5.08` and `+5.08`. The eastern exit at X `20` opens into a walled outdoor court from X `20` to `36`.
- `build_asylum_level.gd` is an `@tool` script attached to the scene root. Its `_ready()` calls `build_level()`. It adds one `CSGCombiner3D` shell with collision enabled; direct child CSG subtraction volumes cut the room doors, exterior windows, and court exit. Generated details are grouped below `GeneratedAsylum` and are recreated safely when the builder runs again.
- The root scene keeps the `WorldEnvironment`, dust and rain particle emitters, and the player as explicit scene nodes. The generated shell and room dressing are created by the builder.

## Script responsibilities

### `scripts/procedural_materials.gd`

Static, cached material palette for concrete, tile, paint, plaster, metals, wood, vinyl, rubber, glass, emissive phosphor, damp floor, and warning paint. Noise textures are seeded and built with `FastNoiseLite` / `NoiseTexture2D`; the PBR materials combine albedo, normal, roughness, AO, height/parallax, and detail-mask inputs. The script also produces the projected grime/graffiti images and flashlight projector texture in memory. Change seeds in one place to alter the visual family without adding imported textures.

### `scripts/prop_factory.gd`

Small architectural pieces and props are assembled from reusable `SurfaceTool`-generated `ArrayMesh` surfaces. The factory includes flanged pipe runs and sagging cables; ribbed arches and ventilation; gurneys; CRTs; window grilles and glass shards; door assemblies; sink/mirror units; lockers; desks/tables; bent chairs; clocks; switchboards; fence bays; and collision helpers. Shared box/cylinder/torus meshes and cached materials reduce repeated allocations. New props should be rooted at their floor contact point unless the caller clearly documents another pivot.

### `scripts/build_asylum_level.gd`

Builds the static floorplan and scenery: CSG shell, tile fields, mouldings, pilasters, vault ribs, trim, doors, windows, utility networks, room dressing, decals, light placement, and the rain court. This is a level-content script, not a gameplay manager. Keep dynamic gameplay systems in dedicated scripts/nodes rather than adding them to the generator.

### `scripts/player_controller.gd`

`CharacterBody3D` first-person movement with acceleration, friction-like inertia, smooth mouse look, head bob, footsteps, sprinting, crouch-height interpolation, and a toggled SpotLight flashlight. It emits `footstep_emitted(world_position, crouching, sprinting)` for future sound/noise propagation. Mouse capture toggles with Escape.

### `shaders/vhs_atmosphere.gdshader`

A single lightweight screen-space CanvasItem shader for low-amplitude film grain, edge vignette, restrained chromatic offset, and subtle scanline modulation. Keep this effect subtle so it does not obscure player readability.

## Controls

| Input action | Key |
| --- | --- |
| Move | W / A / S / D |
| Sprint | Shift |
| Crouch | Ctrl |
| Toggle flashlight | F |
| Capture/release mouse | Escape |

## Extending the level with characters and stealth

1. Add character scenes below the level root or a dedicated `Actors` node. Use `CharacterBody3D` for moving actors and avoid placing runtime state in the `@tool` builder.
2. Add navigation only after the static route and room boundaries are finalized. Bake a `NavigationRegion3D` from the generated walkable geometry, then keep actors and gameplay props on separate collision layers.
3. Use `footstep_emitted` as the player sound source. A future `StealthDirector` can convert it into an event with radius/strength based on crouching, walking, or sprinting. Do not make this script query rendered light values every frame; expose player flashlight state and add explicit visibility probes when enemies arrive.
4. For line-of-sight, use physics ray queries against the static CSG shell and door/window geometry. Add occluder meshes only where measured profiling shows they help.
5. Preserve a clear center lane in the corridor. Place future interactive props in the room pockets or against the walls, and provide a collision shape that matches their visible footprint.
6. Keep character and stealth code in new focused scripts, signal between systems, and document any new input actions in `project.godot` and this file.

## Visual and performance notes

- The active renderer is Forward Plus. The environment intentionally enables SSAO, SSIL, volumetric fog, glow, and cold color adjustment; volumetric fog uses temporal reprojection. Decorative lights do not cast shadows. The player's flashlight is the principal dynamic shadow caster.
- Geometry is static and divided into a moderate number of reusable meshes; tile fields are batched into `ArrayMesh` surfaces rather than one node per tile. If profiling on a GTX 1650 shows a bottleneck, first reduce the Forward Plus render scale or disable SSIL / reduce fog length and particle counts. Do not add many shadowed OmniLights.
- The dark palette is designed to keep corners readable: ambient fill and unshadowed edge pools are deliberately present, while the flashlight and CSG shell preserve strong local contrast.
- Decals and noise textures are generated in memory; do not add generated runtime caches or large baked output to version control. `.godot/` remains ignored.

## Validation

Open the repository root with Godot 4.7.2 and run the main scene. Godot initializes the explicit scene children (environment, emitters, and player) before the root's `_ready()` invokes the `@tool` builder; the shell is created in the same startup frame, before the first rendered frame. For a command-line smoke check use Godot 4.7.2's headless editor/import pass and a short headless main-scene run; inspect the output for script parse errors and CSG/renderer warnings before committing future changes.

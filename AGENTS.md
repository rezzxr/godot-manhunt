# Contributor and agent notes — Mercer Syndrome: St. Jude Asylum

This is a self-contained Godot Engine 4.7.2 Forward Plus first-person environment prototype set during the October 22, 2006 riot at St. Jude Asylum. It has no imported art or audio dependencies: procedural PBR textures, architecture, props, signage, grime, graffiti, atmospheric particles, and the player's footstep waveform are generated in GDScript. Keep gameplay systems separate from the level-content generator.

## Scene and coordinate plan

- Main scene: `scenes/level_01_asylum.tscn`; project title: **Mercer Syndrome — St. Jude Asylum**.
- The building's nominal footprint runs along **X = -20…20** and spans **Z = -8…8**. The corridor is centered on **Z = 0**; its partitions are near **Z = ±2.38**, room bays are on either side, and exterior walls are centered near **Z = ±7.79**.
- The player starts in the west admissions foyer at **(-18.3, 0, 2.2)**, facing **+X (east)** into the level. Ground-floor level is **Y = 0** and the upper ward is **Y = 4.87**. Wall height is **4.45**; the top roof slab reaches approximately **Y = 9.74**.
- The double-height foyer occupies approximately **X = -19.85…-12.15**. The 25-step stair climbs from **X = -19.15** to **X = -12.05** through the foyer opening; upper-floor corridor and tiles begin just east of that opening.
- Each floor has eight ward door bays on each side, centered at **X = -10, -6, -2, 2, 6, 10, 14, 18**. Ground-floor bays at **(-10, Z < 0)**, **(-6, Z > 0)**, **(-2, Z < 0)**, and **(2, Z > 0)** are the operating room, ECT room, dining/day room, and showers. Upper service bays are Dr. Rizor (**-10, Z < 0**), Dr. Chen (**-6, Z > 0**), Pharmacy 409-B (**2, Z < 0**), sealed records (**2, Z > 0**), and the leaking electrical room (**6, Z < 0**). Remaining bays retain ward dressing; all barred gates swing wide open.
- The upper broken east window drops onto the walled rain court from **X = 20** to **X = 36**. The lower exit remains welded shut, and there is no route beyond the court.

## Generation and script responsibilities

At runtime, the root's `@tool` builder recreates its generated content beneath `GeneratedAsylum` during `_ready()`. Rebuilding first removes the prior generated subtree. The scene-authored `WorldEnvironment`, dust and court-rain emitters, and player remain explicit scene children.

`build_asylum_level.gd` builds in this order: subtractive CSG shell and collision, floor surfaces, architectural trim, staircase and landing rails, doors and windows, two-storey utilities, room dressing, wear and decals, lighting, and the night court. `_build_staircase()` is explicitly called from `build_level()`; keep that call when changing the build sequence.

### `scripts/build_asylum_level.gd`

Owns static level composition and the flickering lamp's small runtime effect. Keep actor state, stealth logic, and other gameplay systems out of this `@tool` builder. Generated nodes should remain under `_generated_root` so a rebuild can cleanly replace them.

### `scripts/prop_factory.gd`

Provides reusable mesh/prop constructors and `combine_mesh_children()`, which batches static mesh surfaces by material while retaining non-mesh children such as collision shapes. Preserve mesh transforms during batching and do not combine or discard gameplay nodes. Props should be rooted at their floor contact point unless the caller documents another pivot. Use deterministic RNG seeds for generated variation.

### `scripts/procedural_materials.gd`

Provides cached PBR materials and in-memory noise/projector textures. Add material helpers here rather than embedding duplicate material setup in the builder or prop factory.

### `scripts/player_controller.gd`

Implements first-person acceleration, mouse look, jumping, crouching, sprinting, flashlight toggle, head motion, and procedural footsteps. `footstep_emitted(world_position, crouching, sprinting)` is the integration point for future sound propagation.

### `shaders/vhs_atmosphere.gdshader`

Applies a restrained screen-space grain, vignette, chromatic offset, and scanline effect. Keep distortion low enough to preserve navigation and interaction readability.

## Controls and input actions

| Action | Key |
| --- | --- |
| Move | W / A / S / D |
| Sprint | Shift |
| Crouch | Ctrl |
| Jump | Space |
| Toggle flashlight | F |
| Capture/release mouse | Escape |

When adding an input action, update both `project.godot` and this table.

## Adding actors and stealth systems

1. Put actors under a dedicated `Actors` node or separate scene; use `CharacterBody3D` for physics-driven characters.
2. Keep runtime state out of the procedural builder and signal between focused gameplay systems.
3. Use the player's `footstep_emitted` signal as a noise source. Scale event radius/strength by walking, sprinting, or crouching rather than polling rendered lighting every frame.
4. Add navigation only after the walkable route and room boundaries are stable. Keep actor and gameplay-prop collision layers separate from static architecture.
5. For line of sight, raycast against the CSG shell and door/window geometry; add occluders only when profiling demonstrates a need.
6. Preserve a clear center lane in both corridors. Put future interactive objects in room pockets or against walls, with collision that matches their visible footprint.

## Visual and performance notes

- Forward Plus is active. SSAO is enabled at a moderate radius/intensity; **SSIL is disabled**. Volumetric fog is enabled with density **0.014** and length **30**.
- The scene uses 180 lower-floor dust particles, 140 upper-floor dust particles, and 460 court-rain particles. The builder adds two exterior rain sheets. Keep particle visibility AABBs large enough to contain their emission and drift regions.
- Decorative OmniLights and SpotLights do not cast shadows; the player's flashlight is the main dynamic shadow caster. Avoid adding many shadowed lights.
- Static prop mesh batching reduces repeated draw calls. Keep collision shapes separate from combined visual meshes.
- Noise textures and decals are created in memory. Do not commit generated runtime caches, `.godot/`, or large baked output; `.godot/` is ignored.
- The builder and prop factory exceed `gdlint`'s default 1,000-line file limit. The current default lint run reports only those two size-rule findings; consider extracting future feature groups into focused scripts before growing either module further.

## Validation

1. With Godot 4.7.2 installed, run `godot --headless --editor --path . --quit` to import resources and catch script/resource errors.
2. Run `godot --headless --path . --quit-after 2` to smoke-test the main scene; inspect the output for GDScript parse errors and CSG/renderer warnings. Also open the scene interactively to check navigation, room access, staircase traversal, lighting, and particle bounds.
3. When `gdtoolkit` is installed, run `gdformat --check scripts/*.gd` and `gdlint scripts/*.gd`. The default linter's `max-file-lines` rule currently reports `build_asylum_level.gd` and `prop_factory.gd`; all other default lint checks pass.

# Contributor and agent notes — Mercer Syndrome: St. Jude Asylum

This is a self-contained Godot Engine 4.7.2 Forward Plus first-person environment prototype set during the October 22, 2006 riot at St. Jude Asylum. It has no imported art or audio dependencies: procedural PBR textures, architecture, props, signage, grime, aerosol graffiti, and atmospheric particles are all generated in typed GDScript. The project contains **no audio at all** — the old procedural footstep synthesizer was removed from the player controller. Keep gameplay systems separate from the level-content generator.

## Scene and coordinate plan

- Main scene: `scenes/level_01_asylum.tscn`; project title: **Mercer Syndrome — St. Jude Asylum**.
- The whole complex occupies **X = -35…49, Z = -22…22** (84 × 44 m): a fenced **35 × 44 m night yard** in front (X < 0) and the hermetic two-storey asylum building behind it (X = 0…49).
- Vertical levels: ground floor **Y = 0**, upper slab top **Y = 4.8** (slab 4.4–4.8), roof 9.2–9.6. Exterior walls are 0.7 m, interior partitions 0.35 m. **No holes to the empty sky** — all roof/floor slabs are CSG unions; every opening (doors, windows, gates, the escape window, the HV roof leak) is a later CSG subtraction.
- **Wing A — atrium (X 0…23.4, Z ±13.7):** a 22 × 26 m double-height hall (h 9.6) with four massive columns, a semicircular reception desk with three screen-to-player CRT intake stations, the beam sign `ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH`, three open-entrance army-medical tents (5.5 × 7.0, h 3.2), a switchback grand stair on the north side (15 steps × 0.16 rise per flight, half landing at Y 2.4, ≥ 2.8 m headroom, zero collisions on the steps), a full upper gallery ring (slab strips around the void X 3.2…20.2 × Z ±10.5), and a suspended metal catwalk (deck Y 6.7) with an access stair from the north gallery strip. The courtyard gates (welded, 7.2 m) and the bent-bar escape window with its yard canopy are cut into the west wall.
- **Wing B — ground floor (X 23.4…49):** a central vestibule at X 23.4…25.95 connects the atrium opening to both corridors; the **north corridor (Z 7.6…11.95)** serves the surgery, ECT, morgue, and boiler rooms (Z 0.175…7.25), the **south corridor (Z -11.95…-7.6)** serves laundry, kitchen, canteen, and supply (Z -7.25…-0.175); a spine wall at Z = 0 divides them east of the vestibule. **Twelve cells** (rows at Z = ±12.125 partitions, cells Z 12.3…17.3, six per row, 4.15 m wide) all have their barred gates thrown wide open.
- **Wing C — upper floor (Y 4.8):** corridor Z ±2.2; north side holds the high-voltage accident zone (X 23.4…30.4, roof leak and mirror puddle at (26.5, 5.5)), Dr. Rizor's and Dr. Chen's offices, Pharmacy `BATCH #409-B`, and the sealed Project ViJuda lab behind the pharmacy; south side holds sealed records and two observation wards. Gallery archways (Z ±7) connect the atrium gallery to the north and south room rows.
- **Night yard:** 6.5 m brick fence with barbed-wire crown and a corner guard tower, old ambulance, transformer substation, dumpsters, concrete barricades, rain puddles, and pole floodlights. There is no empty horizon: fence and building walls close every sightline.
- The player starts at **(2.0, 0.1, 5.5)** facing **-X (west)** toward the gates. Scene-authored environment: ambient 0.90, tonemap exposure 1.25, volumetric fog 0.007.

## Generation and script responsibilities

At runtime, the root's `@tool` builder recreates its generated content beneath `GeneratedAsylum` during `_ready()`. Rebuilding first removes the prior generated subtree. The scene-authored `WorldEnvironment`, dust and court-rain emitters, and player remain explicit scene children.

`build_level()` runs twelve steps **in this order**: `_build_csg_shell` (all union children first, then every subtraction, in one `CSGCombiner3D` with `use_collision`), `_build_floor_surfaces`, `_build_architecture_trim`, `_build_grand_staircase_and_galleries`, `_build_doorways_and_windows`, `_build_engineering_networks`, `_build_room_dressing`, `_build_wear_and_decals`, `_build_graffiti`, `_build_lighting`, `_build_courtyard`, `_build_micro_details`. Keep the shell's union-before-subtraction rule when editing geometry.

### `scripts/build_asylum_level.gd`

Owns static level composition plus two small runtime effects: the flickering corridor ballast (`_flicker_lamp`) and the storm lightning flash outside the north windows (`_lightning_light`, stepped sequence every 7–16 s). Keep actor state, stealth logic, and gameplay systems out of this `@tool` builder. All generated nodes live under `_generated_root` so a rebuild can cleanly replace them. Every prop reaches the world through `place_on_floor` / `place_on_surface` / `attach_to_ceiling` / `attach_to_wall`, which assert that the prop's Y equals its support surface.

### `scripts/prop_factory.gd`

Provides ~120 reusable mesh/prop constructors (`make_*`) plus `box_piece()`, `box_mesh()`, `make_tile_grid()`, `make_pipe_run()`, `make_hanging_wire()`, `make_scatter_field()` (MultiMesh micro-debris), and `combine_mesh_children()`, which batches static mesh surfaces by material while retaining non-mesh children such as collision shapes. Preserve mesh transforms during batching and do not combine or discard gameplay nodes. Props are rooted at their floor contact point. Use deterministic RNG seeds for generated variation.

### `scripts/procedural_materials.gd`

Provides cached PBR materials (`Materials.*`) and in-memory textures: `grime_decal_texture()`, `graffiti_decal_texture(text, seed, mirror)` (real spray-noise glyphs with spatter and drips for `RIOT`, `VIJUDA`, `409-B`, `WAKE UP`, `NO ESCAPE`), and `flashlight_gobo()`. Add material helpers here rather than embedding duplicate material setup in the builder or prop factory.

### `scripts/player_controller.gd`

Implements first-person acceleration, mouse look, jumping, crouching, sprinting, flashlight toggle, and head motion. It contains **no audio code** — footstep synthesis was deleted entirely; add any future sound system as a separate script.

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

## Anti-bug protocol (verify before every commit)

1. `.tscn` AABBs are strictly six comma-separated floats — `AABB(Vector3(...), Vector3(...))` crashes the Godot 4.7 parser.
2. Never call `surface_get_primitive_type()` on BoxMesh/SphereMesh/CylinderMesh; use `Mesh.PRIMITIVE_TRIANGLES`.
3. Strict GDScript 4 typing: const arrays are `Array[float]` / `Array[Vector3]`, never `PackedFloat32Array(...)`; use `absf()` / `absi()`, never untyped `abs()`; all size constants live at the top of the file.
4. Perfect tabs and scope in the procedural scripts — no variable (e.g. `drip_x`, `glyph_center`) may slide into a nested block.
5. Every prop's Y equals its support surface; exterior walls stay hermetic (no floating props, no wall holes).
6. The player controller contains zero audio code.
7. Run `python3 tools/self_check.py` (below) before committing; it enforces 1–3, scope resolution, call signatures, scene constants, and `gdformat --check`.

## Adding actors and stealth systems

1. Put actors under a dedicated `Actors` node or separate scene; use `CharacterBody3D` for physics-driven characters.
2. Keep runtime state out of the procedural builder and signal between focused gameplay systems.
3. Add navigation only after the walkable route and room boundaries are stable. Keep actor and gameplay-prop collision layers separate from the CSG shell.
4. For line of sight, raycast against the CSG shell and door/window geometry; add occluders only when profiling demonstrates a need.
5. Preserve a clear center lane in both corridors. Put future interactive objects in room pockets or against walls, with collision that matches their visible footprint.

## Visual and performance notes

- Forward Plus is active; SSAO and Glow are enabled in the scene environment. Volumetric fog density is **0.007**.
- Lighting policy: every fluorescent fixture is an `OmniLight3D` with `light_energy = 2.4`, `omni_range = 14.0`, `shadow_enabled = false`, placed flush at `ceiling_y - 0.04` every ~6 m and in every room. Exactly four builder lights cast shadows (atrium high key, corridor north key, stair landing, yard floodlight) plus the player's flashlight. One corridor tube flickers; lightning flashes outside the windows in a stepped sequence.
- Particle systems: 180 atrium dust, 140 upper dust, 460 yard rain in the scene, plus builder spark emitters at the welded gates and the HV breach. Keep particle visibility AABBs large enough to contain their emission and drift regions.
- Static prop mesh batching reduces repeated draw calls. Keep collision shapes separate from combined visual meshes.
- Noise textures, decals, and graffiti are created in memory. Do not commit generated runtime caches, `.godot/`, or large baked output; `.godot/` and `.venv/` are ignored.
- `gdlintrc` raises `max-file-lines` to 7000 for the two large procedural modules; all other default `gdlint` rules apply and pass.

## Validation

1. **First:** `python3 tools/self_check.py` — must print `All self-checks passed.` (exit 0). It verifies the anti-bug protocol, identifier scope resolution, function-call signatures against their declarations (including `PropFactory.*` / `Materials.*` cross-file), scene constants (AABBs, ambient 0.90, exposure 1.25, fog 0.007, no Footsteps node), audio-free player controller, and `gdformat --check scripts/*.gd`.
2. With Godot 4.7.2 installed, run `godot --headless --editor --path . --quit` to import resources and catch script/resource errors.
3. Run `godot --headless --path . --quit-after 2` to smoke-test the main scene; inspect the output for GDScript parse errors and CSG/renderer warnings. Also open the scene interactively to check navigation, room access, staircase traversal, catwalk reachability, lighting, and particle bounds.
4. When `gdtoolkit` is installed (`.venv/bin/gdformat`, `.venv/bin/gdlint`), run `gdformat --check scripts/*.gd` and `gdlint scripts/*.gd` directly if you prefer; `self_check.py` already covers `gdformat`.

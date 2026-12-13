# Contributor and agent notes — Mercer Syndrome: St. Jude Asylum

Self-contained Godot Engine 4.7.2 Forward Plus first-person environment prototype set during the
October 22, 2006 riot at St. Jude Asylum. There are no imported art or audio assets: PBR materials,
procedural textures, architecture, props, signage, grime, aerosol graffiti and atmospheric
particles are all generated in typed GDScript. The project contains **no audio at all**. Keep
gameplay systems separate from the level-content generator.

## How the level is authored now

The layout is **compiled, not hand placed**. `tools/plan_01_asylum.py` is the single source of truth
for the floor plan; it emits `scripts/level_plan_data.gd`, and `scripts/build_asylum_level.gd` only
instantiates that data and dresses it.

```
tools/plan_01_asylum.py  ──emits──▶  scripts/level_plan_data.gd  ──consumed by──▶  build_asylum_level.gd
        ▲                                                                                    │
        └──────────────────── props / materials from prop_factory.gd, procedural_materials.gd ┘
```

The compiler validates every run and refuses to emit broken data:

- rooms must be non-overlapping axis-aligned rectangles with a 0.6 m grid alignment;
- every wall between two rooms gets a door cut, and a flood fill proves all 85 rooms are reachable;
- wall bands are rasterised and re-checked so no plan cell is left without a wall (T-junction gaps
  are welded into the wall union; a genuine hole wider than 0.8 m fails the run);
- window cuts are placed on exterior façades per floor and per room kind.

`python3 tools/plan_01_asylum.py` rewrites `scripts/level_plan_data.gd` (and formats it with
`gdformat`); `python3 tools/plan_01_asylum.py --check --verify-data` validates the plan and fails if
the committed data file is stale. Edit the plan in Python, never by hand in the generated file.

### `scripts/level_plan_data.gd` contract

| Table | Columns |
| --- | --- |
| `KIND_NAMES` | 24 room kinds used by the dressing dispatch |
| `ROOMS` | `name, kind index, floor, x0, z0, x1, z1` |
| `SOLIDS` | `floor, material index, x0, z0, x1, z1, y0, y1` (pre-split walls + door lintels) |
| `OPENINGS` | `floor, axis (0 = wall along X, 1 = wall along Z), band start, u centre, width, height, kind` (0 door, 1 cell gate, 2 open junction, 3 welded gate bay) |
| `WINDOWS` | `floor, side (0 W, 1 E, 2 N, 3 S), u centre, width, sill, height, kind` (0 sash, 1 barred, 2 escape) |
| `STEPS` | `floor, x0, z0, x1, z1, y0, y1` solid stair blocks |

Also exported: `BUILDING_X0/X1 = 0/52`, `BUILDING_Z0/Z1 = -22/22`, `SHELL = 0.6`,
`WALL = 0.6`, `IN_X0/IN_X1 = 0.6/51.4`, `IN_Z0/IN_Z1 = -21.4/21.4`,
`FLOOR_BASEMENT/GROUND/UPPER = -4/0/4`, `STOREY_CLEAR = 3.6`, `SLAB = 0.4`,
`STAIR_MAIN_RECT/HOLE`, `STAIR_BASE_RECT/HOLE`.

## Scene and coordinate plan

- Main scene: `scenes/level_01_asylum.tscn`; project title **Mercer Syndrome — St. Jude Asylum**.
- The complex occupies **X = -35…52, Z = -22…22**: a fenced **35 × 44 m night yard** (X < 0) and a
  hermetic **52 × 44 m** asylum block (X = 0…52).
- Floors: basement **Y = -4**, ground **Y = 0**, upper **Y = 4**. Clear storey height **3.6 m**,
  structural slab **0.4 m**, all walls (exterior shell and partitions) **0.6 m**. Roof deck
  7.8…8.2 m plus a 0.6 m parapet: **no sightline to empty sky** anywhere indoors.
- **85 rooms / 5793 m²** of clear floor: ground 30 rooms (1932 m²), upper 32 (1915 m²), basement 23
  (1946 m²). Corridors are **3.5 m** wide; cells are **4.4 × 3.4 m**; ceilings are 3.6 m everywhere.
- **Intake (`lobby`, 16 × 18 m):** four concrete columns, an enterable U-shaped reception desk (the
  east side is open, so the player can walk behind it), CRTs facing the clerk chairs with keyboards,
  phones and folder stacks resting on `y = 1.10` counter tops, the flat enamel sign
  `ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH`, three closed two-slope canvas tents
  (3.8 × 2.8 × 2.2 m) with folded-back flaps, cots, IV stands, field crates and lanterns, bench rows,
  an overturned gurney, crutches, cooler and privacy screen.
- **Gate vestibule:** 7.2 × 3.4 m double courtyard gates welded shut with I-beams, warning placard,
  sparks and a rain puddle just inside.
- **Cell blocks:** 12 cells (ground `cell_01…06`, upper `cell_07…12`) along two long corridors with
  overhead steam mains, caged lamps and every barred gate thrown wide open. Each cell has a
  floor-bolted steel cot with mattress/pillow/blanket, stool, basin with mirror, stainless toilet,
  radiator and a barred window onto the yard.
- **Ground-floor departments:** surgery 8.4 × 7.7 m (tiled, two restraint tables, multi-arm shadowless
  lamps, chrome instrument trolleys, oxygen cylinders, glass cabinets), ECT 6.3 × 8.4 m (restraint
  chair, generator cabinet with dials and dangling cables, couch, screens), morgue 8.4 × 9 m (two
  refrigerated drawer banks, two draining autopsy tables, balance scale, specimen jar shelves),
  boiler/generator hall 10 × 11.4 m (two riveted 3.35 m steam boilers with service ladders, steam
  header, gas main with red valves, diesel generator, transformer cabinets), plus laundry, canteen
  with a grated serving hatch, shower block and the main stair hall 7.0 × 7.7 m.
- **Main stair:** 22 solid treads (11 per flight, 0.18 m rise, 0.28 m going) with a half landing at
  Y = 2.0, pipe handrails, landing guard and an upper-floor guard around the 5.0 × 6.1 m ceiling cut;
  the upper room `stair_hall_u` has the matching floor cut, so the route is physically open.
  A second flight in `basement_stair` (ground) drops through the `b_stair_hall` ceiling cut to the
  basement block.
- **Upper floor:** `hv_breach` high-voltage accident zone (three torn-open cabinets, charred cable
  ends, roof leak with a puddle, gas main with valves, tipped mop bucket, `HIGH VOLTAGE` placard),
  Dr. Rizor's and Dr. Chen's offices (desks, leather chairs, bookcases, cork boards, correctly
  oriented CRTs, desk lamps), pharmacy `BATCH #409-B`, the sealed Project ViJuda lab, observation
  wards, archive and the escape window at the corridor end (`make_escape_bent_bars`, torn frame,
  canopy below in the yard).
- **Night yard:** 6.5 m brick fence with barbed-wire crown and a corner guard tower, wrecked
  ambulance, dumpsters, concrete barricades, crates, cordon stakes, puddles, pole floodlights and
  rain — every sightline closes on fence or building.
- Player spawn: **(2.0, 0.02, 5.5)** inside the gate vestibule, facing **+X** into the intake.

## Build pipeline (`scripts/build_asylum_level.gd`)

`build_level()` replaces `GeneratedAsylum` and then runs fourteen steps **in this order**:

1. `_prepare_materials` / `_prepare_batches` — one `SurfaceTool` per material key.
2. `_load_plan` — rooms become dictionaries with `floor_y` and `ceiling_y`.
3. `_build_exterior_shell` + `_build_facade` — 0.6 m envelope from the basement footing to the roof,
   with every window and the welded gate bay cut out; roof deck and parapet seal the sky.
4. `_build_plan_solids` — pre-split interior walls and lintels from `SOLIDS`.
5. `_build_floors_and_ceilings` — `_slab_with_hole` punches the stair shafts.
6. `_build_staircases` — `STEPS` blocks plus pipe railings.
7. `_build_openings_and_windows` — cell gates (±1.18 m), door assemblies, `make_welded_gate`, window
   grilles, escape bars, cell number plates, room plaques.
8. `_build_room_dressing` — one `_dress_*` function per room kind (24 kinds, all handled).
9. `_build_graffiti` — slogan quads only on walls proven free of doors and windows.
10. `_build_micro_debris` — corridor floor decals and paper trails.
11. `_build_lighting` — flush fluorescent fixtures and their omni lights.
12. `_build_yard` — ground slab, fence, tower, ambulance, dumpsters, puddles, floodlights, canopy.
13. `_flush_architecture` — one merged `MeshInstance3D` per material (shadow casting off) plus a
    single `StaticBody3D` shell collider built from the recorded box specs.

Rules when editing:

- Geometry only enters the world through `_box(key, centre, size, collide)`. It batches into
  `SurfaceTool`; never create a `CSGCombiner3D` or one `MeshInstance3D` per wall.
- Props enter through `_add_prop` / `_add_prop_at`, which set the transform, parent them to
  `Props` and immediately run `PropFactory.combine_mesh_children()` to collapse their surfaces.
- Placement helpers: `_wall_point(room, side, u, inset)`, `_wall_yaw(side)`, `_scatter` (MultiMesh
  litter at `floor_y + 0.005`), `_paper_pile`, `_add_wall_decal`, `_add_floor_decal`, `_add_pipe_prop`,
  `_add_sign_panel`, `_attach_fixture`, `_new_omni`, `_add_spark_emitter`.
- Two runtime effects live here and nowhere else: `_update_flicker` (one dying ballast in
  `corr_nc_1`) and `_update_lightning` (stepped storm flash through `_lightning_light`).

## `scripts/prop_factory.gd`

`extends RefCounted`, ~124 `make_*` builders. Core helpers: `box_piece(parent, size, position,
material, rotation := Vector3.ZERO, cast_shadow := false, piece_name := ...)` — **the fourth argument
is a `Material`**, wrap a colour with `_color_mat(color)` — plus `box_mesh()`, `_box_mesh()`,
`make_tile_grid()`, `make_pipe_run(points, radius, material, flange_material, flange_spacing)`,
`make_hanging_wire()`, `make_scatter_field(kind, count, seed, area)` and `combine_mesh_children()`,
which batches mesh surfaces by material while keeping collision children intact.

Props are rooted at their support surface (floor contact, or the exact table/desk top). Never orient
with `Basis(Vector3(...))`: use `Basis.looking_at(direction.normalized(), Vector3.UP)` or a
`Vector3(0, -angle, 0)` rotation. Use `Mesh.PRIMITIVE_TRIANGLES` only. Keep seeds deterministic.

## `scripts/procedural_materials.gd`

Cached PBR materials (`Materials.*`) and in-memory textures: `grime_decal_texture()`,
`graffiti_decal_texture(text, seed, mirror)` (spray-noise glyphs for `RIOT`, `VIJUDA`, `409-B`,
`WAKE UP`, `NO ESCAPE`) and `flashlight_gobo()`. The palette is deliberately mid-grey rather than
mirror-black: concrete, plaster and linoleum sit at `roughness = 0.85` with
`uv1_scale = Vector3(3, 3, 3)`, metals around `Color(0.55, 0.58, 0.60)`, mattresses
`Color(0.72, 0.70, 0.66)`. Add new materials here, never inline in the builder.

## `scripts/player_controller.gd` and `shaders/vhs_atmosphere.gdshader`

Movement, crouch, sprint, jump, flashlight and head motion only — **no audio code**; any future sound
system is a separate script. The shader adds restrained grain, vignette, chromatic offset and
scanlines; keep distortion low enough to keep navigation readable.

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

1. `.tscn` AABBs are strictly six comma-separated floats — `AABB(-20, -2, -9, 40, 8, 18)`. Inside
   `.gd` files always use `AABB(Vector3(...), Vector3(...))`, never six numbers.
2. Never call `surface_get_primitive_type()`; use `Mesh.PRIMITIVE_TRIANGLES`.
3. Strict GDScript 4 typing: const arrays are `Array[float]` / `Array[Vector3]`, never
   `PackedFloat32Array(...)`; use `absf()` / `absi()`, never untyped `abs()`; every size constant
   lives at the top of the file. Never assign to `_` (it is not a variable in GDScript).
4. Perfect tabs and scope — no variable may slide into a nested block.
5. No floating props: every prop's Y equals its support surface (floor at `floor_y`, litter at
   `floor_y + 0.005`, table-top props on the exact top height). No wall holes, no gaps to the sky.
6. The player controller contains zero audio code.
7. Run `python3 tools/self_check.py` before committing (see below).

## Adding actors and stealth systems

1. Put actors under a dedicated `Actors` node or separate scene; use `CharacterBody3D`.
2. Keep runtime state out of the procedural builder; signal between focused gameplay systems.
3. Add navigation only once the walkable route is stable. Keep actor/gameplay collision separate from
   the `AsylumShellCollision` body.
4. For line of sight, raycast against the shell collider and door/window geometry; add occluders only
   when profiling demonstrates a need.
5. Preserve the corridor centre lane; put interactables in room pockets or against walls.

## Visual and performance notes

- Forward Plus; SSAO, glow and volumetric fog (density **0.007**) are enabled in the scene.
- Lighting policy: an `OmniLight3D` per fixture with `light_energy = 2.3`, `omni_range = 13.0`,
  `omni_attenuation = 1.35`, on a **5.5 m** grid through every room, mounted flush at
  `ceiling_y - 0.04`; fixtures are skipped over stair cuts. Exactly **four** builder lights cast
  shadows (`lobby`, `cell_cor_north`, `corr_vc_1`, `stair_hall`, plus the first yard floodlight while
  the budget lasts) and the flashlight is the fifth shadow caster. One corridor tube flickers;
  lightning flashes in a stepped sequence every 7–17 s. Volume lighting is what sells the scale —
  keep `ambient_light_energy` at 0.90 and `tonemap_exposure` at 1.25.
- Static meshes are batched twice: architecture into one merged surface per material, props into one
  surface per material by `combine_mesh_children()`. Collision stays as box shapes.
- Particle systems: 180 intake dust, 140 upper dust, 460 yard rain in the scene, plus builder spark
  emitters at the welded gates. Keep visibility AABBs large enough for emission and drift.
- Noise textures, decals and graffiti are created in memory. Do not commit `.godot/`, `.venv/` or
  generated caches. `gdlintrc` raises `max-file-lines` to 7000 for the large procedural modules.

## Validation

1. **First:** `python3 tools/self_check.py` — must print `All self-checks passed.` (exit 0). It checks
   the anti-bug protocol, identifier-scope resolution, call signatures across
   `build_asylum_level.gd` → `prop_factory.gd` / `procedural_materials.gd`, scene constants (AABBs,
   ambient 0.90, exposure 1.25, fog 0.007, no Footsteps node), the audio-free player controller,
   `tools/plan_01_asylum.py --check --verify-data`, that all 24 plan room kinds have a dressing
   branch, and `gdformat --check scripts/*.gd`.
2. `python3 tools/plan_01_asylum.py` regenerates the plan data after layout edits; commit the result.
3. With Godot 4.7.2 installed, run `godot --headless --editor --path . --quit` to import resources and
   catch script errors, then `godot --headless --path . --quit-after 2` as a smoke test. Open the
   scene interactively to check navigation, the stair route to floor 2, room access, lighting and
   particle bounds.
4. `gdformat --check scripts/*.gd` and `gdlint scripts/*.gd` (`gdtoolkit` in `.venv/bin/`) must both
   report no problems. These checks do not replace running the scene in Godot.

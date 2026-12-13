# Mercer Syndrome — St. Jude Asylum

A self-contained Godot Engine 4.7.2 Forward Plus first-person exploration and stealth-thriller
prototype set during the October 22, 2006 riot at St. Jude Asylum. The whole 87 × 44 m site — a
hermetic three-level asylum with **85 rooms** plus a fenced night yard — is generated from typed
GDScript: procedural materials and textures, architecture, medical and prison props, signage, grime,
aerosol graffiti and weather. There is no imported art and **no audio whatsoever**.

## Run

Open the repository in Godot 4.7.2 and run `scenes/level_01_asylum.tscn` (the configured main scene).

**Controls:** WASD move, Space jump, Shift sprint, Ctrl crouch, F toggle the flashlight, Escape
capture or release the mouse.

## How the level is built

The floor plan is compiled rather than hand placed:

```sh
python3 tools/plan_01_asylum.py              # validate the plan and regenerate the data
python3 tools/plan_01_asylum.py --check --verify-data   # CI gate: plan valid + data current
```

`tools/plan_01_asylum.py` owns the layout: 85 non-overlapping rooms on three levels, doors cut into
every shared wall, window cuts on the façades, stair flights and shaft cuts. It proves the plan is
watertight (no wall gaps), walkable (flood fill over the door graph) and fully furnished, then emits
`scripts/level_plan_data.gd`. `scripts/build_asylum_level.gd` turns that data into geometry in a
fourteen-step pipeline and dresses every room at human scale.

## Level overview

- **Intake & sorting (16 × 18 m):** four concrete columns, an enterable U-shaped reception desk (open
  on the east side so you can walk behind it) with CRTs facing the clerk chairs, keyboards, phones and
  dossier stacks sitting exactly on the counter, the flat enamel sign
  `ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH`, three closed two-slope canvas tents with
  folded-back flaps (cots, IV stands, first-aid crates, lanterns inside), bench rows, an overturned
  gurney, discarded crutches, water cooler — and the courtyard gates, welded shut with I-beams that
  still throw sparks, with a rain puddle just inside.
- **Prison-hospital block:** 12 fully furnished cells along two long corridors with overhead steam
  mains, caged lamps and every barred gate thrown wide open. Each cell: floor-bolted steel cot with
  mattress, pillow and blanket, stool, basin with cracked mirror, stainless toilet, radiator and a
  barred window onto the rainy yard. Cell number plates over every gate.
- **Ground-floor departments:** surgery (tiled, two restraint tables, multi-arm shadowless lamps,
  chrome trolleys, oxygen cylinders, glass cabinets), ECT (restraint chair, generator cabinet with
  dials and dangling cables, couch, screens), morgue (two refrigerated drawer banks, draining
  autopsy tables, balance scale, specimen jars), boiler/generator hall 10 × 11.4 m (two riveted
  3.35 m steam boilers with service ladders, steam header, gas main with red valves, diesel
  generator, transformer cabinets), plus laundry, canteen with a grated serving hatch, shower block
  and a 7 × 7.7 m stair hall.
- **Stairs:** 22 solid treads, 11 per flight with a half landing at Y 2.0, pipe handrails and guards,
  a matching cut through the first-floor slab and a guard around the upper opening — a genuinely
  walkable route to floor 2. A second flight drops to the basement tech block.
- **Upper floor:** the high-voltage accident zone (torn-open cabinets, charred cable ends, roof leak
  and puddle, `GAS MAIN` with red valves, tipped mop bucket), Dr. Rizor's and Dr. Chen's offices
  (desks, leather chairs, bookcases, cork boards, desk lamps, CRTs turned to face the chair),
  pharmacy `BATCH #409-B`, the sealed Project ViJuda lab, observation wards, archive — and the escape
  window at the corridor end: frame torn out, bars bent outward, opening over a rain-beaten canopy.
- **Night yard (35 × 44 m):** 6.5 m brick fence crowned with barbed wire, corner guard tower, wrecked
  ambulance, dumpsters, concrete barricades, crates, puddles, pole floodlights, rain and lightning.
  No empty horizon in any direction.
- Micro-detail everywhere: overhead pipes and cable bundles, peeling plaster and hospital wainscot,
  MultiMesh litter (pills, charts, shards, butts, bandages, jars) at floor height, grime and blood
  decals, and real spray-painted graffiti — `RIOT`, `VIJUDA`, `409-B`, `WAKE UP`, `NO ESCAPE`,
  `MERCER LIED` — placed only on walls verified free of doors and windows.

This is an environment prototype rather than a complete stealth game: no characters or enemy AI yet,
and no audio. The player controller is a clean movement/crouch/sprint/flashlight rig.

## Performance

Fluorescent fixtures are flush with the ceiling on a 5.5 m grid through every room at energy 2.3 and
13 m range, but only four of them cast shadows (the rest, plus the flashlight, do not) to keep the
scene inside a 100+ FPS budget on modest hardware such as a GTX 1650. Architecture is merged into one
mesh per material with a single collision body, and every prop's surfaces are batched by material as
it is placed.

## Project structure

- `scenes/level_01_asylum.tscn` — main scene, environment (ambient 0.90, exposure 1.25, fog 0.007),
  player, dust and rain particle systems.
- `tools/plan_01_asylum.py` — the layout compiler and its validation gates.
- `scripts/level_plan_data.gd` — generated plan tables (rooms, wall solids, openings, windows, steps).
- `scripts/build_asylum_level.gd` — the fourteen-step builder: shell, walls, slabs, stairs, openings,
  room dressing, graffiti, debris, lighting, yard, batching.
- `scripts/prop_factory.gd` — ~124 reusable procedural props (cells, medical equipment, boilers,
  tents, gates, ambulance, scatter fields, decal and graffiti quads).
- `scripts/procedural_materials.gd` — cached procedural PBR materials and in-memory textures.
- `scripts/player_controller.gd` — first-person movement, jumping, crouching, sprinting, flashlight,
  head motion. No audio code.
- `shaders/vhs_atmosphere.gdshader` — restrained grain, vignette, chromatic offset, scanlines.
- `tools/self_check.py` — the pre-commit gate.
- `gdlintrc` — gdlint configuration (`max-file-lines: 7000` for the large procedural modules).

See [AGENTS.md](AGENTS.md) for the coordinate plan, build order, anti-bug protocol and extension
guidance.

## Validation

Run the automated gate first — it must print `All self-checks passed.`:

```sh
python3 tools/self_check.py
```

It enforces flat six-float `AABB(...)` in `.tscn` files, no `surface_get_primitive_type()`, no untyped
`abs()`, typed const arrays, identifier-scope resolution (catches typos and scope drift), call
signatures across the builder → prop factory / materials, scene constants (ambient 0.90, exposure
1.25, fog 0.007, no Footsteps node), an audio-free player controller, the plan compiler plus data
freshness, full room-kind coverage of the dressing dispatch, and `gdformat --check scripts/*.gd`.

Layout changes go through the compiler, never the generated file:

```sh
python3 tools/plan_01_asylum.py --check --verify-data
```

With Godot 4.7.2 installed, also run an import pass and a short headless smoke test, then open the
scene interactively to check navigation, the stair route, room access and lighting:

```sh
godot --headless --editor --path . --quit
godot --headless --path . --quit-after 2
```

`gdformat`/`gdlint` live in `.venv/bin/` (gdtoolkit). None of these checks replace running the scene
in Godot.

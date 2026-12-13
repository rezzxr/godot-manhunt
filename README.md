# Mercer Syndrome — St. Jude Asylum

A self-contained Godot Engine 4.7.2 Forward Plus first-person exploration and stealth-thriller prototype, set during the October 22, 2006 riot at St. Jude Asylum. The full 84 × 44 m complex — hermetic two-storey asylum plus fenced night yard — its procedural materials, props, grime, aerosol graffiti, and atmospheric effects are generated from typed GDScript; the project has no imported art and **no audio assets**.

## Run

Open this repository in Godot 4.7.2 and run `scenes/level_01_asylum.tscn` (the configured main scene).

**Controls:** WASD move, Space jump, Shift sprint, Ctrl crouch, F toggle the flashlight, Escape capture or release the mouse.

## Level overview

- **Wing A — double-height atrium (22 × 26 m, h 9.6):** massive columns, a curved reception desk with three screen-to-player intake CRTs, keyboards, phones and folders, the beam transfer sign `ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH`, three open-entrance army-medical tents with cots, IV stands, monitors and field crates, a grand two-flight stair with steel railings (≥ 2.8 m headroom), a full second-floor gallery, a suspended metal catwalk, and the welded courtyard gates.
- **Wing B — ground floor:** twelve prison-hospital cells (two wide corridors, every barred gate thrown open; cot, sink, toilet, stool and barred window per cell), surgery block with restraints and shadowless lamps, ECT room, morgue with refrigerated drawers, boiler/generator room with giant steam boilers and red-valve mains, laundry and canteen with a grated serving hatch.
- **Wing C — upper floor:** the high-voltage accident zone (open cabinets, charred wires, roof leak with a mirror-black puddle, yellow GAS MAIN), Dr. Rizor's and Dr. Chen's offices, Pharmacy `BATCH #409-B`, the sealed Project ViJuda laboratory, observation wards, and the escape window at the corridor end — frame torn out, bars bent outward, dropping onto a rain-beaten canopy over the yard.
- **Night yard:** 6.5 m brick fence crowned with barbed wire, corner guard tower, abandoned ambulance, transformer substation, dumpsters, concrete barricades, puddles and pole floodlights under cold volumetric fog and rain.
- Procedural steam and gas pipes, hanging wire bundles, hospital wainscot and peeling plaster, MultiMesh micro-debris (pills, charts, shards, cigarette butts, bandages), grime and blood decals, and real spray-painted graffiti: `RIOT`, `VIJUDA`, `409-B`, `WAKE UP`, `NO ESCAPE`.
- Fluorescent fixtures run shadowless at energy 2.4 with only four shadowed key lights plus the flashlight; one corridor tube flickers and lightning flashes outside the windows.

This is an environment prototype rather than a complete stealth game: there are no characters or enemy AI yet, and no audio — the player controller is a clean movement/crouch/sprint/flashlight rig.

## Project structure

- `scenes/level_01_asylum.tscn` — main scene, environment (ambient 0.90, exposure 1.25, fog 0.007), player, and particle systems.
- `scripts/build_asylum_level.gd` — the twelve-step procedural build: hermetic CSG shell, floors, trim, grand stair and catwalk, doors and windows, engineering networks, room dressing, wear and decals, graffiti, lighting, yard, micro-details.
- `scripts/prop_factory.gd` — ~120 reusable procedural meshes and static props (cells, medical equipment, boilers, tents, gates, ambulance, MultiMesh scatter fields, decal and graffiti quads).
- `scripts/procedural_materials.gd` — cached procedural PBR materials and generated in-memory textures (grime decals, spray graffiti, flashlight gobo).
- `scripts/player_controller.gd` — first-person movement, jumping, crouching, sprinting, flashlight, head motion. No audio code.
- `shaders/vhs_atmosphere.gdshader` — subtle grain, vignette, chromatic offset, and scanline modulation.
- `tools/self_check.py` — pre-commit anti-bug gate (see below).
- `gdlintrc` — gdlint configuration (`max-file-lines: 7000` for the two large procedural modules).

See [AGENTS.md](AGENTS.md) for the coordinate plan, generation order, anti-bug protocol, performance notes, and extension guidance.

## Validation

Run the automated self-check first — it must print `All self-checks passed.`:

```sh
python3 tools/self_check.py
```

It enforces the project's anti-bug rules: flat six-float `AABB(...)` constructors in `.tscn` files, no `surface_get_primitive_type()`, no untyped `abs()`, typed const arrays, full identifier-scope resolution (catches typos and scope drift), function-call signature checks across `build_asylum_level.gd` → `prop_factory.gd` / `procedural_materials.gd`, scene constants (ambient 0.90, exposure 1.25, fog 0.007, no Footsteps node), an audio-free player controller, and `gdformat --check scripts/*.gd`.

With Godot 4.7.2 installed, also run an editor/import pass and a short headless main-scene smoke test:

```sh
godot --headless --editor --path . --quit
godot --headless --path . --quit-after 2
```

`gdformat`/`gdlint` live in `.venv/bin/` (gdtoolkit). These checks do not replace running the scene in Godot.

# Mercer Syndrome — St. Jude Asylum

A self-contained Godot Engine 4.7.2 Forward Plus first-person exploration and stealth-thriller prototype, set during the October 22, 2006 riot at St. Jude Asylum. Its two-storey ward, procedural materials, props, grime, graffiti, and atmospheric effects are generated from typed GDScript; the project has no imported art or audio assets.

## Run

Open this repository in Godot 4.7.2 and run `scenes/level_01_asylum.tscn` (the configured main scene).

**Controls:** WASD move, Space jump, Shift sprint, Ctrl crouch, F toggle the flashlight, Escape capture or release the mouse.

## Level overview

- A double-height admissions foyer with temporary triage bays, a damaged reception desk, and a broad stair to the upper ward.
- Two levels of barred ward rooms, with every gate swung wide open. Ground-floor surgery, ECT, dining/day room, and tiled shower cubicles contrast with Dr. Rizor's and Dr. Chen's upper offices, Pharmacy 409-B, sealed records, and a leaking electrical room.
- A low, open broken window creates a jump-and-drop route from the upper ward into the walled rain court; the eastern ground-floor exit remains welded shut.
- Procedural steam pipes, cable trays, medical and office props, water damage, peeling plaster, hand-painted riot graffiti, emergency lighting, rain, dust, volumetric fog, and a restrained VHS-style screen treatment.

This is an environment prototype rather than a complete stealth game: there are no characters or enemy AI yet. The player controller already emits footstep events for future noise and stealth systems and synthesizes its footstep sound at runtime.

## Project structure

- `scenes/level_01_asylum.tscn` — main scene, environment, player, and particle systems.
- `scripts/build_asylum_level.gd` — two-storey procedural architecture, room dressing, lighting, wear, and rain court.
- `scripts/prop_factory.gd` — reusable procedural meshes and static props, including doors, triage equipment, ward furniture, lab items, and paperwork.
- `scripts/procedural_materials.gd` — cached procedural PBR materials and generated in-memory textures.
- `scripts/player_controller.gd` — first-person movement, jumping, crouching, sprinting, flashlight, head motion, and procedural footsteps.
- `shaders/vhs_atmosphere.gdshader` — subtle grain, vignette, chromatic offset, and scanline modulation.

See [AGENTS.md](AGENTS.md) for the coordinate plan, generation order, performance notes, and extension guidance.

## Validation

With Godot 4.7.2 installed, run an editor/import pass and a short headless main-scene smoke test:

```sh
godot --headless --editor --path . --quit
godot --headless --path . --quit-after 2
```

For script formatting and lint checks, use `gdformat --check scripts/*.gd` and `gdlint scripts/*.gd` when `gdtoolkit` is installed. The default `gdlint` 1,000-line limit currently flags the level builder and prop factory; their other default lint checks pass. These checks do not replace running the scene in Godot.

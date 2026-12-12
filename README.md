# Saint Aurelia — Ward 6

A self-contained Godot 4.7.2 Forward Plus first-person psychological-stealth environment set inside a decaying mid-2000s asylum. The level is generated from typed GDScript, procedural PBR textures, `SurfaceTool` / `ArrayMesh` props, and a subtractive CSG architectural shell. No external art or audio assets are required.

## Run

Open this repository root in Godot 4.7.2 and run `scenes/level_01_asylum.tscn` (also configured as the main scene).

**Controls:** WASD move, Shift sprint, Ctrl crouch, F toggle the flashlight, Escape capture/release the mouse.

The first level includes a reception/ward corridor, observation and procedure rooms, a washroom, records and supply spaces, a walled night court under rain, dust motes, volumetric fog, and a restrained VHS-style screen treatment. There are no characters or enemy AI yet; the player controller emits footstep events for future stealth/noise systems.

See [AGENTS.md](AGENTS.md) for the coordinate plan, script responsibilities, performance notes, and guidance for adding actors and stealth mechanics.

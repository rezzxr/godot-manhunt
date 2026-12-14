# Mercer Syndrome — St. Jude Asylum

A Godot 4.7.2 Forward Plus first-person horror prototype set at St. Jude Asylum on October 22,
2006. Level 1 has been rebuilt from a **two-storey ASCII grid**: every character is a 2.5 × 2.5 m
module, each storey is 3.6 m tall, and all walls, floors, ceilings and stair treads are generated at
runtime from the map. There is no CSG and no imported art or audio.

## Run

Open the repository in Godot 4.7.2 and run `scenes/level_01_asylum.tscn`.

**Controls:** WASD move, Space jump, Shift sprint, Ctrl crouch, F toggle flashlight, Escape capture
or release the mouse.

## ASCII map grammar

The maps live directly in `scripts/build_asylum_level.gd` as `FLOOR_1_MAP` and `FLOOR_2_MAP`.
Both maps are 16 columns × 12 rows (40 × 30 m). World coordinates are calculated from the row and
column; the player starts at the `P` module in the intake lobby.

| Cell | Generated content |
| --- | --- |
| `#` | 2.5 m concrete partition wall, 3.6 m high, 0.4 m thick, with collision |
| `W` | Sealed exterior wall module with a sill, barred window and collision |
| `.` | Open, collidable floor tile and sealed ceiling tile |
| `D` | Wide-open doorway with a hinged door leaf |
| `P` | Player spawn in the reception/intake hall |
| `T` | Open-front field tent |
| `R` | Reception counter, CRTs and transfer sign |
| `B` | Cell cot, mattress, pillow, sink and mirror |
| `S` | Operating table and ceiling-mounted shadowless lamp |
| `M` | Morgue refrigerator drawers and stainless section table |
| `K` | Boiler and attached service pipework |
| `L` | Aligned two-module stair run; twenty 0.18 m risers connect storeys |
| `C` | Dr. Rizor / Dr. Chen desk, chair and CRT |
| `X` | High-voltage panel or `BATCH #409-B` crate |

The outside windows face a rainy apron contained by a six-metre brick perimeter fence. One upper-floor
window is broken. Every indoor module receives a floor and ceiling; the stair shaft is the only
intentional floor opening. Triplanar, matte concrete/plaster/tile materials avoid stretched UVs and
wet mirror-like floors. Graffiti appears on partition walls facing walkable cells. The second-floor
map uses `L` in exactly the same cells so its floor stays open above the stairs.

## Main files

- `scenes/level_01_asylum.tscn` — environment, player, flashlight and dust.
- `scripts/build_asylum_level.gd` — ASCII map validation and modular architecture, collision,
  furniture, stair, exterior fence, lighting and graffiti construction.
- `scripts/prop_factory.gd` — reusable procedural furniture and set-dressing meshes.
- `scripts/procedural_materials.gd` — cached PBR materials and in-memory textures.
- `scripts/player_controller.gd` — movement, crouching, sprinting, jumping and flashlight; no audio.
- `tools/self_check.py` — map, coordinate, material and formatting checks.

## Validation

```sh
python3 tools/self_check.py
gdformat --check scripts/*.gd
```

The self-check requires `gdformat` from `gdtoolkit`. With Godot 4.7.2 installed, also run:

```sh
godot --headless --editor --path . --quit
godot --headless --path . --quit-after 2
```

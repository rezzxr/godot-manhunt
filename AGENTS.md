# Contributor notes — St. Jude Asylum

This is a self-contained Godot 4.7.2 Forward Plus project. The level generator is modular ASCII, not
CSG and not a compiler-generated room graph. Keep gameplay logic separate from the environment build.

## Level layout and coordinates

- `scripts/build_asylum_level.gd` owns `FLOOR_1_MAP` and `FLOOR_2_MAP`.
- Each map is 12 rows × 16 columns; each cell is exactly 2.5 × 2.5 m. The building footprint is
  approximately 40 × 30 m. Floors are 3.6 m apart.
- The map origin and cell-centre conversion are in `_cell_center()`. All furniture placement comes
  from the symbol's cell centre; avoid freehand world-space placement in the map dispatch.
- The `L` cells are a matching two-cell stair run. Twenty 0.18 m risers cover a 5 m run. Floor 2
  intentionally omits floor tiles in those cells; ceilings remain closed at both storeys.
- `W` modules make exterior wall panels, sills, grilles and collision. The upper-end broken window is
  the sole exterior opening; the outdoor apron is enclosed by a six-metre brick fence.
- Valid symbols: `# W . D P T R B S M K L C X`. `_validate_maps()` asserts map dimensions,
  perimeter closure and stair alignment.

## Geometry and materials

- Never add `CSGCombiner3D` or boolean subtraction. Generate geometry from `BoxMesh`, `QuadMesh` or
  the reusable procedural props in `prop_factory.gd`.
- `#` wall panels are 2.5 × 3.6 × 0.4 m and collidable. Floor, wall, window and stair collision
  must agree with the visual geometry. Keep upper `L` cells clear for the stair opening.
- Use `Mesh.PRIMITIVE_TRIANGLES` for custom `SurfaceTool` meshes. Orient pipe/cylinder details using
  the two-argument `Basis.looking_at(direction.normalized(), Vector3.UP)` form (guard near-vertical
  directions).
- Walls, plaster, concrete and floor materials must use triplanar mapping and roughness 0.88. Keep
  architecture light enough to read under the scene's ambient energy 0.90 and exposure 1.25.
- Ceiling fixtures mount at `floor_y + 3.55`. Props use their support surface as the root origin;
  tabletop CRTs start at the exact counter/desk top height.
- Graffiti quads belong on `#` faces directed toward adjacent walkable cells, around `floor_y + 1.6`.
- The player controller contains no audio or procedural footstep synthesis.

## Godot syntax and verification

- In `.tscn`, write visibility bounds as `AABB(x, y, z, sx, sy, sz)` (six scalar values).
- In `.gd`, write them as `AABB(Vector3(...), Vector3(...))`.
- Use typed GDScript variables, `absf()` / `absi()`, and proper tab indentation. Do not assign `_`.
- Run `python3 tools/self_check.py` and `gdformat --check scripts/*.gd` before handing off.
- When available, run `godot --headless --editor --path . --quit` and
  `godot --headless --path . --quit-after 2`; static checks cannot replace a Godot parse and runtime
  smoke test.

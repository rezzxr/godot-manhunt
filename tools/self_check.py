#!/usr/bin/env python3
"""Static validation for the two-storey ASCII-grid asylum level."""
from __future__ import annotations

import collections
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILDER = ROOT / "scripts" / "build_asylum_level.gd"
MATERIALS = ROOT / "scripts" / "procedural_materials.gd"
PLAYER = ROOT / "scripts" / "player_controller.gd"
SCENE = ROOT / "scenes" / "level_01_asylum.tscn"
failures: list[str] = []


def check(condition: bool, message: str) -> None:
    if not condition:
        failures.append(message)


def read_maps() -> dict[str, list[str]]:
    text = BUILDER.read_text(encoding="utf-8")
    result: dict[str, list[str]] = {}
    for name in ("FLOOR_1_MAP", "FLOOR_2_MAP"):
        match = re.search(
            rf"const {name}: Array\[String\] = \[(.*?)\n\]", text, flags=re.S
        )
        if match is None:
            failures.append(f"missing {name}")
            continue
        result[name] = re.findall(r'"([#W.DPTRBSMKLCX]+)"', match.group(1))
    return result


def reachable_cells(rows: list[str], start: tuple[int, int]) -> set[tuple[int, int]]:
    pending = collections.deque([start])
    visited = {start}
    while pending:
        row, column = pending.popleft()
        for next_row, next_column in (
            (row - 1, column),
            (row + 1, column),
            (row, column - 1),
            (row, column + 1),
        ):
            if not (0 <= next_row < len(rows) and 0 <= next_column < len(rows[next_row])):
                continue
            if rows[next_row][next_column] in "#W" or (next_row, next_column) in visited:
                continue
            visited.add((next_row, next_column))
            pending.append((next_row, next_column))
    return visited


def main() -> int:
    builder = BUILDER.read_text(encoding="utf-8")
    materials = MATERIALS.read_text(encoding="utf-8")
    player = PLAYER.read_text(encoding="utf-8")
    scene = SCENE.read_text(encoding="utf-8")
    maps = read_maps()

    check("const CELL_SIZE: float = 2.5" in builder, "CELL_SIZE must be 2.5 m")
    check("const FLOOR_HEIGHT: float = 3.6" in builder, "floor height must be 3.6 m")
    check("CSG" not in builder and "CSG" not in scene, "CSG geometry found")
    check("CSGCombiner3D" not in builder and "OPERATION_SUBTRACTION" not in builder,
          "CSG subtraction is forbidden")
    check("uv1_triplanar = true" in materials, "triplanar mapping is not enabled")
    check("material.roughness = 0.88" in materials, "matte material roughness 0.88 is missing")
    check(re.search(r"AABB\(\s*Vector3\(", builder) is not None,
          "GDScript particle bounds must use AABB(Vector3, Vector3)")
    check("AABB(Vector3" not in scene, "scene AABB must use six scalar arguments")
    check("ambient_light_energy = 0.90" in scene, "ambient light must be 0.90")
    check("tonemap_exposure = 1.25" in scene, "tonemap exposure must be 1.25")
    check("Footsteps" not in scene, "obsolete Footsteps node found")
    check(not re.search(r"AudioStream|AudioServer|footstep|noise_synth", player, re.I),
          "player controller must not synthesize audio")
    check("Mesh.PRIMITIVE_TRIANGLES" in (ROOT / "scripts/prop_factory.gd").read_text(encoding="utf-8"),
          "prop mesh builders must use triangles")
    prop_factory = (ROOT / "scripts/prop_factory.gd").read_text(encoding="utf-8")
    check("Mesh.PRIMITIVE_TRIANGLE_STRIP" not in prop_factory, "non-triangle primitive used")
    check("Basis.looking_at(direction.normalized(), Vector3.UP)" in prop_factory,
          "pipe orientation must use two-argument Basis.looking_at")
    check("QuadMesh" in builder and "_build_graffiti" in builder, "wall graffiti is missing")

    expected_symbols = set("#W.DPTRBSMKLCX")
    for name, rows in maps.items():
        check(len(rows) == 12, f"{name} must contain 12 rows")
        check(all(len(row) == 16 for row in rows), f"{name} rows must be 16 cells wide")
        check(all(set(row) <= expected_symbols for row in rows), f"{name} has unknown symbols")
        if len(rows) == 12 and all(len(row) == 16 for row in rows):
            check(set(rows[0]) == {"W"} and set(rows[-1]) == {"W"},
                  f"{name} has an open end wall")
            check(all(row[0] == "W" and row[-1] == "W" for row in rows),
                  f"{name} has an open side wall")
    if "FLOOR_1_MAP" in maps:
        floor1 = "".join(maps["FLOOR_1_MAP"])
        check(floor1.count("P") == 1, "floor 1 must contain exactly one spawn tile")
        check(floor1.count("B") == 8, "floor 1 must have eight bed cells")
        check(floor1.count("T") >= 2, "reception hall needs tents")
        check(floor1.count("R") == floor1.count("S") == floor1.count("M") == floor1.count("K") == 1,
              "floor 1 needs reception, surgery, morgue and boiler cells")
        check(floor1.count("L") == 2, "floor 1 stair footprint must be two adjacent cells")
        if maps["FLOOR_1_MAP"] and "P" in floor1:
            spawn_row = next(index for index, row in enumerate(maps["FLOOR_1_MAP"]) if "P" in row)
            spawn_column = maps["FLOOR_1_MAP"][spawn_row].index("P")
            reachable = reachable_cells(maps["FLOOR_1_MAP"], (spawn_row, spawn_column))
            check(all((row, column) in reachable for row, line in enumerate(maps["FLOOR_1_MAP"])
                      for column, symbol in enumerate(line) if symbol not in "#W"),
                  "floor 1 has unreachable open or furnished cells")
            spawn_x = -20.0 + (spawn_column + 0.5) * 2.5
            spawn_z = -15.0 + (spawn_row + 0.5) * 2.5
            check(f"position = Vector3({spawn_x:.2f}, 0.1, {spawn_z:.2f})" in scene,
                  "scene Player position must match the P cell centre")
    if "FLOOR_2_MAP" in maps:
        floor2 = "".join(maps["FLOOR_2_MAP"])
        check(floor2.count("B") == 4, "floor 2 must have four bed cells")
        check(floor2.count("C") >= 2, "floor 2 needs both curator offices")
        check(floor2.count("X") >= 2, "floor 2 needs electrical and batch storage cells")
        check(floor2.count("L") == 2, "floor 2 stair void must align with floor 1")
        if maps["FLOOR_2_MAP"] and "L" in floor2:
            stair_row = next(index for index, row in enumerate(maps["FLOOR_2_MAP"]) if "L" in row)
            stair_column = maps["FLOOR_2_MAP"][stair_row].index("L")
            reachable = reachable_cells(maps["FLOOR_2_MAP"], (stair_row, stair_column))
            check(all((row, column) in reachable for row, line in enumerate(maps["FLOOR_2_MAP"])
                      for column, symbol in enumerate(line) if symbol not in "#W"),
                  "floor 2 has unreachable open or furnished cells")
    if "FLOOR_1_MAP" in maps and "FLOOR_2_MAP" in maps:
        check(maps["FLOOR_1_MAP"][10] == maps["FLOOR_2_MAP"][10],
              "stair opening must align on both floors")

    for line_number, line in enumerate(scene.splitlines(), start=1):
        if "AABB(" not in line:
            continue
        args = line.split("AABB(", 1)[1].split(")", 1)[0].split(",")
        check(len(args) == 6, f"scene AABB at line {line_number} must have six scalar values")
    for path in (ROOT / "scripts").glob("*.gd"):
        check("surface_get_primitive_type" not in path.read_text(encoding="utf-8"),
              f"forbidden primitive introspection in {path.name}")

    gdformat = shutil.which("gdformat") or str(ROOT / ".venv" / "bin" / "gdformat")
    if not Path(gdformat).exists():
        gdformat = None
    if gdformat:
        result = subprocess.run(
            [gdformat, "--check", *map(str, sorted((ROOT / "scripts").glob("*.gd")))],
            cwd=ROOT,
            text=True,
            capture_output=True,
            check=False,
        )
        check(result.returncode == 0, "gdformat --check scripts/*.gd failed: " + result.stdout + result.stderr)
    else:
        failures.append("gdformat is not installed; install gdtoolkit and rerun the check")

    if failures:
        print("Self-check failures:")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("ASCII maps, scene coordinates, materials, collision policy and gdformat passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

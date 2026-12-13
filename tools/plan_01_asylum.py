#!/usr/bin/env python3
"""Floor-plan compiler for level 01 (St. Jude Asylum).

The asylum is too large to hand-place walls: this tool holds the single source
of truth for the layout (clear-floor rectangles per room, per storey), proves
that the plan is watertight and walkable, and then emits the flat constant
tables that `scripts/build_asylum_level.gd` instantiates:

  * `scripts/level_plan_data.gd`  -- ROOMS, SOLIDS (walls + lintels), OPENINGS,
    WINDOWS, plus the stair-shaft rectangles.

Wall bands are always 0.6 m thick. Adjacent rooms are separated by exactly one
0.6 m band (`room_a.z1 + 0.6 == room_b.z0`), so the emitted wall boxes never
overlap and the interior is fully tiled by rooms + walls (validated below by
rasterisation). Corridors that meet share an edge with no band at all: the
junction stays open, exactly like a real hospital corridor crossing.

Run:
    python3 tools/plan_01_asylum.py            # validate + write the data file
    python3 tools/plan_01_asylum.py --check    # validate only, no write
"""

from __future__ import annotations

import argparse
import subprocess
import tempfile
import math
import sys
from collections import defaultdict, deque
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA_PATH = ROOT / "scripts" / "level_plan_data.gd"

# --- master dimensions -----------------------------------------------------
BUILDING_X0 = 0.0
BUILDING_X1 = 52.0
BUILDING_Z0 = -22.0
BUILDING_Z1 = 22.0
SHELL = 0.6                      # exterior wall thickness
WALL = 0.6                       # interior wall thickness

IN_X0 = BUILDING_X0 + SHELL      # 0.6
IN_X1 = BUILDING_X1 - SHELL      # 51.4
IN_Z0 = BUILDING_Z0 + SHELL      # -21.4
IN_Z1 = BUILDING_Z1 - SHELL      # 21.4

FLOOR_BASEMENT = -4.0
FLOOR_GROUND = 0.0
FLOOR_UPPER = 4.0
STOREY_CLEAR = 3.6               # floor-to-ceiling clear height
SLAB = 0.4                       # structural slab thickness

DOOR_WIDTH = 1.4
DOOR_HEIGHT = 2.45
CELL_DOOR_WIDTH = 1.45
CELL_DOOR_HEIGHT = 2.60
OPENING_WIDTH = 3.0
OPENING_HEIGHT = 3.20

KINDS = [
    "corridor",
    "cell",
    "lobby",
    "vestibule",
    "surgery",
    "ect",
    "morgue",
    "boiler",
    "laundry",
    "canteen",
    "showers",
    "stairwell",
    "office",
    "pharmacy",
    "lab",
    "ward",
    "archive",
    "storage",
    "electrical",
    "mechanical",
    "seclusion",
    "staff",
    "workshop",
    "cold_store",
]

KIND_INDEX = {name: index for index, name in enumerate(KINDS)}


@dataclass
class Room:
    name: str
    kind: str
    floor: int
    x0: float
    z0: float
    x1: float
    z1: float
    door: tuple | None = None      # ("n"|"s"|"e"|"w", offset_from_min, width, height)
    windows: list = field(default_factory=list)


# ---------------------------------------------------------------------------
# Plan definition
# ---------------------------------------------------------------------------
def ground_floor() -> list[Room]:
    rooms = [
        Room("gate_vestibule", "vestibule", 0, 0.6, -9.6, 9.1, 9.6),
        Room("lobby", "lobby", 0, 9.7, -9.0, 25.7, 9.0),
        Room("cell_cor_north", "corridor", 0, 5.6, 10.2, 9.1, 21.4),
        Room("cell_cor_south", "corridor", 0, 5.6, -21.4, 9.1, -10.2),
        Room("cell_01", "cell", 0, 0.6, 10.2, 5.0, 13.6),
        Room("cell_02", "cell", 0, 0.6, 14.2, 5.0, 17.6),
        Room("cell_03", "cell", 0, 0.6, 18.2, 5.0, 21.4),
        Room("cell_04", "cell", 0, 0.6, -21.4, 5.0, -18.2),
        Room("cell_05", "cell", 0, 0.6, -17.6, 5.0, -14.2),
        Room("cell_06", "cell", 0, 0.6, -13.6, 5.0, -10.2),
        Room("surgery", "surgery", 0, 9.7, 9.6, 18.1, 17.3),
        Room("stair_hall", "stairwell", 0, 18.7, 9.6, 25.7, 17.3),
        Room("canteen", "canteen", 0, 9.7, -17.3, 19.7, -9.6),
        Room("showers", "showers", 0, 20.3, -17.3, 25.7, -9.6),
        Room("corr_nc_1", "corridor", 0, 9.7, 17.9, 26.3, 21.4),
        Room("corr_sc_1", "corridor", 0, 9.7, -21.4, 26.3, -17.9),
        Room("corr_vc_1", "corridor", 0, 26.3, -21.4, 29.8, 21.4),
        Room("boiler", "boiler", 0, 30.4, 5.9, 40.4, 17.3),
        Room("morgue", "morgue", 0, 30.4, -3.7, 40.4, 5.3),
        Room("laundry", "laundry", 0, 30.4, -12.6, 40.4, -4.3),
        Room("basement_stair", "stairwell", 0, 30.4, -17.3, 40.4, -13.2),
        Room("corr_nc_2", "corridor", 0, 29.8, 17.9, 41.0, 21.4),
        Room("corr_sc_2", "corridor", 0, 29.8, -21.4, 41.0, -17.9),
        Room("corr_vc_2", "corridor", 0, 41.0, -21.4, 44.5, 21.4),
        Room("records", "archive", 0, 45.1, 5.9, 51.4, 17.3),
        Room("ect", "ect", 0, 45.1, -3.1, 51.4, 5.3),
        Room("supply", "storage", 0, 45.1, -11.5, 51.4, -3.7),
        Room("workshop", "workshop", 0, 45.1, -17.3, 51.4, -12.1),
        Room("corr_nc_3", "corridor", 0, 44.5, 17.9, 51.4, 21.4),
        Room("corr_sc_3", "corridor", 0, 44.5, -21.4, 51.4, -17.9),
    ]
    return rooms


def upper_floor() -> list[Room]:
    return [
        Room("upper_west_hall", "corridor", 1, 0.6, -9.6, 9.1, 9.6),
        Room("day_room", "ward", 1, 9.7, -9.0, 18.1, 9.0),
        Room("group_therapy", "ward", 1, 18.7, -9.0, 25.7, 9.0),
        Room("cell_cor_north_u", "corridor", 1, 5.6, 10.2, 9.1, 21.4),
        Room("cell_cor_south_u", "corridor", 1, 5.6, -21.4, 9.1, -10.2),
        Room("cell_07", "cell", 1, 0.6, 10.2, 5.0, 13.6),
        Room("cell_08", "cell", 1, 0.6, 14.2, 5.0, 17.6),
        Room("cell_09", "cell", 1, 0.6, 18.2, 5.0, 21.4),
        Room("cell_10", "cell", 1, 0.6, -21.4, 5.0, -18.2),
        Room("cell_11", "cell", 1, 0.6, -17.6, 5.0, -14.2),
        Room("cell_12", "cell", 1, 0.6, -13.6, 5.0, -10.2),
        Room("hv_breach", "electrical", 1, 9.7, 9.6, 18.1, 17.3),
        Room("stair_hall_u", "stairwell", 1, 18.7, 9.6, 25.7, 17.3),
        Room("rizor_office", "office", 1, 9.7, -17.3, 18.1, -9.6),
        Room("chen_office", "office", 1, 18.7, -17.3, 25.7, -9.6),
        Room("corr_nc_1_u", "corridor", 1, 9.7, 17.9, 26.3, 21.4),
        Room("corr_sc_1_u", "corridor", 1, 9.7, -21.4, 26.3, -17.9),
        Room("corr_vc_1_u", "corridor", 1, 26.3, -21.4, 29.8, 21.4),
        Room("pharmacy", "pharmacy", 1, 30.4, 12.2, 40.4, 17.3),
        Room("vijuda_lab", "lab", 1, 30.4, 5.9, 40.4, 11.6),
        Room("observation", "ward", 1, 30.4, -3.7, 40.4, 5.3),
        Room("archive", "archive", 1, 30.4, -12.6, 40.4, -4.3),
        Room("mech_room", "mechanical", 1, 30.4, -17.3, 40.4, -13.2),
        Room("corr_nc_2_u", "corridor", 1, 29.8, 17.9, 41.0, 21.4),
        Room("corr_sc_2_u", "corridor", 1, 29.8, -21.4, 41.0, -17.9),
        Room("corr_vc_2_u", "corridor", 1, 41.0, -21.4, 44.5, 21.4),
        Room("staff_dorm", "staff", 1, 45.1, 5.9, 51.4, 17.3),
        Room("seclusion_1", "seclusion", 1, 45.1, -3.1, 51.4, 5.3),
        Room("seclusion_2", "seclusion", 1, 45.1, -11.5, 51.4, -3.7),
        Room("store_b", "storage", 1, 45.1, -17.3, 51.4, -12.1),
        Room("corr_nc_3_u", "corridor", 1, 44.5, 17.9, 51.4, 21.4),
        Room("corr_sc_3_u", "corridor", 1, 44.5, -21.4, 51.4, -17.9),
    ]


def basement() -> list[Room]:
    return [
        Room("b_corr_west", "corridor", -1, 5.6, -21.4, 9.1, 21.4),
        Room("b_corr_mid", "corridor", -1, 9.7, -2.0, 26.3, 1.5),
        Room("b_corr_nc_w", "corridor", -1, 9.7, 17.9, 26.3, 21.4),
        Room("b_corr_sc_w", "corridor", -1, 9.7, -21.4, 26.3, -17.9),
        Room("b_corr_vc_1", "corridor", -1, 26.3, -21.4, 29.8, 21.4),
        Room("b_store_w_n", "storage", -1, 0.6, 10.2, 5.0, 21.4),
        Room("b_store_w_s", "storage", -1, 0.6, -21.4, 5.0, -10.2),
        Room("b_water_tank", "mechanical", -1, 0.6, -9.6, 5.0, 9.6),
        Room("b_workshop", "workshop", -1, 9.7, 2.1, 25.7, 17.3),
        Room("b_archive", "archive", -1, 9.7, -17.3, 25.7, -2.6),
        Room("b_stair_hall", "stairwell", -1, 30.4, -17.3, 40.4, -13.2),
        Room("b_generator", "mechanical", -1, 30.4, -12.6, 40.4, -4.3),
        Room("b_plant", "boiler", -1, 30.4, -3.7, 40.4, 5.3),
        Room("b_boiler", "boiler", -1, 30.4, 5.9, 40.4, 17.3),
        Room("b_corr_nc", "corridor", -1, 29.8, 17.9, 41.0, 21.4),
        Room("b_corr_sc", "corridor", -1, 29.8, -21.4, 41.0, -17.9),
        Room("b_corr_vc_2", "corridor", -1, 41.0, -21.4, 44.5, 21.4),
        Room("b_store_1", "storage", -1, 45.1, 5.9, 51.4, 17.3),
        Room("b_store_2", "storage", -1, 45.1, -3.1, 51.4, 5.3),
        Room("b_store_3", "storage", -1, 45.1, -11.5, 51.4, -3.7),
        Room("b_store_4", "cold_store", -1, 45.1, -17.3, 51.4, -12.1),
        Room("b_corr_nc_3", "corridor", -1, 44.5, 17.9, 51.4, 21.4),
        Room("b_corr_sc_3", "corridor", -1, 44.5, -21.4, 51.4, -17.9),
    ]


STAIR_MAIN = (18.7, 9.6, 25.7, 17.3)      # switchback stair hall (ground + upper)
STAIR_BASE = (30.4, -17.3, 40.4, -13.2)   # straight basement stair


def plan() -> list[Room]:
    rooms = ground_floor() + upper_floor() + basement()
    # resident windows: every cell looks west into the rain-soaked courtyard
    for room in rooms:
        if room.kind == "cell":
            room.windows.append(("w", (room.z1 - room.z0) * 0.5, 1.30, 1.15, 1.30, 1))
    # escape window at the west end of the upper hall: bars bent outward
    for room in rooms:
        if room.name == "upper_west_hall":
            room.windows.append(("w", 6.2, 1.60, 0.90, 1.80, 2))
        if room.name == "records":
            room.windows.append(("e", 5.0, 1.10, 1.35, 1.20, 0))
        if room.name == "staff_dorm":
            room.windows.append(("e", 5.0, 1.10, 1.35, 1.20, 0))
        if room.name == "day_room":
            room.windows.append(("n", 3.0, 1.20, 1.40, 1.20, 0))
    # explicit doors where the automatic choice would be poor
    explicit = {
        # wide openings into the lobby / corridors
        "lobby": ("w", 6.0, OPENING_WIDTH, OPENING_HEIGHT),
        "gate_vestibule": ("n", 7.35, 1.6, 2.6),
        "surgery": ("n", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "canteen": ("n", 6.0, DOOR_WIDTH, DOOR_HEIGHT),
        "boiler": ("n", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "morgue": ("w", 2.5, DOOR_WIDTH, DOOR_HEIGHT),
        "laundry": ("w", 2.5, DOOR_WIDTH, DOOR_HEIGHT),
        "basement_stair": ("w", 1.2, 1.2, DOOR_HEIGHT),
        "stair_hall": ("n", 1.4, 1.3, DOOR_HEIGHT),
        "stair_hall_u": ("n", 3.6, 1.3, DOOR_HEIGHT),
        "hv_breach": ("n", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "rizor_office": ("s", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "chen_office": ("s", 3.6, DOOR_WIDTH, DOOR_HEIGHT),
        "pharmacy": ("n", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "vijuda_lab": ("n", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "observation": ("w", 4.5, DOOR_WIDTH, DOOR_HEIGHT),
        "archive": ("w", 4.2, DOOR_WIDTH, DOOR_HEIGHT),
        "mech_room": ("w", 2.0, 1.2, DOOR_HEIGHT),
        "day_room": ("w", 4.5, DOOR_WIDTH, DOOR_HEIGHT),
        "group_therapy": ("e", 4.5, DOOR_WIDTH, DOOR_HEIGHT),
        "records": ("w", 6.0, DOOR_WIDTH, DOOR_HEIGHT),
        "ect": ("w", 4.2, DOOR_WIDTH, DOOR_HEIGHT),
        "supply": ("w", 3.9, DOOR_WIDTH, DOOR_HEIGHT),
        "workshop": ("w", 2.6, DOOR_WIDTH, DOOR_HEIGHT),
        "staff_dorm": ("w", 6.0, DOOR_WIDTH, DOOR_HEIGHT),
        "seclusion_1": ("w", 4.2, 1.2, DOOR_HEIGHT),
        "seclusion_2": ("w", 3.9, 1.2, DOOR_HEIGHT),
        "store_b": ("w", 2.6, DOOR_WIDTH, DOOR_HEIGHT),
        "b_store_w_n": ("e", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "b_store_w_s": ("e", -5.0 + 6.4, DOOR_WIDTH, DOOR_HEIGHT),
        "b_water_tank": ("e", 6.0, DOOR_WIDTH, DOOR_HEIGHT),
        "b_workshop": ("n", 6.0, DOOR_WIDTH, DOOR_HEIGHT),
        "b_archive": ("s", 6.0, DOOR_WIDTH, DOOR_HEIGHT),
        "b_stair_hall": ("w", 1.2, 1.2, DOOR_HEIGHT),
        "b_generator": ("w", 4.0, DOOR_WIDTH, DOOR_HEIGHT),
        "b_plant": ("w", 4.5, DOOR_WIDTH, DOOR_HEIGHT),
        "b_boiler": ("w", 5.0, DOOR_WIDTH, DOOR_HEIGHT),
        "b_store_1": ("w", 6.0, DOOR_WIDTH, DOOR_HEIGHT),
        "b_store_2": ("w", 4.2, DOOR_WIDTH, DOOR_HEIGHT),
        "b_store_3": ("w", 3.9, DOOR_WIDTH, DOOR_HEIGHT),
        "b_store_4": ("w", 2.6, DOOR_WIDTH, DOOR_HEIGHT),
    }
    for room in rooms:
        if room.name in explicit:
            room.door = explicit[room.name]
    return rooms


# ---------------------------------------------------------------------------
# Geometry helpers
# ---------------------------------------------------------------------------
def rect_area(room: Room) -> float:
    return max(0.0, room.x1 - room.x0) * max(0.0, room.z1 - room.z0)


def overlap(a0: float, a1: float, b0: float, b1: float) -> float:
    return max(0.0, min(a1, b1) - max(a0, b0))


def side_axis(side: str) -> tuple[str, float]:
    """Return (axis, coordinate) for a wall side of a room."""
    return {"w": ("x", 0.0), "e": ("x", 1.0), "n": ("z", 0.0), "s": ("z", 1.0)}[side]


def room_side_span(room: Room, side: str) -> tuple[float, float]:
    if side in ("n", "s"):
        return room.x0, room.x1
    return room.z0, room.z1


def room_side_line(room: Room, side: str) -> float:
    return {
        "w": room.x0,
        "e": room.x1,
        "n": room.z0,
        "s": room.z1,
    }[side]


def band_for(room: Room, side: str) -> tuple[float, float]:
    """Wall band immediately outside `side` of `room`."""
    if side in ("w", "n"):
        line = room_side_line(room, side)
        return line - WALL, line
    line = room_side_line(room, side)
    return line, line + WALL


def side_normal_sign(side: str) -> float:
    return -1.0 if side in ("w", "n") else 1.0


# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
def validate_rects(rooms: list[Room]) -> list[str]:
    problems: list[str] = []
    by_floor: dict[int, list[Room]] = defaultdict(list)
    for room in rooms:
        by_floor[room.floor].append(room)
    for floor, floor_rooms in by_floor.items():
        for index, a in enumerate(floor_rooms):
            if a.x1 <= a.x0 or a.z1 <= a.z0:
                problems.append(f"floor {floor}: {a.name} has non-positive area")
            for b in floor_rooms[index + 1 :]:
                if (
                    overlap(a.x0, a.x1, b.x0, b.x1) > 1e-6
                    and overlap(a.z0, a.z1, b.z0, b.z1) > 1e-6
                ):
                    problems.append(
                        f"floor {floor}: {a.name} overlaps {b.name} "
                        f"({a.x0},{a.z0},{a.x1},{a.z1}) vs ({b.x0},{b.z0},{b.x1},{b.z1})"
                    )
    return problems


def adjacency(rooms: list[Room]) -> list[tuple[Room, Room, str]]:
    """Rooms separated by exactly one wall band (gap 0.6)."""
    result: list[tuple[Room, Room, str]] = []
    by_floor: dict[int, list[Room]] = defaultdict(list)
    for room in rooms:
        by_floor[room.floor].append(room)
    for floor, floor_rooms in by_floor.items():
        for a in floor_rooms:
            for b in floor_rooms:
                if a is b:
                    continue
                # b north of a
                if (
                    abs((b.z0 - a.z1) - WALL) < 1e-6
                    and overlap(a.x0, a.x1, b.x0, b.x1) > 1e-6
                ):
                    result.append((a, b, "n"))
    return result


def compute_walls(rooms: list[Room]) -> list[tuple[int, str, float, float, float]]:
    """Return wall segments: (floor, axis, band_start, u0, u1).

    axis 'z' -> wall runs along X at constant Z band [band_start, band_start+WALL];
    axis 'x' -> wall runs along Z at constant X band.
    """
    segments: dict[tuple, list[tuple[float, float]]] = defaultdict(list)
    by_floor: dict[int, list[Room]] = defaultdict(list)
    for room in rooms:
        by_floor[room.floor].append(room)

    for floor, floor_rooms in by_floor.items():
        for room in floor_rooms:
            for side in ("n", "s", "w", "e"):
                line = room_side_line(room, side)
                exterior = (
                    (side == "w" and abs(line - IN_X0) < 1e-6)
                    or (side == "e" and abs(line - IN_X1) < 1e-6)
                    or (side == "n" and abs(line - IN_Z0) < 1e-6)
                    or (side == "s" and abs(line - IN_Z1) < 1e-6)
                )
                if exterior:
                    continue
                axis = "z" if side in ("n", "s") else "x"
                band0 = band_for(room, side)[0]
                span0, span1 = room_side_span(room, side)
                segments[(floor, axis, round(band0, 4))].append((span0, span1))

    merged: list[tuple[int, str, float, float, float]] = []
    for (floor, axis, band0), spans in segments.items():
        spans.sort()
        current = list(spans[0])
        for start, end in spans[1:]:
            if start <= current[1] + 1e-6:
                current[1] = max(current[1], end)
            else:
                merged.append((floor, axis, band0, current[0], current[1]))
                current = [start, end]
        merged.append((floor, axis, band0, current[0], current[1]))
    merged.sort()
    return merged


def compute_corners(walls) -> list[tuple]:
    """Fill the 0.6 x 0.6 squares where two perpendicular wall bands meet.

    Room edges rarely line up across a junction, so a vertical band can stop
    exactly where a horizontal band ends and leave a 0.6 m square open to the
    next room. Every such junction square is emitted as a solid.
    """
    verticals = [w for w in walls if w[1] == "x"]
    horizontals = [w for w in walls if w[1] == "z"]
    fillers: list[tuple] = []
    for floor, _axis, bx0, bz0, bz1 in verticals:
        bx1 = bx0 + WALL
        for other_floor, _oaxis, bz, bx_min, bx_max in horizontals:
            if other_floor != floor:
                continue
            if overlap(bx0, bx1, bx_min, bx_max) <= 1e-6:
                continue
            if overlap(bz0, bz1, bz, bz + WALL) <= 1e-6:
                continue
            # already covered by the horizontal band?
            if bx_min - 1e-6 <= bx0 and bx_max + 1e-6 >= bx1:
                continue
            # already covered by the vertical band?
            if bz0 - 1e-6 <= bz and bz1 + 1e-6 >= bz + WALL:
                continue
            fillers.append((floor, bx0, bz, bx1, bz + WALL))
    unique = sorted(set(fillers))
    return unique


def wall_exists(
    walls: list[tuple[int, str, float, float, float]], floor: int, axis: str,
    band0: float, u: float
) -> bool:
    for f, ax, b0, u0, u1 in walls:
        if f == floor and ax == axis and abs(b0 - band0) < 1e-6 and u0 - 1e-6 <= u <= u1 + 1e-6:
            return True
    return False


def validate_coverage(rooms: list[Room], walls) -> list[str]:
    """Rasterise: interior must be covered by rooms or wall bands."""
    problems: list[str] = []
    by_floor: dict[int, list[Room]] = defaultdict(list)
    for room in rooms:
        by_floor[room.floor].append(room)
    step = 0.15
    z = IN_Z0 + step * 0.5
    uncovered: dict[int, list[tuple[float, float]]] = defaultdict(list)
    while z < IN_Z1 - 1e-6:
        x = IN_X0 + step * 0.5
        while x < IN_X1 - 1e-6:
            for floor, floor_rooms in by_floor.items():
                inside = any(
                    room.x0 <= x <= room.x1 and room.z0 <= z <= room.z1
                    for room in floor_rooms
                )
                if inside:
                    continue
                in_wall = False
                for f, axis, b0, u0, u1 in walls:
                    if f != floor:
                        continue
                    if axis == "z":
                        if b0 <= z <= b0 + WALL and u0 <= x <= u1:
                            in_wall = True
                            break
                    elif b0 <= x <= b0 + WALL and u0 <= z <= u1:
                        in_wall = True
                        break
                if not in_wall:
                    uncovered[floor].append((x, z))
            x += step
        z += step
    for floor, points in uncovered.items():
        sample = ", ".join(f"({px:.1f},{pz:.1f})" for px, pz in points[:6])
        problems.append(
            f"floor {floor}: {len(points)} uncovered raster points e.g. {sample}"
        )
    return problems


def resolve_doors(
    rooms: list[Room], walls
) -> tuple[list[tuple[int, str, float, float, float, float, int]], list[str]]:
    """Pick one door per non-corridor room, plus corridor junction openings."""
    problems: list[str] = []
    doors: list[tuple[int, str, float, float, float, float, int]] = []
    corridors = [r for r in rooms if r.kind in ("corridor", "vestibule", "lobby")]
    by_floor: dict[int, list[Room]] = defaultdict(list)
    for room in rooms:
        by_floor[room.floor].append(room)

    def door_kind(room: Room) -> int:
        return 1 if room.kind == "cell" else 0

    def emit(room: Room, side: str, offset: float, width: float, height: float) -> None:
        axis = "z" if side in ("n", "s") else "x"
        band0 = band_for(room, side)[0]
        span0, span1 = room_side_span(room, side)
        u = span0 + offset
        if not (span0 + width * 0.5 - 1e-6 <= u <= span1 - width * 0.5 + 1e-6):
            problems.append(f"{room.name}: door on {side} at {u:.2f} outside wall span")
            return
        if not wall_exists(walls, room.floor, axis, band0, u):
            problems.append(f"{room.name}: door on {side} at {u:.2f} has no wall to cut")
            return
        if not wall_exists(walls, room.floor, axis, band0, u - width * 0.5 + 0.02) or not wall_exists(
            walls, room.floor, axis, band0, u + width * 0.5 - 0.02
        ):
            problems.append(f"{room.name}: door on {side} overhangs the wall end")
            return
        doors.append((room.floor, axis, band0, u, width, height, door_kind(room)))

    for room in rooms:
        if room.kind == "corridor":
            continue
        if room.door is not None:
            side, offset, width, height = room.door
            if offset < 0:
                span0, span1 = room_side_span(room, side)
                offset = (span1 - span0) + offset
            emit(room, side, offset, width, height)
            continue
        # automatic door: face the corridor with the longest shared wall
        best = None
        for side in ("n", "s", "w", "e"):
            axis = "z" if side in ("n", "s") else "x"
            band0 = band_for(room, side)[0]
            span0, span1 = room_side_span(room, side)
            for corridor in corridors:
                if corridor.floor != room.floor:
                    continue
                if side in ("n", "s"):
                    shared = overlap(room.x0, room.x1, corridor.x0, corridor.x1)
                    touching = abs(corridor.z1 - band0) < 1e-6 or abs(corridor.z0 - (band0 + WALL)) < 1e-6
                else:
                    shared = overlap(room.z0, room.z1, corridor.z0, corridor.z1)
                    touching = abs(corridor.x1 - band0) < 1e-6 or abs(corridor.x0 - (band0 + WALL)) < 1e-6
                if not touching or shared < 1.2:
                    continue
                if best is None or shared > best[0]:
                    best = (shared, side, corridor)
        if best is None:
            problems.append(f"{room.name}: no corridor to open a door into")
            continue
        shared, side, corridor = best
        span0, span1 = room_side_span(room, side)
        c0 = corridor.x0 if side in ("n", "s") else corridor.z0
        c1 = corridor.x1 if side in ("n", "s") else corridor.z1
        start = max(span0, c0)
        end = min(span1, c1)
        width = min(CELL_DOOR_WIDTH if room.kind == "cell" else DOOR_WIDTH, max(1.0, (end - start) - 1.0))
        height = CELL_DOOR_HEIGHT if room.kind == "cell" else DOOR_HEIGHT
        center = (start + end) * 0.5
        emit(room, side, center - span0, width, height)

    # corridor junctions: full-height openings through the shared wall bands
    for a in corridors:
        for b in corridors:
            if a is b or b.floor != a.floor:
                continue
            if a.kind != "corridor":
                continue
            for side in ("n", "s", "w", "e"):
                band0 = band_for(a, side)[0]
                axis = "z" if side in ("n", "s") else "x"
                span0, span1 = room_side_span(a, side)
                if side in ("n", "s"):
                    touching = abs(b.z0 - (band0 + WALL)) < 1e-6 or abs(b.z1 - band0) < 1e-6
                    shared = overlap(a.x0, a.x1, b.x0, b.x1)
                    b0, b1 = b.x0, b.x1
                else:
                    touching = abs(b.x0 - (band0 + WALL)) < 1e-6 or abs(b.x1 - band0) < 1e-6
                    shared = overlap(a.z0, a.z1, b.z0, b.z1)
                    b0, b1 = b.z0, b.z1
                if not touching or shared < 1.0:
                    continue
                if b.kind == "corridor" and shared >= 2.0:
                    start = max(span0, b0)
                    end = min(span1, b1)
                    width = end - start
                    center = (start + end) * 0.5
                    if width >= 1.0 and width <= 4.2:
                        doors.append(
                            (a.floor, axis, band0, center, width, OPENING_HEIGHT, 2)
                        )
    # de-duplicate openings (each junction is added from both sides)
    unique: dict[tuple, tuple] = {}
    for door in doors:
        floor, axis, band0, u, width, height, kind = door
        key = (floor, axis, round(band0, 3), round(u, 3), round(width, 3))
        unique[key] = door
    return list(unique.values()), problems


def validate_openings(walls, openings) -> list[str]:
    problems = []
    for floor, axis, band0, u, width, height, kind in openings:
        if not wall_exists(walls, floor, axis, band0, u):
            problems.append(f"opening {kind} at floor {floor} {axis} {band0:.2f}/{u:.2f} misses its wall")
    return problems


def validate_connectivity(rooms: list[Room], openings) -> list[str]:
    """BFS over floors: rooms connected through openings, stair halls link storeys."""
    problems: list[str] = []
    # map each opening to the two rooms it joins
    def rooms_at(floor: int, axis: str, band0: float, u: float) -> list[Room]:
        found = []
        for room in rooms:
            if room.floor != floor:
                continue
            if axis == "z":
                if (
                    abs(room.z1 - band0) < 1e-6 or abs(room.z0 - (band0 + WALL)) < 1e-6
                ) and room.x0 - 1e-6 <= u <= room.x1 + 1e-6:
                    found.append(room)
            else:
                if (
                    abs(room.x1 - band0) < 1e-6 or abs(room.x0 - (band0 + WALL)) < 1e-6
                ) and room.z0 - 1e-6 <= u <= room.z1 + 1e-6:
                    found.append(room)
        return found

    graph: dict[str, set[str]] = defaultdict(set)
    for floor, axis, band0, u, width, height, kind in openings:
        touching = rooms_at(floor, axis, band0, u)
        for index in range(len(touching)):
            for other in touching[index + 1 :]:
                graph[touching[index].name].add(other.name)
                graph[other.name].add(touching[index].name)
    # stair halls connect storeys
    graph["stair_hall"].add("stair_hall_u")
    graph["stair_hall_u"].add("stair_hall")
    graph["basement_stair"].add("b_stair_hall")
    graph["b_stair_hall"].add("basement_stair")
    # corridor junctions with zero wall band are open
    for a in rooms:
        for b in rooms:
            if a is b or a.floor != b.floor or a.kind != "corridor" or b.kind != "corridor":
                continue
            if (abs(a.x1 - b.x0) < 1e-6 or abs(b.x1 - a.x0) < 1e-6) and overlap(
                a.z0, a.z1, b.z0, b.z1
            ) > 0.5:
                graph[a.name].add(b.name)
                graph[b.name].add(a.name)
            if (abs(a.z1 - b.z0) < 1e-6 or abs(b.z1 - a.z0) < 1e-6) and overlap(
                a.x0, a.x1, b.x0, b.x1
            ) > 0.5:
                graph[a.name].add(b.name)
                graph[b.name].add(a.name)

    start = "lobby"
    seen = {start}
    queue = deque([start])
    while queue:
        name = queue.popleft()
        for neighbor in graph[name]:
            if neighbor not in seen:
                seen.add(neighbor)
                queue.append(neighbor)
    missing = sorted(room.name for room in rooms if room.name not in seen)
    if missing:
        problems.append("unreachable rooms: " + ", ".join(missing))
    return problems


def compute_windows(rooms, walls) -> tuple[list[tuple], list[str]]:
    problems = []
    windows = []
    for room in rooms:
        for side, offset, width, sill, height, kind in room.windows:
            span0, span1 = room_side_span(room, side)
            u = span0 + offset
            if span0 + width * 0.5 > u or u > span1 - width * 0.5:
                problems.append(f"{room.name}: window on {side} outside the façade")
                continue
            windows.append((room.floor, side, u, width, sill, height, kind))
    return windows, problems


def band_rects(rooms: list[Room]) -> list[tuple[int, float, float, float, float]]:
    """Every interior wall band as a rectangle: (floor, x0, z0, x1, z1)."""
    rects: list[tuple[int, float, float, float, float]] = []
    for room in rooms:
        for side in ("n", "s", "w", "e"):
            line = room_side_line(room, side)
            exterior = (
                (side == "w" and abs(line - IN_X0) < 1e-6)
                or (side == "e" and abs(line - IN_X1) < 1e-6)
                or (side == "n" and abs(line - IN_Z0) < 1e-6)
                or (side == "s" and abs(line - IN_Z1) < 1e-6)
            )
            if exterior:
                continue
            b0, b1 = band_for(room, side)
            u0, u1 = room_side_span(room, side)
            if side in ("n", "s"):
                rects.append((room.floor, u0, b0, u1, b1))
            else:
                rects.append((room.floor, b0, u0, b1, u1))
    return rects


GRID = 0.1


def grid_index(value: float) -> int:
    return int(round(value / GRID))


def opening_rects(openings) -> list[tuple]:
    rects = []
    for floor, axis, band0, u, width, height, kind in openings:
        if axis == "z":
            rects.append((floor, u - width * 0.5, band0, u + width * 0.5, band0 + WALL))
        else:
            rects.append((floor, band0, u - width * 0.5, band0 + WALL, u + width * 0.5))
    return rects


def rasterise_walls(rooms, openings) -> tuple[list[tuple], list[tuple]]:
    """Union of room-edge wall bands on a 0.1 m grid.

    Cells that belong to neither a room, a wall band nor an opening are corner
    junctions where two perpendicular bands fail to meet; they are filled so no
    seam ever leaks into a neighbouring room. Returns merged boxes and the
    number of isolated cells that had to be filled.
    """
    by_floor = defaultdict(list)
    for room in rooms:
        by_floor[room.floor].append(room)

    nx = grid_index(IN_X1) - grid_index(IN_X0)
    nz = grid_index(IN_Z1) - grid_index(IN_Z0)
    boxes: list[tuple] = []
    gaps: list[tuple] = []
    for floor, floor_rooms in by_floor.items():
        room_mask = [[False] * nx for _ in range(nz)]
        wall_mask = [[False] * nx for _ in range(nz)]
        open_mask = [[False] * nx for _ in range(nz)]

        def mark(mask, rect) -> None:
            x0, z0, x1, z1 = rect
            i0 = max(0, grid_index(x0) - grid_index(IN_X0))
            i1 = min(nx, grid_index(x1) - grid_index(IN_X0))
            j0 = max(0, grid_index(z0) - grid_index(IN_Z0))
            j1 = min(nz, grid_index(z1) - grid_index(IN_Z0))
            for j in range(j0, j1):
                row = mask[j]
                for i in range(i0, i1):
                    row[i] = True

        for room in floor_rooms:
            mark(room_mask, (room.x0, room.z0, room.x1, room.z1))
        for band in band_rects([room for room in rooms if room.floor == floor]):
            mark(wall_mask, band[1:])
        for opening in opening_rects([o for o in openings if o[0] == floor]):
            mark(open_mask, opening[1:])

        # collect uncovered cells as connected clusters before filling them
        seen = [[False] * nx for _ in range(nz)]
        for j in range(nz):
            for i in range(nx):
                if seen[j][i] or room_mask[j][i] or wall_mask[j][i] or open_mask[j][i]:
                    continue
                queue = deque([(i, j)])
                seen[j][i] = True
                cells = []
                while queue:
                    ci, cj = queue.popleft()
                    cells.append((ci, cj))
                    wall_mask[cj][ci] = True
                    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ni, nj = ci + di, cj + dj
                        if 0 <= ni < nx and 0 <= nj < nz and not seen[nj][ni]:
                            if not (room_mask[nj][ni] or wall_mask[nj][ni] or open_mask[nj][ni]):
                                seen[nj][ni] = True
                                queue.append((ni, nj))
                xs = [cell[0] for cell in cells]
                zs = [cell[1] for cell in cells]
                gaps.append(
                    (
                        floor,
                        IN_X0 + min(xs) * GRID,
                        IN_Z0 + min(zs) * GRID,
                        IN_X0 + (max(xs) + 1) * GRID,
                        IN_Z0 + (max(zs) + 1) * GRID,
                        len(cells),
                    )
                )

        # merge horizontal runs, then identical runs stacked vertically
        runs: list[tuple[int, int, int]] = []
        for j in range(nz):
            i = 0
            while i < nx:
                if not wall_mask[j][i]:
                    i += 1
                    continue
                start = i
                while i < nx and wall_mask[j][i]:
                    i += 1
                runs.append((j, start, i))
        active: dict[tuple[int, int], int] = {}
        for j, start, end in runs:
            key = (start, end)
            if key in active and active[key] == j - 1:
                active[key] = j
                continue
            if key in active:
                j0 = active[key]
                boxes.append(_run_box(floor, key, j0, j))
            active[key] = j
        for key, j0 in active.items():
            boxes.append(_run_box(floor, key, j0, nz))
    boxes.sort()
    return boxes, gaps


def _run_box(floor: int, key: tuple[int, int], j0: int, j1: int) -> tuple:
    start, end = key
    x0 = IN_X0 + start * GRID
    x1 = IN_X0 + end * GRID
    z0 = IN_Z0 + j0 * GRID
    z1 = IN_Z0 + j1 * GRID
    return (floor, x0, z0, x1, z1)


def emit_lintels(openings) -> list[tuple]:
    lintels = []
    for floor, axis, band0, u, width, height, kind in openings:
        if height >= STOREY_CLEAR - 1e-4:
            continue
        if axis == "z":
            lintels.append(
                (floor, 0, u - width * 0.5, band0, u + width * 0.5, band0 + WALL, height, STOREY_CLEAR)
            )
        else:
            lintels.append(
                (floor, 0, band0, u - width * 0.5, band0 + WALL, u + width * 0.5, height, STOREY_CLEAR)
            )
    return lintels


def emit_stairs() -> list[tuple]:
    """Stair treads as boxes: (floor, x0, z0, x1, z1, y0, y1)."""
    steps = []
    # main switchback: 2 flights x 11 risers, 0.1636 rise, 0.28 run
    risers = 11
    rise = (FLOOR_UPPER - FLOOR_GROUND) * 0.5 / risers
    run = 0.28
    width = 2.0
    # flight 1: west lane, from z 15.7 going south
    x0 = STAIR_MAIN[0]
    for step in range(risers):
        z_high = 15.7 - step * run
        steps.append(
            (0, x0, z_high - run, x0 + width, z_high,
             FLOOR_GROUND, FLOOR_GROUND + rise * (step + 1))
        )
    # half landing
    z_land = 15.7 - risers * run - 1.6
    steps.append(
        (0, STAIR_MAIN[0], z_land, STAIR_MAIN[0] + 5.0, 15.7 - risers * run,
         FLOOR_GROUND, FLOOR_GROUND + rise * risers)
    )
    # flight 2: east lane, from the landing going north
    for step in range(risers):
        z_low = z_land + 1.6 + step * run
        steps.append(
            (0, STAIR_MAIN[0] + 3.0, z_low, STAIR_MAIN[0] + 3.0 + width, z_low + run,
             FLOOR_GROUND, FLOOR_GROUND + rise * (risers + step + 1))
        )
    # straight basement stair: 22 risers down along +X
    risers = 22
    rise = (FLOOR_GROUND - FLOOR_BASEMENT) / risers
    run = 7.0 / (risers - 1)
    x = STAIR_BASE[0] + 2.0
    for step in range(risers - 1):
        steps.append(
            (-1, x + step * run, STAIR_BASE[1] + 0.75, x + (step + 1) * run,
             STAIR_BASE[1] + 0.75 + 2.6,
             FLOOR_BASEMENT + rise * step, FLOOR_GROUND)
        )
    return steps


# ---------------------------------------------------------------------------
# Emitter
# ---------------------------------------------------------------------------
def fmt(value: float) -> str:
    text = f"{value:.3f}".rstrip("0").rstrip(".")
    return text if text not in ("-0", "") else "0"


def emit_data(rooms, solids, openings, windows) -> str:
    lines = [
        "@tool",
        "extends RefCounted",
        "",
        "## GENERATED FILE - do not edit by hand.",
        "## Source of truth: tools/plan_01_asylum.py (run it to regenerate).",
        "##",
        "## Flat layout tables for the St. Jude Asylum complex: clear-floor room",
        "## rectangles, hermetic 0.6 m wall boxes (already split around every",
        "## opening), door/window cuts and the stair-shaft rectangles.",
        "",
        f"const KIND_NAMES: Array[String] = {KINDS}".replace("'", '"'),
        f"const BUILDING_X0: float = {fmt(BUILDING_X0)}",
        f"const BUILDING_X1: float = {fmt(BUILDING_X1)}",
        f"const BUILDING_Z0: float = {fmt(BUILDING_Z0)}",
        f"const BUILDING_Z1: float = {fmt(BUILDING_Z1)}",
        f"const SHELL: float = {fmt(SHELL)}",
        f"const WALL: float = {fmt(WALL)}",
        f"const IN_X0: float = {fmt(IN_X0)}",
        f"const IN_X1: float = {fmt(IN_X1)}",
        f"const IN_Z0: float = {fmt(IN_Z0)}",
        f"const IN_Z1: float = {fmt(IN_Z1)}",
        f"const FLOOR_BASEMENT: float = {fmt(FLOOR_BASEMENT)}",
        f"const FLOOR_GROUND: float = {fmt(FLOOR_GROUND)}",
        f"const FLOOR_UPPER: float = {fmt(FLOOR_UPPER)}",
        f"const STOREY_CLEAR: float = {fmt(STOREY_CLEAR)}",
        f"const SLAB: float = {fmt(SLAB)}",
        "",
        "# Stair shafts: the slab above each rectangle carries a matching hole.",
        "const STAIR_MAIN_RECT: Array[float] = ["
        + ", ".join(fmt(v) for v in STAIR_MAIN)
        + "]",
        "const STAIR_MAIN_HOLE: Array[float] = ["
        + ", ".join(
            fmt(v)
            for v in (STAIR_MAIN[0], STAIR_MAIN[1], STAIR_MAIN[0] + 5.0, 15.7)
        )
        + "]",
        "const STAIR_BASE_RECT: Array[float] = ["
        + ", ".join(fmt(v) for v in STAIR_BASE)
        + "]",
        "const STAIR_BASE_HOLE: Array[float] = ["
        + ", ".join(
            fmt(v) for v in (STAIR_BASE[0] + 2.0, STAIR_BASE[1], STAIR_BASE[2], STAIR_BASE[3])
        )
        + "]",
        "",
        "# [name, kind_index, floor, x0, z0, x1, z1]",
        "const ROOMS: Array[Array] = [",
    ]
    for room in rooms:
        lines.append(
            '\t["%s", %d, %d, %s, %s, %s, %s],'
            % (
                room.name,
                KIND_INDEX[room.kind],
                room.floor,
                fmt(room.x0),
                fmt(room.z0),
                fmt(room.x1),
                fmt(room.z1),
            )
        )
    lines += [
        "]",
        "",
        "# [floor, material, x0, z0, x1, z1, y0, y1] wall boxes relative to the floor",
        "const SOLIDS: Array[Array] = [",
    ]
    for floor, material, x0, z0, x1, z1, y0, y1 in solids:
        lines.append(
            "\t[%d, %d, %s, %s, %s, %s, %s, %s],"
            % (
                floor,
                material,
                fmt(x0),
                fmt(z0),
                fmt(x1),
                fmt(z1),
                fmt(y0),
                fmt(y1),
            )
        )
    lines += [
        "]",
        "",
        "# [floor, axis(0=wall along X,1=wall along Z), band_start, u_center, width, height, kind]",
        "# kind: 0 room door, 1 barred cell gate, 2 open junction, 3 welded gate bay",
        "const OPENINGS: Array[Array] = [",
    ]
    for floor, axis, band0, u, width, height, kind in sorted(openings):
        axis_index = 0 if axis == "z" else 1
        lines.append(
            "\t[%d, %d, %s, %s, %s, %s, %d],"
            % (
                floor,
                axis_index,
                fmt(band0),
                fmt(u),
                fmt(width),
                fmt(height),
                kind,
            )
        )
    lines += [
        "]",
        "",
        "# [floor, side(0=w,1=e,2=n,3=s), u_center, width, sill, height, kind]",
        "# kind: 0 plain sash, 1 barred cell window, 2 bent-bar escape window",
        "const WINDOWS: Array[Array] = [",
    ]
    for floor, side, u, width, sill, height, kind in sorted(windows):
        side_index = {"w": 0, "e": 1, "n": 2, "s": 3}[side]
        lines.append(
            "\t[%d, %d, %s, %s, %s, %s, %d],"
            % (floor, side_index, fmt(u), fmt(width), fmt(sill), fmt(height), kind)
        )
    lines += [
        "]",
        "",
        "# [floor, x0, z0, x1, z1, y0, y1] stair treads and landings",
        "const STEPS: Array[Array] = [",
    ]
    for floor, x0, z0, x1, z1, y0, y1 in emit_stairs():
        lines.append(
            "\t[%d, %s, %s, %s, %s, %s, %s],"
            % (floor, fmt(x0), fmt(z0), fmt(x1), fmt(z1), fmt(y0), fmt(y1))
        )
    lines += ["]", ""]
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="validate without writing")
    parser.add_argument(
        "--verify-data",
        action="store_true",
        help="fail when scripts/level_plan_data.gd is stale versus the compiler",
    )
    args = parser.parse_args()

    rooms = plan()
    problems: list[str] = []
    problems += validate_rects(rooms)
    walls = compute_walls(rooms)
    openings, door_problems = resolve_doors(rooms, walls)
    problems += door_problems
    problems += validate_openings(walls, openings)
    problems += validate_connectivity(rooms, openings)
    windows, window_problems = compute_windows(rooms, walls)
    problems += window_problems
    wall_boxes, gaps = rasterise_walls(rooms, openings)
    for floor, gx0, gz0, gx1, gz1, count in gaps:
        if (gx1 - gx0) > 0.8 or (gz1 - gz0) > 0.8:
            problems.append(
                f"floor {floor}: {count} uncovered plan cells spanning "
                f"({gx0:.1f},{gz0:.1f})-({gx1:.1f},{gz1:.1f}) - missing wall"
            )
    lintels = emit_lintels(openings)
    solids = [
        (floor, 0, x0, z0, x1, z1, 0.0, STOREY_CLEAR)
        for floor, x0, z0, x1, z1 in wall_boxes
    ] + lintels
    solids.sort()
    area = sum(rect_area(room) for room in rooms)
    print(f"rooms: {len(rooms)}  wall boxes: {len(solids)}  openings: {len(openings)}")
    filled_cells = sum(gap[5] for gap in gaps)
    print(f"junction cells welded: {len(gaps)} clusters / {filled_cells} cells")
    print(f"windows: {len(windows)}  clear floor area: {area:.0f} m2")
    for floor, label in ((0, "ground"), (1, "upper"), (-1, "basement")):
        floor_rooms = [room for room in rooms if room.floor == floor]
        floor_area = sum(rect_area(room) for room in floor_rooms)
        print(f"  floor {floor:>2} ({label}): {len(floor_rooms)} rooms, {floor_area:.0f} m2")

    if problems:
        print("\nPLAN PROBLEMS:")
        for problem in problems:
            print("  -", problem)
        return 1
    print("plan is watertight, walkable and fully furnished with doors")
    if args.verify_data:
        if not DATA_PATH.exists():
            print(f"DATA PROBLEM: {DATA_PATH.relative_to(ROOT)} is missing")
            return 1
        with tempfile.TemporaryDirectory() as temp_dir:
            probe = Path(temp_dir) / "level_plan_data.gd"
            probe.write_text(emit_data(rooms, solids, openings, windows), encoding="utf-8")
            formatter = ROOT / ".venv" / "bin" / "gdformat"
            if formatter.exists():
                subprocess.run([str(formatter), str(probe)], check=False, capture_output=True)
            if probe.read_text(encoding="utf-8") != DATA_PATH.read_text(encoding="utf-8"):
                print("DATA PROBLEM: level_plan_data.gd is stale, run tools/plan_01_asylum.py")
                return 1
        print("level_plan_data.gd matches the compiler output")
    if not args.check:
        DATA_PATH.write_text(emit_data(rooms, solids, openings, windows), encoding="utf-8")
        formatter = ROOT / ".venv" / "bin" / "gdformat"
        if formatter.exists():
            subprocess.run([str(formatter), str(DATA_PATH)], check=False)
        print(f"wrote {DATA_PATH.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

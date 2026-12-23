"""Modular St. Jude architecture: walls, ceilings, floors, doors, pipes, facade."""
from __future__ import annotations

import math

import bpy
import bmesh
from mathutils import Matrix, Vector

import common as C

CATEGORY = "architecture"


def _wall_cracks(prefix, coll, mat, y):
    C.jagged_crack(f"{prefix}_crack_a", (-1.6, y, 1.65), (-0.55, y, 0.18), 0.008,
                   mat, coll, seed=3, segments=9)
    C.jagged_crack(f"{prefix}_crack_b", (0.9, y, 2.35), (1.75, y, 1.4), 0.006,
                   mat, coll, seed=8, segments=7)


def wall_section() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_WallSection")
    paint = C.get_material("paint_wall")
    trim = C.get_material("paint_trim")
    steel = C.get_material("steel")
    crack = C.get_material("concrete")

    bm = bmesh.new()
    C.add_box(bm, (0, 0, 1.5), (4.0, 0.20, 3.0))
    C.obj_from_bm("wall_panel", bm, paint, coll, bevel=0.018, weighted=True)

    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.075), (3.98, 0.235, 0.15))
    C.obj_from_bm("skirting", bm, trim, coll, bevel=0.008, weighted=True)

    bm = bmesh.new()
    for y in (-0.113, 0.113):
        C.add_box(bm, (0, y, 0.92), (3.99, 0.035, 0.085))
        C.add_box(bm, (0, y, 0.80), (3.99, 0.02, 0.02))
    C.obj_from_bm("bump_rail", bm, steel, coll, bevel=0.006, weighted=True)

    bm = bmesh.new()
    for x in (-1.85, -0.6, 0.6, 1.85):
        C.add_cyl(bm, (x, 0.118, 1.8), 0.035, 0.02, axis="Y", segments=12)
        C.add_cyl(bm, (x, -0.118, 1.8), 0.035, 0.02, axis="Y", segments=12)
    C.obj_from_bm("wall_bolts", bm, steel, coll, bevel=0.002, weighted=True)

    for i, y in enumerate((0.102, -0.102)):
        _wall_cracks(f"wall{i}", coll, crack, y)
    return C.finish("wall_section", coll, CATEGORY)


def doorway_wall() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_WallDoorway")
    paint = C.get_material("paint_wall")
    trim = C.get_material("paint_trim")
    steel = C.get_material("steel")
    opening_w, opening_h = 1.32, 2.30
    side = (4.0 - opening_w) / 2.0
    bm = bmesh.new()
    C.add_box(bm, (-(opening_w / 2 + side / 2), 0, 1.5), (side, 0.20, 3.0))
    C.add_box(bm, ((opening_w / 2 + side / 2), 0, 1.5), (side, 0.20, 3.0))
    C.add_box(bm, (0, 0, (3.0 + opening_h) / 2), (opening_w, 0.20, 3.0 - opening_h))
    C.obj_from_bm("wall_doorway_panel", bm, paint, coll, bevel=0.018, weighted=True)

    bm = bmesh.new()
    C.add_box(bm, (-(opening_w / 2 + side / 2), 0, 0.075), (side, 0.235, 0.15))
    C.add_box(bm, ((opening_w / 2 + side / 2), 0, 0.075), (side, 0.235, 0.15))
    C.obj_from_bm("doorway_skirting", bm, trim, coll, bevel=0.006, weighted=True)

    bm = bmesh.new()
    for y in (-0.113, 0.113):
        C.add_box(bm, (-(opening_w / 2 + side / 2), y, 0.92), (side, 0.035, 0.085))
        C.add_box(bm, ((opening_w / 2 + side / 2), y, 0.92), (side, 0.035, 0.085))
        C.add_box(bm, (0, y, opening_h - 0.06), (opening_w, 0.05, 0.12))
    C.obj_from_bm("doorway_bump_rail", bm, steel, coll, bevel=0.006, weighted=True)

    bm = bmesh.new()
    C.add_box(bm, (0, 0, opening_h - 0.04), (opening_w + 0.12, 0.28, 0.08))
    C.add_box(bm, (-(opening_w / 2 + 0.04), 0, opening_h / 2), (0.08, 0.28, opening_h))
    C.add_box(bm, ((opening_w / 2 + 0.04), 0, opening_h / 2), (0.08, 0.28, opening_h))
    C.obj_from_bm("doorway_casing", bm, trim, coll, bevel=0.008, weighted=True)

    _wall_cracks("doorwall", coll, C.get_material("concrete"), 0.102)
    return C.finish("wall_section_doorway", coll, CATEGORY)


def ceiling_section() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_CeilingSection")
    paint = C.get_material("paint_wall")
    steel = C.get_material("steel_galv")
    rust = C.get_material("rust_heavy")
    concrete = C.get_material("concrete")

    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.06), (4.0, 4.0, 0.12))
    C.obj_from_bm("ceiling_slab", bm, paint, coll, bevel=0.012, weighted=True)

    bm = bmesh.new()
    for x in (-1.3, 1.3):
        C.add_box(bm, (x, 0, -0.16), (0.05, 3.6, 0.05))
        C.add_box(bm, (x, 0, -0.05), (0.05, 0.05, 0.24))
        for y in (-1.5, -0.5, 0.5, 1.5):
            C.add_cyl(bm, (x, y, -0.035), 0.018, 0.16, axis="Z", segments=8)
    for y in range(-8, 9, 2):
        C.add_box(bm, (0, y * 0.2, -0.16), (2.6, 0.05, 0.035))
    C.obj_from_bm("cable_tray", bm, steel, coll, bevel=0.003, weighted=True)

    for i, (y0, dy) in enumerate(((-1.7, 0.02), (-1.55, -0.01), (-1.4, 0.015))):
        pts = [(-1.6, y0, -0.115), (-0.8, y0 + dy, -0.10), (0.0, y0 - dy, -0.12),
               (0.9, y0 + dy, -0.105), (1.7, y0, -0.115)]
        C.curve_tube(f"tray_cable_{i}", pts, 0.018 + i * 0.003,
                     C.get_material("rubber_black"), coll, cyclic=False)

    bm = bmesh.new()
    C.add_box(bm, (0.9, 1.3, -0.012), (0.9, 0.55, 0.025))
    for k in range(7):
        C.add_box(bm, (0.9, 1.06 + k * 0.075, -0.035), (0.82, 0.045, 0.02))
    C.obj_from_bm("vent_grille", bm, C.get_material("steel"), coll, bevel=0.004, weighted=True)

    bm = bmesh.new()
    C.add_cyl(bm, (-2.0, 0, 0.02), 0.09, 0.08, axis="Y", segments=16)
    C.add_cyl(bm, (2.0, 0, 0.02), 0.09, 0.08, axis="Y", segments=16)
    C.obj_from_bm("ceiling_collars", bm, concrete, coll, bevel=0.004, weighted=True)
    return C.finish("ceiling_section", coll, CATEGORY)


def floor_section() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_FloorSection")
    tile = C.get_material("tile_floor")
    trim = C.get_material("paint_trim")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, -0.08), (4.0, 4.0, 0.16))
    C.obj_from_bm("floor_tile_slab", bm, tile, coll, bevel=0.008, weighted=True)
    bm = bmesh.new()
    for x in (-1.99, 1.99):
        C.add_box(bm, (x, 0, -0.012), (0.02, 4.0, 0.024))
    for y in (-1.99, 1.99):
        C.add_box(bm, (0, y, -0.012), (4.0, 0.02, 0.024))
    C.obj_from_bm("floor_expansion_joints", bm, trim, coll, smooth=False)
    return C.finish("floor_section", coll, CATEGORY)


def door_frame() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_DoorFrame")
    trim = C.get_material("paint_trim")
    steel = C.get_material("steel")
    wood = C.get_material("wood_worn")
    glass = C.get_material("glass_dirty", metallic=0.0, roughness=0.14, alpha=0.55)

    w, h, d = 1.30, 2.30, 0.20
    bm = bmesh.new()
    C.add_box(bm, (-(w / 2 + 0.045), 0, h / 2), (0.09, d + 0.06, h + 0.02))
    C.add_box(bm, ((w / 2 + 0.045), 0, h / 2), (0.09, d + 0.06, h + 0.02))
    C.add_box(bm, (0, 0, h + 0.045), (w + 0.18, d + 0.06, 0.09))
    C.add_box(bm, (0, 0, h + 0.11), (w + 0.30, d + 0.14, 0.05))
    C.obj_from_bm("door_frame_casing", bm, trim, coll, bevel=0.01, weighted=True)

    bm = bmesh.new()
    C.add_box(bm, (-(w / 2 + 0.01), d / 2 + 0.012, h / 2), (0.02, 0.04, h))
    C.add_box(bm, ((w / 2 + 0.01), d / 2 + 0.012, h / 2), (0.02, 0.04, h))
    C.add_box(bm, (0, d / 2 + 0.012, h + 0.01), (w, 0.04, 0.02))
    C.obj_from_bm("door_stop", bm, steel, coll, bevel=0.003, weighted=True)

    # hinges on the left jamb
    bm = bmesh.new()
    for z in (0.42, 1.16, 1.92):
        C.add_cyl(bm, (-w / 2 + 0.015, -0.13, z), 0.025, 0.10, axis="Z", segments=12)
        C.add_box(bm, (-w / 2 + 0.015, -0.08, z), (0.06, 0.12, 0.06))
    C.obj_from_bm("door_hinges", bm, steel, coll, bevel=0.003, weighted=True)

    # open door leaf, hinged at left jamb and swung 104 degrees into the room
    hinge = Vector((-w / 2, -0.02, 0))
    ang = math.radians(-104)
    rot = Matrix.Rotation(ang, 4, "Z")
    bm = bmesh.new()
    local = Matrix.Translation((w / 2, 0, h / 2)) @ Matrix.Diagonal(
        Vector((w, 0.045, h, 1.0)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(hinge) @ rot @ local)
    C.obj_from_bm("door_leaf", bm, wood, coll, bevel=0.012, weighted=True)

    bm = bmesh.new()
    lw, lh = 0.42, 0.55
    local = Matrix.Translation((w / 2, 0.028, 1.55)) @ Matrix.Diagonal(
        Vector((lw, 0.02, lh, 1.0)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(hinge) @ rot @ local)
    C.obj_from_bm("door_leaf_window_glass", bm, glass, coll, bevel=0.008, weighted=True)

    bm = bmesh.new()
    # lever: build in world space after transforming the endpoints
    C.add_cyl(bm, tuple(Matrix.Translation(hinge) @ rot @ Vector((w - 0.12, 0.06, 1.02))),
              0.022, 0.10, axis="Y", segments=10)
    p1 = Matrix.Translation(hinge) @ rot @ Vector((w - 0.12, 0.06, 1.02))
    p2 = Matrix.Translation(hinge) @ rot @ Vector((w - 0.12, 0.19, 1.02))
    C.add_tube(bm, p1, p2, 0.014, 0.012, segments=10)
    C.obj_from_bm("door_handle", bm, steel, coll, bevel=0.002, weighted=True)
    return C.finish("door_frame", coll, CATEGORY)


def pipe_run() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_PipeRun")
    steel = C.get_material("steel")
    rust = C.get_material("rust_heavy")

    bm = bmesh.new()
    for y, z, r in ((-0.22, 2.58, 0.085), (0.0, 2.55, 0.055), (0.19, 2.60, 0.035)):
        C.add_cyl(bm, (0, y, z), r, 4.0, axis="X", segments=18)
        for x in (-1.9, 1.9):
            C.add_cyl(bm, (x, y, z), r * 1.28, 0.055, axis="X", segments=18)
        for x in (-1.2, 0.4):
            C.add_cyl(bm, (x, y, z), r * 1.35, 0.045, axis="X", segments=18)
            C.add_box(bm, (x, y, z + 0.42), (0.035, 0.035, 0.82))
    C.obj_from_bm("pipe_bundle", bm, steel, coll, bevel=0.002, weighted=True)

    bm = bmesh.new()
    for x in (-1.2, 0.4):
        C.add_box(bm, (x, 0.0, 2.76), (0.28, 0.62, 0.05))
    C.obj_from_bm("pipe_clamps", bm, rust, coll, bevel=0.004, weighted=True)

    # valve wheel and elbow drop
    bm = bmesh.new()
    C.add_cyl(bm, (-2.0, 0.0, 2.55), 0.055, 0.18, axis="X", segments=14)
    C.add_cyl(bm, (-2.0, 0.0, 2.40), 0.045, 0.30, axis="Z", segments=14)
    C.add_cyl(bm, (-2.0, 0.0, 2.20), 0.045, 0.18, axis="Y", segments=14)
    C.obj_from_bm("pipe_elbow", bm, steel, coll, bevel=0.003, weighted=True)

    wheel_pts = []
    for i in range(20):
        a = 2 * math.pi * i / 20
        wheel_pts.append((-2.18, 0.0 + math.cos(a) * 0.16, 2.55 + math.sin(a) * 0.16))
    C.curve_tube("valve_wheel", wheel_pts, 0.014, rust, coll, cyclic=True)
    bm = bmesh.new()
    for i in range(4):
        a = math.pi * i / 4
        C.add_tube(bm, (-2.18, 0, 2.55),
                   (-2.18, math.cos(a) * 0.16, 2.55 + math.sin(a) * 0.16),
                   0.009, 0.007, segments=6)
    C.add_cyl(bm, (-2.18, 0, 2.55), 0.025, 0.06, axis="X", segments=10)
    C.obj_from_bm("valve_spokes", bm, rust, coll, bevel=0.001, weighted=True)
    return C.finish("pipe_run", coll, CATEGORY)


def asphalt_section() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_AsphaltSection")
    asphalt = C.get_material("asphalt_wet")
    trim = C.get_material("concrete")
    steel = C.get_material("steel")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, -0.10), (4.0, 4.0, 0.20))
    C.obj_from_bm("asphalt_slab", bm, asphalt, coll, bevel=0.01, weighted=True)
    bm = bmesh.new()
    for x in (-1.99, 1.99):
        C.add_box(bm, (x, 0, 0.002), (0.025, 4.0, 0.008))
    for y in (-1.99, 1.99):
        C.add_box(bm, (0, y, 0.002), (4.0, 0.025, 0.008))
    C.obj_from_bm("asphalt_joints", bm, trim, coll, bevel=0.002, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0.8, -0.7, 0.012), (0.55, 0.38, 0.012))
    for i in range(6):
        C.add_box(bm, (0.8, -0.86 + i * 0.065, 0.022), (0.48, 0.018, 0.008))
    C.obj_from_bm("asphalt_drain", bm, steel, coll, bevel=0.004, weighted=True)
    return C.finish("asphalt_section", coll, CATEGORY)


def window_frame() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_WindowFrame")
    trim = C.get_material("paint_trim")
    glass = C.get_material("glass_dirty", metallic=0.0, roughness=0.18, alpha=0.62)
    steel = C.get_material("steel")
    w, h = 1.6, 1.7
    bm = bmesh.new()
    C.add_box(bm, (0, 0, h / 2), (w + 0.24, 0.14, h + 0.24))
    C.obj_from_bm("window_surround", bm, trim, coll, bevel=0.012, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.045, h / 2), (w, 0.03, h))
    C.obj_from_bm("window_glass", bm, glass, coll, bevel=0.004, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.065, h / 2), (0.05, 0.03, h))
    C.add_box(bm, (0, 0.065, h * 0.58), (w, 0.03, 0.045))
    for x in (-0.35, 0.0, 0.35):
        C.add_box(bm, (x, 0.085, h / 2), (0.025, 0.025, h))
    C.obj_from_bm("window_mullions", bm, steel, coll, bevel=0.003, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.11, 0.07), (w + 0.4, 0.24, 0.07))
    C.obj_from_bm("window_sill", bm, C.get_material("concrete"), coll,
                  bevel=0.006, weighted=True)
    return C.finish("window_frame", coll, CATEGORY)


def canopy() -> dict:
    C.clear_scene()
    coll = C.new_collection("ARCH_ERCanopy")
    steel = C.get_material("steel_galv")
    trim = C.get_material("paint_trim")
    concrete = C.get_material("concrete")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 3.02), (5.2, 2.6, 0.12))
    C.add_box(bm, (0, 0.05, 3.13), (5.0, 2.4, 0.05))
    C.obj_from_bm("canopy_roof", bm, concrete, coll, bevel=0.012, weighted=True)
    bm = bmesh.new()
    for x in (-2.2, 2.2):
        C.add_cyl(bm, (x, -1.05, 1.5), 0.055, 3.0, axis="Z", segments=14)
        C.add_box(bm, (x, -0.5, 2.9), (0.08, 1.4, 0.08))
    C.add_box(bm, (0, -1.05, 3.0), (5.2, 0.1, 0.1))
    C.obj_from_bm("canopy_frame", bm, steel, coll, bevel=0.004, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.2, 2.78), (4.4, 0.08, 0.28))
    C.obj_from_bm("canopy_light_housing", bm, trim, coll, bevel=0.006, weighted=True)
    bm = bmesh.new()
    for x in (-1.6, 0, 1.6):
        C.add_box(bm, (x, 0.24, 2.66), (1.1, 0.06, 0.05))
    C.obj_from_bm("canopy_tubes", bm, C.get_material("light_panel", emission=3.0),
                  coll, bevel=0.004, weighted=True)
    return C.finish("er_canopy", coll, CATEGORY)


def build_all() -> list[dict]:
    out = []
    out.append(wall_section())
    out.append(doorway_wall())
    out.append(ceiling_section())
    out.append(floor_section())
    out.append(door_frame())
    out.append(pipe_run())
    out.append(window_frame())
    out.append(asphalt_section())
    out.append(canopy())
    return out

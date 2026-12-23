"""St. Jude props: bed, desk, chair, 2006 IT, phone, archive, breakers, tent."""
from __future__ import annotations

import math
import random

import bpy
import bmesh
from mathutils import Matrix, Vector

import common as C

CATEGORY = "props"


def _ring(name, center, radius, tube, axis, mat, coll, segments=20):
    pts = []
    cx, cy, cz = center
    for i in range(segments):
        a = 2 * math.pi * i / segments
        if axis == "X":
            pts.append((cx, cy + math.cos(a) * radius, cz + math.sin(a) * radius))
        elif axis == "Y":
            pts.append((cx + math.cos(a) * radius, cy, cz + math.sin(a) * radius))
        else:
            pts.append((cx + math.cos(a) * radius, cy + math.sin(a) * radius, cz))
    return C.curve_tube(name, pts, tube, mat, coll, cyclic=True)


def _castor(coll, name, x, y, z=0.075):
    rubber = C.get_material("rubber_black")
    steel = C.get_material("steel")
    bm = bmesh.new()
    C.add_cyl(bm, (x, y, z), 0.062, 0.045, axis="X", segments=16)
    C.add_cyl(bm, (x, y, z), 0.018, 0.065, axis="X", segments=10)
    C.obj_from_bm(f"{name}_wheel", bm, rubber, coll, bevel=0.006, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (x, y, z + 0.07), (0.085, 0.075, 0.055))
    C.add_cyl(bm, (x, y, z + 0.11), 0.028, 0.03, axis="Z", segments=12)
    C.obj_from_bm(f"{name}_fork", bm, steel, coll, bevel=0.005, weighted=True)


def hospital_bed() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_HospitalBed")
    steel = C.get_material("steel")
    galv = C.get_material("steel_galv")
    linen = C.get_material("canvas", seed=62) if False else C.get_material("canvas_tent")
    sheet = C.get_material("fabric", seed=64) if False else C.get_material("canvas_tent")
    pillowmat = C.get_material("canvas_tent")
    mattress_mat = C.get_material("fabric_scrub")

    bm = bmesh.new()
    for x in (-0.44, 0.44):
        C.add_tube(bm, (x, -1.02, 0.46), (x, 1.02, 0.46), 0.028, segments=12)
        C.add_tube(bm, (x, -1.02, 0.30), (x, 1.02, 0.30), 0.022, segments=10)
        for y in (-0.94, 0.94):
            C.add_box(bm, (x, y, 0.20), (0.06, 0.06, 0.22))
    for y in (-1.02, 1.02):
        C.add_tube(bm, (-0.44, y, 0.30), (-0.44, y, 0.46), 0.026, segments=10)
        C.add_tube(bm, (-0.44, y, 0.46), (0.44, y, 0.46), 0.026, segments=10)
        C.add_tube(bm, (-0.44, y, 0.30), (0.44, y, 0.30), 0.022, segments=10)
    C.obj_from_bm("bed_frame", bm, steel, coll, bevel=0.002, weighted=True)

    # head and foot boards
    bm = bmesh.new()
    for y in (-1.02, 1.02):
        for x in (-0.44, 0.44):
            C.add_tube(bm, (x, y, 0.46), (x, y, 1.02), 0.024, segments=12)
        C.add_tube(bm, (-0.44, y, 1.02), (0.44, y, 1.02), 0.024, segments=12)
        C.add_tube(bm, (-0.44, y, 0.86), (0.44, y, 0.86), 0.014, segments=8)
        for k in range(3):
            C.add_tube(bm, (-0.30 + k * 0.30, y, 0.86), (-0.30 + k * 0.30, y, 1.02),
                       0.009, segments=8)
    C.obj_from_bm("bed_boards", bm, galv, coll, bevel=0.002, weighted=True)

    # mattress with displaced top, sheet and creased linen
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.53), (0.82, 1.90, 0.14))
    mattress = C.obj_from_bm("bed_mattress", bm, mattress_mat, coll, bevel=0.035,
                             bevel_seg=3, subsurf=1, weighted=False)
    C.add_cloth_displace(mattress, 0.015, 0.18)

    bm = bmesh.new()
    C.add_box(bm, (0, 0.03, 0.625), (0.88, 1.86, 0.035))
    top = C.obj_from_bm("bed_sheet", bm, sheet, coll, bevel=0.018, bevel_seg=3,
                        subsurf=1, weighted=False)
    C.add_cloth_displace(top, 0.022, 0.22)
    for side, x in (("l", -0.45), ("r", 0.45)):
        bm = bmesh.new()
        C.add_box(bm, (x, 0.03, 0.50), (0.025, 1.84, 0.28))
        flap = C.obj_from_bm(f"bed_sheet_drape_{side}", bm, sheet, coll, bevel=0.01,
                             subsurf=1, weighted=False)
        C.add_cloth_displace(flap, 0.018, 0.2)

    bm = bmesh.new()
    C.add_sphere(bm, (0, -0.74, 0.66), (0.34, 0.24, 0.085), segments=20, rings=12)
    pil = C.obj_from_bm("bed_pillow", bm, pillowmat, coll, subsurf=1, weighted=False)
    C.add_cloth_displace(pil, 0.018, 0.12)

    bm = bmesh.new()
    for x in (-0.5, 0.5):
        C.add_tube(bm, (x, -0.4, 0.78), (x, 0.55, 0.78), 0.018, segments=10)
        C.add_tube(bm, (x, -0.4, 0.78), (x, -0.4, 0.52), 0.016, segments=8)
        C.add_tube(bm, (x, 0.55, 0.78), (x, 0.55, 0.52), 0.016, segments=8)
    C.obj_from_bm("bed_side_rails", bm, steel, coll, bevel=0.002, weighted=True)

    for i, (x, y) in enumerate(((-0.42, -0.88), (0.42, -0.88),
                                (-0.42, 0.88), (0.42, 0.88))):
        _castor(coll, f"bed_castor_{i}", x, y)
    C.fold_ridges("bed_linen_creases", [
        ((-0.35, -0.55, 0.653), (0.25, -0.35, 0.653)),
        ((-0.2, 0.15, 0.653), (0.4, 0.5, 0.653)),
        ((0.1, -0.2, 0.653), (0.42, 0.05, 0.653)),
    ], 0.007, C.get_material("canvas_tent"), coll, seed=5)
    return C.finish("hospital_bed", coll, CATEGORY)


def desk() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_MetalDesk")
    steel = C.get_material("steel")
    wood = C.get_material("wood_worn")
    trim = C.get_material("paint_trim")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.745), (1.70, 0.78, 0.045))
    top = C.obj_from_bm("desk_top", bm, wood, coll, bevel=0.01, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, -0.37, 0.36), (1.62, 0.025, 0.68))
    C.add_box(bm, (0.52, 0, 0.38), (0.58, 0.68, 0.68))
    for x in (-0.76, 0.20):
        C.add_box(bm, (x, 0, 0.36), (0.04, 0.68, 0.68))
    C.add_box(bm, (0, 0, 0.06), (1.60, 0.72, 0.05))
    C.obj_from_bm("desk_pedestal", bm, steel, coll, bevel=0.006, weighted=True)

    bm = bmesh.new()
    for i, z in enumerate((0.18, 0.36, 0.54)):
        C.add_box(bm, (0.52, -0.361, z), (0.54, 0.03, 0.15))
        C.add_box(bm, (0.52, -0.381, z + 0.01), (0.30, 0.012, 0.055))
    C.obj_from_bm("desk_drawer_fronts", bm, trim, coll, bevel=0.006, weighted=True)

    bm = bmesh.new()
    for i, z in enumerate((0.18, 0.36, 0.54)):
        C.add_box(bm, (0.52, -0.397, z + 0.035), (0.12, 0.014, 0.018))
        C.add_box(bm, (0.34, -0.397, z + 0.035), (0.08, 0.014, 0.018))
    C.obj_from_bm("desk_handles", bm, steel, coll, bevel=0.003, weighted=True)

    bm = bmesh.new()
    for i in range(5):
        C.add_box(bm, (0.52, -0.397, 0.14 + i * 0.105), (0.22, 0.004, 0.035))
    C.obj_from_bm("desk_label_plates", bm, C.get_material("paper"), coll,
                  bevel=0.002, weighted=True)

    bm = bmesh.new()
    for x in (-0.55, 0.0, 0.3):
        C.add_box(bm, (x, -0.12, 0.771), (0.3, 0.22, 0.006))
    C.obj_from_bm("desk_worn_blotter", bm, C.get_material("leather_black"), coll,
                  bevel=0.002, weighted=True)
    return C.finish("metal_desk", coll, CATEGORY)


def office_chair() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_OfficeChair")
    vinyl = C.get_material("leather_black")
    steel = C.get_material("steel_galv")
    rubber = C.get_material("rubber_black")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.47), (0.50, 0.50, 0.085))
    seat = C.obj_from_bm("chair_seat", bm, vinyl, coll, bevel=0.035, bevel_seg=3,
                         subsurf=1, weighted=False)
    C.add_cloth_displace(seat, 0.008, 0.15)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.24, 0.76), (0.48, 0.075, 0.52))
    back = C.obj_from_bm("chair_back", bm, vinyl, coll, bevel=0.04, bevel_seg=3,
                         subsurf=1, weighted=False)
    C.add_cloth_displace(back, 0.007, 0.12)
    bm = bmesh.new()
    C.add_cyl(bm, (0, 0, 0.33), 0.035, 0.24, axis="Z", segments=14)
    C.add_cyl(bm, (0, 0, 0.12), 0.055, 0.06, axis="Z", segments=14)
    C.obj_from_bm("chair_gas_lift", bm, steel, coll, bevel=0.003, weighted=True)
    bm = bmesh.new()
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.3
        p1 = (0, 0, 0.10)
        p2 = (math.cos(a) * 0.30, math.sin(a) * 0.30, 0.08)
        C.add_tube(bm, p1, p2, 0.028, 0.018, segments=8)
        C.add_cyl(bm, (p2[0], p2[1], 0.055), 0.045, 0.035, axis="X", segments=12)
    C.obj_from_bm("chair_base", bm, steel, coll, bevel=0.003, weighted=True)
    bm = bmesh.new()
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.3
        x = math.cos(a) * 0.30
        y = math.sin(a) * 0.30
        C.add_cyl(bm, (x, y, 0.035), 0.035, 0.035, axis="X", segments=12)
        C.add_box(bm, (x, y, 0.075), (0.025, 0.07, 0.06))
    C.obj_from_bm("chair_castors", bm, rubber, coll, bevel=0.004, weighted=True)
    bm = bmesh.new()
    for x in (-0.27, 0.27):
        C.add_box(bm, (x, 0.02, 0.60), (0.045, 0.24, 0.04))
        C.add_box(bm, (x, 0.13, 0.53), (0.04, 0.04, 0.16))
    C.obj_from_bm("chair_armrests", bm, steel, coll, bevel=0.006, weighted=True)
    return C.finish("office_chair", coll, CATEGORY)


def crt_monitor() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_CRTMonitor")
    plastic = C.get_material("plastic_beige")
    dark = C.get_material("plastic_beige", roughness=0.55)
    glass = C.get_material("glass_dirty", metallic=0.0, roughness=0.1,
                           emission=0.35, emission_color=(0.35, 0.55, 0.42, 1.0))
    steel = C.get_material("steel")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.20), (0.45, 0.36, 0.38))
    C.add_box(bm, (0, 0.22, 0.20), (0.33, 0.16, 0.30))
    C.add_box(bm, (0, 0.30, 0.22), (0.25, 0.06, 0.24))
    C.obj_from_bm("crt_shell", bm, plastic, coll, bevel=0.014, bevel_seg=2, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, -0.192, 0.24), (0.40, 0.055, 0.31))
    C.obj_from_bm("crt_bezel", bm, plastic, coll, bevel=0.02, bevel_seg=3, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, -0.215, 0.245), (0.32, 0.012, 0.235))
    C.obj_from_bm("crt_screen", bm, glass, coll, bevel=0.012, bevel_seg=2, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, -0.06, 0.018), (0.30, 0.28, 0.035))
    C.obj_from_bm("crt_stand", bm, plastic, coll, bevel=0.012, weighted=True)
    bm = bmesh.new()
    for x in (-0.08, 0.0, 0.08):
        C.add_cyl(bm, (x, -0.02, 0.055), 0.025, 0.035, axis="Y", segments=12)
    C.add_box(bm, (0.16, -0.045, 0.09), (0.03, 0.018, 0.012))
    C.obj_from_bm("crt_buttons", bm, dark, coll, bevel=0.002, weighted=True)
    bm = bmesh.new()
    for i in range(7):
        C.add_box(bm, (0, 0.12, 0.34 + i * 0.018), (0.22, 0.17, 0.006))
    C.add_box(bm, (-0.21, 0.10, 0.25), (0.03, 0.20, 0.06))
    C.obj_from_bm("crt_vents", bm, dark, coll, bevel=0.002, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.32, 0.10), (0.16, 0.03, 0.08))
    C.obj_from_bm("crt_rear_connectors", bm, steel, coll, bevel=0.003, weighted=True)
    return C.finish("crt_monitor", coll, CATEGORY)


def pc_tower() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_PCTower")
    plastic = C.get_material("plastic_beige")
    dark = C.get_material("plastic_beige", roughness=0.6)
    steel = C.get_material("steel_galv")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.23), (0.21, 0.46, 0.46))
    C.obj_from_bm("pc_shell", bm, plastic, coll, bevel=0.01, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, -0.232, 0.23), (0.20, 0.02, 0.45))
    C.obj_from_bm("pc_front_bezel", bm, plastic, coll, bevel=0.008, weighted=True)
    bm = bmesh.new()
    for z in (0.30, 0.25):
        C.add_box(bm, (0, -0.246, z), (0.16, 0.01, 0.035))
        C.add_box(bm, (0, -0.252, z), (0.14, 0.005, 0.008))
    C.add_box(bm, (0.06, -0.247, 0.16), (0.06, 0.008, 0.025))
    C.obj_from_bm("pc_drive_bays", bm, dark, coll, bevel=0.002, weighted=True)
    bm = bmesh.new()
    for i in range(6):
        C.add_box(bm, (-0.04, -0.247, 0.09 + i * 0.012), (0.10, 0.005, 0.005))
    C.add_cyl(bm, (0.06, -0.248, 0.09), 0.012, 0.012, axis="Y", segments=12)
    C.obj_from_bm("pc_vents_button", bm, dark, coll, bevel=0.002, weighted=True)
    bm = bmesh.new()
    for i in range(5):
        C.add_box(bm, (0, 0.12, 0.10 + i * 0.05), (0.17, 0.12, 0.007))
    C.add_box(bm, (0, 0.02, 0.02), (0.19, 0.40, 0.025))
    C.obj_from_bm("pc_rear_vent", bm, steel, coll, bevel=0.002, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.245, 0.18), (0.14, 0.02, 0.12))
    C.obj_from_bm("pc_ports", bm, dark, coll, bevel=0.003, weighted=True)
    return C.finish("pc_tower", coll, CATEGORY)


def keyboard() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_Keyboard")
    base = C.get_material("plastic_beige")
    keymat = C.get_material("plastic_beige", roughness=0.42)
    rubber = C.get_material("rubber_black")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.012), (0.47, 0.17, 0.024))
    C.obj_from_bm("keyboard_base", bm, base, coll, bevel=0.006, weighted=True)
    bm = bmesh.new()
    rows = [14, 14, 13, 12, 8]
    y = -0.064
    for r, count in enumerate(rows):
        span = 0.42 if r < 4 else 0.30
        for i in range(count):
            x = -span / 2 + span * (i + 0.5) / count
            C.add_box(bm, (x, y + r * 0.026, 0.030), (span / count - 0.006, 0.020, 0.012))
    C.add_box(bm, (0.02, -0.064 + 5 * 0.026, 0.030), (0.24, 0.020, 0.012))
    C.obj_from_bm("keyboard_keys", bm, keymat, coll, bevel=0.0025, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.088, 0.006), (0.47, 0.012, 0.008))
    C.obj_from_bm("keyboard_kickstand", bm, base, coll, bevel=0.002, weighted=True)
    C.curve_tube("keyboard_cable", [(0, 0.09, 0.006), (0.05, 0.24, 0.004),
                                    (0.1, 0.45, 0.003), (0.0, 0.7, 0.003)],
                 0.004, rubber, coll)
    return C.finish("keyboard", coll, CATEGORY)


def cable_bundle() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_CableBundle")
    rubber = C.get_material("rubber_black")
    plastic = C.get_material("plastic_beige", roughness=0.62)
    for i in range(5):
        off = (i - 2) * 0.022
        pts = [(0, off, 0.008), (0.7, off * 1.3, 0.012), (1.4, off * 0.8, 0.006),
               (2.1, off * 1.1, 0.012), (2.8, off, 0.008)]
        C.curve_tube(f"cable_{i}", pts, 0.009 + (i % 2) * 0.003, rubber, coll)
    bm = bmesh.new()
    for x in (0.0, 1.3, 2.6):
        C.add_box(bm, (x, 0, 0.01), (0.035, 0.12, 0.035))
    C.obj_from_bm("cable_ties", bm, plastic, coll, bevel=0.003, weighted=True)
    bm = bmesh.new()
    for i in range(5):
        off = (i - 2) * 0.022
        C.add_box(bm, (2.83, off, 0.012), (0.075, 0.03, 0.025))
    C.obj_from_bm("cable_connectors", bm, plastic, coll, bevel=0.003, weighted=True)
    return C.finish("cable_bundle", coll, CATEGORY)


def landline_phone() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_LandlinePhone")
    plastic = C.get_material("plastic_beige")
    dark = C.get_material("plastic_beige", roughness=0.48)
    rubber = C.get_material("rubber_black")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.035), (0.24, 0.20, 0.07))
    C.obj_from_bm("phone_base", bm, plastic, coll, bevel=0.012, bevel_seg=2,
                  weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.065, 0.085), (0.22, 0.055, 0.03))
    C.obj_from_bm("phone_cradle", bm, dark, coll, bevel=0.005, weighted=True)
    bm = bmesh.new()
    for r in range(4):
        for c in range(3):
            C.add_box(bm, (-0.055 + c * 0.055, -0.065 + r * 0.032, 0.076),
                      (0.038, 0.022, 0.012))
    for i in range(3):
        C.add_box(bm, (-0.09 + i * 0.045, 0.058, 0.076), (0.026, 0.014, 0.01))
    C.obj_from_bm("phone_keys", bm, dark, coll, bevel=0.0025, weighted=True)
    bm = bmesh.new()
    C.add_sphere(bm, (0, 0.055, 0.125), (0.12, 0.035, 0.035), segments=18, rings=10)
    C.add_sphere(bm, (-0.095, 0.055, 0.14), (0.035, 0.045, 0.045), segments=14, rings=8)
    C.add_sphere(bm, (0.095, 0.055, 0.14), (0.035, 0.045, 0.045), segments=14, rings=8)
    C.obj_from_bm("phone_handset", bm, plastic, coll, bevel=0.004, subsurf=1,
                  weighted=False)
    helix = []
    for i in range(80):
        t = i / 79
        a = t * math.pi * 2 * 7
        helix.append((0.12 + t * 0.01, 0.02 + math.cos(a) * 0.018,
                      0.09 + math.sin(a) * 0.018 - t * 0.02))
    C.curve_tube("phone_coiled_cord", helix, 0.0045, rubber, coll)
    bm = bmesh.new()
    C.add_box(bm, (0.125, 0.02, 0.09), (0.025, 0.03, 0.03))
    C.obj_from_bm("phone_cord_anchor", bm, plastic, coll, bevel=0.003, weighted=True)
    return C.finish("landline_phone", coll, CATEGORY)


def archive_cabinet() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_ArchiveCabinet")
    steel = C.get_material("steel")
    trim = C.get_material("paint_trim")
    paper = C.get_material("paper")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.95), (1.0, 0.62, 1.86))
    C.obj_from_bm("cabinet_body", bm, steel, coll, bevel=0.008, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.04), (1.02, 0.64, 0.08))
    C.add_box(bm, (0, -0.315, 1.86), (1.02, 0.03, 0.05))
    C.obj_from_bm("cabinet_plinth", bm, trim, coll, bevel=0.005, weighted=True)
    bm = bmesh.new()
    for i in range(4):
        z = 0.30 + i * 0.40
        C.add_box(bm, (0, -0.322, z), (0.96, 0.035, 0.35))
        C.add_box(bm, (0, -0.345, z + 0.11), (0.26, 0.012, 0.055))
    C.obj_from_bm("cabinet_drawer_fronts", bm, trim, coll, bevel=0.006,
                  weighted=True)
    bm = bmesh.new()
    for i in range(4):
        z = 0.30 + i * 0.40
        C.add_box(bm, (0, -0.36, z), (0.22, 0.018, 0.022))
        C.add_box(bm, (0.28, -0.36, z), (0.07, 0.018, 0.07))
        C.add_cyl(bm, (0.28, -0.367, z), 0.014, 0.012, axis="Y", segments=10)
    C.obj_from_bm("cabinet_handles_locks", bm, C.get_material("steel_galv"),
                  coll, bevel=0.003, weighted=True)
    bm = bmesh.new()
    for i in range(4):
        z = 0.30 + i * 0.40
        C.add_box(bm, (0.0, -0.357, z + 0.13), (0.38, 0.008, 0.045))
    C.obj_from_bm("cabinet_labels", bm, paper, coll, bevel=0.001, weighted=True)
    bm = bmesh.new()
    for i in range(9):
        C.add_box(bm, (0.38, -0.315, 1.68 - i * 0.022), (0.15, 0.01, 0.005))
    C.obj_from_bm("cabinet_vent_slits", bm, C.get_material("steel_galv"), coll,
                  bevel=0.001, weighted=True)
    return C.finish("archive_cabinet", coll, CATEGORY)


def paper_folders() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_PaperFolders")
    paper = C.get_material("paper")
    manila = C.get_material("wood_worn") if False else C.get_material("paper", roughness=0.78)
    rng = random.Random(12)
    bm = bmesh.new()
    z = 0.006
    for i in range(14):
        w = 0.23 + rng.uniform(-0.02, 0.02)
        d = 0.31 + rng.uniform(-0.02, 0.02)
        C.add_box(bm, (rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02), z),
                  (w, d, 0.012))
        z += 0.013
    C.obj_from_bm("folder_stack", bm, manila, coll, bevel=0.002, weighted=True)
    bm = bmesh.new()
    for i in range(9):
        C.add_box(bm, (rng.uniform(-0.08, 0.08), rng.uniform(-0.10, 0.10),
                       z + 0.004 + i * 0.004),
                  (0.21, 0.30, 0.004))
        for j in range(2):
            C.add_box(bm, (rng.uniform(-0.07, 0.07), rng.uniform(-0.1, 0.1),
                           z + 0.008 + i * 0.004),
                      (0.18, 0.004, 0.002))
    C.obj_from_bm("loose_papers", bm, paper, coll, bevel=0.001, weighted=True)
    bm = bmesh.new()
    for i in range(7):
        C.add_box(bm, (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1),
                       z + 0.05 + i * 0.006),
                  (0.06, 0.04, 0.003))
    C.obj_from_bm("folder_tabs", bm, paper, coll, bevel=0.001, weighted=True)
    return C.finish("paper_folders", coll, CATEGORY)


def breaker_panel() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_BreakerPanel")
    steel = C.get_material("steel")
    galv = C.get_material("steel_galv")
    dark = C.get_material("plastic_beige", roughness=0.55)
    rubber = C.get_material("rubber_black")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.5), (0.78, 0.22, 1.0))
    C.obj_from_bm("breaker_box", bm, steel, coll, bevel=0.01, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (0, -0.115, 0.5), (0.70, 0.025, 0.88))
    C.obj_from_bm("breaker_inner_panel", bm, galv, coll, bevel=0.006, weighted=True)
    bm = bmesh.new()
    for r in range(2):
        for c in range(9):
            C.add_box(bm, (-0.27 + c * 0.067, -0.137, 0.66 - r * 0.20),
                      (0.05, 0.025, 0.11))
            C.add_box(bm, (-0.27 + c * 0.067, -0.154, 0.63 - r * 0.20),
                      (0.026, 0.018, 0.035))
    for c in range(3):
        C.add_box(bm, (-0.16 + c * 0.16, -0.137, 0.16), (0.12, 0.025, 0.10))
    C.obj_from_bm("breaker_toggles", bm, dark, coll, bevel=0.003, weighted=True)
    bm = bmesh.new()
    for c in range(9):
        C.add_box(bm, (-0.27 + c * 0.067, -0.142, 0.82), (0.055, 0.012, 0.045))
    C.obj_from_bm("breaker_labels", bm, C.get_material("paper"), coll,
                  bevel=0.001, weighted=True)

    # hinged door swung open to the left
    bm = bmesh.new()
    hinge = Vector((-0.39, -0.115, 0.5))
    rot = Matrix.Rotation(math.radians(-105), 4, "Z")
    local = Matrix.Translation((0.39, 0, 0)) @ Matrix.Diagonal(
        Vector((0.78, 0.03, 0.94, 1.0)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(hinge) @ rot @ local)
    C.obj_from_bm("breaker_door", bm, steel, coll, bevel=0.008, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (-0.30, -0.18, 0.95), (0.10, 0.05, 0.06))
    C.obj_from_bm("breaker_lock_hasp", bm, galv, coll, bevel=0.004, weighted=True)
    bm = bmesh.new()
    C.add_cyl(bm, (0, 0, 1.01), 0.045, 0.06, axis="Z", segments=12)
    C.add_cyl(bm, (0, 0, 0.0), 0.06, 0.05, axis="Z", segments=12)
    C.obj_from_bm("breaker_conduit_collars", bm, galv, coll, bevel=0.003,
                  weighted=True)
    C.curve_tube("breaker_cables", [(-0.12, -0.2, 0.06), (-0.2, -0.25, 0.0),
                                    (-0.3, -0.4, 0.01), (-0.45, -0.7, 0.005)],
                 0.012, rubber, coll)
    return C.finish("breaker_panel", coll, CATEGORY)


def triage_tent() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_TriageTent")
    canvas = C.get_material("canvas_tent")
    frame = C.get_material("steel_galv")
    rope = C.get_material("canvas_tent", roughness=0.9)
    red = C.get_material("paint_red")
    sign_mat = C.get_material("canvas_tent")
    ink = C.get_material("rubber_black")

    def box(name, center, size, mat, bevel=0.006, subs=0, disp=0.0):
        bm = bmesh.new()
        C.add_box(bm, center, size)
        obj = C.obj_from_bm(name, bm, mat, coll, bevel=bevel, bevel_seg=2,
                            subsurf=subs, weighted=(subs == 0))
        if disp:
            C.add_cloth_displace(obj, disp, 0.35)
        return obj

    # canvas walls
    box("tent_back_wall", (0, 2.0, 1.0), (6.0, 0.025, 2.0), canvas, subs=1, disp=0.018)
    box("tent_left_wall", (-3.0, 0, 1.0), (0.025, 4.0, 2.0), canvas, subs=1, disp=0.02)
    box("tent_right_wall", (3.0, 0, 1.0), (0.025, 4.0, 2.0), canvas, subs=1, disp=0.02)
    box("tent_front_left", (-1.9, -2.0, 1.0), (2.2, 0.025, 2.0), canvas, subs=1,
        disp=0.018)
    box("tent_front_right", (1.9, -2.0, 1.0), (2.2, 0.025, 2.0), canvas, subs=1,
        disp=0.018)
    box("tent_front_header", (0, -2.0, 1.90), (1.6, 0.025, 0.20), canvas, subs=1,
        disp=0.012)
    # rolled entrance flap
    bm = bmesh.new()
    C.add_cyl(bm, (0, -2.03, 1.86), 0.09, 1.55, axis="X", segments=16)
    flap = C.obj_from_bm("tent_rolled_flap", bm, canvas, coll, bevel=0.006,
                         subsurf=1, weighted=False)
    C.add_cloth_displace(flap, 0.008, 0.1)

    # gable triangles
    for y in (-2.0, 2.0):
        bm = bmesh.new()
        v1 = bm.verts.new((-3.0, y, 2.0))
        v2 = bm.verts.new((3.0, y, 2.0))
        v3 = bm.verts.new((0.0, y, 3.0))
        bm.faces.new((v1, v2, v3))
        gable = C.obj_from_bm(f"tent_gable_{y}", bm, canvas, coll, solidify=0.018,
                              subsurf=1, weighted=False)
        C.add_cloth_displace(gable, 0.012, 0.2)

    # roof slabs
    for sx, ang in ((1, 18.435), (-1, -18.435)):
        bm = bmesh.new()
        center = (sx * 1.52, 0, 2.52)
        mat = (Matrix.Translation(center) @ Matrix.Rotation(math.radians(ang), 4, "Y")
               @ Matrix.Diagonal(Vector((3.25, 4.15, 0.03, 1.0))))
        bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
        roof = C.obj_from_bm(f"tent_roof_{sx}", bm, canvas, coll, bevel=0.006,
                             subsurf=1, weighted=False)
        C.add_cloth_displace(roof, 0.025, 0.4)
        C.fold_ridges(f"tent_roof_folds_{sx}", [
            ((sx * 0.3, -1.8, 2.82), (sx * 1.4, -1.2, 2.48)),
            ((sx * 0.5, -0.4, 2.75), (sx * 1.8, 0.3, 2.35)),
            ((sx * 0.4, 1.0, 2.78), (sx * 1.5, 1.6, 2.45)),
        ], 0.018, canvas, coll, seed=9 + sx)

    # tube frame
    bm = bmesh.new()
    for x, y in ((-3, -2), (3, -2), (-3, 2), (3, 2)):
        C.add_cyl(bm, (x, y, 1.0), 0.045, 2.0, axis="Z", segments=12)
    C.add_cyl(bm, (0, -2, 3.0), 0.04, 4.0, axis="Y", segments=12)
    for y in (-2.0, 2.0):
        C.add_cyl(bm, (0, y, 3.0), 0.04, 6.0, axis="X", segments=12)
    for x in (-3.0, 3.0):
        C.add_cyl(bm, (x, 0, 2.0), 0.04, 4.0, axis="Y", segments=12)
    for x in (-0.8, 0.8):
        C.add_cyl(bm, (x, -2.0, 1.0), 0.035, 2.0, axis="Z", segments=10)
    C.add_cyl(bm, (0, -2.0, 2.02), 0.035, 1.6, axis="X", segments=10)
    C.obj_from_bm("tent_frame", bm, frame, coll, bevel=0.002, weighted=True)

    # guy lines and stakes
    for sx in (-1, 1):
        for sy in (-1, 1):
            anchor = (sx * 3.0, sy * 2.0, 2.8)
            stake = (sx * 4.25, sy * 3.1, 0.0)
            C.curve_tube(f"tent_guy_{sx}_{sy}", [anchor, (sx * 3.7, sy * 2.6, 1.3),
                                                 stake], 0.008, rope, coll)
            bm = bmesh.new()
            C.add_cyl(bm, (stake[0], stake[1], 0.09), 0.012, 0.18, axis="Z",
                      segments=6)
            C.obj_from_bm(f"tent_stake_{sx}_{sy}", bm, frame, coll, bevel=0.002,
                          weighted=True)

    # entrance banner
    bm = bmesh.new()
    C.add_box(bm, (0, -2.06, 2.30), (2.9, 0.03, 0.46))
    C.obj_from_bm("tent_banner", bm, sign_mat, coll, bevel=0.008, weighted=True)
    txt = C.text_mesh("tent_banner_text", "TRANSFER - MERCER DEPT. OF HEALTH",
                      0.115, ink, coll, extrude=0.002)
    txt.location = (0, -2.085, 2.30)
    txt.rotation_euler = (math.radians(-90), 0, math.radians(180))
    bm = bmesh.new()
    C.add_box(bm, (3.02, 0.4, 1.45), (0.02, 0.5, 0.5))
    C.obj_from_bm("tent_cross_panel", bm, sign_mat, coll, bevel=0.004, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (3.045, 0.4, 1.45), (0.018, 0.34, 0.11))
    C.add_box(bm, (3.045, 0.4, 1.45), (0.018, 0.11, 0.34))
    C.obj_from_bm("tent_red_cross", bm, red, coll, bevel=0.003, weighted=True)

    # interior ground tarp and cot-like bench
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.01), (5.8, 3.8, 0.02))
    C.obj_from_bm("tent_ground_sheet", bm, C.get_material("canvas_tent"), coll,
                  bevel=0.004, weighted=True)
    bm = bmesh.new()
    C.add_box(bm, (-2.0, 1.1, 0.45), (0.75, 1.9, 0.08))
    C.add_cyl(bm, (-2.0, 1.1, 0.22), 0.04, 0.45, axis="Z", segments=10)
    C.obj_from_bm("tent_cot", bm, C.get_material("canvas_tent"), coll,
                  bevel=0.01, weighted=True)
    return C.finish("triage_tent", coll, CATEGORY)


def puddle() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_Puddle")
    water = C.get_material("water_puddle", metallic=0.25, roughness=0.03)
    bm = bmesh.new()
    rng = random.Random(21)
    rings = 5
    segs = 28
    center = bm.verts.new((0, 0, 0.003))
    ring_verts = []
    for r in range(1, rings + 1):
        row = []
        rad = 0.55 * r / rings
        for s in range(segs):
            a = 2 * math.pi * s / segs
            wob = 1.0 + 0.16 * math.sin(a * 3 + r) + rng.uniform(-0.04, 0.04)
            row.append(bm.verts.new((math.cos(a) * rad * wob,
                                     math.sin(a) * rad * wob,
                                     0.003 + math.sin(a * 4) * 0.0015)))
        ring_verts.append(row)
    for s in range(segs):
        bm.faces.new((center, ring_verts[0][s], ring_verts[0][(s + 1) % segs]))
    for r in range(rings - 1):
        for s in range(segs):
            a = ring_verts[r][s]
            b = ring_verts[r][(s + 1) % segs]
            c = ring_verts[r + 1][(s + 1) % segs]
            d = ring_verts[r + 1][s]
            bm.faces.new((a, b, c, d))
    obj = C.obj_from_bm("puddle", bm, water, coll, bevel=0.004, solidify=0.006,
                        smooth=True)
    return C.finish("puddle", coll, CATEGORY)


def fluorescent_fixture() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_FluorescentFixture")
    steel = C.get_material("steel_galv")
    glow = C.get_material("light_panel", emission=4.0)
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.0), (1.25, 0.18, 0.09))
    C.add_box(bm, (0, 0, -0.055), (1.18, 0.14, 0.025))
    C.obj_from_bm("fixture_housing", bm, steel, coll, bevel=0.006, weighted=True)
    bm = bmesh.new()
    for y in (-0.045, 0.045):
        C.add_cyl(bm, (0, y, -0.08), 0.024, 1.12, axis="X", segments=12)
    C.obj_from_bm("fixture_tubes", bm, glow, coll, bevel=0.002, smooth=True)
    bm = bmesh.new()
    for x in (-0.52, 0, 0.52):
        C.add_box(bm, (x, 0, 0.06), (0.05, 0.06, 0.04))
        C.add_cyl(bm, (x, 0, 0.16), 0.007, 0.2, axis="Z", segments=6)
    C.obj_from_bm("fixture_mounts", bm, steel, coll, bevel=0.002, weighted=True)
    return C.finish("fluorescent_fixture", coll, CATEGORY)


def sign_emergency() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_SignEmergency")
    board = C.get_material("paint_trim")
    glow = C.get_material("light_panel", emission=2.6,
                          emission_color=(0.85, 0.16, 0.12, 1.0))
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.30), (2.2, 0.07, 0.60))
    C.obj_from_bm("emergency_sign_board", bm, board, coll, bevel=0.01, weighted=True)
    txt = C.text_mesh("emergency_sign_text", "EMERGENCY", 0.30, glow, coll,
                      extrude=0.008)
    txt.location = (-0.12, -0.045, 0.30)
    txt.rotation_euler = (math.radians(-90), 0, 0)
    bm = bmesh.new()
    C.add_box(bm, (0.83, -0.05, 0.30), (0.38, 0.02, 0.07))
    C.add_box(bm, (0.72, -0.05, 0.38), (0.07, 0.02, 0.20))
    C.add_box(bm, (0.72, -0.05, 0.22), (0.07, 0.02, 0.20))
    C.obj_from_bm("emergency_sign_arrow", bm, glow, coll, bevel=0.004, weighted=True)
    return C.finish("sign_emergency", coll, CATEGORY)


def sign_st_jude() -> dict:
    C.clear_scene()
    coll = C.new_collection("PROP_SignStJude")
    steel = C.get_material("steel")
    stone = C.get_material("concrete")
    letters = C.get_material("steel_galv")
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 0.42), (5.2, 0.18, 0.86))
    C.obj_from_bm("st_jude_sign_backer", bm, stone, coll, bevel=0.02, weighted=True)
    bm = bmesh.new()
    for x in (-2.2, 2.2):
        C.add_box(bm, (x, 0.12, 0.0), (0.08, 0.35, 0.18))
    C.obj_from_bm("st_jude_sign_brackets", bm, steel, coll, bevel=0.004, weighted=True)
    txt = C.text_mesh("st_jude_sign_text", "ST. JUDE", 0.58, letters, coll,
                      extrude=0.025)
    txt.location = (0, -0.11, 0.42)
    txt.rotation_euler = (math.radians(-90), 0, 0)
    return C.finish("sign_st_jude", coll, CATEGORY)


def build_all() -> list[dict]:
    out = []
    for fn in (hospital_bed, desk, office_chair, crt_monitor, pc_tower, keyboard,
               cable_bundle, landline_phone, archive_cabinet, paper_folders,
               breaker_panel, triage_tent, puddle, fluorescent_fixture,
               sign_emergency, sign_st_jude):
        out.append(fn())
    return out

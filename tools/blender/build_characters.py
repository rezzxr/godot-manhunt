"""Static 2006-era St. Jude characters, built from bmesh/metaball volumes.

Each character has an anatomical body under layered clothing, sculpted cloth
folds, separate eye/hair/mask meshes, and a mask that covers the face.  No
rigs or animation data are created.  The character is modelled facing +Y in
Blender, which the glTF exporter turns into -Z in Godot, with soles on Z=0.
"""
from __future__ import annotations

import math
import random

import bpy
import bmesh
from mathutils import Matrix, Vector

import common as C

CATEGORY = "characters"


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------
def finalize_mesh(obj, material, coll, subsurf=0, displace=0.0, bevel=0.0):
    obj.data.materials.append(material)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    C.select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    if bevel > 0:
        m = obj.modifiers.new("Bevel", "BEVEL")
        m.width = bevel
        m.segments = 2
        m.limit_method = "ANGLE"
    if subsurf:
        m = obj.modifiers.new("Subdivision", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    if displace:
        C.add_cloth_displace(obj, displace, 0.14)
    tri = obj.modifiers.new("Triangulate", "TRIANGULATE")
    tri.quad_method = "BEAUTY"
    tri.ngon_method = "BEAUTY"
    return obj


def metaball(name, elements, material, coll, resolution=0.022, subsurf=0):
    mb = bpy.data.metaballs.new(f"MB_{name}")
    mb.resolution = resolution
    mb.render_resolution = resolution
    mb.threshold = 0.6
    obj = bpy.data.objects.new(name, mb)
    coll.objects.link(obj)
    for co, size in elements:
        e = mb.elements.new()
        e.type = "ELLIPSOID"
        e.co = Vector(co)
        e.size_x, e.size_y, e.size_z = size
        e.stiffness = 2.0
    C.select_only([obj])
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.object
    obj.name = name
    return finalize_mesh(obj, material, coll, subsurf=subsurf)


def loft(name, rings, material, coll, segments=28, solidify=0.012, subsurf=1,
         displace=0.0, wrinkle=0.012):
    """rings: [(z, rx, ry, phase)] open shell, solidified."""
    bm = bmesh.new()
    rows = []
    for z, rx, ry, phase in rings:
        row = []
        for i in range(segments):
            a = 2 * math.pi * i / segments
            w = 1.0 + wrinkle * math.sin(6 * a + phase)
            row.append(bm.verts.new((math.cos(a) * rx * w,
                                     math.sin(a) * ry * w, z)))
        rows.append(row)
    for r in range(len(rows) - 1):
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((rows[r][i], rows[r][j], rows[r + 1][j], rows[r + 1][i]))
    return C.obj_from_bm(name, bm, material, coll, subsurf=subsurf, solidify=solidify,
                         smooth=True, displace=displace) if False else _loft_obj(
        name, bm, material, coll, solidify, subsurf, displace)


def _loft_obj(name, bm, material, coll, solidify, subsurf, displace):
    mesh = bpy.data.meshes.new(f"MESH_{name}")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    obj.data.materials.append(material)
    for poly in mesh.polygons:
        poly.use_smooth = True
    C.select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    if solidify > 0:
        m = obj.modifiers.new("Solidify", "SOLIDIFY")
        m.thickness = solidify
        m.offset = 0.0
        m.use_rim = True
    if subsurf:
        m = obj.modifiers.new("Subdivision", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    if displace:
        C.add_cloth_displace(obj, displace, 0.16)
    tri = obj.modifiers.new("Triangulate", "TRIANGULATE")
    tri.quad_method = "BEAUTY"
    return obj


def tube_segment(bm, a, b, r1, r2, segments=12):
    C.add_tube(bm, a, b, r1, r2, segments=segments)


def limb_loft(name, p0, p1, p2, r0, r1, r2, material, coll, segments=16,
              rings=14, solidify=0.008, subsurf=2, displace=0.0):
    """Smooth open-ended sleeve/leg shell along a quadratic path."""
    p0, p1, p2 = Vector(p0), Vector(p1), Vector(p2)
    bm = bmesh.new()
    rows = []
    for i in range(rings):
        t = i / (rings - 1)
        c = (p0 * ((1 - t) ** 2) + p1 * (2 * (1 - t) * t) + p2 * (t * t))
        tang = (p1 - p0) * (2 * (1 - t)) + (p2 - p1) * (2 * t)
        if tang.length < 1e-6:
            tang = p2 - p0
        tang.normalize()
        ref = Vector((0, 1, 0))
        if abs(tang.dot(ref)) > 0.95:
            ref = Vector((1, 0, 0))
        u = tang.cross(ref).normalized()
        v = tang.cross(u).normalized()
        if t < 0.5:
            r = r0 + (r1 - r0) * (t / 0.5)
        else:
            r = r1 + (r2 - r1) * ((t - 0.5) / 0.5)
        row = []
        for k in range(segments):
            a = 2 * math.pi * k / segments
            row.append(bm.verts.new(c + u * (math.cos(a) * r) + v * (math.sin(a) * r)))
        rows.append(row)
    for i in range(rings - 1):
        for k in range(segments):
            k2 = (k + 1) % segments
            bm.faces.new((rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k]))
    return _loft_obj(name, bm, material, coll, solidify, subsurf, displace)


def _default_spec():
    return dict(name="Character", label="Character", height=1.0,
                skin="skin_pale", hair="hair_brown", shirt="fabric_scrub",
                trousers="fabric_coat", outer=None, vest=False, coat=False,
                jacket=False, gloves=False, boots=False, cap=False,
                mask="dust", glasses=False, gear=False, hair_visible=True,
                badge=False, uniform=False, tie=False)


# --------------------------------------------------------------------------
# body and head
# --------------------------------------------------------------------------
def build_body(spec, coll, m):
    skin = m["skin"]
    bm = bmesh.new()
    C.add_sphere(bm, (0, 0, 1.23), (0.175, 0.105, 0.23), segments=20, rings=12)
    C.add_sphere(bm, (0, 0, 1.40), (0.215, 0.10, 0.085), segments=20, rings=10)
    C.add_sphere(bm, (0, 0, 1.02), (0.155, 0.10, 0.09), segments=18, rings=10)
    for sx in (-1, 1):
        sh = (sx * 0.165, 0.0, 1.39)
        el = (sx * 0.225, 0.025, 1.14)
        wr = (sx * 0.255, 0.045, 0.91)
        tube_segment(bm, sh, el, 0.055, 0.042)
        tube_segment(bm, el, wr, 0.042, 0.030)
        hip = (sx * 0.10, 0.0, 0.97)
        knee = (sx * 0.115, 0.02, 0.51)
        ankle = (sx * 0.115, 0.01, 0.12)
        tube_segment(bm, hip, knee, 0.105, 0.075)
        tube_segment(bm, knee, ankle, 0.075, 0.05)
    body = C.obj_from_bm(f"{spec['name']}_body_underlayer", bm, m["under"], coll,
                         subsurf=1, smooth=True)
    # neck and head are seamless metaball volumes (jaw, brow, cheeks, ears)
    head_elements = [
        ((0, 0.005, 1.655), (0.086, 0.098, 0.112)),
        ((0, 0.0, 1.505), (0.055, 0.057, 0.085)),
        ((0, 0.035, 1.585), (0.067, 0.076, 0.062)),
        ((0, 0.065, 1.552), (0.041, 0.040, 0.034)),
        ((0, 0.082, 1.688), (0.072, 0.024, 0.019)),
        ((0, 0.102, 1.630), (0.016, 0.026, 0.024)),
        ((0, 0.098, 1.648), (0.010, 0.016, 0.010)),
        ((0, -0.028, 1.675), (0.076, 0.076, 0.086)),
        ((0.058, 0.058, 1.600), (0.032, 0.028, 0.034)),
        ((-0.058, 0.058, 1.600), (0.032, 0.028, 0.034)),
        ((0.103, 0.000, 1.635), (0.014, 0.028, 0.042)),
        ((-0.103, 0.000, 1.635), (0.014, 0.028, 0.042)),
    ]
    head = metaball(f"{spec['name']}_head", head_elements, skin, coll,
                    resolution=0.018)

    for sx, tag in ((-1, "l"), (1, "r")):
        eye = (sx * 0.037, 0.103, 1.663)
        bm = bmesh.new()
        C.add_sphere(bm, eye, (0.0165, 0.011, 0.0165), segments=16, rings=10)
        C.obj_from_bm(f"{spec['name']}_eye_{tag}", bm, m["eye_white"], coll,
                      smooth=True)
        bm = bmesh.new()
        C.add_sphere(bm, (eye[0], 0.1135, eye[2]), (0.0075, 0.0035, 0.0075),
                     segments=12, rings=8)
        C.obj_from_bm(f"{spec['name']}_iris_{tag}", bm, m["iris"], coll,
                      smooth=True)
        bm = bmesh.new()
        C.add_sphere(bm, (eye[0], 0.1165, eye[2]), (0.0033, 0.0018, 0.0033),
                     segments=10, rings=6)
        C.obj_from_bm(f"{spec['name']}_pupil_{tag}", bm, m["pupil"], coll,
                      smooth=True)
        bm = bmesh.new()
        pts = []
        for i in range(7):
            t = i / 6
            pts.append((eye[0] + (t - 0.5) * 0.048,
                        0.110 - abs(t - 0.5) * 0.018,
                        eye[2] + 0.021 + math.sin(t * math.pi) * 0.004))
        C.curve_tube(f"{spec['name']}_brow_{tag}", pts, 0.0035, m["hair"], coll)
        lid = []
        for i in range(7):
            t = i / 6
            lid.append((eye[0] - 0.015 + t * 0.030, 0.1115,
                        eye[2] + 0.012 + math.sin(t * math.pi) * 0.004))
        C.curve_tube(f"{spec['name']}_upper_lid_{tag}", lid, 0.0032, m["skin"], coll)
    return body, head


def build_hands(spec, coll, m):
    mat = m["glove"] if spec["gloves"] else m["skin"]
    bm = bmesh.new()
    for sx, tag in ((-1, "l"), (1, "r")):
        wx = sx * 0.255
        C.add_sphere(bm, (wx, 0.045, 0.865), (0.033, 0.024, 0.047), segments=14,
                     rings=10)
        for k in range(4):
            x = wx + (k - 1.5) * 0.0135
            top = (x, 0.052, 0.833)
            mid = (x, 0.062, 0.790)
            tip = (x - sx * 0.002, 0.056, 0.752)
            C.add_tube(bm, top, mid, 0.0075, 0.0072, segments=6)
            C.add_tube(bm, mid, tip, 0.0072, 0.0060, segments=6)
            C.add_sphere(bm, tip, (0.006, 0.008, 0.006), segments=8, rings=6)
        C.add_tube(bm, (wx - sx * 0.022, 0.043, 0.862),
                   (wx - sx * 0.034, 0.062, 0.822), 0.010, 0.008, segments=6)
        C.add_sphere(bm, (wx - sx * 0.034, 0.062, 0.818), (0.008, 0.009, 0.008),
                     segments=8, rings=6)
        if spec["gloves"]:
            for k in range(3):
                C.add_box(bm, (wx + (k - 1) * 0.011, 0.071, 0.842),
                          (0.021, 0.004, 0.012))
    return C.obj_from_bm(f"{spec['name']}_hands", bm, mat, coll, subsurf=1,
                         smooth=True)


# --------------------------------------------------------------------------
# clothing
# --------------------------------------------------------------------------
def build_shirt(spec, coll, m):
    bm = bmesh.new()
    C.add_sphere(bm, (0, 0, 1.235), (0.196, 0.125, 0.245), segments=24, rings=14)
    C.add_sphere(bm, (0, 0, 1.38), (0.205, 0.112, 0.08), segments=22, rings=12)
    C.add_cyl(bm, (0, 0, 1.475), 0.072, 0.10, axis="Z", segments=18)
    shirt = C.obj_from_bm(f"{spec['name']}_shirt", bm, m["shirt"], coll, subsurf=1,
                          smooth=True, displace=0.004)
    # sleeves: smooth lofted shells with no internal caps
    sleeves = []
    for sx, tag in ((-1, "l"), (1, "r")):
        sl = limb_loft(f"{spec['name']}_sleeve_{tag}",
                       (sx * 0.155, 0.0, 1.410), (sx * 0.215, 0.02, 1.18),
                       (sx * 0.255, 0.045, 0.902), 0.098, 0.070, 0.044,
                       m["shirt"], coll, rings=16, solidify=0.006, subsurf=2,
                       displace=0.003)
        sleeves.append(sl)
        bm = bmesh.new()
        C.add_cyl(bm, (sx * 0.256, 0.045, 0.900), 0.047, 0.035, axis="Z",
                  segments=14)
        C.obj_from_bm(f"{spec['name']}_shirt_cuff_{tag}", bm, m["shirt"], coll,
                      bevel=0.003, smooth=True)
    # collar
    collar = loft(f"{spec['name']}_collar", [
        (1.455, 0.078, 0.070, 0.0), (1.505, 0.088, 0.078, 0.5),
        (1.52, 0.082, 0.073, 1.0),
    ], m["shirt"], coll, segments=20, solidify=0.006, subsurf=1)
    # button placket and buttons
    bm = bmesh.new()
    C.add_box(bm, (0, 0.126, 1.24), (0.016, 0.012, 0.28))
    for i in range(4):
        C.add_cyl(bm, (0, 0.137, 1.12 + i * 0.072), 0.007, 0.006, axis="Y",
                  segments=8)
    C.obj_from_bm(f"{spec['name']}_shirt_buttons", bm, m["button"], coll,
                  bevel=0.001, smooth=True)
    return shirt, sleeves, collar


def build_trousers(spec, coll, m):
    bm = bmesh.new()
    C.add_sphere(bm, (0, 0, 0.985), (0.175, 0.112, 0.10), segments=20, rings=12)
    C.obj_from_bm(f"{spec['name']}_trouser_seat", bm, m["trousers"], coll,
                  subsurf=1, smooth=True, displace=0.004)
    legs = []
    for sx, tag in ((-1, "l"), (1, "r")):
        leg = limb_loft(f"{spec['name']}_trouser_leg_{tag}",
                        (sx * 0.100, 0.0, 1.00), (sx * 0.113, 0.02, 0.55),
                        (sx * 0.115, 0.015, 0.105), 0.118, 0.075, 0.061,
                        m["trousers"], coll, rings=18, solidify=0.007,
                        subsurf=2, displace=0.005)
        legs.append(leg)
    ridges = []
    for sx in (-1, 1):
        ridges += [
            ((sx * 0.08, 0.10, 0.88), (sx * 0.13, 0.08, 0.65)),
            ((sx * 0.14, 0.09, 0.60), (sx * 0.09, 0.10, 0.36)),
            ((sx * 0.12, 0.08, 0.12), (sx * 0.12, 0.11, 0.20)),
        ]
    C.fold_ridges(f"{spec['name']}_trouser_folds", ridges, 0.007,
                  m["trousers"], coll, seed=4)
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 1.00), (0.335, 0.215, 0.035))
    C.obj_from_bm(f"{spec['name']}_waistband", bm, m["trousers"], coll,
                  bevel=0.006, smooth=True)
    return legs


def build_shoes(spec, coll, m):
    bm = bmesh.new()
    for sx in (-1, 1):
        x = sx * 0.115
        C.add_sphere(bm, (x, 0.035, 0.075), (0.060, 0.145, 0.065), segments=20,
                     rings=12)
        if spec["boots"]:
            C.add_cyl(bm, (x, 0.015, 0.22), 0.072, 0.28, axis="Z", segments=16)
            C.add_cyl(bm, (x, 0.015, 0.34), 0.078, 0.05, axis="Z", segments=16)
        else:
            C.add_cyl(bm, (x, 0.015, 0.12), 0.055, 0.10, axis="Z", segments=14)
    shoes = C.obj_from_bm(f"{spec['name']}_shoes", bm, m["shoe"], coll,
                          bevel=0.008, bevel_seg=2, subsurf=1, smooth=True)
    bm = bmesh.new()
    for sx in (-1, 1):
        x = sx * 0.115
        C.add_box(bm, (x, 0.02, 0.022), (0.122, 0.30, 0.044))
        C.add_box(bm, (x, 0.155, 0.032), (0.115, 0.035, 0.03))
        if spec["boots"]:
            C.add_box(bm, (x, 0.02, 0.055), (0.128, 0.31, 0.03))
    soles = C.obj_from_bm(f"{spec['name']}_soles", bm, m["sole"], coll,
                          bevel=0.012, bevel_seg=2, smooth=True)
    bm = bmesh.new()
    for sx in (-1, 1):
        x = sx * 0.115
        for i in range(4):
            C.add_tube(bm, (x - 0.042, -0.03 + i * 0.035, 0.125),
                       (x + 0.042, -0.03 + i * 0.035, 0.122), 0.004,
                       segments=5)
        C.add_box(bm, (x, 0.15, 0.10), (0.09, 0.02, 0.02))
    C.obj_from_bm(f"{spec['name']}_shoe_laces", bm, m["button"], coll,
                  bevel=0.001, smooth=True)
    return shoes, soles


def build_coat(spec, coll, m):
    if spec["coat"]:
        rings = [(1.46, 0.125, 0.105, 0.0), (1.42, 0.235, 0.145, 0.2),
                 (1.30, 0.235, 0.150, 0.9), (1.15, 0.215, 0.145, 1.4),
                 (1.00, 0.205, 0.140, 2.0), (0.82, 0.235, 0.160, 2.6),
                 (0.62, 0.255, 0.175, 3.1), (0.54, 0.260, 0.180, 3.5)]
        outer = loft(f"{spec['name']}_long_coat", rings, m["outer"], coll,
                     segments=32, solidify=0.014, subsurf=1, displace=0.006,
                     wrinkle=0.016)
        cuff_z = 0.90
    elif spec["jacket"]:
        rings = [(1.46, 0.125, 0.105, 0.0), (1.42, 0.233, 0.145, 0.3),
                 (1.30, 0.230, 0.148, 0.8), (1.15, 0.212, 0.142, 1.2),
                 (1.00, 0.200, 0.138, 1.8), (0.84, 0.210, 0.145, 2.3),
                 (0.80, 0.214, 0.148, 2.6)]
        outer = loft(f"{spec['name']}_jacket", rings, m["outer"], coll,
                     segments=30, solidify=0.013, subsurf=1, displace=0.008,
                     wrinkle=0.016)
        cuff_z = 0.90
    else:
        return None
    for sx, tag in ((-1, "l"), (1, "r")):
        limb_loft(f"{spec['name']}_coat_sleeve_{tag}",
                  (sx * 0.155, 0.0, 1.410), (sx * 0.218, 0.02, 1.18),
                  (sx * 0.260, 0.045, cuff_z), 0.101, 0.073, 0.054,
                  m["outer"], coll, rings=16, solidify=0.008, subsurf=2,
                  displace=0.004)
        bm = bmesh.new()
        C.add_cyl(bm, (sx * 0.261, 0.045, cuff_z - 0.005), 0.059, 0.044,
                  axis="Z", segments=16)
        C.obj_from_bm(f"{spec['name']}_coat_cuff_{tag}", bm, m["outer"], coll,
                      bevel=0.003, smooth=True)
    # lapels and collar
    bm = bmesh.new()
    C.add_box(bm, (0, 0, 1.455), (0.22, 0.03, 0.055))
    for sx in (-1, 1):
        mat = (Matrix.Translation((sx * 0.065, 0.145, 1.36))
               @ Matrix.Rotation(math.radians(sx * 12), 4, "Y")
               @ Matrix.Diagonal(Vector((0.065, 0.014, 0.19, 1.0))))
        bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    C.obj_from_bm(f"{spec['name']}_lapels", bm, m["outer"], coll,
                  bevel=0.008, smooth=True)
    # front seam, buttons and welt pockets
    bm = bmesh.new()
    C.add_box(bm, (0, 0.155, 1.15), (0.010, 0.015, 0.55))
    for i in range(3):
        C.add_cyl(bm, (0.0, 0.166, 1.27 - i * 0.18),
                  0.011, 0.008, axis="Y", segments=10)
    C.obj_from_bm(f"{spec['name']}_coat_buttons", bm, m["button"], coll,
                  bevel=0.003, smooth=True)
    bm = bmesh.new()
    for sx in (-1, 1):
        C.add_box(bm, (sx * 0.145, 0.150, 0.92), (0.11, 0.012, 0.07))
    C.obj_from_bm(f"{spec['name']}_coat_pockets", bm, m["outer"], coll,
                  bevel=0.004, smooth=True)
    C.fold_ridges(f"{spec['name']}_coat_folds", [
        ((-0.18, 0.10, 1.06), (-0.23, 0.10, 0.70)),
        ((0.17, 0.12, 0.98), (0.22, 0.12, 0.62)),
        ((0.0, 0.17, 0.58), (0.12, 0.16, 0.56)),
    ], 0.009, m["outer"], coll, seed=7)
    return outer


def build_vest(spec, coll, m):
    rings = [(1.43, 0.215, 0.142, 0.0), (1.33, 0.225, 0.155, 0.4),
             (1.18, 0.225, 0.160, 0.9), (1.06, 0.215, 0.155, 1.3),
             (1.02, 0.205, 0.148, 1.6)]
    vest = loft(f"{spec['name']}_tactical_vest", rings, m["vest"], coll,
                segments=28, solidify=0.018, subsurf=1, displace=0.004,
                wrinkle=0.006)
    bm = bmesh.new()
    for sx in (-1, 1):
        for z in (1.12, 1.22, 1.32):
            C.add_box(bm, (sx * 0.09, 0.165, z), (0.12, 0.065, 0.10))
            C.add_box(bm, (sx * 0.09, 0.20, z + 0.025), (0.125, 0.02, 0.055))
    C.add_box(bm, (-0.15, 0.155, 1.30), (0.10, 0.035, 0.13))
    C.add_cyl(bm, (-0.15, 0.17, 1.42), 0.007, 0.22, axis="Z", segments=7)
    C.obj_from_bm(f"{spec['name']}_vest_pouches", bm, m["vest"], coll,
                  bevel=0.006, smooth=True)
    bm = bmesh.new()
    for sx in (-1, 1):
        C.add_box(bm, (sx * 0.12, 0.03, 1.45), (0.075, 0.24, 0.025))
    for z in (1.14, 1.25, 1.36):
        C.add_box(bm, (0, 0.19, z), (0.02, 0.02, 0.05))
    C.obj_from_bm(f"{spec['name']}_vest_straps", bm, m["vest_dark"], coll,
                  bevel=0.003, smooth=True)
    return vest


def build_belt(spec, coll, m):
    rings = [(1.00, 0.178, 0.116, 0.0), (0.985, 0.182, 0.12, 0.4),
             (0.955, 0.18, 0.118, 0.8)]
    loft(f"{spec['name']}_belt", rings, m["belt"], coll, segments=28,
         solidify=0.012, subsurf=1, wrinkle=0.002)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.128, 0.978), (0.065, 0.025, 0.055))
    if spec["gear"]:
        # radio, holster, torch and pouches
        C.add_box(bm, (-0.16, 0.02, 0.925), (0.075, 0.055, 0.14))
        C.add_cyl(bm, (-0.16, 0.02, 1.02), 0.008, 0.15, axis="Z", segments=7)
        C.add_box(bm, (0.20, 0.02, 0.90), (0.085, 0.07, 0.19))
        C.add_box(bm, (0.205, -0.025, 0.99), (0.05, 0.10, 0.045))
        C.add_box(bm, (0.205, 0.075, 0.92), (0.065, 0.035, 0.10))
        C.add_box(bm, (0.205, 0.085, 0.985), (0.07, 0.045, 0.035))
        C.add_cyl(bm, (0.16, 0.04, 0.88), 0.025, 0.18, axis="Y", segments=10)
        C.add_box(bm, (-0.02, 0.02, 0.90), (0.08, 0.05, 0.10))
        C.add_box(bm, (0.09, 0.02, 0.90), (0.06, 0.045, 0.09))
    C.obj_from_bm(f"{spec['name']}_belt_kit", bm, m["gear"], coll,
                  bevel=0.006, smooth=True)


# --------------------------------------------------------------------------
# head details, hair, masks and uniforms
# --------------------------------------------------------------------------
def build_hair(spec, coll, m):
    if not spec["hair_visible"]:
        return None
    bm = bmesh.new()
    C.add_sphere(bm, (0, -0.005, 1.702), (0.103, 0.114, 0.098), segments=24,
                 rings=16)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        if c.z < 1.605 or (c.y > 0.055 and c.z < 1.728):
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    hair = C.obj_from_bm(f"{spec['name']}_hair", bm, m["hair"], coll, solidify=0.012,
                         subsurf=1, smooth=True, displace=0.003)
    bm = bmesh.new()
    for sx in (-1, 1):
        C.add_sphere(bm, (sx * 0.098, 0.005, 1.665), (0.012, 0.022, 0.035),
                     segments=10, rings=8)
    C.obj_from_bm(f"{spec['name']}_sideburns", bm, m["hair"], coll,
                  bevel=0.002, smooth=True)
    return hair


def build_cap(spec, coll, m):
    bm = bmesh.new()
    C.add_cyl(bm, (0, 0, 1.80), 0.112, 0.08, axis="Z", segments=24, r2=0.105)
    C.add_cyl(bm, (0, 0.02, 1.755), 0.114, 0.025, axis="Z", segments=24)
    C.obj_from_bm(f"{spec['name']}_cap_crown", bm, m["cap"], coll,
                  bevel=0.008, smooth=True)
    bm = bmesh.new()
    C.add_sphere(bm, (0, 0.145, 1.745), (0.115, 0.105, 0.018), segments=24,
                 rings=8)
    C.obj_from_bm(f"{spec['name']}_cap_brim", bm, m["cap"], coll, smooth=True)
    bm = bmesh.new()
    C.add_box(bm, (0, 0.105, 1.775), (0.085, 0.012, 0.045))
    C.obj_from_bm(f"{spec['name']}_cap_badge", bm, m["button"], coll,
                  bevel=0.003, smooth=True)
    return None


def _mask_straps(prefix, coll, mat, x0, z0, y0=0.075):
    for sx in (-1, 1):
        C.curve_tube(f"{prefix}_strap_{'l' if sx < 0 else 'r'}", [
            (sx * x0, y0, z0), (sx * 0.085, 0.02, z0 + 0.01),
            (sx * 0.09, -0.075, z0 - 0.01),
        ], 0.0045, mat, coll)


def build_mask(spec, coll, m):
    name = spec["name"]
    kind = spec["mask"]
    if kind == "balaclava":
        bm = bmesh.new()
        C.add_sphere(bm, (0, -0.004, 1.650), (0.124, 0.136, 0.150), segments=28,
                     rings=18)
        kill = []
        for f in bm.faces:
            c = f.calc_center_median()
            if c.z < 1.50:
                kill.append(f)
            elif 1.652 < c.z < 1.694 and c.y > 0.02:
                kill.append(f)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bal = C.obj_from_bm(f"{name}_balaclava", bm, m["mask_fabric"], coll,
                            solidify=0.009, subsurf=1, smooth=True, displace=0.002)
        # half-face respirator over the balaclava
        bm = bmesh.new()
        C.add_sphere(bm, (0, 0.083, 1.585), (0.076, 0.058, 0.062), segments=22,
                     rings=14)
        kill = []
        for f in bm.faces:
            c = f.calc_center_median()
            if c.y < 0.045:
                kill.append(f)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        C.obj_from_bm(f"{name}_respirator", bm, m["mask_rubber"], coll,
                      solidify=0.01, subsurf=1, smooth=True)
        bm = bmesh.new()
        C.add_cyl(bm, (0, 0.138, 1.585), 0.025, 0.025, axis="Y", segments=14)
        for sx in (-1, 1):
            C.add_cyl(bm, (sx * 0.075, 0.095, 1.585), 0.022, 0.018, axis="X",
                      segments=12)
        C.obj_from_bm(f"{name}_respirator_filters", bm, m["mask_rubber"], coll,
                      bevel=0.003, smooth=True)
        _mask_straps(f"{name}_respirator", coll, m["mask_fabric"], 0.085, 1.60)
        return bal

    if kind == "surgical":
        bm = bmesh.new()
        nx, nz = 18, 8
        verts = []
        for iz in range(nz + 1):
            row = []
            tz = iz / nz
            z = 1.532 + tz * 0.110
            for ix in range(nx + 1):
                tx = ix / nx
                x = (tx - 0.5) * 0.155
                y = 0.143 - 0.030 * (abs(x) / 0.0775) ** 2 + 0.004 * math.sin(tz * 34)
                row.append(bm.verts.new((x, y, z)))
            verts.append(row)
        for iz in range(nz):
            for ix in range(nx):
                bm.faces.new((verts[iz][ix], verts[iz][ix + 1],
                              verts[iz + 1][ix + 1], verts[iz + 1][ix]))
        mask = C.obj_from_bm(f"{name}_surgical_mask", bm, m["mask_paper"], coll,
                             solidify=0.005, subsurf=1, smooth=True)
        bm = bmesh.new()
        for z in (1.560, 1.589, 1.618):
            C.add_tube(bm, (-0.075, 0.130, z), (0.075, 0.130, z), 0.0025,
                       segments=6)
        C.obj_from_bm(f"{name}_mask_pleats", bm, m["mask_paper"], coll,
                      smooth=True)
        _mask_straps(f"{name}_surgical", coll, m["mask_paper"], 0.075, 1.60,
                     y0=0.125)
        return mask

    if kind == "gaiter":
        rings = [(1.500, 0.112, 0.118, 0.0), (1.555, 0.124, 0.138, 0.4),
                 (1.610, 0.122, 0.138, 0.9), (1.652, 0.110, 0.123, 1.4)]
        gaiter = loft(f"{name}_gaiter_mask", rings, m["mask_fabric"], coll,
                      segments=24, solidify=0.007, subsurf=1, displace=0.003,
                      wrinkle=0.01)
        C.fold_ridges(f"{name}_gaiter_folds", [
            ((-0.07, 0.09, 1.61), (0.05, 0.108, 1.60)),
            ((-0.05, 0.10, 1.57), (0.06, 0.10, 1.58)),
        ], 0.004, m["mask_fabric"], coll, seed=11)
        return gaiter

    # dust mask (Lenny)
    bm = bmesh.new()
    C.add_sphere(bm, (0, 0.099, 1.583), (0.078, 0.052, 0.058), segments=22,
                 rings=14)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        if c.y < 0.047:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    dust = C.obj_from_bm(f"{name}_dust_mask", bm, m["mask_paper"], coll,
                         solidify=0.005, subsurf=1, smooth=True)
    bm = bmesh.new()
    for z in (1.560, 1.583, 1.606):
        C.add_tube(bm, (-0.067, 0.113, z), (0.067, 0.113, z), 0.003, segments=6)
    C.obj_from_bm(f"{name}_dust_mask_ridges", bm, m["mask_paper"], coll,
                  smooth=True)
    _mask_straps(f"{name}_dust", coll, m["mask_paper"], 0.075, 1.60, y0=0.085)
    return dust


def build_glasses(spec, coll, m):
    bm = bmesh.new()
    for sx in (-1, 1):
        cx = sx * 0.040
        # rounded rectangular frame from tubes
        pts = []
        for i in range(17):
            a = 2 * math.pi * i / 16
            pts.append((cx + math.cos(a) * 0.034, 0.122 + 0.002 * math.cos(a*2),
                        1.665 + math.sin(a) * 0.022))
        C.curve_tube(f"{spec['name']}_glasses_frame_{'l' if sx < 0 else 'r'}",
                     pts, 0.0035, m["glasses_frame"], coll, cyclic=True)
        C.add_tube(bm, (cx + sx * 0.034, 0.122, 1.665),
                   (sx * 0.103, 0.02, 1.665), 0.0025, segments=6)
        C.add_box(bm, (cx, 0.122, 1.665), (0.062, 0.002, 0.040))
    C.add_tube(bm, (-0.008, 0.122, 1.665), (0.008, 0.122, 1.665), 0.003,
               segments=6)
    lens = C.obj_from_bm(f"{spec['name']}_safety_glasses", bm, m["glasses"],
                         coll, bevel=0.001, subsurf=1, smooth=True)
    return lens


def build_uniform_details(spec, coll, m):
    bm = bmesh.new()
    # epaulets, badge, name tape, tie
    for sx in (-1, 1):
        C.add_box(bm, (sx * 0.15, 0.0, 1.445), (0.11, 0.075, 0.015))
    C.add_box(bm, (-0.075, 0.128, 1.34), (0.055, 0.012, 0.07))
    C.add_box(bm, (0.075, 0.128, 1.34), (0.07, 0.012, 0.025))
    if spec["tie"]:
        C.add_box(bm, (0, 0.133, 1.36), (0.035, 0.012, 0.16))
        C.add_box(bm, (0, 0.133, 1.44), (0.048, 0.012, 0.05))
    C.obj_from_bm(f"{spec['name']}_uniform_details", bm, m["button"], coll,
                  bevel=0.003, smooth=True)
    if spec["badge"]:
        bm = bmesh.new()
        C.add_cyl(bm, (0.10, 0.142, 1.27), 0.022, 0.006, axis="Y", segments=10)
        C.obj_from_bm(f"{spec['name']}_id_badge", bm, m["button"], coll,
                      bevel=0.002, smooth=True)
        C.curve_tube(f"{spec['name']}_lanyard", [
            (-0.075, 0.04, 1.478), (-0.06, 0.12, 1.40), (0.0, 0.145, 1.31),
            (0.06, 0.12, 1.40), (0.075, 0.04, 1.478),
        ], 0.004, m["lanyard"], coll)


# --------------------------------------------------------------------------
# character assembly
# --------------------------------------------------------------------------
def build_character(spec: dict) -> dict:
    C.clear_scene()
    name = spec["name"]
    coll = C.new_collection(f"CHAR_{name}")
    m = {
        "skin": C.get_material(spec["skin"]),
        "under": C.get_material("fabric_tactical"),
        "hair": C.get_material(spec["hair"]),
        "eye_white": C.get_material("eye_sclera"),
        "iris": C.get_material("eye_iris"),
        "pupil": C.get_material("rubber_black"),
        "shirt": C.get_material(spec["shirt"]),
        "trousers": C.get_material(spec["trousers"]),
        "outer": C.get_material(spec["outer"]) if spec["outer"] else None,
        "vest": C.get_material("fabric_tactical"),
        "vest_dark": C.get_material("leather_black"),
        "belt": C.get_material("leather_black"),
        "gear": C.get_material("leather_black"),
        "shoe": C.get_material("leather_black"),
        "sole": C.get_material("rubber_black"),
        "button": C.get_material("steel_galv"),
        "mask_paper": C.get_material("fabric_mask"),
        "mask_fabric": C.get_material("fabric_tactical"),
        "mask_rubber": C.get_material("rubber_black"),
        "glasses": C.get_material("glass_clear", metallic=0.0, roughness=0.06,
                                  alpha=0.25),
        "glasses_frame": C.get_material("leather_black"),
        "glove": C.get_material("leather_black"),
        "cap": C.get_material("fabric_navy"),
        "lanyard": C.get_material("fabric_navy"),
    }
    build_body(spec, coll, m)
    build_hands(spec, coll, m)
    build_shirt(spec, coll, m)
    build_trousers(spec, coll, m)
    build_shoes(spec, coll, m)
    if spec["coat"] or spec["jacket"]:
        build_coat(spec, coll, m)
    if spec["vest"]:
        build_vest(spec, coll, m)
    build_belt(spec, coll, m)
    if spec["uniform"]:
        build_uniform_details(spec, coll, m)
    build_hair(spec, coll, m)
    if spec["cap"]:
        build_cap(spec, coll, m)
    build_mask(spec, coll, m)
    if spec["glasses"]:
        build_glasses(spec, coll, m)

    if abs(spec.get("height", 1.0) - 1.0) > 1e-6:
        s = spec["height"]
        for obj in coll.objects:
            if obj.type == "MESH":
                obj.scale = (s, s, s)
    return C.finish(name, coll, CATEGORY, ground_char=True)


def specs():
    return [
        dict(_default_spec(), name="Lenny", label="Lenny", height=0.995,
             skin="skin_pale", hair="hair_brown", shirt="fabric_scrub",
             trousers="fabric_coat", outer="fabric_coat", jacket=True,
             boots=False, mask="dust", badge=True, glasses=False,
             hair_visible=True),
        dict(_default_spec(), name="Pitty", label="Pitty", height=1.025,
             skin="skin_ruddy", hair="hair_brown", shirt="fabric_tactical",
             trousers="fabric_tactical", outer="fabric_tactical", vest=True,
             gloves=True, boots=True, mask="balaclava", gear=True,
             hair_visible=False, cap=False),
        dict(_default_spec(), name="DrRizor", label="Dr. Rizor", height=0.985,
             skin="skin_pale", hair="hair_grey", shirt="fabric_scrub",
             trousers="fabric_coat", outer="fabric_coat", coat=True,
             boots=False, mask="surgical", glasses=True, badge=True,
             tie=True, hair_visible=True),
        dict(_default_spec(), name="Guard", label="St. Jude Guard", height=1.04,
             skin="skin_ruddy", hair="hair_brown", shirt="fabric_navy",
             trousers="fabric_navy", outer=None, vest=False, boots=True,
             mask="gaiter", cap=True, gear=True, uniform=True,
             hair_visible=False),
    ]


def build_all() -> list[dict]:
    return [build_character(s) for s in specs()]

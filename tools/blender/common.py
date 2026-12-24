"""Shared Blender-side construction helpers for St. Jude Asylum.

Every asset is built from bmesh geometry, receives bevels and either
Subdivision Surface or Weighted Normal shading, is UV unwrapped, and is
assigned a procedural PBR material with distinct Albedo / Roughness /
Metallic / Normal / Ambient Occlusion image slots.

Blender coordinates are metric and Z-up while building.  The glTF exporter
converts to the glTF/Godot convention (+Y up, front facing -Z); characters
are modelled facing +Y in Blender so they face -Z after export.
"""
from __future__ import annotations

import math
import os
import random
from pathlib import Path

import bpy  # must be imported before bmesh when running through the bpy module
import bmesh
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "assets" / "models" / "textures"
MODEL_DIR = ROOT / "assets" / "models"
BLEND_DIR = ROOT / "source_blend"
for _p in (TEX_DIR, MODEL_DIR, BLEND_DIR):
    _p.mkdir(parents=True, exist_ok=True)

TEXTURE_RES = 256
_MATERIALS: dict[str, bpy.types.Material] = {}
_GLTF_AO_GROUP = None


# --------------------------------------------------------------------------
# scene / collection plumbing
# --------------------------------------------------------------------------
def clear_scene() -> None:
    """Remove objects and collections but keep generated materials/images."""
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def new_collection(name: str) -> bpy.types.Collection:
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_object(obj: bpy.types.Object, coll: bpy.types.Collection) -> None:
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    coll.objects.link(obj)


def select_only(objs: list[bpy.types.Object]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    if objs:
        bpy.context.view_layer.objects.active = objs[0]


# --------------------------------------------------------------------------
# procedural texture generation
# --------------------------------------------------------------------------
def _smooth(t: np.ndarray) -> np.ndarray:
    return t * t * (3.0 - 2.0 * t)


def value_noise(shape: tuple[int, int], res: int, rng: np.random.Generator) -> np.ndarray:
    h, w = shape
    grid = rng.random((res + 1, res + 1)).astype(np.float32)
    yy = np.arange(h, dtype=np.float32) * res / h
    xx = np.arange(w, dtype=np.float32) * res / w
    y0 = np.floor(yy).astype(np.int32)
    x0 = np.floor(xx).astype(np.int32)
    ty = _smooth(yy - y0)[:, None]
    tx = _smooth(xx - x0)[None, :]
    g00 = grid[np.ix_(y0, x0)]
    g01 = grid[np.ix_(y0, x0 + 1)]
    g10 = grid[np.ix_(y0 + 1, x0)]
    g11 = grid[np.ix_(y0 + 1, x0 + 1)]
    top = g00 * (1 - tx) + g01 * tx
    bot = g10 * (1 - tx) + g11 * tx
    return top * (1 - ty) + bot * ty


def fbm(shape: tuple[int, int], seed: int, base_res: int = 4, octaves: int = 5,
        persistence: float = 0.5) -> np.ndarray:
    rng = np.random.default_rng(seed)
    out = np.zeros(shape, dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for i in range(octaves):
        res = min(base_res * (2 ** i), min(shape) // 2)
        out += amp * value_noise(shape, max(1, res), rng)
        norm += amp
        amp *= persistence
    out /= max(norm, 1e-6)
    return np.clip(out, 0.0, 1.0)


def _mix(a: np.ndarray, b: np.ndarray, mask: np.ndarray) -> np.ndarray:
    m = np.clip(mask, 0, 1)[..., None]
    return a * (1.0 - m) + b * m


def _rgb(hex_or_tuple) -> np.ndarray:
    if isinstance(hex_or_tuple, str):
        s = hex_or_tuple.lstrip("#")
        return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float32)
    return np.array(hex_or_tuple, dtype=np.float32)


def _save_image(name: str, arr: np.ndarray, colorspace: str) -> bpy.types.Image:
    h, w = arr.shape[:2]
    rgba = np.ones((h, w, 4), dtype=np.float32)
    if arr.ndim == 2:
        rgba[..., 0] = arr
        rgba[..., 1] = arr
        rgba[..., 2] = arr
    else:
        rgba[..., :3] = np.clip(arr, 0, 1)
    img = bpy.data.images.new(name, width=w, height=h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(rgba.ravel())
    path = TEX_DIR / f"{name}.png"
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def _height_normal(height: np.ndarray, strength: float) -> np.ndarray:
    gy, gx = np.gradient(height.astype(np.float32))
    nx = -gx * strength * 12.0
    ny = -gy * strength * 12.0
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], axis=-1) * 0.5 + 0.5


def _cavity_ao(height: np.ndarray) -> np.ndarray:
    blur = (height + np.roll(height, 1, 0) + np.roll(height, -1, 0)
            + np.roll(height, 1, 1) + np.roll(height, -1, 1)) / 5.0
    cav = np.clip(0.55 + (height - blur) * 4.0 + height * 0.35, 0.35, 1.0)
    return cav


def _base_pattern(style: str, seed: int, res: int):
    """Return albedo, roughness scalar map, metallic map, height, params."""
    shape = (res, res)
    n1 = fbm(shape, seed, 3, 5)
    n2 = fbm(shape, seed + 11, 8, 4)
    fine = fbm(shape, seed + 23, 32, 3)
    yy, xx = np.mgrid[0:1:complex(res), 0:1:complex(res)]
    if style == "paint":
        base = _rgb("#9aa58c")
        dirt = fbm(shape, seed + 31, 2, 4)
        peel = np.clip((n1 - 0.58) * 6.0, 0, 1) * np.clip((0.62 - n2) * 3.0, 0, 1)
        concrete = _rgb("#7c7a70") * (0.75 + 0.35 * n2[..., None])
        alb = _mix(np.clip(base * (0.72 + 0.45 * n2[..., None]), 0, 1), concrete,
                   np.clip(peel * 1.4 + np.clip((dirt - 0.7) * 3.0, 0, 1) * 0.5, 0, 1))
        rough = 0.62 + 0.25 * n2 + 0.2 * peel
        metal = np.zeros(shape)
        height = peel * 0.6 + n2 * 0.35
        return alb, rough, metal, height, 0.55
    if style == "concrete":
        base = _rgb("#77776e")
        alb = np.clip(base * (0.62 + 0.55 * n2[..., None]), 0, 1)
        stains = np.clip((fbm(shape, seed + 5, 2, 4) - 0.55) * 2.4, 0, 1)
        alb = _mix(alb, _rgb("#4d4a42"), stains * 0.45)
        cracks = np.clip((np.abs(n2 - 0.5) - 0.47) * 20.0, 0, 1)
        alb = _mix(alb, _rgb("#2f2e2a"), cracks * 0.7)
        rough = 0.82 + 0.15 * fine
        return alb, rough, np.zeros(shape), cracks * 0.5 + n2 * 0.4, 0.8
    if style == "tile":
        base = _rgb("#8f9387")
        grout = np.clip((np.abs(((xx * 4) % 1) - 0.5) - 0.45) * 30, 0, 1)
        grout += np.clip((np.abs(((yy * 4) % 1) - 0.5) - 0.45) * 30, 0, 1)
        grout = np.clip(grout, 0, 1)
        alb = _mix(np.clip(base * (0.7 + 0.35 * n2[..., None]), 0, 1), _rgb("#4c4b45"),
                   grout * 0.9)
        alb = _mix(alb, _rgb("#5e5b4e"), np.clip((n1 - 0.62) * 3, 0, 1) * 0.4)
        rough = 0.48 + 0.3 * grout + 0.1 * n2
        height = (1 - grout) * 0.4 + n2 * 0.15
        return alb, rough, np.zeros(shape), height, 0.35
    if style == "asphalt":
        base = _rgb("#2c2e30")
        speck = (fine > 0.66).astype(np.float32)
        alb = np.clip(base * (0.55 + 0.8 * n2[..., None]) + speck[..., None] * 0.12, 0, 1)
        wet = np.clip((fbm(shape, seed + 3, 2, 4) - 0.47) * 3.0, 0, 1)
        alb = _mix(alb, _rgb("#1b1e20"), wet * 0.7)
        rough = np.clip(0.72 - wet * 0.5 + 0.12 * fine, 0.08, 1.0)
        height = speck * 0.15 + n2 * 0.3
        return alb, rough, np.zeros(shape), height, 0.9
    if style == "metal":
        base = _rgb("#8b9095")
        rust = np.clip((fbm(shape, seed + 7, 3, 5) - 0.5) * 3.2, 0, 1)
        rust *= np.clip((fbm(shape, seed + 19, 2, 4) - 0.35) * 2.0, 0, 1)
        alb = _mix(np.clip(base * (0.55 + 0.6 * n2[..., None]), 0, 1),
                   _rgb("#6f3b20") * (0.7 + 0.5 * n2[..., None]), rust * 0.9)
        rough = 0.34 + 0.5 * rust + 0.15 * n2
        metal = np.clip(1.0 - rust * 1.3, 0, 1)
        height = rust * 0.5 + n2 * 0.2
        return alb, rough, metal, height, 0.65
    if style == "galv":
        base = _rgb("#9da4a7")
        spangle = fbm(shape, seed + 41, 6, 4)
        alb = np.clip(base * (0.7 + 0.4 * spangle[..., None]), 0, 1)
        rough = 0.42 + 0.25 * n2
        metal = np.ones(shape)
        return alb, rough, metal, spangle * 0.35, 0.4
    if style == "rust":
        base = _rgb("#6d3a20")
        alb = np.clip(base * (0.6 + 0.65 * n2[..., None]), 0, 1)
        alb = _mix(alb, _rgb("#2f2119"), np.clip((n1 - 0.65) * 3, 0, 1))
        rough = 0.82 + 0.15 * fine
        return alb, rough, np.clip(0.5 - n2, 0, 1), n2 * 0.8, 0.9
    if style == "fabric":
        weave = (np.sin(xx * res * 0.55) * np.sin(yy * res * 0.55)) * 0.5 + 0.5
        base = _rgb("#3a4048")
        alb = np.clip(base * (0.7 + 0.35 * n2[..., None] + 0.1 * weave[..., None]), 0, 1)
        alb = _mix(alb, _rgb("#24282d"), np.clip((n1 - 0.66) * 2.4, 0, 1) * 0.5)
        rough = 0.86 + 0.1 * fine
        height = weave * 0.3 + n2 * 0.2
        return alb, rough, np.zeros(shape), height, 0.35
    if style == "canvas":
        weave = (np.sin(xx * res * 0.5) * np.sin(yy * res * 0.5)) * 0.5 + 0.5
        base = _rgb("#8c8a74")
        alb = np.clip(base * (0.68 + 0.4 * n2[..., None] + 0.1 * weave[..., None]), 0, 1)
        stain = np.clip((fbm(shape, seed + 13, 2, 4) - 0.52) * 2.5, 0, 1)
        alb = _mix(alb, _rgb("#55503c"), stain * 0.55)
        rough = 0.88 + 0.1 * fine
        height = weave * 0.35 + n2 * 0.3 + stain * 0.2
        return alb, rough, np.zeros(shape), height, 0.5
    if style == "leather":
        base = _rgb("#2a2622")
        crease = np.clip((np.abs(fbm(shape, seed + 17, 8, 4) - 0.5) - 0.42) * 12, 0, 1)
        alb = _mix(np.clip(base * (0.6 + 0.6 * n2[..., None]), 0, 1), _rgb("#0f0d0b"),
                   crease * 0.7)
        rough = 0.55 + 0.3 * n2
        return alb, rough, np.zeros(shape), crease * 0.6 + n2 * 0.3, 0.7
    if style == "rubber":
        base = _rgb("#1b1c1d")
        alb = np.clip(base * (0.7 + 0.5 * n2[..., None]), 0, 1)
        rough = 0.78 + 0.15 * fine
        return alb, rough, np.zeros(shape), n2 * 0.4, 0.5
    if style == "skin":
        base = np.array([0.76, 0.59, 0.49], dtype=np.float32)
        alb = np.clip(base[None, None, :] * (0.82 + 0.22 * n2[..., None]), 0, 1)
        red = np.clip((fbm(shape, seed + 29, 4, 4) - 0.6) * 2.0, 0, 1) * 0.14
        alb[..., 0] += red
        alb[..., 1] -= red * 0.35
        alb[..., 2] -= red * 0.3
        rough = 0.52 + 0.16 * fine
        pores = np.clip((fine - 0.7) * 4, 0, 1)
        return np.clip(alb, 0, 1), rough, np.zeros(shape), pores * 0.2, 0.25
    if style == "hair":
        base = _rgb("#2d211a")
        strand = 0.5 + 0.5 * np.sin(xx * 900 + fbm(shape, seed + 2, 12, 3) * 30)
        alb = np.clip(base * (0.5 + 0.6 * n2[..., None] + 0.2 * strand[..., None]), 0, 1)
        rough = 0.6 + 0.2 * n2
        return alb, rough, np.zeros(shape), strand * 0.5 + n2 * 0.3, 0.45
    if style == "paper":
        base = _rgb("#b9b19a")
        alb = np.clip(base * (0.78 + 0.3 * n2[..., None]), 0, 1)
        alb = _mix(alb, _rgb("#8f8468"), np.clip((n1 - 0.6) * 2.4, 0, 1) * 0.5)
        rough = 0.85 + 0.1 * fine
        return alb, rough, np.zeros(shape), n2 * 0.3, 0.3
    if style == "wood":
        grain = 0.5 + 0.5 * np.sin(xx * 60 + fbm(shape, seed + 9, 6, 4) * 14)
        base = _rgb("#5d4632")
        alb = np.clip(base * (0.6 + 0.4 * grain[..., None] + 0.2 * n2[..., None]), 0, 1)
        rough = 0.6 + 0.25 * n2
        return alb, rough, np.zeros(shape), grain * 0.4 + n2 * 0.3, 0.5
    if style == "plastic":
        base = _rgb("#b9b39f")
        alb = np.clip(base * (0.82 + 0.22 * n2[..., None]), 0, 1)
        scratch = np.clip((np.abs(fine - 0.5) - 0.46) * 18, 0, 1)
        alb = _mix(alb, _rgb("#8d8776"), scratch * 0.5)
        rough = 0.48 + 0.2 * n2
        return alb, rough, np.zeros(shape), scratch * 0.3 + n2 * 0.1, 0.3
    if style == "porcelain":
        base = _rgb("#d8d6c8")
        chip = np.clip((fbm(shape, seed + 21, 5, 4) - 0.7) * 4, 0, 1)
        alb = _mix(np.clip(base * (0.88 + 0.12 * n2[..., None]), 0, 1), _rgb("#6a6660"),
                   chip * 0.8)
        rough = 0.3 + 0.35 * chip + 0.12 * fine
        return alb, rough, np.zeros(shape), chip * 0.5, 0.25
    if style == "glass":
        base = _rgb("#5b6a6d")
        alb = np.clip(base * (0.7 + 0.2 * n2[..., None]), 0, 1)
        rough = 0.06 + 0.05 * n2
        return alb, rough, np.zeros(shape), np.zeros(shape), 0.05
    if style == "emissive":
        alb = np.ones(shape + (3,), dtype=np.float32) * 0.92
        return alb, np.full(shape, 0.3), np.zeros(shape), np.zeros(shape), 0.0
    # generic
    alb = np.clip(_rgb("#7d7a70") * (0.75 + 0.35 * n2[..., None]), 0, 1)
    return alb, 0.65 + 0.2 * n2, np.zeros(shape), n2 * 0.4, 0.5


RECIPES = {
    "paint_wall": dict(style="paint", seed=10),
    "paint_trim": dict(style="paint", seed=12, tint="#4f5a4d"),
    "concrete": dict(style="concrete", seed=20),
    "tile_floor": dict(style="tile", seed=30),
    "asphalt_wet": dict(style="asphalt", seed=40),
    "steel": dict(style="metal", seed=50),
    "steel_galv": dict(style="galv", seed=52),
    "rust_heavy": dict(style="rust", seed=54),
    "canvas_tent": dict(style="canvas", seed=60),
    "fabric_navy": dict(style="fabric", seed=70, tint="#263345"),
    "fabric_tactical": dict(style="fabric", seed=72, tint="#202326"),
    "fabric_coat": dict(style="fabric", seed=74, tint="#33302c"),
    "fabric_scrub": dict(style="fabric", seed=76, tint="#3e5a55"),
    "fabric_mask": dict(style="fabric", seed=78, tint="#7f9aa8"),
    "leather_black": dict(style="leather", seed=80),
    "rubber_black": dict(style="rubber", seed=82),
    "skin_pale": dict(style="skin", seed=90),
    "skin_ruddy": dict(style="skin", seed=92),
    "hair_brown": dict(style="hair", seed=100),
    "hair_grey": dict(style="hair", seed=102),
    "eye_sclera": dict(style="porcelain", seed=142),
    "eye_iris": dict(style="porcelain", seed=144, tint="#4b4a3a"),
    "paper": dict(style="paper", seed=110),
    "wood_worn": dict(style="wood", seed=120),
    "plastic_beige": dict(style="plastic", seed=130),
    "ceramic": dict(style="porcelain", seed=140),
    "glass_dirty": dict(style="glass", seed=150),
    "glass_clear": dict(style="glass", seed=152),
    "water_puddle": dict(style="glass", seed=154),
    "paint_red": dict(style="paint", seed=14, tint="#7d2b25"),
    "light_panel": dict(style="emissive", seed=160),
}


def _get_ao_group():
    global _GLTF_AO_GROUP
    if _GLTF_AO_GROUP is not None:
        return _GLTF_AO_GROUP
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket(name="Occlusion", in_out="INPUT",
                                   socket_type="NodeSocketColor")
    _GLTF_AO_GROUP = group
    return group


def make_texture_set(name: str, style: str, seed: int, tint: str | None = None,
                     res: int = TEXTURE_RES) -> dict[str, bpy.types.Image | None]:
    key = f"mat_{name}"
    if bpy.data.images.get(f"{key}_albedo"):
        return {
            ch: bpy.data.images.get(f"{key}_{ch}")
            for ch in ("albedo", "rough", "metal", "normal", "ao")
        }
    alb, rough, metal, height, nstr = _base_pattern(style, seed, res)
    if tint:
        t = _rgb(tint)
        lum = alb.mean(axis=2, keepdims=True)
        alb = np.clip(t[None, None, :] * (0.55 + lum * 0.9), 0, 1)
    rough = np.clip(rough, 0.03, 1.0)
    ao = _cavity_ao(height)
    normal = _height_normal(height, nstr)
    imgs = {
        "albedo": _save_image(f"{key}_albedo", alb, "sRGB"),
        "rough": _save_image(f"{key}_rough", rough, "Non-Color"),
        "metal": _save_image(f"{key}_metal", metal, "Non-Color"),
        "normal": _save_image(f"{key}_normal", normal, "Non-Color"),
        "ao": _save_image(f"{key}_ao", ao, "Non-Color"),
    }
    return imgs


def get_material(name: str, metallic: float | None = None, roughness: float | None = None,
                 alpha: float | None = None, emission: float = 0.0,
                 emission_color=(1.0, 0.86, 0.62, 1.0)) -> bpy.types.Material:
    key = f"{name}|{metallic}|{roughness}|{alpha}|{emission}"
    if key in _MATERIALS:
        return _MATERIALS[key]
    recipe = RECIPES.get(name, dict(style="generic", seed=abs(hash(name)) % 9999))
    imgs = make_texture_set(name, recipe["style"], recipe["seed"], recipe.get("tint"))
    suffix = "" if (metallic is None and roughness is None and alpha is None
                    and emission == 0) else f"_{abs(hash(key)) % 100000}"
    mat = bpy.data.materials.new(f"MAT_{name}{suffix}")
    mat.use_nodes = True
    mat.use_backface_culling = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (620, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (280, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def tex(img, loc, non_color=True):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        n.location = loc
        n.interpolation = "Linear"
        return n

    n_alb = tex(imgs["albedo"], (-560, 260))
    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])
    n_rough = tex(imgs["rough"], (-560, 20))
    nt.links.new(n_rough.outputs["Color"], bsdf.inputs["Roughness"])
    n_metal = tex(imgs["metal"], (-560, -220))
    nt.links.new(n_metal.outputs["Color"], bsdf.inputs["Metallic"])
    n_norm = tex(imgs["normal"], (-560, -460))
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.location = (-260, -460)
    nmap.inputs["Strength"].default_value = 0.9
    nt.links.new(n_norm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    n_ao = tex(imgs["ao"], (-560, -700))
    ao_group = nt.nodes.new("ShaderNodeGroup")
    ao_group.node_tree = _get_ao_group()
    ao_group.location = (-240, -700)
    nt.links.new(n_ao.outputs["Color"], ao_group.inputs["Occlusion"])

    # Keep the baked roughness/metallic maps linked on every material.  The
    # glTF exporter packs those two channels plus AO into one ORM texture.
    if roughness is not None and not bsdf.inputs["Roughness"].links:
        bsdf.inputs["Roughness"].default_value = roughness
    if metallic is not None and not bsdf.inputs["Metallic"].links:
        bsdf.inputs["Metallic"].default_value = metallic
    if alpha is not None:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            mat.blend_method = "BLEND"
        except Exception:
            pass
        try:
            mat.surface_render_method = "DITHERED"
        except Exception:
            pass
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission
    mat["pbr_maps"] = "albedo,roughness,metallic,normal,ao"
    _MATERIALS[key] = mat
    return mat


# --------------------------------------------------------------------------
# geometry helpers
# --------------------------------------------------------------------------
def add_box(bm: bmesh.types.BMesh, center, size) -> None:
    mat = Matrix.Translation(Vector(center)) @ Matrix.Diagonal(
        Vector((size[0], size[1], size[2], 1.0)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_sphere(bm: bmesh.types.BMesh, center, radii, segments=24, rings=16) -> None:
    mat = Matrix.Translation(Vector(center)) @ Matrix.Diagonal(
        Vector((radii[0] * 2, radii[1] * 2, radii[2] * 2, 1.0)))
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings,
                              radius=0.5, matrix=mat)


def add_cyl(bm: bmesh.types.BMesh, center, radius, depth, axis="Z", segments=16,
            r2: float | None = None) -> None:
    rot = Matrix.Identity(4)
    if axis == "X":
        rot = Matrix.Rotation(math.radians(90), 4, "Y")
    elif axis == "Y":
        rot = Matrix.Rotation(math.radians(90), 4, "X")
    mat = Matrix.Translation(Vector(center)) @ rot
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=radius, radius2=radius if r2 is None else r2,
                          depth=depth, matrix=mat)


def add_tube(bm: bmesh.types.BMesh, p1, p2, r1, r2=None, segments=12) -> None:
    a = Vector(p1)
    b = Vector(p2)
    d = b - a
    length = d.length
    if length < 1e-6:
        return
    quat = d.to_track_quat("Z", "Y")
    mat = Matrix.Translation((a + b) * 0.5) @ quat.to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=r1, radius2=r1 if r2 is None else r2,
                          depth=length, matrix=mat)


def obj_from_bm(name: str, bm: bmesh.types.BMesh, material: bpy.types.Material,
                coll: bpy.types.Collection, bevel: float = 0.0, bevel_seg: int = 2,
                subsurf: int = 0, smooth: bool = True, weighted: bool = False,
                solidify: float = 0.0, uv: bool = True,
                displace: float = 0.0, wireframe: bool = False) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(f"MESH_{name}")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    obj.data.materials.append(material)
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    if uv and len(mesh.polygons):
        select_only([obj])
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = bevel_seg
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(40)
        mod.harden_normals = True
    if solidify > 0:
        mod = obj.modifiers.new("Solidify", "SOLIDIFY")
        mod.thickness = solidify
        mod.offset = 0.0
    if subsurf > 0:
        mod = obj.modifiers.new("Subdivision", "SUBSURF")
        mod.levels = subsurf
        mod.render_levels = subsurf
    if displace > 0:
        add_cloth_displace(obj, displace, 0.16)
    if weighted:
        mod = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
    tri = obj.modifiers.new("Triangulate", "TRIANGULATE")
    tri.quad_method = "BEAUTY"
    tri.ngon_method = "BEAUTY"
    if wireframe:
        obj.display_type = "WIRE"
    return obj


def curve_tube(name: str, points: list, radius: float, material: bpy.types.Material,
               coll: bpy.types.Collection, resolution: int = 8,
               cyclic: bool = False) -> bpy.types.Object:
    curve = bpy.data.curves.new(f"CURVE_{name}", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = resolution
    curve.bevel_depth = radius
    curve.bevel_resolution = 2
    curve.resolution_u = 4
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for bp, p in zip(spline.bezier_points, points):
        bp.co = Vector(p)
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    coll.objects.link(obj)
    obj.data.materials.append(material)
    select_only([obj])
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.object
    obj.name = name
    for poly in obj.data.polygons:
        poly.use_smooth = True
    _basic_uv(obj)
    tri = obj.modifiers.new("Triangulate", "TRIANGULATE")
    tri.quad_method = "BEAUTY"
    tri.ngon_method = "BEAUTY"
    return obj


def text_mesh(name: str, body: str, size: float, material: bpy.types.Material,
              coll: bpy.types.Collection, extrude: float = 0.004,
              align: str = "CENTER") -> bpy.types.Object:
    curve = bpy.data.curves.new(f"TXT_{name}", "FONT")
    curve.body = body
    curve.size = size
    curve.extrude = extrude
    curve.align_x = align
    curve.align_y = "CENTER"
    curve.space_character = 1.05
    obj = bpy.data.objects.new(name, curve)
    coll.objects.link(obj)
    obj.data.materials.append(material)
    select_only([obj])
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.object
    obj.name = name
    _basic_uv(obj)
    return obj


def _basic_uv(obj) -> None:
    if obj.type != "MESH" or not len(obj.data.polygons):
        return
    select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def jagged_crack(name: str, start, end, width: float, material, coll,
                 seed: int = 1, segments: int = 7) -> bpy.types.Object:
    rng = random.Random(seed)
    a = Vector(start)
    b = Vector(end)
    bm = bmesh.new()
    pts = []
    for i in range(segments + 1):
        t = i / segments
        p = a.lerp(b, t)
        if 0 < i < segments:
            p += Vector((rng.uniform(-0.03, 0.03), 0, rng.uniform(-0.018, 0.018)))
        pts.append(p)
    for i in range(len(pts) - 1):
        add_tube(bm, pts[i], pts[i + 1], width * (1.0 - i / (segments * 1.4)), width * 0.3,
                 segments=5)
    return obj_from_bm(name, bm, material, coll, smooth=True)


def fold_ridges(name: str, points: list, radius: float, material, coll,
                seed: int = 1) -> bpy.types.Object:
    rng = random.Random(seed)
    bm = bmesh.new()
    for i, (start, end) in enumerate(points):
        a = Vector(start)
        b = Vector(end)
        mid = (a + b) * 0.5
        mid += Vector((rng.uniform(-0.008, 0.008), rng.uniform(-0.008, 0.008), 0))
        add_tube(bm, a, mid, radius * 0.7, radius, segments=6)
        add_tube(bm, mid, b, radius, radius * 0.6, segments=6)
    return obj_from_bm(name, bm, material, coll, smooth=True, subsurf=1)


def add_cloth_displace(obj: bpy.types.Object, strength: float,
                       size: float = 0.25) -> None:
    tex = bpy.data.textures.new(f"TEX_cloth_{obj.name}", type="CLOUDS")
    tex.noise_scale = size
    tex.noise_depth = 2
    mod = obj.modifiers.new("ClothFolds", "DISPLACE")
    mod.texture = tex
    mod.strength = strength
    mod.mid_level = 0.5
    mod.texture_coords = "GLOBAL"
    idx = next((i for i, m in enumerate(obj.modifiers) if m.type == "SUBSURF"), None)
    if idx is not None:
        obj.modifiers.move(len(obj.modifiers) - 1, idx)


def apply_all_transforms(objs) -> None:
    if not objs:
        return
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        if obj.type in {"MESH", "CURVE", "FONT"}:
            obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def evaluated_min_z(objs) -> float:
    deps = bpy.context.evaluated_depsgraph_get()
    zmin = 1e9
    for obj in objs:
        if obj.type != "MESH":
            continue
        ev = obj.evaluated_get(deps)
        me = ev.to_mesh()
        if me and len(me.vertices):
            mw = ev.matrix_world
            for v in me.vertices:
                z = (mw @ v.co).z
                zmin = min(zmin, z)
        if me:
            ev.to_mesh_clear()
    return zmin


def snap_to_ground(coll: bpy.types.Collection) -> None:
    objs = [o for o in coll.objects if o.type == "MESH"]
    zmin = evaluated_min_z(objs)
    if abs(zmin) > 1e-6:
        for obj in objs:
            obj.location.z -= zmin
        bpy.context.view_layer.update()
    apply_all_transforms(objs)


def purge_orphans() -> None:
    for coll in (bpy.data.materials, bpy.data.images, bpy.data.textures,
                 bpy.data.meshes, bpy.data.curves, bpy.data.node_groups):
        for block in list(coll):
            if block.users == 0:
                try:
                    coll.remove(block)
                except Exception:
                    pass
    _MATERIALS.clear()
    global _GLTF_AO_GROUP
    _GLTF_AO_GROUP = None


def export_asset(coll: bpy.types.Collection, glb_rel: str, blend_rel: str,
                 ground_char: bool = False) -> tuple[int, int]:
    objs = [o for o in coll.objects if o.type in {"MESH", "CURVE", "FONT"}]
    apply_all_transforms(objs)
    if ground_char:
        snap_to_ground(coll)
    bpy.context.view_layer.update()
    select_only(objs)
    glb_path = MODEL_DIR / glb_rel
    blend_path = BLEND_DIR / blend_rel
    glb_path.parent.mkdir(parents=True, exist_ok=True)
    blend_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path), export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_texcoords=True,
        export_normals=True, export_tangents=True, export_materials="EXPORT",
        export_image_format="AUTO", export_animations=False, export_cameras=False,
        export_lights=False, export_extras=True,
    )
    purge_orphans()
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), compress=True)
    mesh_count = sum(len(o.data.vertices) for o in objs if o.type == "MESH")
    return glb_path.stat().st_size, mesh_count


def finish(name: str, coll: bpy.types.Collection, category: str,
           ground_char: bool = False) -> dict:
    size, verts = export_asset(
        coll,
        f"{category}/{name}.glb",
        f"{category}/{name}.blend",
        ground_char=ground_char,
    )
    print(f"BUILT {category}/{name}.glb  {size/1024:.1f} KiB  base_verts={verts}")
    return {"name": name, "category": category, "glb_bytes": size, "verts": verts}

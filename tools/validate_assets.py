#!/usr/bin/env python3
"""Offline integrity checks for the St. Jude location build.

Verifies glTF 2.0 binary headers and accessor bounds, the presence of the five
PBR maps on every material, matching editable .blend sources, scene resource
paths, unique scene nodes, and the project's main scene.
"""
from __future__ import annotations

import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "assets" / "models"
BLENDS = ROOT / "source_blend"
SCENE = ROOT / "scenes" / "st_jude_location.tscn"
PROJECT = ROOT / "project.godot"

errors: list[str] = []
warnings: list[str] = []


def parse_glb(path: Path) -> dict:
    data = path.read_bytes()
    if len(data) < 20:
        errors.append(f"{path}: too short")
        return {}
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        errors.append(f"{path}: bad magic {magic!r}")
        return {}
    if version != 2:
        errors.append(f"{path}: glTF version {version}")
    if length != len(data):
        errors.append(f"{path}: declared length {length} != file {len(data)}")
    chunk_len, chunk_type = struct.unpack_from("<I4s", data, 12)
    if chunk_type != b"JSON":
        errors.append(f"{path}: first chunk not JSON")
        return {}
    doc = json.loads(data[20:20 + chunk_len].decode("utf-8"))
    bin_off = 20 + chunk_len
    if bin_off + 8 <= len(data):
        blen, btype = struct.unpack_from("<I4s", data, bin_off)
        if btype != b"BIN\x00":
            warnings.append(f"{path}: second chunk is {btype!r}")
    doc["_bytes"] = len(data)
    return doc


def glb_bounds(doc: dict) -> tuple[list[float], list[float]]:
    mn = [1e9, 1e9, 1e9]
    mx = [-1e9, -1e9, -1e9]
    for mesh in doc.get("meshes", []):
        for prim in mesh.get("primitives", []):
            acc_i = prim.get("attributes", {}).get("POSITION")
            if acc_i is None:
                continue
            acc = doc["accessors"][acc_i]
            if "min" in acc and "max" in acc:
                for i in range(3):
                    mn[i] = min(mn[i], float(acc["min"][i]))
                    mx[i] = max(mx[i], float(acc["max"][i]))
    return mn, mx


def check_models() -> list[tuple[str, int, int, int]]:
    rows = []
    for path in sorted(MODELS.rglob("*.glb")):
        rel = path.relative_to(MODELS)
        doc = parse_glb(path)
        if not doc:
            continue
        if doc.get("asset", {}).get("version") != "2.0":
            errors.append(f"{path}: asset.version != 2.0")
        if not doc.get("meshes"):
            errors.append(f"{path}: no meshes")
        mats = doc.get("materials", [])
        if not mats:
            errors.append(f"{path}: no materials")
        for mat in mats:
            pbr = mat.get("pbrMetallicRoughness", {})
            if "baseColorTexture" not in pbr:
                errors.append(f"{path}: {mat.get('name')} has no albedo texture")
            if "metallicRoughnessTexture" not in pbr:
                errors.append(f"{path}: {mat.get('name')} has no metallic/roughness texture")
            if "normalTexture" not in mat:
                errors.append(f"{path}: {mat.get('name')} has no normal texture")
            if "occlusionTexture" not in mat:
                errors.append(f"{path}: {mat.get('name')} has no AO texture")
        for n in doc.get("nodes", []):
            if "scale" in n and n["scale"] != [1, 1, 1]:
                errors.append(f"{path}: node {n.get('name')} has unapplied scale {n['scale']}")
            if "matrix" in n:
                m = n["matrix"]
                # no shear/scale in the 3x3 part
                if abs(m[0] - 1) > 1e-5 or abs(m[5] - 1) > 1e-5 or abs(m[10] - 1) > 1e-5:
                    errors.append(f"{path}: node {n.get('name')} has unapplied matrix")
        blend = BLENDS / rel.with_suffix(".blend")
        if not blend.exists():
            errors.append(f"{path}: missing source {blend.relative_to(ROOT)}")
        else:
            head = blend.read_bytes()[:12]
            if not (head.startswith(b"BLENDER") or head.startswith(b"\x28\xb5\x2f\xfd")):
                errors.append(f"{blend}: not a Blender file")
        mn, mx = glb_bounds(doc)
        if rel.parts[0] == "characters":
            if abs(mn[1]) > 0.004:
                errors.append(f"{rel}: soles not on Y=0 (min Y {mn[1]:.4f})")
            height = mx[1] - mn[1]
            if not 1.6 <= height <= 2.05:
                warnings.append(f"{rel}: character height {height:.2f} m")
            if abs(mn[2]) < abs(mx[2]) - 0.01:
                warnings.append(f"{rel}: front may not face -Z (z {mn[2]:.3f}..{mx[2]:.3f})")
        rows.append((str(rel), doc["_bytes"], len(doc.get("meshes", [])),
                     len(mats), len(doc.get("images", []))))
    return rows


def check_scene() -> tuple[int, int, int]:
    if not SCENE.exists():
        errors.append("scene missing")
        return 0, 0, 0
    text = SCENE.read_text()
    m = re.search(r"load_steps=(\d+)", text)
    ext_ids = set()
    ext_paths = []
    for line in text.splitlines():
        if line.startswith("[ext_resource"):
            id_m = re.search(r'id="([^"]+)"', line)
            path_m = re.search(r'path="res://([^"]+)"', line)
            if id_m:
                ext_ids.add(id_m.group(1))
            if path_m:
                p = ROOT / path_m.group(1)
                ext_paths.append(p)
                if not p.exists():
                    errors.append(f"scene: missing {p.relative_to(ROOT)}")
    subs = [l for l in text.splitlines() if l.startswith("[sub_resource")]
    nodes = [l for l in text.splitlines() if l.startswith("[node")]
    if m:
        expected = len(ext_paths) + len(subs) + 1
        if int(m.group(1)) != expected:
            errors.append(f"scene: load_steps {m.group(1)} != {expected}")
    node_paths: set[str] = set()
    name_by_path: dict[str, str] = {}
    for line in nodes:
        name_m = re.search(r'name="([^"]+)"', line)
        parent_m = re.search(r'parent="([^"]+)"', line)
        if not name_m or not parent_m:
            errors.append(f"scene: malformed node {line}")
            continue
        name, parent = name_m.group(1), parent_m.group(1)
        if parent == ".":
            full = name
        else:
            if parent not in node_paths:
                errors.append(f"scene: node {name} has unknown parent {parent}")
            full = parent + "/" + name
        if full in node_paths:
            errors.append(f"scene: duplicate node path {full}")
        node_paths.add(full)
        if "instance=ExtResource(" in line:
            id_m = re.search(r'instance=ExtResource\("([^"]+)"\)', line)
            if not id_m or id_m.group(1) not in ext_ids:
                errors.append(f"scene: {name} bad instance id")
        for ref in re.findall(r'ExtResource\("([^"]+)"\)', line):
            if ref not in ext_ids:
                errors.append(f"scene: {name} references unknown ext {ref}")
        for ref in re.findall(r'SubResource\("([^"]+)"\)', line):
            if f'id="{ref}"' not in text:
                errors.append(f"scene: {name} references unknown sub {ref}")
    # every character/props/architecture glb used somewhere
    for p in MODELS.rglob("*.glb"):
        rel = p.relative_to(ROOT).as_posix()
        if f'path="res://{rel}"' not in text:
            warnings.append(f"scene: model not instanced: {rel}")
    return len(ext_paths), len(subs), len(nodes)


def check_project() -> None:
    if not PROJECT.exists():
        errors.append("project.godot missing")
        return
    text = PROJECT.read_text()
    m = re.search(r'run/main_scene="res://([^"]+)"', text)
    if not m:
        errors.append("project: no main scene")
        return
    scene_path = ROOT / m.group(1)
    if not scene_path.exists():
        errors.append(f"project: main scene missing {scene_path}")
    if 'renderer/rendering_method="forward_plus"' not in text:
        errors.append("project: Forward+ not selected")
    scripts = list((ROOT / "scripts").rglob("*.gd"))
    if len(scripts) != 1:
        errors.append(f"scripts: expected only viewer_controller.gd, found {len(scripts)}")
    for bad in ("stealth", "combat", "inventory", "dialogue", "enemy", "npc_guard"):
        if any(bad in p.name.lower() for p in scripts):
            errors.append(f"scripts: leftover gameplay script {p.name}")


def main() -> int:
    rows = check_models()
    ext_n, sub_n, node_n = check_scene()
    check_project()
    print("MODEL / SOURCE PAIRS")
    print(f"{'asset':46} {'glb KiB':>9} {'meshes':>7} {'mats':>5} {'imgs':>5} {'blend KiB':>10}")
    total_glb = 0
    total_blend = 0
    for rel, size, meshes, mats, imgs in rows:
        blend = BLENDS / Path(rel).with_suffix(".blend")
        bsize = blend.stat().st_size if blend.exists() else 0
        total_glb += size
        total_blend += bsize
        print(f"{rel:46} {size/1024:9.1f} {meshes:7d} {mats:5d} {imgs:5d} {bsize/1024:10.1f}")
    print(f"\nTOTAL glb {total_glb/1024/1024:.1f} MiB, blend {total_blend/1024/1024:.1f} MiB")
    print(f"SCENE ext={ext_n} sub={sub_n} nodes={node_n}")
    if warnings:
        print(f"\nWARNINGS ({len(warnings)})")
        for w in warnings:
            print(" -", w)
    if errors:
        print(f"\nERRORS ({len(errors)})")
        for e in errors:
            print(" -", e)
        return 1
    print("\nVALIDATION OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Pre-commit self-check for the St. Jude Asylum rebuild (Godot 4.7).

Verifies, straight from the anti-bug protocol:
  1. scenes/*.tscn contain no AABB(Vector3(...), Vector3(...)) constructor form;
     Godot 4.7 parses only the flat AABB(x, y, z, sx, sy, sz) form.
  2. no .gd file calls surface_get_primitive_type() on primitive meshes and no
     untyped abs() call remains (absf/absi only).
  3. every identifier used in scripts/*.gd resolves to a declared local,
     parameter, const, function or known GDScript/class name (catches typos
     such as `rail` vs `rails` and scope drift of drip_x / glyph_center).
  4. every function call (internal, PropFactory.*, Materials.*) matches the
     declared parameter count of its target.
  5. const arrays are typed Array[float]/Array[Vector3], never
     PackedFloat32Array(...) inside a const declaration.
  6. gdformat --check scripts/*.gd is clean.
  7. player_controller.gd contains no audio/footstep synthesis at all.

Exit code 0 = all checks pass.
"""
from __future__ import annotations

import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = sorted((ROOT / "scripts").glob("*.gd"))
SCENES = sorted((ROOT / "scenes").glob("*.tscn"))
GDFORMAT = ROOT / ".venv" / "bin" / "gdformat"

failures: list[str] = []
passes: list[str] = []


def fail(msg: str) -> None:
    failures.append(msg)


def ok(msg: str) -> None:
    passes.append(msg)


# ---------------------------------------------------------------------------
# 1. .tscn AABB constructor form
# ---------------------------------------------------------------------------
def check_tscn_aabb() -> None:
    bad = []
    for scene in SCENES:
        text = scene.read_text(encoding="utf-8")
        for lineno, line in enumerate(text.splitlines(), 1):
            if "AABB(Vector3" in line:
                bad.append(f"{scene.relative_to(ROOT)}:{lineno}: {line.strip()}")
    if bad:
        for entry in bad:
            fail(f"tscn AABB: {entry}")
    else:
        ok("tscn AABB: only flat AABB(x, y, z, sx, sy, sz) form present")


# ---------------------------------------------------------------------------
# 2. forbidden Godot calls / untyped abs()
# ---------------------------------------------------------------------------
def check_forbidden_calls() -> None:
    spt = []
    untyped_abs = []
    for path in SCRIPTS:
        text = path.read_text(encoding="utf-8")
        for lineno, line in enumerate(text.splitlines(), 1):
            if "surface_get_primitive_type" in line:
                spt.append(f"{path.name}:{lineno}")
            if re.search(r"(?<![.\w])abs\s*\(", line):
                untyped_abs.append(f"{path.name}:{lineno}: {line.strip()}")
    if spt:
        fail(f"surface_get_primitive_type present: {', '.join(spt)}")
    else:
        ok("no surface_get_primitive_type() anywhere")
    if untyped_abs:
        for entry in untyped_abs:
            fail(f"untyped abs(): {entry}")
    else:
        ok("no untyped abs() (absf/absi only)")


# ---------------------------------------------------------------------------
# 3. const arrays must not use Packed*Array constructors
# ---------------------------------------------------------------------------
def check_const_arrays() -> None:
    bad = []
    for path in SCRIPTS:
        text = path.read_text(encoding="utf-8")
        for lineno, line in enumerate(text.splitlines(), 1):
            if re.match(r"\s*const\s+\w+\s*:", line) and re.search(
                r"Packed(?:Float32|Int32|Vector3|Vector2|String)Array\s*\(", line
            ):
                bad.append(f"{path.name}:{lineno}: {line.strip()}")
    if bad:
        for entry in bad:
            fail(f"const packed array: {entry}")
    else:
        ok("const arrays use typed Array[...] declarations")


# ---------------------------------------------------------------------------
# 3b. player_controller must be audio-free
# ---------------------------------------------------------------------------
def check_player_audio_free() -> None:
    path = ROOT / "scripts" / "player_controller.gd"
    text = strip_code_keep_strings(path.read_text(encoding="utf-8"))
    offenders = []
    for pattern in (
        r"AudioStream",
        r"AudioServer",
        r"audio/",
        r"footstep",
        r"Footstep",
        r"generate_.*noise",
        r"PlaybackPool",
    ):
        for lineno, line in enumerate(text.splitlines(), 1):
            if re.search(pattern, line):
                offenders.append(f"{path.name}:{lineno}: {line.strip()}")
    if offenders:
        for entry in offenders:
            fail(f"audio remnant in player_controller: {entry}")
    else:
        ok("player_controller.gd is audio-free (no footstep synthesizer)")


# ---------------------------------------------------------------------------
# helper: strip strings/comments line-wise (no multiline literals in repo)
# ---------------------------------------------------------------------------
def strip_code(src: str) -> str:
    out_lines = []
    for line in src.split("\n"):
        out: list[str] = []
        i, n = 0, len(line)
        in_str = None
        while i < n:
            ch = line[i]
            if in_str is not None:
                if ch == "\\" and i + 1 < n:
                    i += 2
                    continue
                if ch == in_str:
                    in_str = None
                i += 1
                continue
            if ch in ('"', "'"):
                in_str = ch
                out.append('""')
                i += 1
                continue
            if ch == "#":
                break
            out.append(ch)
            i += 1
        out_lines.append("".join(out))
    return "\n".join(out_lines)


def strip_code_keep_strings(src: str) -> str:
    """Blank comments only; string literals stay (they may hold audio paths)."""
    out_lines = []
    for line in src.split("\n"):
        out: list[str] = []
        i, n = 0, len(line)
        in_str = None
        while i < n:
            ch = line[i]
            if in_str is not None:
                if ch == "\\" and i + 1 < n:
                    i += 2
                    continue
                if ch == in_str:
                    in_str = None
                i += 1
                continue
            if ch in ('"', "'"):
                in_str = ch
                out.append(ch)
                i += 1
                continue
            if ch == "#":
                break
            out.append(ch)
            i += 1
        out_lines.append("".join(out))
    return "\n".join(out_lines)


def split_args(argstr: str) -> list[str]:
    args: list[str] = []
    depth = 0
    cur = ""
    for ch in argstr:
        if ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        if ch == "," and depth == 0:
            args.append(cur)
            cur = ""
        else:
            cur += ch
    if cur.strip():
        args.append(cur)
    return [a.strip() for a in args if a.strip()]


def get_signatures(code: str) -> dict[str, tuple[int, int, list[str]]]:
    sigs: dict[str, tuple[int, int, list[str]]] = {}
    for m in re.finditer(r"(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(", code):
        name = m.group(1)
        start = m.end()
        depth, i = 1, start
        while i < len(code) and depth > 0:
            if code[i] == "(":
                depth += 1
            elif code[i] == ")":
                depth -= 1
            i += 1
        params = [p.strip() for p in split_args(code[start : i - 1])]
        required = sum(1 for p in params if "=" not in p)
        sigs[name] = (required, len(params), params)
    return sigs


GDSCRIPT_KEYWORDS = set(
    """
    func var const static class_name extends if else elif for while match return
    break continue pass self null true false and or not in is as void signal
    enum preload assert await yield
    """.split()
)

GDSCRIPT_BUILTINS = set(
    """
    range print printerr str int float bool absf absi abs maxi mini maxf minf
    clampi clampf lerpf lerpi lerp sin cos tan asin acos atan atan2 sqrt pow
    floor floori ceil ceili round roundi sign fmod wrapi wrapf deg_to_rad
    rad_to_deg move_toward ease randf randi seed shuffle PI TAU INF NAN
    Vector2 Vector3 Vector4 Vector2i Vector3i Vector4i Color Rect2 AABB Plane
    Quaternion Basis Transform2D Transform3D Projection PackedByteArray
    PackedInt32Array PackedFloat32Array PackedStringArray PackedVector2Array
    PackedVector3Array PackedColorArray Array Dictionary String StringName
    Callable Signal Variant Rid Object RefCounted Resource Image ImageTexture
    Texture2D Noise NoiseTexture2D FastNoiseLite Mesh ArrayMesh BoxMesh
    SphereMesh CylinderMesh CapsuleMesh QuadMesh PlaneMesh StandardMesh
    SurfaceTool Material StandardMaterial3D ShaderMaterial Shader Node Node2D
    Node3D Control Label Camera2D Camera3D WorldEnvironment Environment FogVolume
    Sky Light3D OmniLight3D SpotLight3D DirectionalLight3D GeometryInstance3D
    MeshInstance3D MultiMesh MultiMeshInstance3D VisualInstance3D Label3D
    PhysicsBody3D StaticBody3D RigidBody3D CharacterBody3D Area2D Area3D
    CollisionShape3D ConvexPolygonShape3D BoxShape3D CapsuleShape3D CSGShape3D
    CSGBox3D CSGCombiner3D CSGCylinder3D GPUParticles3D ParticleProcessMaterial
    RandomNumberGenerator Timer Input InputEvent InputEventKey
    InputEventMouseMotion InputEventMouseButton InputEventAction
    AudioStreamPlayer PhysicsServer3D RenderingServer OS Time Engine
    DisplayServer Window ProjectSettings InputMap FileAccess JSON Thread
    WorkerThreadPool VisibleOnScreenNotifier3D Decal Path3D PathFollow3D
    SubViewport Viewport CameraAttributes StyleBoxFlat AnimationPlayer
    EditorInterface EditorPlugin SyntaxHighlighter GraphEdit GraphNode Tree
    TreeItem RichTextLabel Button CheckBox OptionButton LineEdit TextEdit
    CodeEdit ProgressBar Slider SpinBox ColorRect PanelContainer ScrollContainer
    ConvexPolygonShape3D SphereShape3D CylinderShape3D
    EditorInspector EditorSelection EditorUndoRedoManager EditorResourcePicker
    EditorFileSystem EditorExportPlugin EditorScenePostImport
    """.split()
)

# CharacterBody3D / CollisionObject3D built-in properties assigned bare on self.
SELF_PROPERTIES = set(
    """
    floor_snap_length floor_stop_on_slope floor_max_angle floor_constant_speed
    floor_block_on_wall safe_margin up_direction motion_mode platform_on_leave
    platform_velocity platform_surface_velocity platform_exclude_layers
    gravity mass physics_material_override collision_layer collision_mask
    input_ray_pickable max_slides slope_min_angle
    global_position global_transform global_basis velocity
    """.split()
)

PROJECT_CLASSES = {"Materials", "PropFactory", "Player"}


def check_identifier_resolution() -> None:
    for path in SCRIPTS:
        code = strip_code(path.read_text(encoding="utf-8"))
        declared: set[str] = set()
        for m in re.finditer(r"\b(?:const|var|for)\s+([A-Za-z_]\w*)", code):
            declared.add(m.group(1))
        for m in re.finditer(r"\bfunc\s+([A-Za-z_]\w*)\s*\(([^)]*)\)", code):
            declared.add(m.group(1))
            for param in split_args(m.group(2)):
                pname = param.split(":")[0].split("=")[0].strip()
                if pname:
                    declared.add(pname)
        for m in re.finditer(r"\b(?:class_name|signal)\s+([A-Za-z_]\w*)", code):
            declared.add(m.group(1))

        text = code
        text = re.sub(r"@[A-Za-z_]\w*", " ", text)          # @export, @tool
        text = re.sub(r"\$[A-Za-z0-9_/]+", " ", text)        # $Head/Camera3D
        while True:                                          # foo().bar / arr[i].bar
            new_text = re.sub(r"[)\]]\.\w+", lambda m: m.group(0)[0], text)
            if new_text == text:
                break
            text = new_text
        text = re.sub(r"\b[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)+", " ", text)
        text = re.sub(r"\b[A-Za-z_]\w*(?=\s*\()", " ", text)

        used = set(re.findall(r"\b[A-Za-z_]\w*\b", text))
        unknown = sorted(
            n
            for n in used
            if n not in declared
            and n not in GDSCRIPT_KEYWORDS
            and n not in GDSCRIPT_BUILTINS
            and n not in PROJECT_CLASSES
            and n not in SELF_PROPERTIES
            and n != "_"
        )
        if unknown:
            fail(f"unresolved identifiers in {path.name}: {', '.join(unknown)}")
        else:
            ok(f"{path.name}: all identifiers resolve")


# ---------------------------------------------------------------------------
# 4. arity of every call whose target is declared in the same file or in
#    prop_factory / procedural_materials
# ---------------------------------------------------------------------------
def check_arity() -> None:
    sources = {path.name: strip_code(path.read_text(encoding="utf-8")) for path in SCRIPTS}
    sigs_by_file = {name: get_signatures(code) for name, code in sources.items()}

    def arity_of_call(code: str, sigs: dict, name: str, open_paren: int) -> int | None:
        if name not in sigs:
            return None
        start = open_paren + 1
        depth, i = 1, start
        while i < len(code) and depth > 0:
            if code[i] == "(":
                depth += 1
            elif code[i] == ")":
                depth -= 1
            i += 1
        return len(split_args(code[start : i - 1]))

    problems = 0
    # intra-file calls
    for name, code in sources.items():
        sigs = sigs_by_file[name]
        for m in re.finditer(r"(?<![.\w])([A-Za-z_]\w*)\s*\(", code):
            fname = m.group(1)
            if fname not in sigs:
                continue
            prefix = code[max(0, m.start() - 30) : m.start()]
            if re.search(r"(?:static\s+)?func\s+$", prefix):
                continue
            nargs = arity_of_call(code, sigs, fname, m.end() - 1)
            if nargs is None:
                continue
            required, maximum, params = sigs[fname]
            if not (required <= nargs <= maximum):
                line = code[: m.start()].count("\n") + 1
                fail(
                    f"arity {name}:{line} {fname}() gets {nargs}, "
                    f"signature allows {required}..{maximum} {params}"
                )
                problems += 1

    # cross-file calls from the builder
    builder = sources.get("build_asylum_level.gd", "")
    for prefix, fname_key in (("PropFactory", "prop_factory.gd"), ("Materials", "procedural_materials.gd")):
        remote_sigs = sigs_by_file[fname_key]
        for m in re.finditer(re.escape(prefix) + r"\.(\w+)\s*\(", builder):
            fname = m.group(1)
            nargs = arity_of_call(builder, remote_sigs, fname, m.end() - 1)
            if fname not in remote_sigs:
                fail(f"missing {prefix}.{fname}() called from build_asylum_level.gd")
                problems += 1
                continue
            required, maximum, params = remote_sigs[fname]
            if not (required <= nargs <= maximum):
                line = builder[: m.start()].count("\n") + 1
                fail(
                    f"arity builder:{line} {prefix}.{fname}() gets {nargs}, "
                    f"signature allows {required}..{maximum} {params}"
                )
                problems += 1

    # player_controller -> Materials
    player = sources.get("player_controller.gd", "")
    remote_sigs = sigs_by_file["procedural_materials.gd"]
    for m in re.finditer(r"Materials\.(\w+)\s*\(", player):
        fname = m.group(1)
        nargs = arity_of_call(player, remote_sigs, fname, m.end() - 1)
        if fname not in remote_sigs:
            fail(f"missing Materials.{fname}() called from player_controller.gd")
            problems += 1
            continue
        required, maximum, params = remote_sigs[fname]
        if not (required <= nargs <= maximum):
            fail(
                f"arity player: Materials.{fname}() gets {nargs}, "
                f"allows {required}..{maximum} {params}"
            )
            problems += 1

    if problems == 0:
        ok("all function calls match their declared signatures")


# ---------------------------------------------------------------------------
# 5. scene sanity: no Footsteps node, spawn present, env values applied
# ---------------------------------------------------------------------------
def check_scene_contract() -> None:
    scene = ROOT / "scenes" / "level_01_asylum.tscn"
    text = scene.read_text(encoding="utf-8")
    if "Footsteps" in text:
        fail("scenes/level_01_asylum.tscn still contains a Footsteps node")
    else:
        ok("scene has no Footsteps node")
    if "ambient_light_energy = 0.9" not in text:
        fail("scene ambient_light_energy is not 0.90")
    else:
        ok("scene ambient_light_energy = 0.90")
    if "tonemap_exposure = 1.25" not in text:
        fail("scene tonemap_exposure is not 1.25")
    else:
        ok("scene tonemap_exposure = 1.25")
    if "volumetric_fog_density = 0.007" not in text:
        fail("scene volumetric_fog_density is not 0.007")
    else:
        ok("scene volumetric_fog_density = 0.007")


# ---------------------------------------------------------------------------
# 6. gdformat --check
# ---------------------------------------------------------------------------
def check_plan_compiler() -> None:
    tool = ROOT / "tools" / "plan_01_asylum.py"
    if not tool.exists():
        fail("tools/plan_01_asylum.py missing")
        return
    result = subprocess.run(
        [sys.executable, str(tool), "--check", "--verify-data"],
        capture_output=True,
        text=True,
        cwd=ROOT,
    )
    if result.returncode != 0:
        fail(f"plan compiler rejected the layout:\n{result.stdout}{result.stderr}")
    else:
        ok("level plan compiles, is watertight and level_plan_data.gd is current")


def check_layout_coverage() -> None:
    builder = ROOT / "scripts" / "build_asylum_level.gd"
    if not builder.exists():
        fail("scripts/build_asylum_level.gd missing")
        return
    code = builder.read_text(encoding="utf-8")
    data = (ROOT / "scripts" / "level_plan_data.gd").read_text(encoding="utf-8")
    kinds_block = re.search(r"const KIND_NAMES.*?\n\]", data, re.S)
    if kinds_block is None:
        fail("level_plan_data.gd has no KIND_NAMES table")
        return
    kinds = re.findall(r'"(\w+)"', kinds_block.group(0))
    unhandled = [kind for kind in kinds if f'"{kind}"' not in code]
    if unhandled:
        fail(f"room kinds with no dressing branch: {', '.join(sorted(set(unhandled)))}")
    else:
        ok(f"all {len(kinds)} plan room kinds have a dressing branch")


def check_gdformat() -> None:
    gdformat = GDFORMAT if GDFORMAT.exists() else shutil.which("gdformat")
    if not gdformat:
        fail("gdformat not found (install gdtoolkit or create .venv)")
        return
    result = subprocess.run(
        [str(gdformat), "--check", *[str(p) for p in SCRIPTS]],
        capture_output=True,
        text=True,
        cwd=ROOT,
    )
    if result.returncode != 0:
        fail(f"gdformat --check failed:\n{result.stdout}{result.stderr}")
    else:
        ok("gdformat --check clean for scripts/*.gd")


def main() -> int:
    if not SCRIPTS:
        fail("no scripts/*.gd found")
    check_tscn_aabb()
    check_forbidden_calls()
    check_const_arrays()
    check_player_audio_free()
    check_identifier_resolution()
    check_arity()
    check_scene_contract()
    check_plan_compiler()
    check_layout_coverage()
    check_gdformat()

    for line in passes:
        print(f"  ok  {line}")
    if failures:
        print()
        for line in failures:
            print(f"FAIL  {line}")
        print(f"\n{len(failures)} problem(s) found.")
        return 1
    print("\nAll self-checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

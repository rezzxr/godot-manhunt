#!/usr/bin/env python3
"""Generate res://scenes/st_jude_location.tscn from the Blender-built glTF assets.

The scene is deliberately assembled as text: every visible object is an
instance of a project-authored .glb, never a Godot primitive.  Collision is a
single StaticBody3D containing box shapes for the ground and architecture.
"""
from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "scenes" / "st_jude_location.tscn"

EXTS: dict[str, tuple[str, str]] = {}
SUBS: list[str] = []
NODES: list[str] = []


def ext(kind: str, rel: str) -> str:
    key = rel
    if key in EXTS:
        return EXTS[key][0]
    ident = f"res_{len(EXTS) + 1}"
    EXTS[key] = (ident, kind)
    return ident


def sub(kind: str, ident: str, props: list[str]) -> str:
    body = "\n".join(props)
    SUBS.append(f'[sub_resource type="{kind}" id="{ident}"]\n{body}\n')
    return ident


def node(name: str, kind: str, parent: str, props: list[str] | None = None) -> None:
    text = f'[node name="{name}" type="{kind}" parent="{parent}"]'
    if props:
        text += "\n" + "\n".join(props)
    NODES.append(text + "\n")


def inst(name: str, rel: str, parent: str, pos=(0, 0, 0), yaw: float = 0.0) -> None:
    ident = ext("PackedScene", rel)
    text = f'[node name="{name}" parent="{parent}" instance=ExtResource("{ident}")]'
    text += "\ntransform = " + transform(pos, yaw)
    NODES.append(text + "\n")


def transform(pos=(0, 0, 0), yaw_deg: float = 0.0) -> str:
    a = math.radians(yaw_deg)
    c, s = math.cos(a), math.sin(a)
    x, y, z = pos
    return (f"Transform3D({c:.6f}, 0, {-s:.6f}, 0, 1, 0, {s:.6f}, 0, {c:.6f}, "
            f"{x:.3f}, {y:.3f}, {z:.3f})")


def box_collision(name: str, pos, size) -> None:
    ident = f"BoxShape_{len([s for s in SUBS if 'BoxShape3D' in s]) + 1}"
    sub("BoxShape3D", ident, [f"size = Vector3({size[0]}, {size[1]}, {size[2]})"])
    node(name, "CollisionShape3D", "Collision", [
        f"transform = {transform(pos)}",
        f'shape = SubResource("{ident}")',
    ])


def omni(name: str, pos, energy: float, rng: float, color, shadow=False) -> None:
    node(name, "OmniLight3D", "Lighting", [
        f"transform = {transform(pos)}",
        f"light_color = Color({color[0]}, {color[1]}, {color[2]}, 1)",
        f"light_energy = {energy}",
        f"omni_range = {rng}",
        "shadow_enabled = true" if shadow else "shadow_enabled = false",
    ])


def spot(name: str, pos, rot, energy: float, rng: float, angle: float, color,
         shadow=True) -> None:
    node(name, "SpotLight3D", "Lighting", [
        f"transform = {transform(pos)}",
        f"rotation = Vector3({math.radians(rot[0]):.6f}, {math.radians(rot[1]):.6f}, "
        f"{math.radians(rot[2]):.6f})",
        f"light_color = Color({color[0]}, {color[1]}, {color[2]}, 1)",
        f"light_energy = {energy}",
        f"spot_range = {rng}",
        f"spot_angle = {angle}",
        "shadow_enabled = true" if shadow else "shadow_enabled = false",
    ])


# ---------------------------------------------------------------------------
# resources
# ---------------------------------------------------------------------------
A = {
    "wall": "res://assets/models/architecture/wall_section.glb",
    "doorwall": "res://assets/models/architecture/wall_section_doorway.glb",
    "ceiling": "res://assets/models/architecture/ceiling_section.glb",
    "floor": "res://assets/models/architecture/floor_section.glb",
    "asphalt": "res://assets/models/architecture/asphalt_section.glb",
    "door": "res://assets/models/architecture/door_frame.glb",
    "pipe": "res://assets/models/architecture/pipe_run.glb",
    "window": "res://assets/models/architecture/window_frame.glb",
    "canopy": "res://assets/models/architecture/er_canopy.glb",
}
P = {
    "bed": "res://assets/models/props/hospital_bed.glb",
    "desk": "res://assets/models/props/metal_desk.glb",
    "chair": "res://assets/models/props/office_chair.glb",
    "crt": "res://assets/models/props/crt_monitor.glb",
    "pc": "res://assets/models/props/pc_tower.glb",
    "keyboard": "res://assets/models/props/keyboard.glb",
    "cables": "res://assets/models/props/cable_bundle.glb",
    "phone": "res://assets/models/props/landline_phone.glb",
    "archive": "res://assets/models/props/archive_cabinet.glb",
    "folders": "res://assets/models/props/paper_folders.glb",
    "breaker": "res://assets/models/props/breaker_panel.glb",
    "tent": "res://assets/models/props/triage_tent.glb",
    "puddle": "res://assets/models/props/puddle.glb",
    "fixture": "res://assets/models/props/fluorescent_fixture.glb",
    "sign_er": "res://assets/models/props/sign_emergency.glb",
    "sign_jude": "res://assets/models/props/sign_st_jude.glb",
}
C = {
    "lenny": "res://assets/models/characters/Lenny.glb",
    "pitty": "res://assets/models/characters/Pitty.glb",
    "rizor": "res://assets/models/characters/DrRizor.glb",
    "guard": "res://assets/models/characters/Guard.glb",
}
for d in (A, P, C):
    for path in d.values():
        ext("PackedScene", path)
SCRIPT_ID = ext("Script", "res://scripts/viewer_controller.gd")
AUDIO_ID = ext("AudioStream", "res://assets/audio/night_ambience.wav")

sky_mat = sub("ProceduralSkyMaterial", "SkyMat", [
    "sky_top_color = Color(0.008, 0.011, 0.020, 1)",
    "sky_horizon_color = Color(0.045, 0.055, 0.070, 1)",
    "sky_curve = 0.18",
    "sky_energy_multiplier = 0.45",
    "ground_bottom_color = Color(0.006, 0.007, 0.009, 1)",
    "ground_horizon_color = Color(0.035, 0.040, 0.050, 1)",
    "sun_angle_max = 9.0",
])
sky = sub("Sky", "NightSky", [
    f'sky_material = SubResource("{sky_mat}")',
    "radiance_size = 4",
    "process_mode = 1",
])
env = sub("Environment", "NightEnvironment", [
    "background_mode = 2",
    f'sky = SubResource("{sky}")',
    "background_energy_multiplier = 0.35",
    "ambient_light_source = 2",
    "ambient_light_color = Color(0.20, 0.25, 0.34, 1)",
    "ambient_light_energy = 0.42",
    "reflected_light_source = 2",
    "tonemap_mode = 4",
    "tonemap_exposure = 0.95",
    "ssao_enabled = true",
    "ssao_radius = 1.4",
    "ssao_intensity = 2.1",
    "ssao_power = 1.6",
    "ssr_enabled = true",
    "ssr_max_steps = 36",
    "ssr_fade_in = 0.15",
    "ssr_fade_out = 3.5",
    "ssr_depth_tolerance = 0.4",
    "glow_enabled = true",
    "glow_intensity = 0.75",
    "glow_strength = 1.0",
    "glow_bloom = 0.12",
    "glow_hdr_threshold = 1.1",
    "fog_enabled = true",
    "fog_light_color = Color(0.16, 0.20, 0.27, 1)",
    "fog_light_energy = 0.55",
    "fog_density = 0.011",
    "fog_aerial_perspective = 0.45",
    "fog_sky_affect = 0.55",
    "volumetric_fog_enabled = true",
    "volumetric_fog_density = 0.012",
    "volumetric_fog_albedo = Color(0.72, 0.78, 0.87, 1)",
    "volumetric_fog_emission = Color(0.004, 0.006, 0.010, 1)",
    "volumetric_fog_anisotropy = 0.35",
    "volumetric_fog_length = 52.0",
    "volumetric_fog_detail_spread = 1.5",
    "volumetric_fog_ambient_inject = 0.35",
    "volumetric_fog_sky_affect = 0.2",
    "volumetric_fog_temporal_reprojection_enabled = true",
    "volumetric_fog_temporal_reprojection_amount = 0.9",
])
capsule = sub("CapsuleShape3D", "Capsule_player", [
    "radius = 0.34",
    "height = 1.78",
])
rain_mat = sub("StandardMaterial3D", "RainMaterial", [
    "transparency = 1",
    "shading_mode = 0",
    "albedo_color = Color(0.58, 0.66, 0.76, 0.38)",
    "billboard_mode = 1",
    "disable_receive_shadows = true",
])
rain_mesh = sub("QuadMesh", "RainQuad", [
    f'material = SubResource("{rain_mat}")',
    "size = Vector2(0.018, 0.52)",
])
rain_proc = sub("ParticleProcessMaterial", "RainProcess", [
    "emission_shape = 3",
    "emission_box_extents = Vector3(10, 0.5, 9)",
    "direction = Vector3(0, -1, 0)",
    "spread = 3.0",
    "initial_velocity_min = 11.0",
    "initial_velocity_max = 15.0",
    "gravity = Vector3(0, -12.0, 0)",
    "scale_min = 0.7",
    "scale_max = 1.35",
])

# ---------------------------------------------------------------------------
# root, environment, weather, audio
# ---------------------------------------------------------------------------
node("StJudeLocation", "Node3D", ".", [])
node("WorldEnvironment", "WorldEnvironment", ".", [f'environment = SubResource("{env}")'])
node("Lighting", "Node3D", ".", [])
NODES.append('[node name="Moon" type="DirectionalLight3D" parent="Lighting"]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 8, 0)\n'
             'rotation = Vector3(-0.82, -0.50, 0)\n'
             'light_color = Color(0.52, 0.63, 0.84, 1)\n'
             'light_energy = 0.55\n'
             'shadow_enabled = true\n'
             'directional_shadow_max_distance = 90.0\n')

omni("CourtyardFill", (0, 5.2, 11), 0.55, 22.0, (0.30, 0.42, 0.62))
omni("ERCanopyWarm", (0, 2.55, 2.3), 2.4, 7.0, (1.0, 0.74, 0.46), True)
omni("EREntryFill", (0, 1.8, 0.2), 0.9, 4.5, (0.95, 0.72, 0.46))
spot("ERSpill", (0, 2.85, 1.1), (-112, 0, 0), 3.0, 12.0, 42.0,
     (1.0, 0.78, 0.55), False)
spot("CorridorShaft", (0, 2.85, -1.2), (0, 0, 0), 1.4, 16.0, 34.0,
     (0.84, 0.90, 0.74), False)
omni("CorridorLampA", (0, 2.68, -2.5), 1.5, 7.0, (0.80, 0.88, 0.70), True)
omni("CorridorLampB", (0, 2.68, -10.0), 1.0, 6.0, (0.74, 0.82, 0.68))
omni("CorridorLampC", (0, 2.68, -18.0), 1.1, 6.0, (0.78, 0.85, 0.70))
omni("CorridorLampD", (0, 2.68, -26.0), 0.9, 6.0, (0.74, 0.80, 0.66), False)
omni("CorridorEndFill", (0, 1.0, -27.2), 0.35, 5.0, (0.35, 0.42, 0.55))
omni("CorridorFillMidA", (0, 1.65, -6.0), 0.30, 4.0, (0.40, 0.48, 0.60))
omni("CorridorFillMidB", (0, 1.65, -14.0), 0.30, 4.0, (0.40, 0.48, 0.60))
omni("CorridorFillMidC", (0, 1.65, -22.0), 0.30, 4.0, (0.40, 0.48, 0.60))
omni("GuardPostFill", (4.0, 2.45, -6.0), 1.4, 6.0, (0.80, 0.86, 0.72), False)
omni("GuardDeskLamp", (4.9, 1.35, -7.0), 1.7, 4.0, (1.0, 0.72, 0.44), True)
omni("CRTGlow", (4.4, 1.05, -7.1), 0.45, 2.2, (0.35, 0.55, 0.42))
omni("OfficeFill", (-4.0, 2.45, -18.0), 0.9, 6.0, (0.78, 0.84, 0.72), False)
omni("OfficeDeskLamp", (-3.65, 1.32, -19.0), 1.8, 4.0, (1.0, 0.70, 0.42), True)
omni("OfficeDoorFill", (-2.2, 2.2, -18.0), 0.55, 3.5, (0.70, 0.78, 0.68))
omni("TentWorkLamp", (5.0, 2.15, 8.3), 2.3, 6.5, (1.0, 0.72, 0.43), True)
omni("CourtyardCornerEast", (9.0, 3.0, 4.0), 0.45, 7.0, (0.40, 0.50, 0.62))
omni("CourtyardCornerWest", (-9.0, 3.0, 16.0), 0.4, 7.0, (0.38, 0.48, 0.60))

node("Weather", "Node3D", ".", [])
node("Rain", "GPUParticles3D", "Weather", [
    "transform = " + transform((0, 8.5, 11)),
    "amount = 3800",
    "lifetime = 1.4",
    "preprocess = 1.0",
    "visibility_aabb = AABB(-11, -9, -10, 22, 18, 20)",
    f'process_material = SubResource("{rain_proc}")',
    f'draw_pass_1 = SubResource("{rain_mesh}")',
    "cast_shadow = 0",
])
node("NightAmbience", "AudioStreamPlayer", ".", [
    f'stream = ExtResource("{AUDIO_ID}")',
    "autoplay = true",
    "volume_db = -11.0",
])

# ---------------------------------------------------------------------------
# architecture
# ---------------------------------------------------------------------------
node("Architecture", "Node3D", ".", [])
# courtyard wet asphalt: 5x5 four-metre slabs
for ix, x in enumerate((-8, -4, 0, 4, 8)):
    for iz, z in enumerate((2, 6, 10, 14, 18)):
        inst(f"Asphalt_{ix}_{iz}", A["asphalt"], "Architecture", (x, 0, z))
# façade, door bay and upper storey
for i, x in enumerate((-8, -4, 4, 8)):
    inst(f"FacadeWall_{i}", A["wall"], "Architecture", (x, 0, 0))
inst("FacadeDoorBay", A["doorwall"], "Architecture", (0, 0, 0))
for i, x in enumerate((-8, -4, 0, 4, 8)):
    inst(f"FacadeUpper_{i}", A["wall"], "Architecture", (x, 3, 0))
inst("FacadeDoorFrame", A["door"], "Architecture", (0, 0, 0.02), 180)
inst("STJudeSign", P["sign_jude"], "Architecture", (0, 4.15, 0.15), 180)
inst("EmergencySign", P["sign_er"], "Architecture", (0, 2.42, 1.42), 180)
inst("ERCanopy", A["canopy"], "Architecture", (0, 0, 0.2))
for i, x in enumerate((-6, 6)):
    inst(f"FacadeWindow_{i}", A["window"], "Architecture", (x, 3.62, 0.12), 180)
# courtyard perimeter walls, two storeys high
for side, x in (("W", -10), ("E", 10)):
    for i, z in enumerate((2, 6, 10, 14, 18)):
        inst(f"YardWall{side}_{i}", A["wall"], "Architecture", (x, 0, z), 90)
        inst(f"YardWall{side}Upper_{i}", A["wall"], "Architecture", (x, 3, z), 90)
for i, x in enumerate((-8, -4, 0, 4, 8)):
    inst(f"YardBack_{i}", A["wall"], "Architecture", (x, 0, 20), 0)
    inst(f"YardBackUpper_{i}", A["wall"], "Architecture", (x, 3, 20), 0)
# corridor floor and ceiling
for i, z in enumerate((-2, -6, -10, -14, -18, -22, -26)):
    inst(f"CorridorFloor_{i}", A["floor"], "Architecture", (0, 0, z))
    inst(f"CorridorCeiling_{i}", A["ceiling"], "Architecture", (0, 3, z))
# corridor walls and door bays
for i, z in enumerate((-2, -10, -14, -22, -26)):
    inst(f"CorridorWallR_{i}", A["wall"], "Architecture", (2, 0, z), 90)
    inst(f"CorridorWallL_{i}", A["wall"], "Architecture", (-2, 0, z), 90)
inst("GuardDoorBay", A["doorwall"], "Architecture", (2, 0, -6), 90)
inst("OfficeDoorBay", A["doorwall"], "Architecture", (-2, 0, -18), 90)
inst("GuardDoorFrame", A["door"], "Architecture", (2, 0, -6), 90)
inst("OfficeDoorFrame", A["door"], "Architecture", (-2, 0, -18), -90)
inst("CorridorEndWall", A["wall"], "Architecture", (0, 0, -28), 0)
# guard post room
inst("GuardFloor", A["floor"], "Architecture", (4, 0, -6))
inst("GuardCeiling", A["ceiling"], "Architecture", (4, 3, -6))
inst("GuardSideWall", A["wall"], "Architecture", (6, 0, -6), 90)
inst("GuardEndWallN", A["wall"], "Architecture", (4, 0, -4), 0)
inst("GuardEndWallS", A["wall"], "Architecture", (4, 0, -8), 0)
# curator office
inst("OfficeFloor", A["floor"], "Architecture", (-4, 0, -18))
inst("OfficeCeiling", A["ceiling"], "Architecture", (-4, 3, -18))
inst("OfficeSideWall", A["wall"], "Architecture", (-6, 0, -18), 90)
inst("OfficeEndWallN", A["wall"], "Architecture", (-4, 0, -16), 0)
inst("OfficeEndWallS", A["wall"], "Architecture", (-4, 0, -20), 0)
# pipes and fixtures
for i, z in enumerate((-4, -12, -20, -26)):
    inst(f"PipeRun_{i}", A["pipe"], "Architecture", (0, 0, z), 90)
inst("BreakerPanel", P["breaker"], "Architecture", (1.86, 1.05, -12.0), 90)
for i, z in enumerate((-2.5, -10.0, -18.0, -25.5)):
    inst(f"CorridorFixture_{i}", P["fixture"], "Architecture", (0, 2.88, z))
inst("GuardFixture", P["fixture"], "Architecture", (4.0, 2.88, -6.0))
inst("OfficeFixture", P["fixture"], "Architecture", (-4.0, 2.88, -18.0))

# ---------------------------------------------------------------------------
# props
# ---------------------------------------------------------------------------
node("Props", "Node3D", ".", [])
inst("TriageTent", P["tent"], "Props", (5, 0, 8))
inst("CourtyardBed", P["bed"], "Props", (6.3, 0, 8.7))
inst("CorridorBed", P["bed"], "Props", (-1.2, 0, -3.7))
# guard post furniture
inst("GuardDesk", P["desk"], "Props", (4.4, 0, -7.25), 180)
inst("GuardChair", P["chair"], "Props", (4.35, 0, -6.35), 0)
inst("GuardCRT_A", P["crt"], "Props", (4.0, 0.77, -7.25), 180)
inst("GuardCRT_B", P["crt"], "Props", (4.82, 0.77, -7.25), 180)
inst("GuardPC", P["pc"], "Props", (5.55, 0, -7.35), 0)
inst("GuardKeyboard", P["keyboard"], "Props", (4.4, 0.77, -6.9), 180)
inst("GuardCables", P["cables"], "Props", (4.2, 0, -6.9), 90)
inst("GuardPhone", P["phone"], "Props", (5.0, 0.77, -6.9), 0)
# office furniture
inst("OfficeDesk", P["desk"], "Props", (-4.2, 0, -19.2), 180)
inst("OfficeChair", P["chair"], "Props", (-4.3, 0, -18.35), 0)
inst("OfficeCRT", P["crt"], "Props", (-4.65, 0.77, -19.2), 180)
inst("OfficePC", P["pc"], "Props", (-5.1, 0, -19.45), 0)
inst("OfficeKeyboard", P["keyboard"], "Props", (-4.65, 0.77, -18.8), 180)
inst("OfficePhone", P["phone"], "Props", (-3.65, 0.77, -19.05), 0)
inst("OfficeFolders", P["folders"], "Props", (-3.85, 0.77, -19.45), 0)
inst("OfficeArchive", P["archive"], "Props", (-5.55, 0, -19.4), 180)
inst("ArchiveFolders", P["folders"], "Props", (-5.55, 1.88, -19.4), 0)
inst("OfficeCables", P["cables"], "Props", (-4.4, 0, -18.9), 90)
# courtyard puddles
for i, (x, z, yaw) in enumerate(((-3.5, 4.5, 20), (2.2, 13.0, 70),
                                 (-6.5, 15.5, 140), (7.2, 5.4, 300),
                                 (0.2, 17.5, 250), (5.0, 11.8, 100),
                                 (-1.5, 8.0, 30), (8.0, 17.0, 190))):
    inst(f"Puddle_{i}", P["puddle"], "Props", (x, 0.004, z), yaw)

# ---------------------------------------------------------------------------
# characters, soles exactly on the floor
# ---------------------------------------------------------------------------
node("Characters", "Node3D", ".", [])
inst("Guard_ER", C["guard"], "Characters", (1.55, 0, 1.7), 180)
inst("Guard_Corridor", C["guard"], "Characters", (-1.25, 0, -11.3), 180)
inst("Guard_Post", C["guard"], "Characters", (2.85, 0, -7.0), 90)
inst("Lenny", C["lenny"], "Characters", (-1.15, 0, -17.7), 90)
inst("Pitty", C["pitty"], "Characters", (-3.15, 0, -17.2), 180)
inst("Dr_Rizor", C["rizor"], "Characters", (-5.35, 0, -18.0), -90)

# ---------------------------------------------------------------------------
# collision
# ---------------------------------------------------------------------------
node("Collision", "StaticBody3D", ".", [])
box_collision("Ground", (0, -0.2, 5), (60, 0.4, 60))
for i, x in enumerate((-8, -4, 4, 8)):
    box_collision(f"FacadeWall_{i}", (x, 1.5, 0), (4, 3, 0.2))
box_collision("FacadeDoorLeft", (-1.33, 1.5, 0), (1.34, 3, 0.2))
box_collision("FacadeDoorRight", (1.33, 1.5, 0), (1.34, 3, 0.2))
box_collision("FacadeLintel", (0, 2.7, 0), (1.32, 0.6, 0.2))
box_collision("YardWallW", (-10, 1.5, 10), (0.2, 3, 20))
box_collision("YardWallE", (10, 1.5, 10), (0.2, 3, 20))
box_collision("YardWallBack", (0, 1.5, 20), (20, 3, 0.2))
box_collision("CorridorWallR_A", (2, 1.5, -2.67), (0.2, 3, 5.34))
box_collision("CorridorWallR_B", (2, 1.5, -17.33), (0.2, 3, 21.34))
box_collision("CorridorWallL_A", (-2, 1.5, -8.67), (0.2, 3, 17.34))
box_collision("CorridorWallL_B", (-2, 1.5, -23.33), (0.2, 3, 9.34))
box_collision("CorridorEnd", (0, 1.5, -28), (4.4, 3, 0.2))
box_collision("GuardSideWall", (6, 1.5, -6), (0.2, 3, 4))
box_collision("GuardEndWallN", (4, 1.5, -4), (4, 3, 0.2))
box_collision("GuardEndWallS", (4, 1.5, -8), (4, 3, 0.2))
box_collision("OfficeSideWall", (-6, 1.5, -18), (0.2, 3, 4))
box_collision("OfficeEndWallN", (-4, 1.5, -16), (4, 3, 0.2))
box_collision("OfficeEndWallS", (-4, 1.5, -20), (4, 3, 0.2))
box_collision("GuardDeskBody", (4.4, 0.38, -7.25), (1.8, 0.76, 0.85))
box_collision("OfficeDeskBody", (-4.2, 0.38, -19.2), (1.8, 0.76, 0.85))
box_collision("OfficeArchiveBody", (-5.55, 0.95, -19.4), (1.05, 1.9, 0.66))
box_collision("CorridorBedBody", (-1.2, 0.33, -3.7), (0.95, 0.66, 2.15))
box_collision("TentBedBody", (6.3, 0.33, 8.7), (0.95, 0.66, 2.15))
box_collision("TentBack", (5, 1.0, 6.0), (6, 2.1, 0.12))
box_collision("TentSideW", (2, 1.0, 8), (0.12, 2.1, 4))
box_collision("TentSideE", (8, 1.0, 8), (0.12, 2.1, 4))
box_collision("TentFrontW", (3.1, 1.0, 10), (2.2, 2.1, 0.12))
box_collision("TentFrontE", (6.9, 1.0, 10), (2.2, 2.1, 0.12))

# ---------------------------------------------------------------------------
# player
# ---------------------------------------------------------------------------
node("Player", "CharacterBody3D", ".", [
    "transform = " + transform((0, 0.03, 17), 0),
    f'script = ExtResource("{SCRIPT_ID}")',
    "floor_max_angle = 0.7854",
])
node("Collision", "CollisionShape3D", "Player", [
    "transform = " + transform((0, 0.89, 0)),
    f'shape = SubResource("{capsule}")',
])
node("Head", "Node3D", "Player", [
    "transform = " + transform((0, 1.63, 0)),
])
node("Camera3D", "Camera3D", "Player/Head", [
    "current = true",
    "fov = 72.0",
    "near = 0.05",
    "far = 180.0",
])

# ---------------------------------------------------------------------------
# write
# ---------------------------------------------------------------------------
load_steps = len(EXTS) + len(SUBS) + 1
header = f'[gd_scene load_steps={load_steps} format=3]\n\n'
ext_lines = []
for rel, (ident, kind) in EXTS.items():
    ext_lines.append(f'[ext_resource type="{kind}" path="{rel}" id="{ident}"]\n')
content = header + "\n".join(ext_lines) + "\n" + "\n".join(SUBS) + "\n".join(NODES)
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(content)
print(f"WROTE {OUT.relative_to(ROOT)}  ext={len(EXTS)} sub={len(SUBS)} "
      f"nodes={len(NODES)} load_steps={load_steps} bytes={OUT.stat().st_size}")

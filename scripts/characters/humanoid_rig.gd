class_name HumanoidRig
extends Node3D

## Procedural humanoid rig for LENNY, the guards, Rizor, Chen and the patients.
## Realistic proportions, layered clothing meshes and a hand-written pose solver
## (walk, run, crouch, turns, interactions, hits, fatigue, collapse).
##
## The rig is intentionally isolated: every visible mesh lives under a joint
## hierarchy that matches the naming of a standard humanoid skeleton, so an
## imported rigged character can replace it by rebuilding joints in _build().

const Materials = preload("res://scripts/world/material_library.gd")

const NOMINAL_HEIGHT: float = 1.78
const PELVIS_HEIGHT: float = 0.97

const STATE_IDLE: String = "idle"
const STATE_WALK: String = "walk"
const STATE_RUN: String = "run"
const STATE_CROUCH_IDLE: String = "crouch_idle"
const STATE_CROUCH_WALK: String = "crouch_walk"

static var _material_cache: Dictionary = {}

var profile: Dictionary = {}
var joints: Dictionary = {}
var body: Node3D
var _built: bool = false
var _time: float = 0.0
var _phase: float = 0.0
var _speed_ratio: float = 0.0
var _state: String = STATE_IDLE
var _crouch: float = 0.0
var _fatigue: float = 0.0
var _lean: float = 0.0
var _look_yaw: float = 0.0
var _look_pitch: float = 0.0
var _look_weight: float = 0.0
var _action: String = ""
var _action_time: float = 0.0
var _action_duration: float = 0.0
var _downed: bool = false
var _body_visible: bool = true
var _flashlight: SpotLight3D
var _detail_meshes: Array[GeometryInstance3D] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	if not _built:
		build()


func configure(profile_id: String) -> void:
	profile = CharacterProfiles.get_profile(profile_id)
	_rng.seed = hash(profile_id)
	if _built:
		_rebuild()


func build() -> void:
	if _built:
		_rebuild()
		return
	var height: float = float(profile.get("height", NOMINAL_HEIGHT))
	var build_factor: float = float(profile.get("build", 1.0))
	body = Node3D.new()
	body.name = "Body"
	body.scale = Vector3(build_factor, height / NOMINAL_HEIGHT, build_factor)
	add_child(body)

	var skin: Material = _material(Color(profile.get("skin", Color(0.62, 0.48, 0.39))), 0.72)
	var shirt: Material = _material(Color(profile.get("shirt", Color(0.3, 0.3, 0.3))), 0.86)
	var trousers: Material = _material(Color(profile.get("trousers", Color(0.2, 0.2, 0.2))), 0.9)
	var shoes: Material = _material(Color(profile.get("shoes", Color(0.08, 0.08, 0.08))), 0.66)
	var hair: Material = _material(Color(profile.get("hair", Color(0.15, 0.12, 0.1))), 0.94)
	var coat_color: Color = Color(profile.get("coat", Color(0.6, 0.6, 0.6)))
	var coat: Material = _material(coat_color, 0.82)

	var pelvis: Node3D = _joint("pelvis", body, Vector3(0.0, PELVIS_HEIGHT, 0.0))
	_mesh_box(pelvis, "Pelvis", Vector3(0.30, 0.20, 0.21), Vector3(0.0, -0.05, 0.0), trousers)
	_mesh_box(pelvis, "Belt", Vector3(0.31, 0.045, 0.22), Vector3(0.0, 0.03, 0.0), shoes)

	var spine: Node3D = _joint("spine", pelvis, Vector3(0.0, 0.13, 0.0))
	_mesh_capsule(
		spine, "LowerTorso", 0.24, 0.135, Vector3(0.0, 0.09, 0.0), shirt, Vector3(1.1, 1.0, 0.8)
	)

	var chest: Node3D = _joint("chest", spine, Vector3(0.0, 0.2, 0.0))
	_mesh_capsule(
		chest, "Chest", 0.34, 0.16, Vector3(0.0, 0.08, 0.0), shirt, Vector3(1.12, 1.0, 0.76)
	)

	if bool(profile.get("has_coat", false)):
		_mesh_capsule(
			chest, "CoatTorso", 0.38, 0.175, Vector3(0.0, 0.05, 0.01), coat, Vector3(1.14, 1.0, 0.8)
		)
		_mesh_cylinder(pelvis, "CoatSkirt", 0.21, 0.26, 0.5, Vector3(0.0, -0.22, 0.0), coat)
		_mesh_box(chest, "LapelLeft", Vector3(0.06, 0.24, 0.02), Vector3(0.06, 0.12, -0.13), coat)
		_mesh_box(chest, "LapelRight", Vector3(0.06, 0.24, 0.02), Vector3(-0.06, 0.12, -0.13), coat)

	if bool(profile.get("has_vest", false)):
		var vest_material: Material = _material(Color(0.08, 0.09, 0.10), 0.86)
		_mesh_box(
			chest, "TacticalVest", Vector3(0.35, 0.36, 0.24), Vector3(0.0, 0.07, 0.0), vest_material
		)
		_mesh_box(
			chest,
			"VestPouch",
			Vector3(0.12, 0.10, 0.06),
			Vector3(0.08, -0.02, -0.14),
			vest_material
		)
		_mesh_box(
			chest,
			"Radio",
			Vector3(0.055, 0.12, 0.035),
			Vector3(-0.13, 0.14, -0.13),
			_material(Color(0.11, 0.12, 0.13), 0.7)
		)
		_mesh_box(
			chest,
			"RadioAntenna",
			Vector3(0.008, 0.15, 0.008),
			Vector3(-0.13, 0.27, -0.13),
			_material(Color(0.05, 0.05, 0.05), 0.4)
		)

	var neck: Node3D = _joint("neck", chest, Vector3(0.0, 0.27, 0.0))
	_mesh_capsule(neck, "Neck", 0.10, 0.05, Vector3(0.0, 0.02, 0.0), skin, Vector3(1.0, 1.0, 1.0))

	var head: Node3D = _joint("head", neck, Vector3(0.0, 0.085, 0.0))
	_mesh_capsule(
		head, "Skull", 0.23, 0.103, Vector3(0.0, 0.055, 0.0), skin, Vector3(0.94, 1.0, 1.04)
	)
	_mesh_capsule(
		head, "Hair", 0.14, 0.108, Vector3(0.0, 0.115, 0.012), hair, Vector3(0.98, 0.9, 1.02)
	)
	_mesh_box(head, "Nose", Vector3(0.028, 0.05, 0.05), Vector3(0.0, 0.045, -0.10), skin, 14.0)
	_mesh_box(head, "EarLeft", Vector3(0.02, 0.055, 0.035), Vector3(0.10, 0.06, 0.0), skin, 12.0)
	_mesh_box(head, "EarRight", Vector3(0.02, 0.055, 0.035), Vector3(-0.10, 0.06, 0.0), skin, 12.0)
	_mesh_box(head, "Jaw", Vector3(0.11, 0.06, 0.10), Vector3(0.0, 0.0, -0.035), skin, 16.0)
	if bool(profile.get("has_glasses", false)):
		var frame_material: Material = _material(Color(0.06, 0.06, 0.06), 0.3, 0.7)
		_mesh_box(
			head,
			"GlassesLensL",
			Vector3(0.045, 0.028, 0.006),
			Vector3(0.045, 0.065, -0.098),
			frame_material
		)
		_mesh_box(
			head,
			"GlassesLensR",
			Vector3(0.045, 0.028, 0.006),
			Vector3(-0.045, 0.065, -0.098),
			frame_material
		)
		_mesh_box(
			head,
			"GlassesBridge",
			Vector3(0.03, 0.006, 0.006),
			Vector3(0.0, 0.065, -0.098),
			frame_material
		)
	if bool(profile.get("has_cap", false)):
		var cap_material: Material = _material(Color(0.06, 0.08, 0.10), 0.88)
		_mesh_cylinder(
			head, "CapCrown", 0.112, 0.112, 0.075, Vector3(0.0, 0.135, 0.0), cap_material
		)
		_mesh_box(
			head, "CapBrim", Vector3(0.18, 0.014, 0.10), Vector3(0.0, 0.105, -0.11), cap_material
		)

	for side: String in ["l", "r"]:
		var sign_x: float = 1.0 if side == "l" else -1.0
		var clavicle: Node3D = _joint("clavicle_" + side, chest, Vector3(0.06 * sign_x, 0.20, 0.0))
		var shoulder: Node3D = _joint(
			"upper_arm_" + side, clavicle, Vector3(0.115 * sign_x, -0.01, 0.0)
		)
		_mesh_capsule(
			shoulder,
			"UpperArm_" + side,
			0.28,
			0.058,
			Vector3(0.0, -0.14, 0.0),
			coat if bool(profile.get("has_coat", false)) else shirt,
			Vector3(1.0, 1.0, 1.0)
		)
		var elbow: Node3D = _joint("forearm_" + side, shoulder, Vector3(0.0, -0.285, 0.0))
		_mesh_capsule(
			elbow,
			"Forearm_" + side,
			0.26,
			0.048,
			Vector3(0.0, -0.13, 0.0),
			coat if bool(profile.get("has_coat", false)) else shirt,
			Vector3(1.0, 1.0, 1.0)
		)
		var hand: Node3D = _joint("hand_" + side, elbow, Vector3(0.0, -0.265, 0.0))
		_mesh_box(
			hand, "Hand_" + side, Vector3(0.06, 0.10, 0.035), Vector3(0.0, -0.045, 0.0), skin, 10.0
		)
		var hip: Node3D = _joint("thigh_" + side, pelvis, Vector3(0.10 * sign_x, -0.04, 0.0))
		_mesh_capsule(hip, "Thigh_" + side, 0.44, 0.078, Vector3(0.0, -0.22, 0.0), trousers)
		var knee: Node3D = _joint("shin_" + side, hip, Vector3(0.0, -0.43, 0.0))
		_mesh_capsule(knee, "Shin_" + side, 0.42, 0.062, Vector3(0.0, -0.21, 0.0), trousers)
		var foot: Node3D = _joint("foot_" + side, knee, Vector3(0.0, -0.42, 0.0))
		_mesh_box(
			foot, "Boot_" + side, Vector3(0.11, 0.085, 0.25), Vector3(0.0, -0.035, -0.055), shoes
		)

	_flashlight = SpotLight3D.new()
	_flashlight.name = "RigFlashlight"
	_flashlight.light_color = Color(0.92, 0.94, 0.86, 1.0)
	_flashlight.light_energy = 4.0
	_flashlight.spot_range = 16.0
	_flashlight.spot_angle = 26.0
	_flashlight.spot_angle_attenuation = 1.2
	_flashlight.shadow_enabled = false
	_flashlight.visible = false
	chest.add_child(_flashlight)
	_flashlight.position = Vector3(0.12, 0.06, -0.16)
	_flashlight.rotation = Vector3(deg_to_rad(-4.0), 0.0, 0.0)

	_built = true
	_rest_pose()


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	joints.clear()
	_detail_meshes.clear()
	_built = false
	body = null
	build()


func _joint(joint_name: String, parent: Node3D, offset: Vector3) -> Node3D:
	var joint: Node3D = Node3D.new()
	joint.name = joint_name
	joint.position = offset
	parent.add_child(joint)
	joints[joint_name] = joint
	return joint


func _material(color: Color, roughness: float, metallic: float = 0.0) -> Material:
	var key: String = "%s_%.2f_%.2f" % [color.to_html(), roughness, metallic]
	if _material_cache.has(key):
		return _material_cache[key] as Material
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(2.0, 2.0, 2.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_material_cache[key] = material
	return material


func _mesh_box(
	parent: Node3D,
	mesh_name: String,
	size: Vector3,
	offset: Vector3,
	material: Material,
	lod_distance: float = 0.0
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = offset
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	_register_detail(instance, lod_distance)
	return instance


func _mesh_capsule(
	parent: Node3D,
	mesh_name: String,
	height: float,
	radius: float,
	offset: Vector3,
	material: Material,
	mesh_scale: Vector3 = Vector3.ONE,
	lod_distance: float = 0.0
) -> MeshInstance3D:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.height = maxf(height, radius * 2.0 + 0.001)
	mesh.radius = radius
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = offset
	instance.scale = mesh_scale
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	_register_detail(instance, lod_distance)
	return instance


func _mesh_cylinder(
	parent: Node3D,
	mesh_name: String,
	top_radius: float,
	bottom_radius: float,
	height: float,
	offset: Vector3,
	material: Material
) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 12
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = offset
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	_register_detail(instance, 0.0)
	return instance


func _register_detail(instance: GeometryInstance3D, lod_distance: float) -> void:
	if lod_distance > 0.0:
		instance.visibility_range_end = lod_distance
		_detail_meshes.append(instance)


func _rest_pose() -> void:
	for joint_name: String in joints.keys():
		var joint: Node3D = joints[joint_name] as Node3D
		joint.rotation = Vector3.ZERO
	var pelvis: Node3D = joints.get("pelvis", null) as Node3D
	if pelvis != null:
		pelvis.position.y = PELVIS_HEIGHT
	var upper_arm_l: Node3D = joints.get("upper_arm_l", null) as Node3D
	var upper_arm_r: Node3D = joints.get("upper_arm_r", null) as Node3D
	if upper_arm_l != null:
		upper_arm_l.rotation.z = -0.08
	if upper_arm_r != null:
		upper_arm_r.rotation.z = 0.08


func set_locomotion(speed: float, max_speed: float, crouching: bool, grounded: bool) -> void:
	var ratio: float = clampf(speed / maxf(max_speed, 0.1), 0.0, 1.0)
	_speed_ratio = ratio
	if not grounded:
		_state = STATE_WALK
	elif crouching:
		_state = STATE_CROUCH_WALK if ratio > 0.05 else STATE_CROUCH_IDLE
	elif ratio > 0.55:
		_state = STATE_RUN
	elif ratio > 0.05:
		_state = STATE_WALK
	else:
		_state = STATE_IDLE
	_crouch = move_toward(_crouch, 1.0 if crouching else 0.0, 0.12)


func set_fatigue(value: float) -> void:
	_fatigue = clampf(value, 0.0, 1.0)


func set_lean(value: float) -> void:
	_lean = clampf(value, -1.0, 1.0)


func set_look_direction(world_direction: Vector3, weight: float = 1.0) -> void:
	if world_direction.length_squared() < 0.0001:
		_look_weight = move_toward(_look_weight, 0.0, 0.15)
		return
	var local: Vector3 = global_transform.basis.inverse() * world_direction
	_look_yaw = clampf(atan2(local.x, -local.z), -1.1, 1.1)
	_look_pitch = clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.6, 0.6)
	_look_weight = clampf(weight, 0.0, 1.0)


func play_action(action_name: String, duration: float = 0.6) -> void:
	_action = action_name
	_action_time = 0.0
	_action_duration = maxf(duration, 0.05)


func is_action_active() -> bool:
	return _action != ""


func set_downed(value: bool, fall_direction: Vector3 = Vector3.ZERO) -> void:
	if _downed == value:
		return
	_downed = value
	if value:
		_apply_collapse(fall_direction)
	else:
		body.rotation = Vector3.ZERO
		body.position = Vector3.ZERO
		_rest_pose()


func _apply_collapse(fall_direction: Vector3) -> void:
	var direction: Vector3 = (
		fall_direction.normalized()
		if fall_direction.length_squared() > 0.001
		else Vector3(0.0, 0.0, 1.0)
	)
	var side: float = 1.0 if direction.dot(global_transform.basis.z) >= 0.0 else -1.0
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(body, "rotation:x", -side * 1.42, 0.85)
	tween.tween_property(body, "position:y", 0.32, 0.85)
	var pelvis: Node3D = joints.get("pelvis", null) as Node3D
	if pelvis != null:
		tween.tween_property(pelvis, "position:y", 0.28, 0.85)
	for side_name: String in ["l", "r"]:
		var thigh: Node3D = joints.get("thigh_" + side_name, null) as Node3D
		var shin: Node3D = joints.get("shin_" + side_name, null) as Node3D
		var arm: Node3D = joints.get("upper_arm_" + side_name, null) as Node3D
		if thigh != null:
			tween.tween_property(thigh, "rotation:x", -0.35, 0.85)
		if shin != null:
			tween.tween_property(shin, "rotation:x", 0.65, 0.85)
		if arm != null:
			tween.tween_property(arm, "rotation:x", 0.45, 0.85)
	if _flashlight != null:
		_flashlight.visible = false
	AudioDirector.play_3d("body_fall", global_position, -2.0, _rng.randf_range(0.92, 1.05), 22.0)


func set_body_visible(value: bool) -> void:
	if _body_visible == value:
		return
	_body_visible = value
	if body != null:
		body.visible = value


func set_flashlight_enabled(value: bool) -> void:
	if _flashlight != null and not _downed:
		_flashlight.visible = value


func is_flashlight_enabled() -> bool:
	return _flashlight != null and _flashlight.visible


func get_eye_position() -> Vector3:
	var head: Node3D = joints.get("head", null) as Node3D
	if head != null:
		return head.global_position
	return global_position + Vector3(0.0, 1.62, 0.0)


func get_head_node() -> Node3D:
	return joints.get("head", null) as Node3D


func _process(delta: float) -> void:
	if not _built or _downed:
		return
	_time += delta
	_action_time += delta
	if _action != "" and _action_time >= _action_duration:
		_action = ""
	var stride: float = lerpf(1.55, 2.9, _speed_ratio)
	if _state == STATE_IDLE or _state == STATE_CROUCH_IDLE:
		_phase = move_toward(_phase, 0.0, delta * 1.2)
	else:
		_phase += delta * stride * lerpf(0.7, 1.25, _speed_ratio)
	_apply_pose()


func _apply_pose() -> void:
	var pelvis: Node3D = joints.get("pelvis", null) as Node3D
	var spine: Node3D = joints.get("spine", null) as Node3D
	var chest: Node3D = joints.get("chest", null) as Node3D
	var neck: Node3D = joints.get("neck", null) as Node3D
	var head: Node3D = joints.get("head", null) as Node3D
	if pelvis == null or spine == null or chest == null:
		return

	var breathe: float = sin(_time * 1.5) * 0.012
	var walk_amount: float = 0.0
	if _state == STATE_WALK:
		walk_amount = 0.55
	elif _state == STATE_RUN:
		walk_amount = 0.95
	elif _state == STATE_CROUCH_WALK:
		walk_amount = 0.42
	var crouch: float = _crouch
	var fatigue_slump: float = _fatigue * 0.18
	var bob: float = absf(sin(_phase)) * walk_amount * 0.045

	pelvis.position.y = PELVIS_HEIGHT - crouch * 0.34 - bob + breathe * 0.4
	spine.rotation.x = -crouch * 0.28 - _speed_ratio * 0.06 - fatigue_slump + breathe
	spine.rotation.z = _lean * 0.06
	chest.rotation.x = -crouch * 0.05 + breathe * 0.6 - fatigue_slump * 0.6
	chest.rotation.y = -_look_yaw * 0.14

	var swing: float = sin(_phase) * walk_amount
	var counter_swing: float = sin(_phase + PI) * walk_amount

	for side: String in ["l", "r"]:
		var sign_x: float = 1.0 if side == "l" else -1.0
		var thigh: Node3D = joints.get("thigh_" + side, null) as Node3D
		var shin: Node3D = joints.get("shin_" + side, null) as Node3D
		var foot: Node3D = joints.get("foot_" + side, null) as Node3D
		var upper_arm: Node3D = joints.get("upper_arm_" + side, null) as Node3D
		var forearm: Node3D = joints.get("forearm_" + side, null) as Node3D
		if thigh == null or shin == null or upper_arm == null or forearm == null:
			continue
		var leg_swing: float = swing if side == "l" else counter_swing
		var arm_swing: float = counter_swing if side == "l" else swing
		thigh.rotation.x = -leg_swing * 0.62 - crouch * 0.9
		thigh.rotation.z = sign_x * (0.03 + crouch * 0.05)
		shin.rotation.x = maxf(0.0, leg_swing) * 0.7 + crouch * 1.55
		if foot != null:
			foot.rotation.x = -maxf(0.0, -leg_swing) * 0.25 - crouch * 0.62
		upper_arm.rotation.x = arm_swing * lerpf(0.5, 0.85, _speed_ratio) - crouch * 0.18
		upper_arm.rotation.z = sign_x * lerpf(0.09, 0.16, _speed_ratio) + sign_x * crouch * 0.12
		forearm.rotation.x = -0.18 - maxf(0.0, arm_swing) * 0.55 - _fatigue * 0.22 - crouch * 0.28
		forearm.rotation.z = sign_x * 0.04

	if neck != null:
		neck.rotation.x = -crouch * 0.12
	if head != null:
		head.rotation.y = _look_yaw * _look_weight
		head.rotation.x = clampf(
			-_look_pitch * _look_weight + crouch * 0.22 + fatigue_slump * 0.5, -0.6, 0.7
		)
		head.rotation.z = sin(_time * 0.7) * 0.015

	_apply_action_pose()


func _apply_action_pose() -> void:
	if _action == "":
		return
	var progress: float = clampf(_action_time / _action_duration, 0.0, 1.0)
	var curve: float = sin(progress * PI)
	var arm_r: Node3D = joints.get("upper_arm_r", null) as Node3D
	var forearm_r: Node3D = joints.get("forearm_r", null) as Node3D
	var arm_l: Node3D = joints.get("upper_arm_l", null) as Node3D
	var forearm_l: Node3D = joints.get("forearm_l", null) as Node3D
	var spine: Node3D = joints.get("spine", null) as Node3D
	var chest: Node3D = joints.get("chest", null) as Node3D
	match _action:
		"interact", "door_open":
			if arm_r != null:
				arm_r.rotation.x = -0.95 * curve
				arm_r.rotation.z = 0.2 * curve
			if forearm_r != null:
				forearm_r.rotation.x = -0.35 * curve
		"pickup":
			if spine != null:
				spine.rotation.x += -0.42 * curve
			if arm_r != null:
				arm_r.rotation.x = -1.15 * curve
			if forearm_r != null:
				forearm_r.rotation.x = -0.5 * curve
		"inspect":
			if arm_r != null:
				arm_r.rotation.x = -0.9 * curve
				arm_r.rotation.z = -0.25 * curve
			if forearm_r != null:
				forearm_r.rotation.x = -0.9 * curve
			if arm_l != null:
				arm_l.rotation.x = -0.7 * curve
			if forearm_l != null:
				forearm_l.rotation.x = -0.8 * curve
		"hit":
			if chest != null:
				chest.rotation.y += 0.35 * curve
				chest.rotation.x += 0.18 * curve
			if arm_l != null:
				arm_l.rotation.z = -0.5 * curve
		"stumble":
			if spine != null:
				spine.rotation.x += -0.35 * curve
				spine.rotation.z += sin(progress * TAU) * 0.16
		"stealth_action":
			if arm_r != null:
				arm_r.rotation.x = -1.35 * curve
				arm_r.rotation.z = -0.1 * curve
			if forearm_r != null:
				forearm_r.rotation.x = -0.9 * curve
			if arm_l != null:
				arm_l.rotation.x = -0.8 * curve
			if spine != null:
				spine.rotation.x += -0.24 * curve
		"recovery":
			if spine != null:
				spine.rotation.x += sin(progress * PI * 2.0) * 0.12
		_:
			pass

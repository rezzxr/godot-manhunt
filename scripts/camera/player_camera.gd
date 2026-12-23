class_name PlayerCamera
extends Node3D

## Third-person orbit camera. Smooth follow, spring-arm wall collision, shoulder
## offset, aim zoom, panic breathing sway and short impact shakes. The rig is
## top-level so the body can turn independently of the view.

@export var follow_height: float = 1.48
@export var follow_distance: float = 3.35
@export var aim_distance: float = 1.85
@export var crouch_height: float = 1.05
@export var shoulder_offset: float = 0.34
@export var smooth_speed: float = 12.0
@export var pitch_min_degrees: float = -68.0
@export var pitch_max_degrees: float = 62.0

var follow_target: Node3D = null
var yaw: float = 0.0
var pitch: float = -0.14
var aiming: bool = false
var input_enabled: bool = true
var hidden_mode: bool = false

var _shake_amount: float = 0.0
var _shake_time: float = 0.0
var _sway_time: float = 0.0
var _panic: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _base_camera_offset: Vector3 = Vector3(0.34, 0.06, 0.0)
var _current_height: float = 1.48

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	_rng.randomize()
	top_level = true
	spring_arm.collision_mask = 1
	spring_arm.margin = 0.28
	spring_arm.spring_length = follow_distance
	camera.fov = 68.0
	camera.near = 0.05
	camera.far = 160.0
	_base_camera_offset = Vector3(shoulder_offset, 0.06, 0.0)
	camera.position = _base_camera_offset


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or follow_target == null:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var sensitivity: float = SettingsManager.mouse_sensitivity
		yaw -= motion.relative.x * sensitivity
		var pitch_delta: float = motion.relative.y * sensitivity
		pitch += pitch_delta if SettingsManager.invert_y else -pitch_delta
		var min_pitch: float = deg_to_rad(pitch_min_degrees)
		var max_pitch: float = deg_to_rad(pitch_max_degrees)
		pitch = clampf(pitch, min_pitch, max_pitch)


func _process(delta: float) -> void:
	if follow_target == null or not is_instance_valid(follow_target):
		return
	_sway_time += delta
	var crouching: bool = false
	if follow_target.has_method("is_crouching"):
		crouching = bool(follow_target.call("is_crouching"))
	var target_height: float = crouch_height if crouching else follow_height
	if hidden_mode:
		target_height = 1.35
	_current_height = MathUtils.damp(_current_height, target_height, smooth_speed * 0.35, delta)
	var desired_position: Vector3 = (
		follow_target.global_position + Vector3(0.0, _current_height, 0.0)
	)
	global_position = MathUtils.damp_vector(global_position, desired_position, smooth_speed, delta)
	var sway: float = sin(_sway_time * 1.3) * 0.006 * (1.0 + _panic * 1.8)
	rotation = Vector3(pitch + sway, yaw, sin(_sway_time * 0.7) * 0.003)
	var target_length: float = aim_distance if aiming else follow_distance
	if hidden_mode:
		target_length = 1.15
	spring_arm.spring_length = MathUtils.damp(spring_arm.spring_length, target_length, 8.0, delta)
	camera.fov = MathUtils.damp(camera.fov, 55.0 if aiming else 68.0, 6.0, delta)
	var target_offset: Vector3 = _base_camera_offset
	if aiming:
		target_offset = Vector3(0.52, 0.04, 0.0)
	if hidden_mode:
		target_offset = Vector3(0.0, 0.0, 0.0)
	_apply_shake(delta, target_offset)


func _apply_shake(delta: float, base_offset: Vector3) -> void:
	if _shake_time <= 0.0:
		camera.position = MathUtils.damp_vector(camera.position, base_offset, 14.0, delta)
		return
	_shake_time = maxf(_shake_time - delta, 0.0)
	_shake_amount = MathUtils.damp(_shake_amount, 0.0, 4.0, delta)
	var offset: Vector3 = (
		Vector3(
			_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.4, 0.4)
		)
		* _shake_amount
	)
	camera.position = base_offset + offset


func get_yaw() -> float:
	return yaw


func get_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()


func get_look_direction() -> Vector3:
	return -global_transform.basis.z


func set_follow_target(target: Node3D) -> void:
	follow_target = target
	if target != null:
		global_position = target.global_position + Vector3(0.0, follow_height, 0.0)


func set_aiming(value: bool) -> void:
	aiming = value


func set_input_enabled(value: bool) -> void:
	input_enabled = value


func set_hidden_mode(value: bool) -> void:
	hidden_mode = value


func set_panic(value: float) -> void:
	_panic = clampf(value / 100.0, 0.0, 1.0)


func add_shake(amount: float, duration: float = 0.28) -> void:
	_shake_amount = maxf(_shake_amount, amount * SettingsManager.camera_shake)
	_shake_time = maxf(_shake_time, duration)


func snap_behind_target(target: Node3D, behind_yaw: float = 0.0) -> void:
	follow_target = target
	yaw = behind_yaw
	pitch = -0.14
	if target != null:
		global_position = target.global_position + Vector3(0.0, follow_height, 0.0)


func get_camera() -> Camera3D:
	return camera


func set_camera_active(active: bool) -> void:
	if camera != null:
		camera.current = active

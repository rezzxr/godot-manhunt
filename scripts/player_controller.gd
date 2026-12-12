extends CharacterBody3D

signal footstep_emitted(world_position: Vector3, crouching: bool, sprinting: bool)

const Materials = preload("res://scripts/procedural_materials.gd")

@export var walk_speed: float = 2.45
@export var sprint_speed: float = 4.30
@export var crouch_speed: float = 1.22
@export var ground_acceleration: float = 11.0
@export var air_acceleration: float = 3.2
@export var gravity_strength: float = 9.8
@export var mouse_sensitivity: float = 0.0022
@export var mouse_smoothing: float = 19.0
@export var crouch_transition_speed: float = 5.5
@export var jump_velocity: float = 4.0
@export var standing_height: float = 1.78
@export var crouching_height: float = 1.16

var _capsule: CapsuleShape3D = CapsuleShape3D.new()
var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _camera_height: float = 1.60
var _bob_phase: float = 0.0
var _step_timer: float = 0.0
var _step_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _is_crouching: bool = false
var _is_sprinting: bool = false

@onready var _head: Node3D = $Head
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D
@onready var _flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var _footsteps: AudioStreamPlayer3D = $Footsteps


func _ready() -> void:
	floor_snap_length = 0.20
	safe_margin = 0.035
	_step_rng.seed = 20050619
	_target_yaw = rotation.y
	_target_pitch = _head.rotation.x
	_camera_height = _head.position.y
	var loaded_capsule: CapsuleShape3D = _collision_shape.shape as CapsuleShape3D
	if loaded_capsule != null:
		_capsule = loaded_capsule
	_capsule.height = standing_height
	_collision_shape.position.y = standing_height * 0.5
	_flashlight.light_projector = Materials.flashlight_gobo()
	_footsteps.stream = _create_footstep_stream()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		_target_yaw -= mouse_motion.relative.x * mouse_sensitivity
		_target_pitch = clampf(
			_target_pitch - mouse_motion.relative.y * mouse_sensitivity,
			deg_to_rad(-86.0),
			deg_to_rad(86.0)
		)
	if event.is_action_pressed("toggle_mouse"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _process(delta: float) -> void:
	var smoothing: float = 1.0 - exp(-mouse_smoothing * delta)
	rotation.y = lerp_angle(rotation.y, _target_yaw, smoothing)
	var head_rotation: Vector3 = _head.rotation
	head_rotation.x = lerp_angle(head_rotation.x, _target_pitch, smoothing)
	_head.rotation = head_rotation
	if Input.is_action_just_pressed("flashlight"):
		_flashlight.visible = not _flashlight.visible


func _physics_process(delta: float) -> void:
	_is_crouching = Input.is_action_pressed("crouch")
	_is_sprinting = Input.is_action_pressed("sprint") and not _is_crouching
	_update_crouch_and_head(delta)

	var input_axis: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var wish_direction: Vector3 = global_transform.basis * Vector3(input_axis.x, 0.0, input_axis.y)
	wish_direction.y = 0.0
	if wish_direction.length_squared() > 0.0001:
		wish_direction = wish_direction.normalized()

	var target_speed: float = walk_speed
	if _is_crouching:
		target_speed = crouch_speed
	elif _is_sprinting:
		target_speed = sprint_speed
	var target_horizontal_velocity: Vector3 = wish_direction * target_speed
	var acceleration: float = ground_acceleration if is_on_floor() else air_acceleration
	velocity.x = move_toward(velocity.x, target_horizontal_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_horizontal_velocity.z, acceleration * delta)
	if not is_on_floor():
		velocity.y -= gravity_strength * delta
	elif velocity.y < 0.0:
		velocity.y = -0.35
	if Input.is_action_just_pressed("jump") and is_on_floor() and not _is_crouching:
		velocity.y = jump_velocity

	move_and_slide()
	_update_footstep_timing(delta)


func _update_crouch_and_head(delta: float) -> void:
	var desired_height: float = crouching_height if _is_crouching else standing_height
	_capsule.height = move_toward(_capsule.height, desired_height, crouch_transition_speed * delta)
	_collision_shape.position.y = _capsule.height * 0.5
	_camera_height = move_toward(
		_camera_height, 1.02 if _is_crouching else 1.60, crouch_transition_speed * delta
	)

	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var bob_amount: float = 0.0
	if is_on_floor() and horizontal_speed > 0.16:
		_bob_phase += delta * (8.4 if _is_sprinting else 6.2)
		bob_amount = sin(_bob_phase) * (0.018 if _is_crouching else 0.032)
	var target_head_position: Vector3 = _head.position
	target_head_position.y = _camera_height + bob_amount
	_head.position = _head.position.lerp(target_head_position, 1.0 - exp(-12.0 * delta))


func _update_footstep_timing(delta: float) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horizontal_speed < 0.55:
		_step_timer = 0.12
		return
	_step_timer += delta
	var interval: float = 0.62
	if _is_crouching:
		interval = 0.76
	elif _is_sprinting:
		interval = 0.39
	if _step_timer >= interval:
		_step_timer = 0.0
		_play_footstep()


func _play_footstep() -> void:
	_footsteps.pitch_scale = _step_rng.randf_range(0.90, 1.08)
	_footsteps.volume_db = -15.0 if _is_crouching else (-6.5 if _is_sprinting else -9.0)
	_footsteps.play()
	footstep_emitted.emit(global_position, _is_crouching, _is_sprinting)


func _create_footstep_stream() -> AudioStreamWAV:
	var sample_rate: int = 22050
	var sample_count: int = 3307
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(sample_count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 890417
	for sample_index: int in range(sample_count):
		var time: float = float(sample_index) / float(sample_count)
		var envelope: float = exp(-time * 13.5) * (1.0 - time * 0.38)
		var low_thud: float = sin(float(sample_index) * 0.038) * 0.40
		var heel_click: float = sin(float(sample_index) * 0.16) * 0.12
		var room_noise: float = (rng.randf() * 2.0 - 1.0) * 0.14
		var waveform: float = clampf((low_thud + heel_click + room_noise) * envelope, -0.92, 0.92)
		samples.encode_s16(sample_index * 2, int(waveform * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = samples
	return stream

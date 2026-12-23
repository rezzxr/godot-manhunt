extends CharacterBody3D
## Minimal free-look walker for the St. Jude location build.
## WASD walk, mouse look, Shift to move faster, Esc releases / recaptures the cursor.
## No gameplay systems are implemented here.

const WALK_SPEED: float = 3.1
const RUN_SPEED: float = 5.3
const MOUSE_SENSITIVITY: float = 0.0024
const PITCH_LIMIT: float = 1.35
const GRAVITY_FALLBACK: float = 18.0
const FLOOR_STICK: float = -0.1

var _pitch: float = 0.0
var _gravity: float = GRAVITY_FALLBACK

@onready var head: Node3D = $Head


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 18.0))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var ambience: AudioStreamPlayer = get_node_or_null("NightAmbience") as AudioStreamPlayer
	if ambience != null and ambience.stream is AudioStreamWAV:
		(ambience.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY)
		_pitch = clampf(_pitch - motion.relative.y * MOUSE_SENSITIVITY, -PITCH_LIMIT, PITCH_LIMIT)
		head.rotation.x = _pitch
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity.y = FLOOR_STICK
	else:
		velocity.y -= _gravity * delta

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var input_vector: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		input_vector.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		input_vector.y += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		input_vector.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		input_vector.x += 1.0
	input_vector = input_vector.normalized()

	var move_direction: Vector3 = (
		global_transform.basis * Vector3(input_vector.x, 0.0, input_vector.y)
	)
	move_direction.y = 0.0
	move_direction = move_direction.normalized()

	var speed: float = WALK_SPEED
	if Input.is_physical_key_pressed(KEY_SHIFT):
		speed = RUN_SPEED

	velocity.x = move_direction.x * speed
	velocity.z = move_direction.z * speed
	move_and_slide()

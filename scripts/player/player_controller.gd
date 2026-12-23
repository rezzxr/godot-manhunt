class_name PlayerController
extends CharacterBody3D

## LENNY. Third-person controller: walk / sprint / crouch / aim / dodge, stamina
## and panic pressure, flashlight with a real budget, hiding, takedowns and death.
## Camera orbit lives in PlayerCamera, combat in PlayerCombat, stealth sampling in
## PlayerStealth, animation and footsteps in CharacterAnimator.

const WALK_SPEED: float = 2.2
const SPRINT_SPEED: float = 4.5
const CROUCH_SPEED: float = 1.12
const AIM_SPEED: float = 1.4
const BLOCK_SPEED: float = 1.3
const ACCELERATION: float = 11.0
const DECELERATION: float = 15.0
const JUMP_VELOCITY: float = 3.9
const GRAVITY: float = 10.5
const STAND_HEIGHT: float = 1.78
const CROUCH_HEIGHT: float = 1.2
const FLASHLIGHT_DRAIN: float = 0.52
const FLASHLIGHT_RECHARGE_TIME: float = 0.0

var crouching: bool = false
var sprinting: bool = false
var aiming: bool = false
var flashlight_on: bool = false
var flashlight_charge: float = 100.0
var input_locked: bool = false
var is_dead: bool = false
var is_hidden: bool = false
var is_takedown: bool = false

var _dodge_time: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var _stagger_time: float = 0.0
var _takedown_time: float = 0.0
var _takedown_target: Node = null
var _step_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _capsule: CapsuleShape3D
var _saved_collision_layer: int = 1

@onready var rig: HumanoidRig = $Rig
@onready var camera_rig: PlayerCamera = $CameraRig
@onready var condition: PlayerCondition = $Condition
@onready var stealth: PlayerStealth = $Stealth
@onready var combat: PlayerCombat = $Combat
@onready var animator: CharacterAnimator = $Animator
@onready var interactor: PlayerInteractor = $CameraRig/SpringArm3D/Camera3D/Interactor
@onready var capsule_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_rng.randomize()
	add_to_group("player")
	GameState.register_player(self)
	_saved_collision_layer = collision_layer
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	_capsule = capsule_shape.shape as CapsuleShape3D
	if _capsule == null:
		_capsule = CapsuleShape3D.new()
		_capsule.radius = 0.34
		capsule_shape.shape = _capsule
	_capsule.height = STAND_HEIGHT
	capsule_shape.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
	rig.configure(CharacterProfiles.LENNY)
	rig.set_flashlight_enabled(false)
	camera_rig.follow_target = self
	stealth.setup(self, condition)
	combat.setup(self, condition, animator, camera_rig)
	animator.setup(rig, self)
	condition.died.connect(_on_died)
	condition.damaged.connect(_on_damaged)
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.cinematic_started.connect(_on_cinematic_started)
	EventBus.cinematic_finished.connect(_on_cinematic_finished)
	camera_rig.get_camera().current = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	EventBus.player_health_changed.emit(condition.health, condition.max_health)
	EventBus.player_stamina_changed.emit(condition.stamina, condition.max_stamina)


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.y -= GRAVITY * delta
		velocity.x = move_toward(velocity.x, 0.0, DECELERATION * delta)
		velocity.z = move_toward(velocity.z, 0.0, DECELERATION * delta)
		move_and_slide()
		return
	if is_hidden:
		velocity = Vector3.ZERO
		return
	var frozen: bool = input_locked or is_takedown or _stagger_time > 0.0
	_stagger_time = maxf(_stagger_time - delta, 0.0)
	var input_vector: Vector2 = Vector2.ZERO
	if not frozen:
		input_vector = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var input_direction: Vector3 = Vector3(input_vector.x, 0.0, input_vector.y).rotated(
		Vector3.UP, camera_rig.get_yaw()
	)
	if input_direction.length_squared() > 1.0:
		input_direction = input_direction.normalized()
	_update_stance(input_vector.length())
	var max_speed: float = _compute_max_speed(input_vector.length())
	_apply_horizontal_movement(delta, input_direction, max_speed, frozen)
	_apply_gravity(delta, frozen)
	move_and_slide()
	_rotate_body(delta, input_direction)
	var planar_speed: float = MathUtils.flat(velocity).length()
	animator.update_locomotion(
		delta, planar_speed, SPRINT_SPEED, crouching, is_on_floor(), camera_rig.get_look_direction()
	)
	rig.set_fatigue(condition.fatigue)
	condition.regenerate_stamina(delta, is_on_floor() and input_vector.length() < 0.1)
	if sprinting and planar_speed > 0.5:
		condition.consume_stamina(15.0 * delta)
	var pressure: float = StealthDirector.get_threat_pressure()
	if pressure > 0.05:
		condition.add_panic(pressure * delta * 6.0)
	elif stealth.visibility < 0.3:
		condition.reduce_panic(delta * 1.6)
	camera_rig.set_panic(condition.panic)
	_update_flashlight(delta)
	_update_takedown(delta)
	_update_dodge(delta)


func _update_stance(input_strength: float) -> void:
	var wants_crouch: bool = Input.is_action_pressed("crouch") and not aiming and not input_locked
	if wants_crouch and not crouching:
		crouching = true
		_set_capsule_height(CROUCH_HEIGHT)
	elif not wants_crouch and crouching:
		if _can_stand_up():
			crouching = false
			_set_capsule_height(STAND_HEIGHT)
	sprinting = (
		Input.is_action_pressed("sprint")
		and not crouching
		and not aiming
		and not combat.blocking
		and input_strength > 0.1
		and condition.stamina > 4.0
		and is_on_floor()
	)


func _set_capsule_height(height: float) -> void:
	if _capsule == null:
		return
	_capsule.height = height
	capsule_shape.position = Vector3(0.0, height * 0.5, 0.0)


func _can_stand_up() -> bool:
	var test_motion: Vector3 = Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT + 0.08)
	return not test_move(global_transform, test_motion)


func _compute_max_speed(input_strength: float) -> float:
	var speed: float = WALK_SPEED
	if crouching:
		speed = CROUCH_SPEED
	elif sprinting:
		speed = SPRINT_SPEED
	if aiming:
		speed = minf(speed, AIM_SPEED)
	if combat.blocking:
		speed = minf(speed, BLOCK_SPEED)
	if input_strength < 0.05:
		speed = 0.0
	return speed * condition.get_speed_factor()


func _apply_horizontal_movement(
	delta: float, direction: Vector3, max_speed: float, frozen: bool
) -> void:
	if _dodge_time > 0.0:
		velocity.x = _dodge_direction.x * 8.2
		velocity.z = _dodge_direction.z * 8.2
		return
	if frozen or direction.length_squared() < 0.001 or max_speed <= 0.01:
		velocity.x = move_toward(velocity.x, 0.0, DECELERATION * delta)
		velocity.z = move_toward(velocity.z, 0.0, DECELERATION * delta)
		return
	var target: Vector3 = direction * max_speed
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta)


func _apply_gravity(delta: float, frozen: bool) -> void:
	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = -0.4
		if (
			not frozen
			and Input.is_action_just_pressed("jump")
			and not crouching
			and condition.stamina > 6.0
		):
			velocity.y = JUMP_VELOCITY
			condition.consume_stamina(7.0)
			AudioDirector.play_3d("cloth", global_position, -14.0, 1.1)
	else:
		velocity.y -= GRAVITY * delta


func _rotate_body(delta: float, direction: Vector3) -> void:
	if is_takedown:
		return
	var target_yaw: float = rotation.y
	if direction.length_squared() > 0.01:
		target_yaw = atan2(-direction.x, -direction.z)
	elif aiming:
		target_yaw = camera_rig.get_yaw()
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))


func _update_flashlight(delta: float) -> void:
	if not flashlight_on:
		return
	flashlight_charge = maxf(flashlight_charge - FLASHLIGHT_DRAIN * delta, 0.0)
	if flashlight_charge <= 0.0:
		set_flashlight(false)
		EventBus.toast_requested.emit("Flashlight battery dead")
		AudioDirector.play_ui("deny")
		return


func _update_takedown(delta: float) -> void:
	if not is_takedown:
		return
	_takedown_time -= delta
	if _takedown_target != null and is_instance_valid(_takedown_target):
		var target_position: Vector3 = _takedown_target.call("get_chest_position") as Vector3
		var offset: Vector3 = target_position - global_position
		if offset.length_squared() > 0.04:
			rotation.y = atan2(-offset.x, -offset.z)
	if _takedown_time <= 0.0:
		is_takedown = false
		_takedown_target = null


func _update_dodge(delta: float) -> void:
	if _dodge_time <= 0.0:
		return
	_dodge_time = maxf(_dodge_time - delta, 0.0)
	velocity.x = _dodge_direction.x * 7.2 * (_dodge_time / 0.22)
	velocity.z = _dodge_direction.z * 7.2 * (_dodge_time / 0.22)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event.is_action_pressed("pause"):
		return
	if is_hidden:
		if event.is_action_pressed("interact"):
			exit_hide_spot()
		elif event.is_action_pressed("flashlight"):
			set_flashlight(not flashlight_on)
		return
	if input_locked:
		return
	if event.is_action_pressed("interact"):
		interactor.try_interact()
	elif event.is_action_pressed("flashlight"):
		set_flashlight(not flashlight_on)
	elif event.is_action_pressed("attack"):
		combat.try_attack()
	elif event.is_action_pressed("takedown"):
		combat.try_takedown()
	elif event.is_action_pressed("dodge"):
		combat.try_dodge(_input_direction())
	elif event.is_action_pressed("block"):
		combat.set_blocking(true)
	elif event.is_action_released("block"):
		combat.set_blocking(false)
	elif event.is_action_pressed("aim"):
		aiming = true
		camera_rig.set_aiming(true)
	elif event.is_action_released("aim"):
		aiming = false
		camera_rig.set_aiming(false)
	elif event.is_action_pressed("quicksave"):
		_quick_save()
	elif event.is_action_pressed("quickload"):
		_quick_load()


func _input_direction() -> Vector3:
	var vector: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return Vector3(vector.x, 0.0, vector.y).rotated(Vector3.UP, camera_rig.get_yaw()).normalized()


func _quick_save() -> void:
	var slot: int = SaveManager.current_slot
	if slot <= 0:
		slot = SaveManager.AUTOSAVE_SLOT
	var ok: bool = SaveManager.save_game(slot, slot == SaveManager.AUTOSAVE_SLOT)
	EventBus.toast_requested.emit("Saved" if ok else "Save failed")


func _quick_load() -> void:
	var slot: int = SaveManager.current_slot
	if slot <= 0:
		EventBus.toast_requested.emit("No manual save in this run")
		return
	if SaveManager.load_game(slot):
		EventBus.toast_requested.emit("Checkpoint restored")
	else:
		EventBus.toast_requested.emit("Load failed")


func set_flashlight(value: bool) -> void:
	if value and flashlight_charge <= 0.5:
		AudioDirector.play_ui("deny")
		EventBus.toast_requested.emit("Flashlight is dead")
		return
	flashlight_on = value
	rig.set_flashlight_enabled(value)
	AudioDirector.play_ui("click")


func recharge_flashlight() -> bool:
	if flashlight_charge >= 99.5:
		return false
	flashlight_charge = 100.0
	flashlight_on = true
	rig.set_flashlight_enabled(true)
	AudioDirector.play_ui("confirm")
	EventBus.toast_requested.emit("Flashlight recharged")
	return true


func enter_hide_spot(spot: HideSpot) -> void:
	if spot == null or is_hidden:
		return
	is_hidden = true
	global_position = spot.get_inside_position()
	velocity = Vector3.ZERO
	stealth.set_hidden(true, spot)
	animator.set_hidden(true)
	camera_rig.set_hidden_mode(true)
	set_flashlight(false)
	AudioDirector.play_3d("locker", spot.global_position, -2.0, _rng.randf_range(0.9, 1.05))
	EventBus.noise_emitted.emit(global_position, 0.1, "player")
	EventBus.toast_requested.emit("Hidden. Press E to step out.")


func exit_hide_spot() -> void:
	if not is_hidden:
		return
	var spot: HideSpot = stealth.hide_spot
	is_hidden = false
	stealth.set_hidden(false, null)
	animator.set_hidden(false)
	camera_rig.set_hidden_mode(false)
	if spot != null and is_instance_valid(spot):
		global_position = spot.get_outside_position()
		rotation.y = spot.facing_yaw + PI
		if spot.has_method("clear_occupant"):
			spot.call("clear_occupant")
	AudioDirector.play_3d("locker", global_position, -4.0, 1.0)


func begin_takedown(target: Node) -> void:
	is_takedown = true
	_takedown_time = 1.1
	_takedown_target = target
	velocity = Vector3.ZERO


func apply_dodge(direction: Vector3) -> void:
	_dodge_direction = direction
	_dodge_time = 0.22
	velocity.x = direction.x * 7.2
	velocity.z = direction.z * 7.2


func take_damage(amount: float, source_position: Vector3 = Vector3.ZERO) -> void:
	if is_dead or is_hidden:
		return
	var scaled: float = amount
	if combat.blocking:
		scaled *= 0.4
		condition.consume_stamina(18.0)
		AudioDirector.play_3d("impact_flesh", global_position + Vector3.UP, -8.0, 1.1)
	condition.take_damage(scaled * GameState.difficulty_damage_scale(), source_position)
	_stagger_time = 0.28 if not combat.blocking else 0.12
	if not combat.blocking:
		animator.play_action("hit", 0.4)
	AudioDirector.play_3d(
		"impact_flesh", global_position + Vector3(0.0, 1.2, 0.0), -3.0, _rng.randf_range(0.85, 1.05)
	)
	add_camera_shake(0.3, 0.3)


func heal(amount: float) -> void:
	condition.heal(amount)


func add_camera_shake(amount: float, duration: float = 0.28) -> void:
	camera_rig.add_shake(amount, duration)


func get_chest_position() -> Vector3:
	return global_position + Vector3(0.0, 1.25, 0.0)


func get_eye_position() -> Vector3:
	return rig.get_eye_position()


func get_visibility_score() -> float:
	return stealth.get_visibility()


func is_crouching() -> bool:
	return crouching


func is_flashlight_on() -> bool:
	return flashlight_on


func is_concealed() -> bool:
	return is_hidden


func is_dead_state() -> bool:
	return is_dead


func is_unaware() -> bool:
	return false


func is_neutralized() -> bool:
	return is_dead


func get_flashlight_charge() -> float:
	return flashlight_charge


func set_input_locked(value: bool) -> void:
	input_locked = value
	if value:
		velocity.x = 0.0
		velocity.z = 0.0


func _on_damaged(amount: float, source_position: Vector3) -> void:
	if amount > 15.0:
		add_camera_shake(0.36, 0.35)
		EventBus.screen_effect_requested.emit("blood", clampf(amount / 40.0, 0.2, 1.0))
	if not source_position.is_zero_approx():
		var direction: Vector3 = global_position - source_position
		direction.y = 0.0
		if direction.length_squared() > 0.001:
			velocity += direction.normalized() * 1.6


func _on_died() -> void:
	if is_dead:
		return
	is_dead = true
	input_locked = true
	is_hidden = false
	is_takedown = false
	stealth.set_hidden(false, null)
	animator.set_hidden(false)
	rig.set_downed(true, -global_transform.basis.z)
	camera_rig.set_input_enabled(false)
	camera_rig.set_hidden_mode(false)
	interactor.enabled = false
	set_flashlight(false)
	AudioDirector.play_stinger("stinger_low")
	EventBus.toast_requested.emit("YOU ARE DOWN")


func respawn_at(position: Vector3, yaw: float = 0.0) -> void:
	is_dead = false
	input_locked = false
	is_hidden = false
	is_takedown = false
	global_position = position
	rotation.y = yaw
	velocity = Vector3.ZERO
	condition.health = condition.max_health
	condition.stamina = condition.max_stamina
	condition.panic = 0.0
	EventBus.player_health_changed.emit(condition.health, condition.max_health)
	rig.set_downed(false)
	rig.set_body_visible(true)
	camera_rig.set_input_enabled(true)
	camera_rig.set_hidden_mode(false)
	camera_rig.snap_behind_target(self, yaw)
	interactor.enabled = true
	GameState.register_player(self)


func _on_dialogue_started(_dialogue_id: String) -> void:
	set_input_locked(true)
	camera_rig.set_input_enabled(false)
	if is_instance_valid(interactor):
		interactor.enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_dialogue_finished(_dialogue_id: String) -> void:
	if is_dead:
		return
	set_input_locked(false)
	camera_rig.set_input_enabled(true)
	interactor.enabled = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_cinematic_started(_cinematic_id: String) -> void:
	set_input_locked(true)
	camera_rig.set_input_enabled(false)
	interactor.enabled = false


func _on_cinematic_finished(_cinematic_id: String) -> void:
	if is_dead:
		return
	set_input_locked(false)
	camera_rig.set_input_enabled(true)
	interactor.enabled = true
	camera_rig.get_camera().current = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func apply_medical_item(item_id: String) -> bool:
	if is_dead:
		return false
	match item_id:
		"battery":
			if not recharge_flashlight():
				EventBus.toast_requested.emit("Battery already full")
				return false
			return true
		"bandage":
			if condition.health >= condition.max_health:
				EventBus.toast_requested.emit("Not injured enough for a bandage")
				return false
			condition.heal(26.0)
			condition.reduce_panic(6.0)
			AudioDirector.play_3d("cloth", global_position, -6.0, 1.0)
			EventBus.toast_requested.emit("Bandage applied")
			return true
		"painkiller":
			condition.heal(12.0)
			condition.reduce_panic(34.0)
			AudioDirector.play_ui("confirm")
			EventBus.toast_requested.emit("Painkillers take the edge off")
			return true
		_:
			EventBus.toast_requested.emit("Nothing happens")
			return false

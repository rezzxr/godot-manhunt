class_name PlayerCondition
extends Node

## Physical and psychological state of LENNY: health, stamina, panic and fatigue.
## Nothing regenerates instantly; sprinting costs, being seen costs more, and
## medical items only take the edge off.

signal died
signal damaged(amount: float, source_position: Vector3)

@export var max_health: float = 100.0
@export var max_stamina: float = 100.0

var health: float = 100.0
var stamina: float = 100.0
var panic: float = 0.0
var fatigue: float = 0.0
var exhausted: bool = false

var _stamina_regen_delay: float = 0.0
var _panic_target: float = 0.0
var _invulnerable_time: float = 0.0


func _ready() -> void:
	health = max_health
	stamina = max_stamina
	EventBus.player_health_changed.emit(health, max_health)
	EventBus.player_stamina_changed.emit(stamina, max_stamina)


func _process(delta: float) -> void:
	_invulnerable_time = maxf(_invulnerable_time - delta, 0.0)
	_stamina_regen_delay = maxf(_stamina_regen_delay - delta, 0.0)
	panic = move_toward(panic, _panic_target, delta * 2.2)
	_panic_target = move_toward(_panic_target, 0.0, delta * 0.6)
	fatigue = move_toward(
		fatigue, clampf(panic * 0.4 + (1.0 - stamina / max_stamina) * 0.5, 0.0, 1.0), delta * 0.12
	)
	_emit_condition()


func consume_stamina(amount: float) -> bool:
	if stamina <= 0.0:
		return false
	stamina = maxf(stamina - maxf(amount, 0.0), 0.0)
	_stamina_regen_delay = 0.9
	exhausted = stamina <= 1.0
	EventBus.player_stamina_changed.emit(stamina, max_stamina)
	return true


func regenerate_stamina(delta: float, resting: bool) -> void:
	if _stamina_regen_delay > 0.0 and not resting:
		return
	var rate: float = 16.0 if resting else 9.0
	rate *= lerpf(1.0, 0.55, clampf(panic / 100.0, 0.0, 1.0))
	stamina = minf(stamina + rate * delta, max_stamina)
	if stamina > 8.0:
		exhausted = false
	EventBus.player_stamina_changed.emit(stamina, max_stamina)


func take_damage(amount: float, source_position: Vector3 = Vector3.ZERO) -> void:
	if _invulnerable_time > 0.0 or health <= 0.0:
		return
	_invulnerable_time = 0.55
	health = maxf(health - maxf(amount, 0.0), 0.0)
	panic = clampf(panic + 18.0, 0.0, 100.0)
	_panic_target = clampf(_panic_target + 6.0, 0.0, 100.0)
	EventBus.player_health_changed.emit(health, max_health)
	damaged.emit(amount, source_position)
	EventBus.screen_effect_requested.emit("damage", clampf(amount / 35.0, 0.2, 1.0))
	if health <= 0.0:
		died.emit()
		EventBus.player_died.emit()


func heal(amount: float) -> void:
	health = minf(health + maxf(amount, 0.0), max_health)
	EventBus.player_health_changed.emit(health, max_health)


func reduce_panic(amount: float) -> void:
	panic = maxf(panic - maxf(amount, 0.0), 0.0)
	_panic_target = maxf(_panic_target - amount * 0.4, 0.0)


func set_panic_pressure(value: float) -> void:
	_panic_target = clampf(value, _panic_target, 100.0)


func add_panic(amount: float) -> void:
	panic = clampf(panic + amount, 0.0, 100.0)
	_panic_target = clampf(_panic_target + amount * 0.5, 0.0, 100.0)


func is_alive() -> bool:
	return health > 0.0


func get_speed_factor() -> float:
	var health_factor: float = clampf(health / max_health, 0.35, 1.0)
	var stamina_factor: float = clampf(stamina / 30.0, 0.6, 1.0)
	return health_factor * stamina_factor


func get_snapshot() -> Dictionary:
	return {
		"health": health,
		"max_health": max_health,
		"stamina": stamina,
		"max_stamina": max_stamina,
		"panic": panic,
		"fatigue": fatigue,
	}


func _emit_condition() -> void:
	EventBus.player_condition_changed.emit(get_snapshot())

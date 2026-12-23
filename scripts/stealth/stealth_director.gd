extends Node

## Global stealth referee. Aggregates every NPC's alertness into one threat value
## for the HUD, the camera and the audio, and holds the level-wide alarm state.
## Also feeds PITTY's commentary triggers.

const UPDATE_INTERVAL: float = 0.2

const STATE_CALM: int = 0
const STATE_SUSPICIOUS: int = 1
const STATE_ALERT: int = 2
const STATE_ALARM: int = 3

var threat_value: float = 0.0
var threat_state: int = 0
var alarm_level: int = 0
var alerted_npcs: Array[Node] = []
var _timer: float = 0.0
var _last_state: int = -1
var _alarm_decay: float = 0.0


func _ready() -> void:
	set_process(true)
	EventBus.level_ready.connect(_on_level_ready)
	EventBus.player_died.connect(_on_player_died)


func _process(delta: float) -> void:
	_timer -= delta
	_alarm_decay = maxf(_alarm_decay - delta, 0.0)
	if _alarm_decay <= 0.0 and alarm_level > 0:
		alarm_level = 0
		EventBus.alarm_changed.emit(alarm_level)
	if _timer > 0.0:
		return
	_timer = UPDATE_INTERVAL
	_recompute()


func _recompute() -> void:
	var highest: float = 0.0
	var alerted: int = 0
	alerted_npcs.clear()
	for raw_npc: Node in get_tree().get_nodes_in_group("npc"):
		if not raw_npc.has_method("get_alertness"):
			continue
		if raw_npc.has_method("is_neutralized") and bool(raw_npc.call("is_neutralized")):
			continue
		var value: float = float(raw_npc.call("get_alertness"))
		highest = maxf(highest, value)
		if value >= 0.99:
			alerted += 1
			alerted_npcs.append(raw_npc)
	threat_value = clampf(highest, 0.0, 1.0)
	var next_state: int = STATE_CALM
	if alarm_level > 0:
		next_state = STATE_ALARM
	elif highest >= 0.98:
		next_state = STATE_ALERT
	elif highest >= 0.35:
		next_state = STATE_SUSPICIOUS
	threat_state = next_state
	if next_state != _last_state:
		_last_state = next_state
		EventBus.detection_changed.emit(threat_value, threat_state)
		_on_state_changed(next_state)


func _on_state_changed(state: int) -> void:
	match state:
		STATE_SUSPICIOUS:
			AudioDirector.set_tension(0.45)
			PittyCore.request_comment("detection_high")
		STATE_ALERT:
			AudioDirector.set_tension(0.85)
			AudioDirector.play_stinger("stinger_high")
			PittyCore.request_comment("spotted")
		STATE_ALARM:
			AudioDirector.set_tension(1.0)
			AudioDirector.play_stinger("alarm")
		STATE_CALM:
			AudioDirector.set_tension(0.15)


func report_lost() -> void:
	PittyCore.request_comment("lost")


func report_alert(_npc: Node) -> void:
	alarm_level = 1
	_alarm_decay = 24.0
	EventBus.alarm_changed.emit(alarm_level)


func raise_alarm(level: int = 2, duration: float = 30.0) -> void:
	alarm_level = maxi(alarm_level, level)
	_alarm_decay = maxf(_alarm_decay, duration)
	EventBus.alarm_changed.emit(alarm_level)
	AudioDirector.play_stinger("alarm")


func clear_alarm() -> void:
	alarm_level = 0
	_alarm_decay = 0.0
	EventBus.alarm_changed.emit(alarm_level)


func get_threat_pressure() -> float:
	if threat_state >= STATE_ALERT:
		return 1.0
	if threat_state == STATE_SUSPICIOUS:
		return 0.35 + threat_value * 0.4
	return 0.0


func is_alarm_active() -> bool:
	return alarm_level > 0


func get_alerted_npcs() -> Array[Node]:
	return alerted_npcs


func get_state_name() -> String:
	match threat_state:
		STATE_SUSPICIOUS:
			return "SUSPICIOUS"
		STATE_ALERT:
			return "SPOTTED"
		STATE_ALARM:
			return "ALARM"
		_:
			return "CALM"


func _on_level_ready(_level_id: String, _display_name: String) -> void:
	threat_value = 0.0
	threat_state = STATE_CALM
	alarm_level = 0
	_last_state = -1
	alerted_npcs.clear()


func _on_player_died() -> void:
	clear_alarm()

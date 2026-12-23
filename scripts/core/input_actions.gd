class_name InputActions
extends RefCounted

## Input map bootstrap. The same map is stored in project.godot, but we re-add
## any missing action at runtime so a hand-edited project file cannot break play.

const DEADZONE: float = 0.2

const KEY_BINDINGS: Dictionary = {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"crouch": [KEY_CTRL, KEY_C],
	"jump": [KEY_SPACE],
	"interact": [KEY_E],
	"takedown": [KEY_Q],
	"attack": [KEY_F],
	"block": [KEY_R],
	"dodge": [KEY_V],
	"aim": [KEY_Z],
	"flashlight": [KEY_L],
	"inventory": [KEY_I],
	"documents": [KEY_J],
	"objectives": [KEY_TAB],
	"pause": [KEY_ESCAPE],
	"quicksave": [KEY_F5],
	"quickload": [KEY_F9],
	"skip_cinematic": [KEY_SPACE, KEY_ENTER],
	"toggle_mouse": [KEY_F1],
}

const MOUSE_BINDINGS: Dictionary = {
	"attack": [MOUSE_BUTTON_LEFT],
	"aim": [MOUSE_BUTTON_RIGHT],
}


static func ensure_actions() -> void:
	for action_name: String in KEY_BINDINGS:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name, DEADZONE)
		for keycode: int in KEY_BINDINGS[action_name]:
			var key_event: InputEventKey = InputEventKey.new()
			key_event.physical_keycode = keycode
			key_event.pressed = true
			InputMap.action_add_event(action_name, key_event)
	for action_name: String in MOUSE_BINDINGS:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name, DEADZONE)
		for button_index: int in MOUSE_BINDINGS[action_name]:
			var mouse_event: InputEventMouseButton = InputEventMouseButton.new()
			mouse_event.button_index = button_index
			mouse_event.pressed = true
			InputMap.action_add_event(action_name, mouse_event)


static func action_label(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return action_name
	for event: InputEvent in InputMap.action_get_events(action_name):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			return OS.get_keycode_string(key_event.physical_keycode)
		if event is InputEventMouseButton:
			var mouse_event: InputEventMouseButton = event as InputEventMouseButton
			match mouse_event.button_index:
				MOUSE_BUTTON_LEFT:
					return "LMB"
				MOUSE_BUTTON_RIGHT:
					return "RMB"
	return action_name.to_upper()

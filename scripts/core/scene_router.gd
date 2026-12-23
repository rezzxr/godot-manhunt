extends Node

## Fades between scenes behind a black loading card. Every transition goes
## through here so gameplay is never torn down while a tween is still running.

signal scene_changed(scene_path: String)
signal transition_started(target_path: String)
signal transition_finished(target_path: String)

const GAMEPLAY_MARKERS: Array[String] = ["/hospital/", "/mercer_city/", "/ost_arcues/"]

var _layer: CanvasLayer
var _fade: ColorRect
var _title_label: Label
var _subtitle_label: Label
var _tip_label: Label
var _busy: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay()


func is_busy() -> bool:
	return _busy


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "TransitionLayer"
	_layer.layer = 120
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)
	var center: CenterContainer = CenterContainer.new()
	center.name = "LoadingCard"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 30)
	_title_label.add_theme_color_override("font_color", Color(0.82, 0.85, 0.82, 1.0))
	_title_label.add_theme_constant_override("outline_size", 4)
	_title_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	column.add_child(_title_label)
	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 16)
	_subtitle_label.add_theme_color_override("font_color", Color(0.52, 0.6, 0.58, 1.0))
	column.add_child(_subtitle_label)
	_tip_label = Label.new()
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.add_theme_font_size_override("font_size", 13)
	_tip_label.add_theme_color_override("font_color", Color(0.35, 0.4, 0.38, 1.0))
	_tip_label.text = "MERCER SYNDROME"
	column.add_child(_tip_label)
	_title_label.visible = false
	_subtitle_label.visible = false
	_tip_label.visible = false


func change_scene(
	scene_path: String, title: String = "", subtitle: String = "", instant: bool = false
) -> bool:
	if _busy:
		return false
	if not ResourceLoader.exists(scene_path):
		GameLog.error("Scene not found: %s" % scene_path)
		return false
	_busy = true
	transition_started.emit(scene_path)
	_show_card(title, subtitle)
	if not instant:
		await _fade_to(1.0, 0.45)
	get_tree().paused = false
	var is_gameplay: bool = _is_gameplay_scene(scene_path)
	if is_gameplay:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var error: Error = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		GameLog.error("Failed to change scene to %s (error %d)" % [scene_path, error])
		_hide_card()
		await _fade_to(0.0, 0.3)
		_busy = false
		return false
	await get_tree().process_frame
	await get_tree().process_frame
	if not instant:
		await get_tree().create_timer(0.2).timeout
		_hide_card()
		await _fade_to(0.0, 0.6)
	else:
		_hide_card()
		_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_busy = false
	scene_changed.emit(scene_path)
	transition_finished.emit(scene_path)
	return true


func reload_scene(title: String = "RESTORING CHECKPOINT") -> void:
	var current: Node = get_tree().current_scene
	if current == null:
		return
	var path: String = current.scene_file_path
	if path == "":
		return
	await change_scene(path, title, "")


func change_to_main_menu() -> void:
	await change_scene(LevelRegistry.MAIN_MENU_SCENE, "", "")


func _is_gameplay_scene(scene_path: String) -> bool:
	for marker: String in GAMEPLAY_MARKERS:
		if scene_path.contains(marker):
			return true
	return false


func _show_card(title: String, subtitle: String) -> void:
	_title_label.text = title
	_subtitle_label.text = subtitle
	_title_label.visible = title != ""
	_subtitle_label.visible = subtitle != ""
	_tip_label.visible = true


func _hide_card() -> void:
	_title_label.visible = false
	_subtitle_label.visible = false
	_tip_label.visible = false


func _fade_to(target_alpha: float, duration: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "color:a", target_alpha, duration)
	await tween.finished

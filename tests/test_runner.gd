extends SceneTree

## Headless test runner. Godot loads global classes for a --script run, so the
## cases can use the same static data loaders as the game.
##
##   godot --headless --path . --script tests/test_runner.gd
##
## The runner exits with code 1 when any assertion fails.

const CASES: Array[Script] = [
	preload("res://tests/cases/test_data.gd"),
	preload("res://tests/cases/test_blueprints.gd"),
	preload("res://tests/cases/test_math.gd"),
	preload("res://tests/cases/test_profiles.gd"),
	preload("res://tests/cases/test_input_map.gd"),
	preload("res://tests/cases/test_ui_theme.gd"),
]


func _initialize() -> void:
	var total: int = 0
	var failures: int = 0
	for case_script: Script in CASES:
		var result: Array = case_script.run() as Array
		for raw_entry: Variant in result:
			var entry: Dictionary = raw_entry as Dictionary
			total += 1
			if not bool(entry.get("ok", false)):
				failures += 1
				printerr(
					"FAIL  %s - %s" % [str(entry.get("name", "?")), str(entry.get("message", ""))]
				)
	print("%d checks, %d failures" % [total, failures])
	if failures > 0:
		quit(1)
	else:
		print("TESTS OK")
		quit(0)

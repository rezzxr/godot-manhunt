extends Node

## Persistent narrative state: named flags, counters and a small condition
## evaluator. Levels, dialogue and the ending manager all query this store.

signal flag_changed(flag_name: String, value: Variant)

var flags: Dictionary = {}
var counters: Dictionary = {}


func set_flag(flag_name: String, value: Variant = true) -> void:
	if flags.get(flag_name) == value:
		return
	flags[flag_name] = value
	flag_changed.emit(flag_name, value)


func clear_flag(flag_name: String) -> void:
	if not flags.has(flag_name):
		return
	flags.erase(flag_name)
	flag_changed.emit(flag_name, false)


func has_flag(flag_name: String) -> bool:
	return bool(flags.get(flag_name, false))


func get_flag(flag_name: String, fallback: Variant = false) -> Variant:
	return flags.get(flag_name, fallback)


func add_counter(counter_name: String, amount: int = 1) -> int:
	counters[counter_name] = int(counters.get(counter_name, 0)) + amount
	return int(counters[counter_name])


func get_counter(counter_name: String) -> int:
	return int(counters.get(counter_name, 0))


func set_counter(counter_name: String, value: int) -> void:
	counters[counter_name] = value


func max_counter(counter_name: String, value: int) -> void:
	counters[counter_name] = maxi(get_counter(counter_name), value)


## Condition format:
## { "all": ["a", "b"], "none": ["c"], "min_counter": {"evidence": 3},
##   "max_counter": {"trust": 2}, "any": ["d", "e"] }
func check(condition: Dictionary) -> bool:
	if condition.is_empty():
		return true
	for flag_name: Variant in condition.get("all", []):
		if not has_flag(str(flag_name)):
			return false
	for flag_name: Variant in condition.get("none", []):
		if has_flag(str(flag_name)):
			return false
	var any_flags: Array = condition.get("any", [])
	if not any_flags.is_empty():
		var matched: bool = false
		for flag_name: Variant in any_flags:
			if has_flag(str(flag_name)):
				matched = true
				break
		if not matched:
			return false
	var minimums: Dictionary = condition.get("min_counter", {})
	for counter_name: Variant in minimums:
		if get_counter(str(counter_name)) < int(minimums[counter_name]):
			return false
	var maximums: Dictionary = condition.get("max_counter", {})
	for counter_name: Variant in maximums:
		if get_counter(str(counter_name)) > int(maximums[counter_name]):
			return false
	return true


func describe_condition(condition: Dictionary) -> String:
	return JSON.stringify(condition)


func reset() -> void:
	flags.clear()
	counters.clear()
	flag_changed.emit("", false)


func to_dict() -> Dictionary:
	return {"flags": flags.duplicate(true), "counters": counters.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	reset()
	flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	counters = (data.get("counters", {}) as Dictionary).duplicate(true)

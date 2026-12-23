class_name GameLog
extends RefCounted

## Tiny logger with a single prefix so the console output stays readable while
## debugging the many runtime-generated systems.

const PREFIX: String = "[Mercer]"


static func info(message: String) -> void:
	print("%s %s" % [PREFIX, message])


static func debug(message: String) -> void:
	if OS.is_debug_build():
		print("%s %s" % [PREFIX, message])


static func warn(message: String) -> void:
	push_warning("%s %s" % [PREFIX, message])


static func error(message: String) -> void:
	push_error("%s %s" % [PREFIX, message])

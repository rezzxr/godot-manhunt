extends RefCounted

## Utility maths used by the camera, guard perception and pitty selection.


static func run() -> Array:
	var checks: Array = []
	checks.append(
		_check(
			"flat removes height",
			MathUtils.flat(Vector3(3.0, 9.0, 4.0)).is_equal_approx(Vector3(3.0, 0.0, 4.0))
		)
	)
	checks.append(_check("damp converges", absf(MathUtils.damp(0.0, 10.0, 8.0, 1.0) - 10.0) < 0.01))
	checks.append(
		_check("move_towards clamps", is_equal_approx(MathUtils.move_towards(0.0, 10.0, 3.0), 3.0))
	)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1234
	var picked: Variant = MathUtils.weighted_pick(
		[{"weight": 1.0, "value": "a"}, {"weight": 0.0, "value": "b"}], rng
	)
	checks.append(_check("weighted_pick respects zero weight", str(picked) == "a", str(picked)))
	var direction: Vector3 = MathUtils.flat_direction(Vector3.ZERO, Vector3(0.0, 2.0, -5.0))
	checks.append(_check("flat_direction normalised", is_equal_approx(direction.length(), 1.0)))
	return checks


static func _check(name: String, ok: bool, message: String = "") -> Dictionary:
	return {"name": name, "ok": ok, "message": message}

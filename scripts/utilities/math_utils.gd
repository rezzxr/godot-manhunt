class_name MathUtils
extends RefCounted

## Small deterministic helpers shared by the controller, camera and AI.


static func damp(current: float, target: float, smoothing: float, delta: float) -> float:
	if smoothing <= 0.0:
		return target
	return lerpf(current, target, 1.0 - exp(-smoothing * delta))


static func damp_vector(
	current: Vector3, target: Vector3, smoothing: float, delta: float
) -> Vector3:
	if smoothing <= 0.0:
		return target
	return current.lerp(target, 1.0 - exp(-smoothing * delta))


static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)


static func flat_direction(from_point: Vector3, to_point: Vector3) -> Vector3:
	var direction: Vector3 = flat(to_point - from_point)
	if direction.length_squared() < 0.0001:
		return Vector3.ZERO
	return direction.normalized()


static func signed_angle(from_direction: Vector3, to_direction: Vector3) -> float:
	var a: Vector3 = flat(from_direction).normalized()
	var b: Vector3 = flat(to_direction).normalized()
	if a.length_squared() < 0.0001 or b.length_squared() < 0.0001:
		return 0.0
	return atan2(a.cross(b).y, a.dot(b))


static func move_towards(current: float, target: float, max_delta: float) -> float:
	if absf(target - current) <= max_delta:
		return target
	return current + signf(target - current) * max_delta


static func clamp_normalized(value: float) -> float:
	return clampf(value, 0.0, 1.0)


static func remap_unclamped(
	value: float, in_min: float, in_max: float, out_min: float, out_max: float
) -> float:
	if is_equal_approx(in_min, in_max):
		return out_min
	return out_min + (value - in_min) * (out_max - out_min) / (in_max - in_min)


static func weighted_pick(entries: Array, rng: RandomNumberGenerator) -> Variant:
	var total: float = 0.0
	for entry: Dictionary in entries:
		total += maxf(float(entry.get("weight", 1.0)), 0.0)
	if total <= 0.0 or entries.is_empty():
		return null
	var roll: float = rng.randf() * total
	for entry: Dictionary in entries:
		roll -= maxf(float(entry.get("weight", 1.0)), 0.0)
		if roll <= 0.0:
			return entry.get("value", entry)
	return entries[entries.size() - 1].get("value", entries[entries.size() - 1])


static func ring_point(center: Vector3, radius: float, angle: float) -> Vector3:
	return center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
